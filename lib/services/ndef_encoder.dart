import 'dart:convert';
import 'dart:typed_data';

import 'package:ndef_record/ndef_record.dart';

import '../models/nfc_batch_item.dart';
import '../models/nfc_content_type.dart';

class DecodedRecordPreview {
  const DecodedRecordPreview({
    required this.formatLabel,
    required this.typeLabel,
    required this.content,
    required this.byteLength,
    required this.tnfName,
    required this.payloadHex,
    required this.hexDump,
  });

  final String formatLabel;
  final String typeLabel;
  final String content;
  final int byteLength;
  final String tnfName;
  final String payloadHex;
  final String hexDump;
}

class NdefEncoder {
  /// Official NFC Forum URI Record Type Definition prefix table (codes 0x00 - 0x23).
  static const List<String> uriPrefixes = [
    '', // 0x00
    'http://www.', // 0x01
    'https://www.', // 0x02
    'http://', // 0x03
    'https://', // 0x04
    'tel:', // 0x05
    'mailto:', // 0x06
    'ftp://anonymous:anonymous@', // 0x07
    'ftp://ftp.', // 0x08
    'ftps://', // 0x09
    'sftp://', // 0x0A
    'smb://', // 0x0B
    'nfs://', // 0x0C
    'ftp://', // 0x0D
    'dav://', // 0x0E
    'news:', // 0x0F
    'telnet://', // 0x10
    'imap:', // 0x11
    'rtsp://', // 0x12
    'urn:', // 0x13
    'pop:', // 0x14
    'sip:', // 0x15
    'sips:', // 0x16
    'tftp:', // 0x17
    'btspp://', // 0x18
    'btl2cap://', // 0x19
    'btgoep://', // 0x1A
    'tcpobex://', // 0x1B
    'irdaobex://', // 0x1C
    'file://', // 0x1D
    'urn:epc:id:', // 0x1E
    'urn:epc:tag:', // 0x1F
    'urn:epc:pat:', // 0x20
    'urn:epc:raw:', // 0x21
    'urn:epc:', // 0x22
    'urn:nfc:', // 0x23
  ];

  /// Encodes a full [NfcBatchItem] including its primary record and any bundled
  /// multi-records ([NfcBatchItem.extraRecords]) into a single [NdefMessage].
  static NdefMessage encodeItem(NfcBatchItem item) {
    final records = <NdefRecord>[
      encodeSingleRecord(item.type, item.fields),
      for (final extra in item.extraRecords)
        encodeSingleRecord(extra.type, extra.fields),
    ];
    return NdefMessage(records: records);
  }

  /// Creates an empty NDEF message (used to erase/reset writable NFC tags).
  static NdefMessage createEmptyMessage() {
    return NdefMessage(
      records: [
        NdefRecord(
          typeNameFormat: TypeNameFormat.empty,
          type: Uint8List(0),
          identifier: Uint8List(0),
          payload: Uint8List(0),
        ),
      ],
    );
  }

  static NdefMessage encodeFields(
    NfcContentType type,
    Map<String, String> fields,
  ) {
    return NdefMessage(records: [encodeSingleRecord(type, fields)]);
  }

  static NdefRecord encodeSingleRecord(
    NfcContentType type,
    Map<String, String> fields,
  ) {
    return switch (type) {
      NfcContentType.url =>
        createUriRecord(_normalizeUrl(fields['url'] ?? '')),
      NfcContentType.text => createTextRecord(
          fields['text'] ?? '',
          languageCode: (fields['lang']?.trim().isNotEmpty ?? false)
              ? fields['lang']!.trim()
              : 'pt',
        ),
      NfcContentType.whatsapp => createUriRecord(_buildWhatsappUri(fields)),
      NfcContentType.phone => createUriRecord(
          'tel:${_cleanPhone(fields['phone'] ?? '', keepPlus: true)}',
        ),
      NfcContentType.sms => createUriRecord(_buildSmsUri(fields)),
      NfcContentType.email => createUriRecord(_buildMailtoUri(fields)),
      NfcContentType.vcard => createMimeRecord(
          'text/vcard',
          Uint8List.fromList(utf8.encode(_buildVcard(fields))),
        ),
      NfcContentType.wifi => createMimeRecord(
          'application/vnd.wfa.wsc',
          _buildWifiWscPayload(
            ssid: fields['ssid'] ?? '',
            password: fields['password'] ?? '',
            authLabel: fields['auth'] ?? 'WPA2-Personal',
          ),
        ),
      NfcContentType.location => createUriRecord(_buildLocationUri(fields)),
      NfcContentType.social => createUriRecord(_buildSocialUri(fields)),
      NfcContentType.pix => createTextRecord(
          (fields['payload'] ?? '').trim(),
          languageCode: 'pt',
        ),
      NfcContentType.iosShortcut => createUriRecord(_buildShortcutUri(fields)),
      NfcContentType.facetime => createUriRecord(_buildFacetimeUri(fields)),
      NfcContentType.deepLink => createUriRecord((fields['uri'] ?? '').trim()),
      NfcContentType.bluetooth => createMimeRecord(
          'application/vnd.bluetooth.ep.oob',
          _buildBluetoothOobPayload(fields['mac'] ?? ''),
        ),
      NfcContentType.androidApp => createExternalRecord(
          'android.com',
          'pkg',
          Uint8List.fromList(utf8.encode((fields['packageName'] ?? '').trim())),
        ),
      NfcContentType.mime => createMimeRecord(
          (fields['mimeType']?.trim().isNotEmpty ?? false)
              ? fields['mimeType']!.trim()
              : 'text/plain',
          Uint8List.fromList(utf8.encode(fields['data'] ?? '')),
        ),
      NfcContentType.externalRecord => createExternalRecord(
          (fields['domain'] ?? 'app.local').trim(),
          (fields['type'] ?? 'custom').trim(),
          Uint8List.fromList(utf8.encode(fields['payload'] ?? '')),
        ),
      NfcContentType.googleReview =>
        createUriRecord(_buildGoogleReviewUri(fields)),
      NfcContentType.menu => createUriRecord(_buildMenuUri(fields)),
      NfcContentType.utmUrl => createUriRecord(_buildUtmUri(fields)),
      NfcContentType.coupon => _buildCouponRecord(fields),
      NfcContentType.crypto => createUriRecord(_buildCryptoUri(fields)),
      NfcContentType.music => createUriRecord(_buildMusicUri(fields)),
      NfcContentType.appStore => createUriRecord(_buildAppStoreUri(fields)),
      NfcContentType.smartPoster => _buildSmartPosterRecord(fields),
      NfcContentType.calendarEvent => createMimeRecord(
          'text/calendar',
          Uint8List.fromList(utf8.encode(_buildCalendarEvent(fields))),
        ),
      NfcContentType.medicalIce => createTextRecord(
          _buildMedicalIceText(fields),
          languageCode: 'pt',
        ),
      NfcContentType.antiCounterfeit =>
        createUriRecord(_buildAntiCounterfeitUri(fields)),
      NfcContentType.assetTag => createMimeRecord(
          'application/json',
          Uint8List.fromList(utf8.encode(_buildAssetJson(fields))),
        ),
      NfcContentType.webhook => createUriRecord(_buildWebhookUri(fields)),
      NfcContentType.rawHex => _buildRawHexRecord(fields),
      NfcContentType.pokerCard => createTextRecord(
          _buildPokerCardPayload(fields),
          languageCode: 'en',
        ),
      NfcContentType.pokerChip => createTextRecord(
          _buildPokerChipPayload(fields),
          languageCode: 'en',
        ),
      NfcContentType.pokerPlayer => createTextRecord(
          _buildPokerPlayerPayload(fields),
          languageCode: 'pt',
        ),
      NfcContentType.gameItem => createMimeRecord(
          'application/json',
          Uint8List.fromList(utf8.encode(_buildGameItemJson(fields))),
        ),
      NfcContentType.accessPass => createUriRecord(_buildAccessPassUri(fields)),
      NfcContentType.patrolPoint =>
        createUriRecord(_buildPatrolPointUri(fields)),
      NfcContentType.productPassport =>
        createUriRecord(_buildProductPassportUri(fields)),
      NfcContentType.petTag => createUriRecord(_buildPetTagUri(fields)),
    };
  }

