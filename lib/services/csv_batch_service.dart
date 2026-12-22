import 'dart:math';

import 'package:csv/csv.dart';

import '../models/nfc_batch_item.dart';
import '../models/nfc_content_type.dart';
import 'ndef_encoder.dart';

class NxpCsvExportResult {
  const NxpCsvExportResult({
    required this.csvContent,
    required this.exportedCount,
    required this.fallbackTextLabels,
  });

  final String csvContent;
  final int exportedCount;
  final List<String> fallbackTextLabels;
}

class CsvBatchService {
  static final Random _secureRandom = _createRandom();

  static Random _createRandom() {
    try {
      return Random.secure();
    } catch (_) {
      return Random();
    }
  }

  static const String _safeAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  static const String _hexAlphabet = '0123456789ABCDEF';

  static const String sampleCsv = '''tipo,titulo,valor1,valor2,valor3
url,Mesa 01,https://meusite.com/cardapio/mesa-01,,
url,Mesa 02,https://meusite.com/cardapio/mesa-02,,
whatsapp,Atendimento,5511999999999,Olá! Vim pela tag NFC,
wifi,Wi-Fi Loja,Loja_Clientes,Senha2026,WPA2-Personal
text,Patrimônio 001,PAT-001,pt,
vcard,João Silva,João Silva,+5511988887777,joao@empresa.com
''';

  /// Applies dynamic production tokens to any template field:
  /// - `{n}` -> 1, 2, 3...
  /// - `{n:6}` -> 000001, 000002...
  /// - `{i}` -> 0-based index
  /// - `{uuid}` -> RFC 4122 v4 UUID
  /// - `{rand6}`, `{rand8}`, `{rand12}` -> unambiguous alphanumeric token
  /// - `{hex4}`, `{hex8}` -> uppercase hex serial
  /// - `{date}` -> current ISO date (YYYY-MM-DD)
  static String applyCounterTemplate(
    String input, {
    required int number,
    required int index,
    String? sharedUuid,
    String? sharedRand8,
  }) {
    if (!input.contains('{')) return input;
    var result = input.replaceAll('{i}', index.toString());

    result = result.replaceAllMapped(
      RegExp(r'\{n(?::(\d+))?\}'),
      (match) {
        final padStr = match.group(1);
        final numStr = number.toString();
        if (padStr == null) return numStr;
        final width = int.tryParse(padStr) ?? 0;
        return numStr.padLeft(width, '0');
      },
    );

    if (result.contains('{uuid}')) {
      result = result.replaceAll('{uuid}', sharedUuid ?? generateUuidV4());
    }
    if (result.contains('{rand8}')) {
      result = result.replaceAll('{rand8}', sharedRand8 ?? randomAlnum(8));
    }
    if (result.contains('{rand')) {
      result = result.replaceAllMapped(
        RegExp(r'\{rand(\d+)\}'),
        (m) => randomAlnum((int.tryParse(m.group(1) ?? '8') ?? 8).clamp(2, 32)),
      );
    }
    if (result.contains('{hex')) {
      result = result.replaceAllMapped(
        RegExp(r'\{hex(\d+)\}'),
        (m) => randomHex((int.tryParse(m.group(1) ?? '8') ?? 8).clamp(2, 32)),
      );
    }
    if (result.contains('{date}')) {
      final now = DateTime.now();
      final iso =
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      result = result.replaceAll('{date}', iso);
    }

    return result;
  }

  static String randomAlnum(int length) {
    final buf = StringBuffer();
    for (int i = 0; i < length; i++) {
      buf.write(_safeAlphabet[_secureRandom.nextInt(_safeAlphabet.length)]);
    }
    return buf.toString();
  }

  static String randomHex(int length) {
    final buf = StringBuffer();
    for (int i = 0; i < length; i++) {
      buf.write(_hexAlphabet[_secureRandom.nextInt(_hexAlphabet.length)]);
    }
    return buf.toString();
  }

  static String generateUuidV4() {
    final bytes = List<int>.generate(16, (_) => _secureRandom.nextInt(256));
    bytes[6] = (bytes[6] & 0x0F) | 0x40;
    bytes[8] = (bytes[8] & 0x3F) | 0x80;
    String hex(int start, int end) => bytes
        .sublist(start, end)
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join();
    return '${hex(0, 4)}-${hex(4, 6)}-${hex(6, 8)}-${hex(8, 10)}-${hex(10, 16)}';
  }

