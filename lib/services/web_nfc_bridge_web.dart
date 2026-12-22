import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:ndef_record/ndef_record.dart';

import '../models/nfc_chip_catalog.dart';
import 'ndef_encoder.dart';
import 'nfc_writer_service.dart';

@JS('NDEFReader')
extension type _NDEFReader._(JSObject _) implements JSObject {
  external factory _NDEFReader();
  external JSPromise<JSAny?> write(JSObject message);
  external JSPromise<JSAny?> scan();
}

bool isWebNfcSupportedImpl() {
  try {
    return globalContext.has('NDEFReader');
  } catch (_) {
    return false;
  }
}

Future<TagWriteOutcome> writeWebNfcMessageImpl(NdefMessage message) async {
  if (!isWebNfcSupportedImpl()) {
    return const TagWriteOutcome(
      success: false,
      errorMessage:
          'Este navegador (Mac ou Safari iPhone) não suporta Web NFC. Use o app Android (.apk), Chrome no Android, ou exporte para NFC TagWriter no iPhone.',
    );
  }

  try {
    final reader = _NDEFReader();
    final jsRecords = <JSObject>[];

    for (final rec in message.records) {
      final obj = JSObject();
      final decoded = NdefEncoder.decodeMessage(NdefMessage(records: [rec])).first;

      if (rec.typeNameFormat == TypeNameFormat.wellKnown) {
        final typeStr = utf8.decode(rec.type, allowMalformed: true);
        if (typeStr == 'U') {
          obj['recordType'] = 'url'.toJS;
          obj['data'] = decoded.content.toJS;
        } else if (typeStr == 'T') {
          obj['recordType'] = 'text'.toJS;
          obj['data'] = decoded.content.toJS;
          final langLen = rec.payload.isNotEmpty ? (rec.payload[0] & 0x3F) : 0;
          if (langLen > 0 && rec.payload.length >= 1 + langLen) {
            final lang = utf8.decode(
              rec.payload.sublist(1, 1 + langLen),
              allowMalformed: true,
            );
            obj['lang'] = lang.toJS;
          }
        } else {
          obj['recordType'] = typeStr.toJS;
          obj['data'] = rec.payload.toJS;
        }
      } else if (rec.typeNameFormat == TypeNameFormat.media) {
        final mime = utf8.decode(rec.type, allowMalformed: true);
        obj['recordType'] = 'mime'.toJS;
        obj['mediaType'] = mime.toJS;
        obj['data'] = rec.payload.toJS;
      } else if (rec.typeNameFormat == TypeNameFormat.external) {
        final extType = utf8.decode(rec.type, allowMalformed: true);
        obj['recordType'] = extType.toJS;
        obj['data'] = rec.payload.toJS;
      } else if (rec.typeNameFormat == TypeNameFormat.empty) {
        obj['recordType'] = 'empty'.toJS;
      } else {
        obj['recordType'] = 'text'.toJS;
        obj['data'] = decoded.content.toJS;
      }
      jsRecords.add(obj);
    }

    final payload = JSObject();
    payload['records'] = jsRecords.toJS;

    await reader.write(payload).toDart;
    return const TagWriteOutcome(success: true);
  } catch (e) {
    return TagWriteOutcome(
      success: false,
      errorMessage: 'Falha ao gravar via Web NFC: $e',
    );
  }
}

Future<TagInspectionResult> readWebNfcSingleTagImpl() async {
  if (!isWebNfcSupportedImpl()) {
    throw UnsupportedError(
      'Este navegador não suporta Web NFC. Use Chrome no Android ou o app instalado.',
    );
  }

  final reader = _NDEFReader();
  final completer = Completer<TagInspectionResult>();

  final onReading = ((JSObject event) {
    if (completer.isCompleted) return;
    try {
      final uidRaw = (event['serialNumber'] as JSString?)?.toDart ?? 'Desconhecido';
      final uid = uidRaw.toUpperCase();
      final msgObj = event['message'] as JSObject?;
      final recordsAny = msgObj?['records'];
      final decodedList = <DecodedRecordPreview>[];
      int totalBytes = 0;

      if (recordsAny != null && recordsAny.isA<JSArray>()) {
        final jsArr = (recordsAny as JSArray).toDart;
        for (final item in jsArr) {
          if (item == null || !item.isA<JSObject>()) continue;
          final rec = item as JSObject;
          final rType = (rec['recordType'] as JSString?)?.toDart ?? 'unknown';
          final mediaType = (rec['mediaType'] as JSString?)?.toDart ?? '';
          final dataView = rec['data'] as JSDataView?;
          Uint8List bytes = Uint8List(0);
          if (dataView != null) {
            final bd = dataView.toDart;
            bytes = bd.buffer.asUint8List(bd.offsetInBytes, bd.lengthInBytes);
          }
          totalBytes += bytes.length;
          final text = utf8.decode(bytes, allowMalformed: true);
          decodedList.add(
            DecodedRecordPreview(
              formatLabel: rType == 'url'
                  ? 'Well-Known URI'
                  : rType == 'text'
                      ? 'Well-Known Text'
                      : mediaType.isNotEmpty
                          ? 'MIME Media'
                          : rType,
              typeLabel: mediaType.isNotEmpty ? mediaType : rType,
              content: text,
              byteLength: bytes.length,
              tnfName: rType,
              payloadHex: NdefEncoder.bytesToHex(bytes),
              hexDump: NdefEncoder.formatHexDump(bytes),
            ),
          );
        }
      }

      completer.complete(
        TagInspectionResult(
          uid: uid,
          isWritable: true,
          maxSize: totalBytes > 137 ? 504 : 144,
          usedBytes: totalBytes,
          records: decodedList,
          technologies: const ['Web NFC (NDEF)'],
          manufacturer: NfcChipCatalog.identifyManufacturer(uid),
          chipEstimate: NfcChipCatalog.estimateChipModel(
            uidHex: uid,
            maxSize: totalBytes > 137 ? 504 : 144,
          ),
          scannedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      if (!completer.isCompleted) completer.completeError(e);
    }
  }).toJS;

  reader.callMethod('addEventListener'.toJS, 'reading'.toJS, onReading);
  await reader.scan().toDart;

  return completer.future.timeout(
    const Duration(seconds: 45),
    onTimeout: () => throw TimeoutException('Nenhuma tag NFC aproximada em 45s.'),
  );
}