  /// Creates an NFC Forum Well-Known Text record (TNF=0x01, Type='T').
  static NdefRecord createTextRecord(
    String text, {
    String languageCode = 'pt',
  }) {
    final langBytes = ascii.encode(
      languageCode.length > 63 ? languageCode.substring(0, 63) : languageCode,
    );
    final textBytes = utf8.encode(text);
    final statusByte = langBytes.length & 0x3F;
    final payload = Uint8List(1 + langBytes.length + textBytes.length)
      ..[0] = statusByte
      ..setRange(1, 1 + langBytes.length, langBytes)
      ..setRange(
        1 + langBytes.length,
        1 + langBytes.length + textBytes.length,
        textBytes,
      );

    return NdefRecord(
      typeNameFormat: TypeNameFormat.wellKnown,
      type: Uint8List.fromList(const [0x54]), // 'T'
      identifier: Uint8List(0),
      payload: payload,
    );
  }

  /// Creates an NFC Forum Well-Known URI record (TNF=0x01, Type='U').
  static NdefRecord createUriRecord(String uriString) {
    final trimmed = uriString.trim();
    int prefixCode = 0x00;
    String remainder = trimmed;

    int bestLen = 0;
    for (int i = 1; i < uriPrefixes.length; i++) {
      final prefix = uriPrefixes[i];
      if (trimmed.startsWith(prefix) && prefix.length > bestLen) {
        prefixCode = i;
        bestLen = prefix.length;
        remainder = trimmed.substring(prefix.length);
      }
    }

    final remainderBytes = utf8.encode(remainder);
    final payload = Uint8List(1 + remainderBytes.length)
      ..[0] = prefixCode
      ..setRange(1, 1 + remainderBytes.length, remainderBytes);

    return NdefRecord(
      typeNameFormat: TypeNameFormat.wellKnown,
      type: Uint8List.fromList(const [0x55]), // 'U'
      identifier: Uint8List(0),
      payload: payload,
    );
  }

  /// Creates a MIME Media record (TNF=0x02).
  static NdefRecord createMimeRecord(String mimeType, Uint8List data) {
    return NdefRecord(
      typeNameFormat: TypeNameFormat.media,
      type: Uint8List.fromList(ascii.encode(mimeType.trim())),
      identifier: Uint8List(0),
      payload: data,
    );
  }

  /// Creates an NFC Forum External Type record (TNF=0x04, Type=`domain:type`).
  static NdefRecord createExternalRecord(
    String domain,
    String type,
    Uint8List data,
  ) {
    final cleanDomain = domain.trim().toLowerCase();
    final cleanType = type.trim();
    return NdefRecord(
      typeNameFormat: TypeNameFormat.external,
      type: Uint8List.fromList(utf8.encode('$cleanDomain:$cleanType')),
      identifier: Uint8List(0),
      payload: data,
    );
  }

  /// Creates an official NFC Forum Smart Poster record (TNF=0x01, Type='Sp')
  /// containing nested URI ('U') and Title ('T') NDEF sub-records.
  static NdefRecord _buildSmartPosterRecord(Map<String, String> fields) {
    final uri = _normalizeUrl(fields['url'] ?? '');
    final title = (fields['title'] ?? '').trim();
    final lang = (fields['lang']?.trim().isNotEmpty ?? false)
        ? fields['lang']!.trim()
        : 'pt';

    final subRecords = <NdefRecord>[
      createUriRecord(uri),
      if (title.isNotEmpty) createTextRecord(title, languageCode: lang),
    ];

    final bytes = _serializeNdefRecords(subRecords);
    return NdefRecord(
      typeNameFormat: TypeNameFormat.wellKnown,
      type: Uint8List.fromList(const [0x53, 0x70]), // 'Sp'
      identifier: Uint8List(0),
      payload: bytes,
    );
  }

