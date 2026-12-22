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
  });

  final String formatLabel;
  final String typeLabel;
  final String content;
  final int byteLength;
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

  static NdefMessage encodeItem(NfcBatchItem item) {
    return encodeFields(item.type, item.fields);
  }

  static NdefMessage encodeFields(
    NfcContentType type,
    Map<String, String> fields,
  ) {
    final record = switch (type) {
      NfcContentType.url => createUriRecord(_normalizeUrl(fields['url'] ?? '')),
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
    };

    return NdefMessage(records: [record]);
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
    // Bit 7 = 0 (UTF-8), Bits 5..0 = length of language code
    final statusByte = langBytes.length & 0x3F;
    final payload = Uint8List(1 + langBytes.length + textBytes.length)
      ..[0] = statusByte
      ..setRange(1, 1 + langBytes.length, langBytes)
      ..setRange(1 + langBytes.length, 1 + langBytes.length + textBytes.length, textBytes);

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

    // Pick longest matching prefix from 0x01..0x23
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

  /// Returns a human-readable recommendation for common NFC tag capacities.
  static String recommendedTagChip(int byteLength) {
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
      NfcContentType.bluetooth => 'BT MAC: ${(fields['mac'] ?? '').toUpperCase()}',
      NfcContentType.androidApp => 'AAR: ${(fields['packageName'] ?? '').trim()}',
      NfcContentType.mime =>
        '${fields['mimeType'] ?? 'text/plain'}\n${fields['data'] ?? ''}',
      NfcContentType.externalRecord =>
        '${fields['domain'] ?? ''}:${fields['type'] ?? ''}\n${fields['payload'] ?? ''}',
    };
  }

  /// Decodes any NDEF message into readable previews (for the Inspector/Reader tab).
  static List<DecodedRecordPreview> decodeMessage(NdefMessage message) {
    return message.records.map(_decodeRecord).toList();
  }

  static DecodedRecordPreview _decodeRecord(NdefRecord record) {
    final typeStr = _safeUtf8(record.type);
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
          );
        }
      } else if (typeStr == 'U' && record.payload.isNotEmpty) {
        final code = record.payload[0];
        final prefix = code < uriPrefixes.length ? uriPrefixes[code] : '';
        final rest = _safeUtf8(record.payload.sublist(1));
        return DecodedRecordPreview(
          formatLabel: 'Well-Known URI',
          typeLabel: 'U',
          content: '$prefix$rest',
          byteLength: record.byteLength,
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
        );
      }
      if (typeStr == 'application/vnd.bluetooth.ep.oob') {
        return DecodedRecordPreview(
          formatLabel: 'MIME Bluetooth OOB',
          typeLabel: typeStr,
          content: _decodeBluetoothOob(record.payload),
          byteLength: record.byteLength,
        );
      }
      return DecodedRecordPreview(
        formatLabel: 'MIME Media',
        typeLabel: typeStr,
        content: _safeUtf8(record.payload),
        byteLength: record.byteLength,
      );
    }

    if (record.typeNameFormat == TypeNameFormat.external) {
      return DecodedRecordPreview(
        formatLabel: 'External Type',
        typeLabel: typeStr,
        content: _safeUtf8(record.payload),
        byteLength: record.byteLength,
      );
    }

    return DecodedRecordPreview(
      formatLabel: record.typeNameFormat.name,
      typeLabel: typeStr.isEmpty ? '-' : typeStr,
      content: _safeUtf8(record.payload),
      byteLength: record.byteLength,
    );
  }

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
        authType = 0x0001; // Open
        encType = 0x0001; // None
      case 'WEP':
        authType = 0x0001; // Open/WEP
        encType = 0x0002; // WEP
      case 'WPA-Personal':
        authType = 0x0002; // WPA-Personal
        encType = 0x0004; // TKIP
      default:
        authType = 0x0020; // WPA2-Personal
        encType = 0x0008; // AES
    }

    final cred = BytesBuilder();
    // Network Index (0x1026): 1 byte = 0x01
    _writeTlv(cred, 0x1026, Uint8List.fromList(const [0x01]));
    // SSID (0x1045)
    _writeTlv(cred, 0x1045, Uint8List.fromList(utf8.encode(ssid)));
    // Authentication Type (0x1003): 2 bytes big-endian
    _writeTlv(cred, 0x1003, _uint16Be(authType));
    // Encryption Type (0x100F): 2 bytes big-endian
    _writeTlv(cred, 0x100F, _uint16Be(encType));
    // Network Key (0x1027)
    _writeTlv(cred, 0x1027, Uint8List.fromList(utf8.encode(password)));
    // MAC Address (0x1020): FF:FF:FF:FF:FF:FF wildcard
    _writeTlv(
      cred,
      0x1020,
      Uint8List.fromList(const [0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF]),
    );

    final credBytes = cred.toBytes();
    final outer = BytesBuilder();
    // Credential container (0x100E)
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
    // Bluetooth OOB stores BD_ADDR in little-endian (reversed byte order).
    final reversed = macBytes.reversed.toList();
    return Uint8List.fromList([0x08, 0x00, ...reversed]);
  }

  static String _decodeWifiWscSummary(Uint8List payload) {
    String ssid = '';
    String password = '';
    int offset = 0;
    // Unwrap 0x100E credential container if present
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
    return payload.map((b) => b.toRadixString(16).padLeft(2, '0')).join(' ');
  }

  static String _safeUtf8(Uint8List bytes) {
    try {
      return utf8.decode(bytes, allowMalformed: true);
    } catch (_) {
      return String.fromCharCodes(bytes);
    }
  }
}