  /// Generates [count] sequential items (up to 5,000 in live queue).
  static List<NfcBatchItem> generateSequence({
    required NfcContentType type,
    required String labelTemplate,
    required Map<String, String> fieldTemplates,
    List<NfcSubRecord> extraRecordTemplates = const [],
    required int count,
    int startNumber = 1,
    int step = 1,
  }) {
    final safeCount = count.clamp(1, 5000);
    final baseMicros = DateTime.now().microsecondsSinceEpoch;
    final items = <NfcBatchItem>[];

    for (int i = 0; i < safeCount; i++) {
      final number = startNumber + (i * step);
      final uuid = generateUuidV4();
      final rand8 = randomAlnum(8);

      final resolvedFields = <String, String>{};
      for (final entry in fieldTemplates.entries) {
        resolvedFields[entry.key] = applyCounterTemplate(
          entry.value,
          number: number,
          index: i,
          sharedUuid: uuid,
          sharedRand8: rand8,
        );
      }

      final resolvedExtras = extraRecordTemplates.map((sub) {
        return NfcSubRecord(
          type: sub.type,
          fields: sub.fields.map(
            (k, v) => MapEntry(
              k,
              applyCounterTemplate(
                v,
                number: number,
                index: i,
                sharedUuid: uuid,
                sharedRand8: rand8,
              ),
            ),
          ),
        );
      }).toList();

      String label = applyCounterTemplate(
        labelTemplate.trim().isEmpty ? '${type.name} #{n}' : labelTemplate,
        number: number,
        index: i,
        sharedUuid: uuid,
        sharedRand8: rand8,
      );
      if (safeCount > 1 &&
          !labelTemplate.contains('{n') &&
          !labelTemplate.contains('{i}')) {
        label = '$label #$number';
      }

      items.add(
        NfcBatchItem(
          id: '${baseMicros}_$i',
          type: type,
          label: label,
          fields: resolvedFields,
          extraRecords: resolvedExtras,
        ),
      );
    }
    return items;
  }

  /// High-speed industrial CSV generator capable of streaming chunks up to
  /// 100,000 rows per file (supporting 1,000,000+ tag production runs by chunk).
  static String generateIndustrialCsvChunk({
    required NfcContentType type,
    required String labelTemplate,
    required Map<String, String> fieldTemplates,
    required int startNumber,
    required int count,
    int step = 1,
    bool nxpTagWriterFormat = true,
    String delimiter = ',',
  }) {
    final safeCount = count.clamp(1, 100000);
    final buf = StringBuffer();

    if (!nxpTagWriterFormat) {
      final header = <String>[
        'numero',
        'tipo',
        'titulo',
        'conteudo_resolvido',
        for (final f in type.fields) f.key,
      ];
      buf.writeln(_csvRow(header, delimiter));
    }

    for (int i = 0; i < safeCount; i++) {
      final number = startNumber + (i * step);
      final uuid = generateUuidV4();
      final rand8 = randomAlnum(8);

      final resolved = <String, String>{};
      for (final entry in fieldTemplates.entries) {
        resolved[entry.key] = applyCounterTemplate(
          entry.value,
          number: number,
          index: i,
          sharedUuid: uuid,
          sharedRand8: rand8,
        );
      }

      if (nxpTagWriterFormat) {
        final item = NfcBatchItem(
          id: '$i',
          type: type,
          label: '$number',
          fields: resolved,
        );
        final row = _toNxpRow(item).row;
        buf.writeln(_csvRow(row, delimiter));
      } else {
        final label = applyCounterTemplate(
          labelTemplate.trim().isEmpty ? '${type.name} #$number' : labelTemplate,
          number: number,
          index: i,
          sharedUuid: uuid,
          sharedRand8: rand8,
        );
        final preview = NdefEncoder.previewText(type, resolved)
            .replaceAll('\r\n', ' | ')
            .replaceAll('\n', ' | ');
        buf.writeln(
          _csvRow(
            [
              number.toString(),
              type.csvKey,
              label,
              preview,
              for (final f in type.fields) resolved[f.key] ?? '',
            ],
            delimiter,
          ),
        );
      }
    }

    return buf.toString();
  }

  static String _csvRow(List<String> cells, String delimiter) {
    return cells.map((cell) {
      final needsQuote = cell.contains(delimiter) ||
          cell.contains('"') ||
          cell.contains('\n') ||
          cell.contains('\r');
      if (!needsQuote) return cell;
      return '"${cell.replaceAll('"', '""')}"';
    }).join(delimiter);
  }