  /// Serializes a list of NDEF records into standard NFC Forum binary format.
  static Uint8List _serializeNdefRecords(List<NdefRecord> records) {
    final builder = BytesBuilder();
    for (int i = 0; i < records.length; i++) {
      final rec = records[i];
      final mb = i == 0 ? 0x80 : 0x00;
      final me = i == records.length - 1 ? 0x40 : 0x00;
      final sr = rec.payload.length <= 255 ? 0x10 : 0x00;
      final il = rec.identifier.isNotEmpty ? 0x08 : 0x00;
      final tnf = _tnfToInt(rec.typeNameFormat) & 0x07;

      builder.addByte(mb | me | sr | il | tnf);
      builder.addByte(rec.type.length);
      if (sr != 0) {
        builder.addByte(rec.payload.length);
      } else {
        final len = rec.payload.length;
        builder.add([
          (len >> 24) & 0xFF,
          (len >> 16) & 0xFF,
          (len >> 8) & 0xFF,
          len & 0xFF,
        ]);
      }
      if (il != 0) {
        builder.addByte(rec.identifier.length);
      }
      builder.add(rec.type);
      if (il != 0) builder.add(rec.identifier);
      builder.add(rec.payload);
    }
    return builder.toBytes();
  }

  static int _tnfToInt(TypeNameFormat tnf) {
    return switch (tnf) {
      TypeNameFormat.empty => 0x00,
      TypeNameFormat.wellKnown => 0x01,
      TypeNameFormat.media => 0x02,
      TypeNameFormat.absoluteUri => 0x03,
      TypeNameFormat.external => 0x04,
      TypeNameFormat.unknown => 0x05,
      TypeNameFormat.unchanged => 0x06,
    };
  }

  /// Returns a human-readable recommendation for common NFC tag capacities.
  static String recommendedTagChip(int byteLength) {
    if (byteLength <= 48) return 'Ultralight / NTAG213';
    if (byteLength <= 137) return 'NTAG213 (144 B)';
    if (byteLength <= 492) return 'NTAG215 (504 B)';
    if (byteLength <= 872) return 'NTAG216 (888 B)';
    return 'Tag > 1 KB necessária';
  }

  static String previewText(NfcContentType type, Map<String, String> fields) {
    return switch (type) {
      NfcContentType.url => _normalizeUrl(fields['url'] ?? ''),
      NfcContentType.text => fields['text'] ?? '',
      NfcContentType.whatsapp => _buildWhatsappUri(fields),
      NfcContentType.phone =>
        'tel:${_cleanPhone(fields['phone'] ?? '', keepPlus: true)}',
      NfcContentType.sms => _buildSmsUri(fields),
      NfcContentType.email => _buildMailtoUri(fields),
      NfcContentType.vcard => _buildVcard(fields),
      NfcContentType.wifi =>
        'SSID: ${fields['ssid'] ?? ''} | Seg: ${fields['auth'] ?? 'WPA2-Personal'}',
      NfcContentType.location => _buildLocationUri(fields),
      NfcContentType.social => _buildSocialUri(fields),
      NfcContentType.pix => (fields['payload'] ?? '').trim(),
      NfcContentType.iosShortcut => _buildShortcutUri(fields),
      NfcContentType.facetime => _buildFacetimeUri(fields),
      NfcContentType.deepLink => (fields['uri'] ?? '').trim(),
      NfcContentType.bluetooth =>
        'BT MAC: ${(fields['mac'] ?? '').toUpperCase()}',
      NfcContentType.androidApp =>
        'AAR: ${(fields['packageName'] ?? '').trim()}',
      NfcContentType.mime =>
        '${fields['mimeType'] ?? 'text/plain'}\n${fields['data'] ?? ''}',
      NfcContentType.externalRecord =>
        '${fields['domain'] ?? ''}:${fields['type'] ?? ''}\n${fields['payload'] ?? ''}',
      NfcContentType.googleReview => _buildGoogleReviewUri(fields),
      NfcContentType.menu => _buildMenuUri(fields),
      NfcContentType.utmUrl => _buildUtmUri(fields),
      NfcContentType.coupon => _buildCouponPreview(fields),
      NfcContentType.crypto => _buildCryptoUri(fields),
      NfcContentType.music => _buildMusicUri(fields),
      NfcContentType.appStore => _buildAppStoreUri(fields),
      NfcContentType.smartPoster =>
        '${(fields['title'] ?? '').trim()}\n${_normalizeUrl(fields['url'] ?? '')}',
      NfcContentType.calendarEvent => _buildCalendarEvent(fields),
      NfcContentType.medicalIce => _buildMedicalIceText(fields),
      NfcContentType.antiCounterfeit => _buildAntiCounterfeitUri(fields),
      NfcContentType.assetTag => _buildAssetJson(fields),
      NfcContentType.webhook => _buildWebhookUri(fields),
      NfcContentType.rawHex =>
        'TNF:${fields['tnf'] ?? 'wellKnown'} TYPE:0x${fields['typeHex'] ?? ''} PAYLOAD:${fields['payloadHex'] ?? ''}',
      NfcContentType.pokerCard => _buildPokerCardPayload(fields),
      NfcContentType.pokerChip => _buildPokerChipPayload(fields),
      NfcContentType.pokerPlayer => _buildPokerPlayerPayload(fields),
      NfcContentType.gameItem => _buildGameItemJson(fields),
      NfcContentType.accessPass => _buildAccessPassUri(fields),
      NfcContentType.patrolPoint => _buildPatrolPointUri(fields),
      NfcContentType.productPassport => _buildProductPassportUri(fields),
      NfcContentType.petTag => _buildPetTagUri(fields),
    };
  }

  /// Decodes any NDEF message into rich readable + hex dump previews.
  static List<DecodedRecordPreview> decodeMessage(NdefMessage message) {
    return message.records.map(_decodeRecord).toList();
  }

