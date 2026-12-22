/// Knowledge base of NFC chips, ISO/IEC 7816-6 manufacturer IDs, and UID formatters.
class NfcChipSpec {
  const NfcChipSpec({
    required this.name,
    required this.manufacturer,
    required this.standard,
    required this.usableBytes,
    required this.totalBytes,
    required this.iosCompatible,
    required this.androidCompatible,
    required this.bestFor,
    this.hasPasswordAuth = false,
    this.hasAesCrypto = false,
  });

  final String name;
  final String manufacturer;
  final String standard;
  final int usableBytes;
  final int totalBytes;
  final bool iosCompatible;
  final bool androidCompatible;
  final String bestFor;
  final bool hasPasswordAuth;
  final bool hasAesCrypto;
}

class UidFormats {
  const UidFormats({
    required this.colonHex,
    required this.plainHex,
    required this.reversedHex,
    required this.decimal,
    required this.byteLength,
    required this.manufacturer,
  });

  final String colonHex;
  final String plainHex;
  final String reversedHex;
  final String decimal;
  final int byteLength;
  final String manufacturer;
}

class NfcChipCatalog {
  static const List<NfcChipSpec> chips = [
    NfcChipSpec(
      name: 'NTAG213',
      manufacturer: 'NXP Semiconductors',
      standard: 'ISO 14443-A (NFC Forum Type 2)',
      usableBytes: 137,
      totalBytes: 180,
      iosCompatible: true,
      androidCompatible: true,
      bestFor: 'URLs curtas, Google Reviews, Cardápios, 1M+ etiquetas econômicas',
      hasPasswordAuth: true,
    ),
    NfcChipSpec(
      name: 'NTAG215',
      manufacturer: 'NXP Semiconductors',
      standard: 'ISO 14443-A (NFC Forum Type 2)',
      usableBytes: 492,
      totalBytes: 540,
      iosCompatible: true,
      androidCompatible: true,
      bestFor: 'Cartões de visita (vCard), Wi-Fi, Multi-Registros, Amiibo',
      hasPasswordAuth: true,
    ),
    NfcChipSpec(
      name: 'NTAG216',
      manufacturer: 'NXP Semiconductors',
      standard: 'ISO 14443-A (NFC Forum Type 2)',
      usableBytes: 872,
      totalBytes: 924,
      iosCompatible: true,
      androidCompatible: true,
      bestFor: 'vCards completos com URL/cargo, JSON grande, Pix + URL juntos',
      hasPasswordAuth: true,
    ),
    NfcChipSpec(
      name: 'NTAG424 DNA',
      manufacturer: 'NXP Semiconductors',
      standard: 'ISO 14443-4 / Type 4 (AES-128 SUN)',
      usableBytes: 256,
      totalBytes: 416,
      iosCompatible: true,
      androidCompatible: true,
      bestFor: 'Anti-falsificação de luxo com URL dinâmica criptografada a cada toque',
      hasPasswordAuth: true,
      hasAesCrypto: true,
    ),
    NfcChipSpec(
      name: 'MIFARE Ultralight EV1',
      manufacturer: 'NXP Semiconductors',
      standard: 'ISO 14443-A (Type 2)',
      usableBytes: 48,
      totalBytes: 80,
      iosCompatible: true,
      androidCompatible: true,
      bestFor: 'Ingressos descartáveis, bilhetes de transporte, URLs ultra-curtas',
      hasPasswordAuth: true,
    ),
    NfcChipSpec(
      name: 'MIFARE Classic 1K',
      manufacturer: 'NXP / Compatíveis',
      standard: 'ISO 14443-A (Proprietário)',
      usableBytes: 716,
      totalBytes: 1024,
      iosCompatible: false,
      androidCompatible: true,
      bestFor: 'Controle de acesso legado (Atenção: iPhone NÃO lê MIFARE Classic!)',
    ),
    NfcChipSpec(
      name: 'ICODE SLIX / SLIX2',
      manufacturer: 'NXP Semiconductors',
      standard: 'ISO 15693 (NFC Forum Type 5)',
      usableBytes: 112,
      totalBytes: 320,
      iosCompatible: true,
      androidCompatible: true,
      bestFor: 'Bibliotecas, logística industrial e leitura a maior distância',
      hasPasswordAuth: true,
    ),
    NfcChipSpec(
      name: 'ST25TV02K / ST25TA',
      manufacturer: 'STMicroelectronics',
      standard: 'ISO 15693 / ISO 14443-A (Type 4/5)',
      usableBytes: 256,
      totalBytes: 256,
      iosCompatible: true,
      androidCompatible: true,
      bestFor: 'Indústria, detecção de violação (tamper loop) e rastreabilidade',
      hasPasswordAuth: true,
    ),
  ];