  /// Parses CSV text OR plain line-by-line values into [NfcBatchItem]s.
  static List<NfcBatchItem> parseCsvOrLines(
    String rawText, {
    NfcContentType fallbackType = NfcContentType.text,
  }) {
    final normalized = rawText.replaceAll('\r\n', '\n').trim();
    if (normalized.isEmpty) return const [];

    final firstLine = normalized.split('\n').first;
    final delimiter =
        ';'.allMatches(firstLine).length > ','.allMatches(firstLine).length
            ? ';'
            : ',';

    final rows = CsvToListConverter(
      fieldDelimiter: delimiter,
      eol: '\n',
      shouldParseNumbers: false,
    ).convert(normalized);

    final items = <NfcBatchItem>[];
    final baseMicros = DateTime.now().microsecondsSinceEpoch;

    for (int rowIndex = 0; rowIndex < rows.length; rowIndex++) {
      final row = rows[rowIndex].map((e) => e.toString().trim()).toList();
      if (row.isEmpty || row.every((cell) => cell.isEmpty)) continue;

      final firstCell = row[0].toLowerCase();
      if (rowIndex == 0 &&
          (firstCell == 'tipo' ||
              firstCell == 'type' ||
              firstCell == 'formato')) {
        continue;
      }

      // Support importing NXP TagWriter CSV files back into the app!
      if (firstCell == 'text_record' && row.length >= 2) {
        items.add(
          NfcBatchItem(
            id: '${baseMicros}_nxp_$rowIndex',
            type: NfcContentType.text,
            label: 'Texto #${items.length + 1}',
            fields: {
              'text': row[1],
              'lang': row.length >= 3 && row[2].isNotEmpty ? row[2] : 'pt',
            },
          ),
        );
        continue;
      }

      final detectedType = NfcContentType.fromCsvKey(row[0]);
      if (detectedType != null && row.length >= 2) {
        final hasTitleColumn = row.length >= 3;
        final title = hasTitleColumn && row[1].isNotEmpty
            ? row[1]
            : '${detectedType.name} #${items.length + 1}';
        final valueCells = hasTitleColumn ? row.sublist(2) : row.sublist(1);

        final fields = <String, String>{};
        for (int i = 0; i < detectedType.fields.length; i++) {
          final spec = detectedType.fields[i];
          final value = i < valueCells.length && valueCells[i].isNotEmpty
              ? valueCells[i]
              : spec.defaultValue;
          fields[spec.key] = value;
        }

        items.add(
          NfcBatchItem(
            id: '${baseMicros}_csv_$rowIndex',
            type: detectedType,
            label: title,
            fields: fields,
          ),
        );
      } else {
        final String label;
        final String value;
        if (row.length >= 2 && row[1].isNotEmpty) {
          label = row[0].isEmpty ? 'Tag #${items.length + 1}' : row[0];
          value = row[1];
        } else {
          value = row[0];
          label = 'Tag #${items.length + 1}';
        }

        final isUrl = value.startsWith('http://') ||
            value.startsWith('https://') ||
            value.startsWith('www.');
        final type = isUrl ? NfcContentType.url : fallbackType;
        final firstFieldKey = type.fields.first.key;
        final fields = <String, String>{
          for (final spec in type.fields) spec.key: spec.defaultValue,
          firstFieldKey: value,
        };

        items.add(
          NfcBatchItem(
            id: '${baseMicros}_line_$rowIndex',
            type: type,
            label: label,
            fields: fields,
          ),
        );
      }
    }

    return items;
  }

  /// Exports the queue (including write status and tag UID) as a CSV string.
  static String exportToCsv(List<NfcBatchItem> items) {
    final maxFields = items.fold<int>(
      1,
      (max, item) =>
          item.type.fields.length > max ? item.type.fields.length : max,
    );

    final header = <String>[
      'tipo',
      'titulo',
      for (int i = 1; i <= maxFields; i++) 'valor$i',
      'registros_extras',
      'status',
      'uid_tag',
      'gravado_em',
    ];

    final rows = <List<String>>[header];
    for (final item in items) {
      final fieldValues = <String>[
        for (int i = 0; i < maxFields; i++)
          i < item.type.fields.length
              ? (item.fields[item.type.fields[i].key] ?? '')
              : '',
      ];
      rows.add([
        item.type.csvKey,
        item.label,
        ...fieldValues,
        item.extraRecords.length.toString(),
        item.status.label,
        item.tagUid ?? '',
        item.writtenAt?.toIso8601String() ?? '',
      ]);
    }

    return const ListToCsvConverter(eol: '\n').convert(rows);
  }