  static DecodedRecordPreview _decodeRecord(NdefRecord record) {
    final typeStr = _safeUtf8(record.type);
    final payloadHex = bytesToHex(record.payload);
    final hexDump = formatHexDump(record.payload);
    final tnfName = record.typeNameFormat.name;

    if (record.typeNameFormat == TypeNameFormat.empty) {
      return DecodedRecordPreview(
        formatLabel: 'Registro Vazio',
        typeLabel: 'EMPTY',
        content: '(Tag formatada / vazia)',
        byteLength: record.byteLength,
        tnfName: tnfName,
        payloadHex: payloadHex,
        hexDump: hexDump,
      );
    }

    if (record.typeNameFormat == TypeNameFormat.wellKnown) {
      if (typeStr == 'T' && record.payload.isNotEmpty) {
        final status = record.payload[0];
        final isUtf16 = (status & 0x80) != 0;
        final langLen = status & 0x3F;
        if (record.payload.length >= 1 + langLen) {
          final lang = _safeUtf8(record.payload.sublist(1, 1 + langLen));
          final bodyBytes = record.payload.sublist(1 + langLen);
          final text = isUtf16
              ? String.fromCharCodes(bodyBytes)
              : _safeUtf8(bodyBytes);
          return DecodedRecordPreview(
            formatLabel: 'Well-Known Text',
            typeLabel: 'T ($lang)',
            content: text,
            byteLength: record.byteLength,
            tnfName: tnfName,
            payloadHex: payloadHex,
            hexDump: hexDump,
          );
        }
      } else if (typeStr == 'U' && record.payload.isNotEmpty) {
        final code = record.payload[0];
        final prefix = code < uriPrefixes.length ? uriPrefixes[code] : '';
        final rest = _safeUtf8(record.payload.sublist(1));
        return DecodedRecordPreview(
          formatLabel: 'Well-Known URI',
          typeLabel: 'U (0x${code.toRadixString(16).padLeft(2, '0')})',
          content: '$prefix$rest',
          byteLength: record.byteLength,
          tnfName: tnfName,
          payloadHex: payloadHex,
          hexDump: hexDump,
        );
      } else if (typeStr == 'Sp') {
        return DecodedRecordPreview(
          formatLabel: 'Smart Poster (NFC Forum)',
          typeLabel: 'Sp',
          content: _decodeSmartPosterSummary(record.payload),
          byteLength: record.byteLength,
          tnfName: tnfName,
          payloadHex: payloadHex,
          hexDump: hexDump,
        );
      }
    }

    if (record.typeNameFormat == TypeNameFormat.media) {
      if (typeStr == 'application/vnd.wfa.wsc') {
        return DecodedRecordPreview(
          formatLabel: 'MIME Wi-Fi WSC',
          typeLabel: typeStr,
          content: _decodeWifiWscSummary(record.payload),
          byteLength: record.byteLength,
          tnfName: tnfName,
          payloadHex: payloadHex,
          hexDump: hexDump,
        );
      }
      if (typeStr == 'application/vnd.bluetooth.ep.oob') {
        return DecodedRecordPreview(
          formatLabel: 'MIME Bluetooth OOB',
          typeLabel: typeStr,
          content: _decodeBluetoothOob(record.payload),
          byteLength: record.byteLength,
          tnfName: tnfName,
          payloadHex: payloadHex,
          hexDump: hexDump,
        );
      }
      return DecodedRecordPreview(
        formatLabel: 'MIME Media',
        typeLabel: typeStr,
        content: _safeUtf8(record.payload),
        byteLength: record.byteLength,
        tnfName: tnfName,
        payloadHex: payloadHex,
        hexDump: hexDump,
      );
    }

    if (record.typeNameFormat == TypeNameFormat.external) {
      return DecodedRecordPreview(
        formatLabel: 'External Type',
        typeLabel: typeStr,
        content: _safeUtf8(record.payload),
        byteLength: record.byteLength,
        tnfName: tnfName,
        payloadHex: payloadHex,
        hexDump: hexDump,
      );
    }

    return DecodedRecordPreview(
      formatLabel: record.typeNameFormat.name,
      typeLabel: typeStr.isEmpty ? '-' : typeStr,
      content: _safeUtf8(record.payload),
      byteLength: record.byteLength,
      tnfName: tnfName,
      payloadHex: payloadHex,
      hexDump: hexDump,
    );
  }

  /// Converts a decoded record back into a reusable [NfcBatchItem] (for cloning).
  static NfcBatchItem decodedToBatchItem(
    List<DecodedRecordPreview> records, {
    required String label,
  }) {
    final now = DateTime.now().microsecondsSinceEpoch;
    if (records.isEmpty) {
      return NfcBatchItem(
        id: '${now}_clone',
        type: NfcContentType.text,
        label: label,
        fields: const {'text': '', 'lang': 'pt'},
      );
    }

    NfcSubRecord mapPreview(DecodedRecordPreview rec) {
      if (rec.formatLabel.contains('URI')) {
        final uri = rec.content.trim();
        if (uri.startsWith('http://') || uri.startsWith('https://')) {
          return NfcSubRecord(type: NfcContentType.url, fields: {'url': uri});
        }
        return NfcSubRecord(type: NfcContentType.deepLink, fields: {'uri': uri});
      }
      if (rec.formatLabel.contains('MIME Media')) {
        return NfcSubRecord(
          type: NfcContentType.mime,
          fields: {'mimeType': rec.typeLabel, 'data': rec.content},
        );
      }
      if (rec.formatLabel.contains('External') && rec.typeLabel.contains(':')) {
        final parts = rec.typeLabel.split(':');
        return NfcSubRecord(
          type: NfcContentType.externalRecord,
          fields: {
            'domain': parts.first,
            'type': parts.sublist(1).join(':'),
            'payload': rec.content,
          },
        );
      }
      return NfcSubRecord(
        type: NfcContentType.text,
        fields: {'text': rec.content, 'lang': 'pt'},
      );
    }

    final primary = mapPreview(records.first);
    final extras = records.skip(1).map(mapPreview).toList();
    return NfcBatchItem(
      id: '${now}_clone',
      type: primary.type,
      label: label,
      fields: primary.fields,
      extraRecords: extras,
    );
  }