  /// ISO/IEC 7816-6 manufacturer byte lookup (first byte of a 7-byte UID).
  static String identifyManufacturer(String uidHex) {
    final bytes = _parseUidBytes(uidHex);
    if (bytes.isEmpty) return 'Desconhecido';
    if (bytes.length == 4) {
      return 'UID 4 bytes (MIFARE Classic / Randômico)';
    }
    return switch (bytes.first) {
      0x01 => 'Motorola',
      0x02 => 'STMicroelectronics',
      0x03 => 'Hitachi',
      0x04 => 'NXP Semiconductors',
      0x05 => 'Infineon Technologies',
      0x06 => 'Cylink',
      0x07 => 'Texas Instruments',
      0x08 => 'Fujitsu',
      0x09 => 'Matsushita / Panasonic',
      0x0A => 'NEC',
      0x0B => 'Oki Electric',
      0x0C => 'Toshiba',
      0x0D => 'Mitsubishi Electric',
      0x0E => 'Samsung Electronics',
      0x0F => 'Hynix',
      0x10 => 'LG Semiconductors',
      0x16 => 'EM Microelectronic',
      0x1D => 'Fudan Microelectronics (FM11RF / NTAG clone)',
      0x25 => 'AMS / Premid',
      0x2A => 'Broadcom',
      0x33 => 'Fudan Microelectronics',
      0x44 => 'Sony (FeliCa)',
      0x53 => 'Shanghai Quanray',
      _ =>
        'Fabricante ISO 0x${bytes.first.toRadixString(16).padLeft(2, '0').toUpperCase()}',
    };
  }

  /// Estimates the chip family based on NDEF maxSize, UID length and manufacturer.
  static String estimateChipModel({
    required String uidHex,
    required int maxSize,
    List<String> technologies = const [],
  }) {
    final bytes = _parseUidBytes(uidHex);
    final techLower = technologies.map((e) => e.toLowerCase()).join(' ');
    if (techLower.contains('15693') || techLower.contains('nfcv')) {
      return 'ISO 15693 / Type 5 (ICODE SLIX / ST25TV)';
    }
    if (techLower.contains('felica') || techLower.contains('nfcf')) {
      return 'Sony FeliCa (Type 3)';
    }
    if (bytes.length == 4 && maxSize >= 700 && maxSize <= 760) {
      return 'MIFARE Classic 1K (compatível apenas Android)';
    }
    if (maxSize >= 130 && maxSize <= 148) {
      return 'NTAG213 (144 B úteis • Type 2)';
    }
    if (maxSize >= 480 && maxSize <= 512) {
      return 'NTAG215 (504 B úteis • Type 2)';
    }
    if (maxSize >= 860 && maxSize <= 900) {
      return 'NTAG216 (888 B úteis • Type 2)';
    }
    if (maxSize >= 40 && maxSize <= 64) {
      return 'MIFARE Ultralight (Type 2)';
    }
    if (maxSize >= 240 && maxSize <= 270) {
      return 'NTAG424 DNA / Type 4 (~256 B)';
    }
    if (maxSize > 1000) {
      return 'MIFARE DESFire / Classic 4K / Alta Capacidade ($maxSize B)';
    }
    return maxSize > 0 ? 'Tag NFC NDEF ($maxSize B)' : 'Tag NFC (capacidade não informada)';
  }

  static UidFormats formatUid(String uidHex) {
    final bytes = _parseUidBytes(uidHex);
    if (bytes.isEmpty) {
      return UidFormats(
        colonHex: uidHex,
        plainHex: uidHex,
        reversedHex: '-',
        decimal: '-',
        byteLength: 0,
        manufacturer: 'Desconhecido',
      );
    }

    final colon = bytes
        .map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase())
        .join(':');
    final plain = bytes
        .map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase())
        .join();
    final reversed = bytes.reversed
        .map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase())
        .join(':');

    BigInt dec = BigInt.zero;
    for (final b in bytes) {
      dec = (dec << 8) | BigInt.from(b);
    }

    return UidFormats(
      colonHex: colon,
      plainHex: plain,
      reversedHex: reversed,
      decimal: dec.toString(),
      byteLength: bytes.length,
      manufacturer: identifyManufacturer(colon),
    );
  }

  static List<int> _parseUidBytes(String uidHex) {
    final cleaned = uidHex.replaceAll(RegExp(r'[^0-9a-fA-F]'), '');
    if (cleaned.length < 2 || cleaned.length.isOdd) return const [];
    final out = <int>[];
    for (int i = 0; i < cleaned.length; i += 2) {
      out.add(int.parse(cleaned.substring(i, i + 2), radix: 16));
    }
    return out;
  }
}