  /// Exports the queue in the headerless CSV format accepted by
  /// **NFC TagWriter by NXP** ("Write tags -> Write from CSV") on iPhone/Android.
  static NxpCsvExportResult exportToNxpTagWriterCsv(
    List<NfcBatchItem> items, {
    String delimiter = ',',
  }) {
    final rows = <List<String>>[];
    final fallbackLabels = <String>[];

    for (final item in items) {
      final mapped = _toNxpRow(item);
      rows.add(mapped.row);
      if (mapped.isFallback) {
        fallbackLabels.add('${item.label} (${item.type.name})');
      }
    }

    final csvContent = ListToCsvConverter(
      fieldDelimiter: delimiter,
      eol: '\n',
    ).convert(rows);

    return NxpCsvExportResult(
      csvContent: csvContent,
      exportedCount: rows.length,
      fallbackTextLabels: fallbackLabels,
    );
  }

  static ({List<String> row, bool isFallback}) _toNxpRow(NfcBatchItem item) {
    switch (item.type) {
      case NfcContentType.url:
      case NfcContentType.whatsapp:
      case NfcContentType.phone:
      case NfcContentType.sms:
      case NfcContentType.email:
      case NfcContentType.location:
      case NfcContentType.social:
      case NfcContentType.iosShortcut:
      case NfcContentType.facetime:
      case NfcContentType.deepLink:
      case NfcContentType.googleReview:
      case NfcContentType.menu:
      case NfcContentType.utmUrl:
      case NfcContentType.crypto:
      case NfcContentType.music:
      case NfcContentType.appStore:
      case NfcContentType.antiCounterfeit:
      case NfcContentType.webhook:
      case NfcContentType.accessPass:
      case NfcContentType.patrolPoint:
      case NfcContentType.productPassport:
      case NfcContentType.petTag:
        final uri = NdefEncoder.previewText(item.type, item.fields).trim();
        return (row: ['LINK', uri], isFallback: false);

      case NfcContentType.coupon:
        final hasUrl = (item.fields['baseUrl'] ?? '').trim().isNotEmpty;
        final content = NdefEncoder.previewText(item.type, item.fields).trim();
        if (hasUrl) {
          return (row: ['LINK', content], isFallback: false);
        }
        return (row: ['TEXT_RECORD', content, 'pt'], isFallback: false);

      case NfcContentType.smartPoster:
        final url = (item.fields['url'] ?? '').trim();
        final norm = url.contains('://') ? url : 'https://$url';
        return (row: ['LINK', norm], isFallback: false);

      case NfcContentType.text:
        final text = (item.fields['text'] ?? '')
            .replaceAll('\r\n', ' ')
            .replaceAll('\n', ' ')
            .trim();
        final lang = (item.fields['lang']?.trim().isNotEmpty ?? false)
            ? item.fields['lang']!.trim()
            : 'pt';
        return (row: ['TEXT_RECORD', text, lang], isFallback: false);

      case NfcContentType.pix:
        final payload = (item.fields['payload'] ?? '')
            .replaceAll('\r\n', '')
            .replaceAll('\n', '')
            .trim();
        return (row: ['TEXT_RECORD', payload, 'pt'], isFallback: false);

      case NfcContentType.medicalIce:
      case NfcContentType.pokerCard:
      case NfcContentType.pokerChip:
      case NfcContentType.pokerPlayer:
        final txt = NdefEncoder.previewText(item.type, item.fields).trim();
        return (row: ['TEXT_RECORD', txt, 'en'], isFallback: false);

      case NfcContentType.wifi:
        final ssid = (item.fields['ssid'] ?? '').trim();
        final password = item.fields['password'] ?? '';
        final auth = item.fields['auth'] ?? 'WPA2-Personal';
        final authCode = switch (auth) {
          'Aberta' => 'nopass',
          'WEP' => 'WEP',
          _ => 'WPA',
        };
        return (
          row: ['WIFI:T:$authCode;S:$ssid;P:$password;;'],
          isFallback: false,
        );

      case NfcContentType.vcard:
      case NfcContentType.bluetooth:
      case NfcContentType.androidApp:
      case NfcContentType.mime:
      case NfcContentType.externalRecord:
      case NfcContentType.calendarEvent:
      case NfcContentType.assetTag:
      case NfcContentType.gameItem:
      case NfcContentType.rawHex:
        final compact = NdefEncoder.previewText(item.type, item.fields)
            .replaceAll('\r\n', ' | ')
            .replaceAll('\n', ' | ')
            .trim();
        return (row: ['TEXT_RECORD', compact, 'pt'], isFallback: true);
    }
  }
}