  static String bytesToHex(Uint8List bytes) {
    return bytes
        .map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase())
        .join(' ');
  }

  /// Formats bytes as an 8-byte wide classic Hex + ASCII dump.
  static String formatHexDump(Uint8List bytes) {
    if (bytes.isEmpty) return '(0 bytes)';
    final buf = StringBuffer();
    for (int offset = 0; offset < bytes.length; offset += 8) {
      final end = (offset + 8).clamp(0, bytes.length);
      final slice = bytes.sublist(offset, end);
      final addr = offset.toRadixString(16).padLeft(4, '0').toUpperCase();
      final hex = slice
          .map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase())
          .join(' ')
          .padRight(23);
      final asciiPart = slice
          .map((b) => (b >= 32 && b <= 126) ? String.fromCharCode(b) : '.')
          .join();
      buf.writeln('$addr  $hex  |$asciiPart|');
    }
    return buf.toString().trimRight();
  }

  // === BUILDERS FOR ALL 32 TYPES ===

  static String _normalizeUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    if (trimmed.contains('://')) return trimmed;
    return 'https://$trimmed';
  }

  static String _cleanPhone(String raw, {bool keepPlus = false}) {
    final trimmed = raw.trim();
    final hasPlus = keepPlus && trimmed.startsWith('+');
    final digits = trimmed.replaceAll(RegExp(r'[^0-9]'), '');
    return hasPlus ? '+$digits' : digits;
  }

  static String _buildWhatsappUri(Map<String, String> fields) {
    final phone = _cleanPhone(fields['phone'] ?? '');
    final msg = (fields['message'] ?? '').trim();
    if (msg.isEmpty) return 'https://wa.me/$phone';
    return 'https://wa.me/$phone?text=${Uri.encodeComponent(msg)}';
  }

  static String _buildSmsUri(Map<String, String> fields) {
    final phone = _cleanPhone(fields['phone'] ?? '', keepPlus: true);
    final body = (fields['body'] ?? '').trim();
    if (body.isEmpty) return 'sms:$phone';
    return 'sms:$phone?body=${Uri.encodeComponent(body)}';
  }

  static String _buildMailtoUri(Map<String, String> fields) {
    final to = (fields['to'] ?? '').trim();
    final subject = (fields['subject'] ?? '').trim();
    final body = (fields['body'] ?? '').trim();
    final params = <String>[];
    if (subject.isNotEmpty) {
      params.add('subject=${Uri.encodeComponent(subject)}');
    }
    if (body.isNotEmpty) {
      params.add('body=${Uri.encodeComponent(body)}');
    }
    if (params.isEmpty) return 'mailto:$to';
    return 'mailto:$to?${params.join('&')}';
  }

  static String _buildVcard(Map<String, String> fields) {
    final buf = StringBuffer()
      ..writeln('BEGIN:VCARD')
      ..writeln('VERSION:3.0');
    final name = (fields['name'] ?? '').trim();
    if (name.isNotEmpty) {
      buf.writeln('FN:$name');
      buf.writeln('N:;$name;;;');
    }
    final phone = (fields['phone'] ?? '').trim();
    if (phone.isNotEmpty) buf.writeln('TEL;TYPE=CELL:$phone');
    final email = (fields['email'] ?? '').trim();
    if (email.isNotEmpty) buf.writeln('EMAIL:$email');
    final org = (fields['org'] ?? '').trim();
    if (org.isNotEmpty) buf.writeln('ORG:$org');
    final title = (fields['title'] ?? '').trim();
    if (title.isNotEmpty) buf.writeln('TITLE:$title');
    final website = (fields['website'] ?? '').trim();
    if (website.isNotEmpty) buf.writeln('URL:${_normalizeUrl(website)}');
    buf.write('END:VCARD');
    return buf.toString();
  }

  static String _buildLocationUri(Map<String, String> fields) {
    final lat = (fields['lat'] ?? '').trim().replaceAll(',', '.');
    final lng = (fields['lng'] ?? '').trim().replaceAll(',', '.');
    final mode = fields['mode'] ?? 'Maps Universal (iOS + Android)';
    return switch (mode) {
      'Apple Maps (iOS)' => 'https://maps.apple.com/?ll=$lat,$lng',
      'geo: URI padrão' => 'geo:$lat,$lng',
      _ => 'https://www.google.com/maps/search/?api=1&query=$lat,$lng',
    };
  }

  static String _buildSocialUri(Map<String, String> fields) {
    final platform = fields['platform'] ?? 'Instagram';
    final rawHandle = (fields['handle'] ?? '').trim();
    if (rawHandle.startsWith('http://') || rawHandle.startsWith('https://')) {
      return rawHandle;
    }
    final clean = rawHandle.replaceFirst(RegExp(r'^@+'), '');
    return switch (platform) {
      'Instagram' => 'https://instagram.com/$clean',
      'TikTok' => 'https://tiktok.com/@$clean',
      'YouTube' => 'https://youtube.com/@$clean',
      'LinkedIn' => 'https://linkedin.com/in/$clean',
      'X (Twitter)' => 'https://x.com/$clean',
      'Facebook' => 'https://facebook.com/$clean',
      'Telegram' => 'https://t.me/$clean',
      'Threads' => 'https://threads.net/@$clean',
      'Pinterest' => 'https://pinterest.com/$clean',
      _ => 'https://instagram.com/$clean',
    };
  }

  static String _buildShortcutUri(Map<String, String> fields) {
    final name = (fields['name'] ?? '').trim();
    final input = (fields['input'] ?? '').trim();
    final encodedName = Uri.encodeComponent(name);
    if (input.isEmpty) {
      return 'shortcuts://run-shortcut?name=$encodedName';
    }
    return 'shortcuts://run-shortcut?name=$encodedName&input=text&text=${Uri.encodeComponent(input)}';
  }

  static String _buildFacetimeUri(Map<String, String> fields) {
    final target = (fields['target'] ?? '').trim();
    final audioOnly = fields['audioOnly'] == 'Somente Áudio';
    final scheme = audioOnly ? 'facetime-audio' : 'facetime';
    return '$scheme://$target';
  }

  static String _buildGoogleReviewUri(Map<String, String> fields) {
    final raw = (fields['placeId'] ?? '').trim();
    if (raw.startsWith('http://') || raw.startsWith('https://')) {
      return raw;
    }
    return 'https://search.google.com/local/writereview?placeid=${Uri.encodeComponent(raw)}';
  }

  static String _buildMenuUri(Map<String, String> fields) {
    final base = _normalizeUrl(fields['baseUrl'] ?? '');
    final table = (fields['tableParam'] ?? '').trim();
    if (table.isEmpty) return base;
    if (base.endsWith('/') || base.endsWith('=') || base.contains('?')) {
      return '$base$table';
    }
    return '$base/$table';
  }

  static String _buildUtmUri(Map<String, String> fields) {
    final base = _normalizeUrl(fields['url'] ?? '');
    if (base.isEmpty) return '';
    final params = <String>[];
    void addParam(String key, String? val) {
      final v = (val ?? '').trim();
      if (v.isNotEmpty) params.add('$key=${Uri.encodeComponent(v)}');
    }

    addParam('utm_source', fields['source']);
    addParam('utm_medium', fields['medium']);
    addParam('utm_campaign', fields['campaign']);
    addParam('utm_content', fields['content']);
    if (params.isEmpty) return base;
    final sep = base.contains('?') ? '&' : '?';
    return '$base$sep${params.join('&')}';
  }

  static String _buildCouponPreview(Map<String, String> fields) {
    final base = (fields['baseUrl'] ?? '').trim();
    final code = (fields['code'] ?? '').trim();
    if (base.isEmpty) return code;
    final norm = _normalizeUrl(base);
    return '$norm${Uri.encodeComponent(code)}';
  }

  static NdefRecord _buildCouponRecord(Map<String, String> fields) {
    final base = (fields['baseUrl'] ?? '').trim();
    if (base.isEmpty) {
      return createTextRecord((fields['code'] ?? '').trim(), languageCode: 'pt');
    }
    return createUriRecord(_buildCouponPreview(fields));
  }

  static String _buildCryptoUri(Map<String, String> fields) {
    final net = (fields['network'] ?? 'bitcoin').trim().toLowerCase();
    final addr = (fields['address'] ?? '').trim();
    final amount = (fields['amount'] ?? '').trim();
    if (amount.isEmpty) return '$net:$addr';
    return '$net:$addr?amount=$amount';
  }

  static String _buildMusicUri(Map<String, String> fields) {
    final raw = (fields['url'] ?? '').trim();
    if (raw.startsWith('http://') ||
        raw.startsWith('https://') ||
        raw.contains('://')) {
      return raw;
    }
    final service = fields['service'] ?? 'Spotify';
    return switch (service) {
      'Spotify' => 'https://open.spotify.com/track/$raw',
      'Apple Music' => 'https://music.apple.com/$raw',
      'YouTube Music' => 'https://music.youtube.com/watch?v=$raw',
      'Deezer' => 'https://www.deezer.com/track/$raw',
      'SoundCloud' => 'https://soundcloud.com/$raw',
      _ => _normalizeUrl(raw),
    };
  }

  static String _buildAppStoreUri(Map<String, String> fields) {
    final store = fields['store'] ?? 'Apple App Store (iOS)';
    final id = (fields['appId'] ?? '').trim();
    if (id.startsWith('http://') || id.startsWith('https://')) return id;
    if (store.contains('Google Play')) {
      return 'https://play.google.com/store/apps/details?id=$id';
    }
    final cleanId = id.startsWith('id') ? id : 'id$id';
    return 'https://apps.apple.com/app/$cleanId';
  }

  static String _buildCalendarEvent(Map<String, String> fields) {
    final buf = StringBuffer()
      ..writeln('BEGIN:VCALENDAR')
      ..writeln('VERSION:2.0')
      ..writeln('BEGIN:VEVENT')
      ..writeln('SUMMARY:${(fields['summary'] ?? '').trim()}')
      ..writeln('DTSTART:${(fields['start'] ?? '').trim()}')
      ..writeln('DTEND:${(fields['end'] ?? '').trim()}');
    final loc = (fields['location'] ?? '').trim();
    if (loc.isNotEmpty) buf.writeln('LOCATION:$loc');
    final desc = (fields['description'] ?? '').trim();
    if (desc.isNotEmpty) buf.writeln('DESCRIPTION:$desc');
    buf
      ..writeln('END:VEVENT')
      ..write('END:VCALENDAR');
    return buf.toString();
  }

  static String _buildMedicalIceText(Map<String, String> fields) {
    final parts = <String>[
      'ICE - EMERGÊNCIA',
      'Nome: ${(fields['name'] ?? '').trim()}',
      if ((fields['bloodType'] ?? '').trim().isNotEmpty)
        'Sangue: ${fields['bloodType']!.trim()}',
      if ((fields['allergies'] ?? '').trim().isNotEmpty)
        'Alergias: ${fields['allergies']!.trim()}',
      'Contato: ${(fields['emergencyPhone'] ?? '').trim()}',
    ];
    return parts.join(' | ');
  }

  static String _buildAntiCounterfeitUri(Map<String, String> fields) {
    final base = _normalizeUrl(fields['verifyUrl'] ?? '');
    if (base.isEmpty) return '';
    final params = <String>[];
    void add(String k, String? v) {
      final val = (v ?? '').trim();
      if (val.isNotEmpty) params.add('$k=${Uri.encodeComponent(val)}');
    }

    add('lote', fields['batchCode']);
    add('sn', fields['serial']);
    add('t', fields['token']);
    final sep = base.contains('?') ? '&' : '?';
    return '$base$sep${params.join('&')}';
  }

  static String _buildAssetJson(Map<String, String> fields) {
    final map = <String, String>{
      'sku': (fields['sku'] ?? '').trim(),
      'lot': (fields['lot'] ?? '').trim(),
      if ((fields['sector'] ?? '').trim().isNotEmpty)
        'sector': fields['sector']!.trim(),
      if ((fields['note'] ?? '').trim().isNotEmpty)
        'note': fields['note']!.trim(),
    };
    return jsonEncode(map);
  }

  static String _buildWebhookUri(Map<String, String> fields) {
    final base = _normalizeUrl(fields['endpoint'] ?? '');
    if (base.isEmpty) return '';
    final tagId = (fields['tagId'] ?? '').trim();
    final action = (fields['action'] ?? '').trim();
    final params = <String>[
      if (tagId.isNotEmpty) 'tag=${Uri.encodeComponent(tagId)}',
      if (action.isNotEmpty) 'event=${Uri.encodeComponent(action)}',
    ];
    if (params.isEmpty) return base;
    final sep = base.contains('?') ? '&' : '?';
    return '$base$sep${params.join('&')}';
  }

  static String _buildPokerCardPayload(Map<String, String> fields) {
    final deck = (fields['deckId'] ?? 'DECK01').trim().toUpperCase();
    final rawRank = (fields['rank'] ?? 'A').trim().toUpperCase();
    final rankCode = rawRank == '10' ? 'T' : rawRank;
    final rawSuit = (fields['suit'] ?? '♠ Espadas (S)').trim();
    String suitCode = 'S';
    if (rawSuit.contains('(H)') || rawSuit.contains('♥') || rawSuit == 'H') {
      suitCode = 'H';
    } else if (rawSuit.contains('(D)') ||
        rawSuit.contains('♦') ||
        rawSuit == 'D') {
      suitCode = 'D';
    } else if (rawSuit.contains('(C)') ||
        rawSuit.contains('♣') ||
        rawSuit == 'C') {
      suitCode = 'C';
    }
    return 'PKR:$deck:$rankCode$suitCode';
  }

  static String _buildPokerChipPayload(Map<String, String> fields) {
    final club = (fields['clubId'] ?? 'CLUB01').trim().toUpperCase();
    final val = (fields['value'] ?? '100').replaceAll(RegExp(r'[^0-9]'), '');
    final serial = (fields['serial'] ?? 'SN00001').trim().toUpperCase();
    final token = (fields['token'] ?? '').trim().toUpperCase();
    return 'CHIP:$club:V${val.isEmpty ? '100' : val}:$serial${token.isNotEmpty ? ':$token' : ''}';
  }

  static String _buildPokerPlayerPayload(Map<String, String> fields) {
    final table = (fields['tableId'] ?? 'MESA-01').trim().toUpperCase();
    final seat = (fields['seat'] ?? 'P01').trim().toUpperCase();
    final name = (fields['playerName'] ?? 'Jogador').trim();
    final buyIn = (fields['buyIn'] ?? '10000').trim();
    return 'SEAT:$table:$seat:$name:BUYIN$buyIn';
  }

  static String _buildGameItemJson(Map<String, String> fields) {
    return jsonEncode({
      'game': (fields['game'] ?? 'NFC Game').trim(),
      'item': (fields['itemName'] ?? 'Item').trim(),
      'rarity': (fields['rarity'] ?? 'Raro').trim(),
      'power': (fields['power'] ?? '100').trim(),
    });
  }

  static String _buildAccessPassUri(Map<String, String> fields) {
    final base = _normalizeUrl(fields['checkinUrl'] ?? '');
    if (base.isEmpty) return '';
    final sector = Uri.encodeComponent((fields['sector'] ?? 'VIP').trim());
    final ticket = Uri.encodeComponent((fields['ticketId'] ?? '').trim());
    final sep = base.contains('?') ? '&' : '?';
    return '$base${sep}sector=$sector&ticket=$ticket';
  }

  static String _buildPatrolPointUri(Map<String, String> fields) {
    final base = _normalizeUrl(fields['baseUrl'] ?? '');
    if (base.isEmpty) return '';
    final cp = Uri.encodeComponent((fields['checkpoint'] ?? '').trim());
    final zone = (fields['zone'] ?? '').trim();
    final sep = base.contains('?') ? '&' : '?';
    return '$base${sep}point=$cp${zone.isNotEmpty ? '&zone=${Uri.encodeComponent(zone)}' : ''}';
  }

  static String _buildProductPassportUri(Map<String, String> fields) {
    final base = _normalizeUrl(fields['portalUrl'] ?? '');
    if (base.isEmpty) return '';
    final model = Uri.encodeComponent((fields['model'] ?? '').trim());
    final serial = Uri.encodeComponent((fields['serial'] ?? '').trim());
    final sep = base.contains('?') ? '&' : '?';
    return '$base${sep}model=$model&sn=$serial';
  }

  static String _buildPetTagUri(Map<String, String> fields) {
    final phone = _cleanPhone(fields['ownerPhone'] ?? '');
    final pet = (fields['petName'] ?? 'Pet').trim();
    final note = (fields['note'] ?? '').trim();
    final msg = note.isEmpty
        ? 'Olá! Encontrei o pet $pet pela coleira NFC.'
        : 'Olá! Encontrei $pet: $note';
    return 'https://wa.me/$phone?text=${Uri.encodeComponent(msg)}';
  }

  static NdefRecord _buildRawHexRecord(Map<String, String> fields) {
    final tnfStr = (fields['tnf'] ?? 'wellKnown').trim();
    final tnf = switch (tnfStr) {
      'media' => TypeNameFormat.media,
      'absoluteUri' => TypeNameFormat.absoluteUri,
      'external' => TypeNameFormat.external,
      'unknown' => TypeNameFormat.unknown,
      _ => TypeNameFormat.wellKnown,
    };
    final typeBytes = _parseHexString(fields['typeHex'] ?? '');
    final payloadBytes = _parseHexString(fields['payloadHex'] ?? '');
    return NdefRecord(
      typeNameFormat: tnf,
      type: typeBytes,
      identifier: Uint8List(0),
      payload: payloadBytes,
    );
  }

  static Uint8List _parseHexString(String raw) {
    final cleaned = raw.replaceAll(RegExp(r'[^0-9a-fA-F]'), '');
    if (cleaned.isEmpty) return Uint8List(0);
    if (cleaned.length.isOdd) {
      throw const FormatException(
        'HEX inválido: número ímpar de dígitos hexadecimais.',
      );
    }
    final out = Uint8List(cleaned.length ~/ 2);
    for (int i = 0; i < cleaned.length; i += 2) {
      out[i ~/ 2] = int.parse(cleaned.substring(i, i + 2), radix: 16);
    }
    return out;
  }

  /// Wi-Fi Simple Configuration (WSC / WPS) TLV binary payload per Wi-Fi Alliance spec.
  static Uint8List _buildWifiWscPayload({
    required String ssid,
    required String password,
    required String authLabel,
  }) {
    final int authType;
    final int encType;
    switch (authLabel) {
      case 'Aberta':
        authType = 0x0001;
        encType = 0x0001;
      case 'WEP':
        authType = 0x0001;
        encType = 0x0002;
      case 'WPA-Personal':
        authType = 0x0002;
        encType = 0x0004;
      default:
        authType = 0x0020;
        encType = 0x0008;
    }

    final cred = BytesBuilder();
    _writeTlv(cred, 0x1026, Uint8List.fromList(const [0x01]));
    _writeTlv(cred, 0x1045, Uint8List.fromList(utf8.encode(ssid)));
    _writeTlv(cred, 0x1003, _uint16Be(authType));
    _writeTlv(cred, 0x100F, _uint16Be(encType));
    _writeTlv(cred, 0x1027, Uint8List.fromList(utf8.encode(password)));
    _writeTlv(
      cred,
      0x1020,
      Uint8List.fromList(const [0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF]),
    );

    final credBytes = cred.toBytes();
    final outer = BytesBuilder();
    _writeTlv(outer, 0x100E, credBytes);
    return outer.toBytes();
  }

  static void _writeTlv(BytesBuilder builder, int tag, Uint8List value) {
    builder.add(_uint16Be(tag));
    builder.add(_uint16Be(value.length));
    builder.add(value);
  }

  static Uint8List _uint16Be(int value) {
    return Uint8List.fromList([(value >> 8) & 0xFF, value & 0xFF]);
  }

  /// Bluetooth OOB payload: 2-byte little-endian length (0x0008) + 6-byte MAC reversed.
  static Uint8List _buildBluetoothOobPayload(String mac) {
    final cleaned = mac.replaceAll(RegExp(r'[^0-9a-fA-F]'), '');
    if (cleaned.length != 12) {
      throw const FormatException(
        'MAC Bluetooth inválido. Use 12 dígitos hex (ex.: AA:BB:CC:DD:EE:FF).',
      );
    }
    final macBytes = <int>[];
    for (int i = 0; i < 12; i += 2) {
      macBytes.add(int.parse(cleaned.substring(i, i + 2), radix: 16));
    }
    final reversed = macBytes.reversed.toList();
    return Uint8List.fromList([0x08, 0x00, ...reversed]);
  }

  static String _decodeSmartPosterSummary(Uint8List payload) {
    // Parse nested short-record NDEF records inside Sp payload
    final parts = <String>[];
    int offset = 0;
    while (offset + 3 <= payload.length) {
      final header = payload[offset];
      final sr = (header & 0x10) != 0;
      final il = (header & 0x08) != 0;
      final typeLen = payload[offset + 1];
      offset += 2;
      int payloadLen;
      if (sr) {
        if (offset >= payload.length) break;
        payloadLen = payload[offset];
        offset += 1;
      } else {
        if (offset + 4 > payload.length) break;
        payloadLen = (payload[offset] << 24) |
            (payload[offset + 1] << 16) |
            (payload[offset + 2] << 8) |
            payload[offset + 3];
        offset += 4;
      }
      int idLen = 0;
      if (il) {
        if (offset >= payload.length) break;
        idLen = payload[offset];
        offset += 1;
      }
      if (offset + typeLen + idLen + payloadLen > payload.length) break;
      final recType = _safeUtf8(payload.sublist(offset, offset + typeLen));
      offset += typeLen + idLen;
      final recPayload = payload.sublist(offset, offset + payloadLen);
      offset += payloadLen;

      if (recType == 'U' && recPayload.isNotEmpty) {
        final code = recPayload[0];
        final prefix = code < uriPrefixes.length ? uriPrefixes[code] : '';
        parts.add('URL: $prefix${_safeUtf8(recPayload.sublist(1))}');
      } else if (recType == 'T' && recPayload.isNotEmpty) {
        final langLen = recPayload[0] & 0x3F;
        if (recPayload.length >= 1 + langLen) {
          parts.add('Título: ${_safeUtf8(recPayload.sublist(1 + langLen))}');
        }
      }
    }
    return parts.isEmpty ? bytesToHex(payload) : parts.join('\n');
  }

  static String _decodeWifiWscSummary(Uint8List payload) {
    String ssid = '';
    String password = '';
    int offset = 0;
    if (payload.length >= 4 && payload[0] == 0x10 && payload[1] == 0x0E) {
      offset = 4;
    }
    while (offset + 4 <= payload.length) {
      final tag = (payload[offset] << 8) | payload[offset + 1];
      final len = (payload[offset + 2] << 8) | payload[offset + 3];
      offset += 4;
      if (offset + len > payload.length) break;
      final val = payload.sublist(offset, offset + len);
      offset += len;
      if (tag == 0x1045) ssid = _safeUtf8(val);
      if (tag == 0x1027) password = _safeUtf8(val);
    }
    return 'SSID: $ssid${password.isNotEmpty ? ' | Senha: $password' : ' | Aberta'}';
  }

  static String _decodeBluetoothOob(Uint8List payload) {
    if (payload.length >= 8) {
      final mac = payload
          .sublist(2, 8)
          .reversed
          .map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase())
          .join(':');
      return 'MAC: $mac';
    }
    return bytesToHex(payload);
  }

  static String _safeUtf8(Uint8List bytes) {
    try {
      return utf8.decode(bytes, allowMalformed: true);
    } catch (_) {
      return String.fromCharCodes(bytes);
    }
  }
}
