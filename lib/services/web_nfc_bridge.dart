import 'package:ndef_record/ndef_record.dart';

import 'nfc_writer_service.dart';
import 'web_nfc_bridge_stub.dart'
    if (dart.library.js_interop) 'web_nfc_bridge_web.dart' as impl;

/// Real browser Web NFC API (`NDEFReader`) bridge for HTTPS Web (Chrome Android).
class WebNfcBridge {
  static bool get isSupported => impl.isWebNfcSupportedImpl();

  static Future<TagWriteOutcome> writeMessage(NdefMessage message) {
    return impl.writeWebNfcMessageImpl(message);
  }

  static Future<TagInspectionResult> readSingleTag() {
    return impl.readWebNfcSingleTagImpl();
  }
}
