import 'package:ndef_record/ndef_record.dart';

import 'nfc_writer_service.dart';

bool isWebNfcSupportedImpl() => false;

Future<TagWriteOutcome> writeWebNfcMessageImpl(NdefMessage message) async {
  return const TagWriteOutcome(
    success: false,
    errorMessage: 'Web NFC não disponível nesta plataforma.',
  );
}

Future<TagInspectionResult> readWebNfcSingleTagImpl() async {
  throw UnsupportedError('Web NFC não disponível nesta plataforma.');
}
