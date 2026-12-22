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
  static const String sampleCsv = '''tipo,titulo,valor1,valor2,valor3
url,Mesa 01,https://meusite.com/cardapio/mesa-01,,
url,Mesa 02,https://meusite.com/cardapio/mesa-02,,
whatsapp,Atendimento,5511999999999,Olá! Vim pela tag NFC,
wifi,Wi-Fi Loja,Loja_Clientes,Senha2026,WPA2-Personal
text,Patrimônio 001,PAT-001,pt,
vcard,João Silva,João Silva,+5511988887777,joao@empresa.com
''';

  /// Applies sequential counter templates:
  /// `{n}` -> 1, 2, 3...
  /// `{n:3}` -> 001, 002, 003...
  /// `{i}` -> 0-based index (0, 1, 2...)
  static String applyCounterTemplate(
    String input, {
    required int number,
    required int index,
  }) {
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
    return result;
  }

  /// Generates [count] sequential items starting at [startNumber] with step [step].
  static List<NfcBatchItem> generateSequence({
    required NfcContentType type,
    required String labelTemplate,
    required Map<String, String> fieldTemplates,
    required int count,
    int startNumber = 1,
    int step = 1,
  }) {
    final safeCount = count.clamp(1, 500);
    final baseMicros = DateTime.now().microsecondsSinceEpoch;
    final items = <NfcBatchItem>[];

    for (int i = 0; i < safeCount; i++) {
      final number = startNumber + (i * step);
      final resolvedFields = <String, String>{};
      for (final entry in fieldTemplates.entries) {
        resolvedFields[entry.key] = applyCounterTemplate(
          entry.value,
          number: number,
          index: i,
        );
      }

      String label = applyCounterTemplate(
        labelTemplate.trim().isEmpty ? '${type.name} #{n}' : labelTemplate,
        number: number,
        index: i,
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
        ),
      );
    }
    return items;
  }

  /// Parses CSV text OR plain line-by-line values into [NfcBatchItem]s.
  ///
  /// Supported formats:
  /// 1) Structured CSV: `tipo,titulo,valor1,valor2,valor3,...` (header optional)
  /// 2) Simple list: one URL or text per line (auto-detects `http://` / `https://` as URL).
  static List<NfcBatchItem> parseCsvOrLines(
    String rawText, {
    NfcContentType fallbackType = NfcContentType.text,
  }) {
    final normalized = rawText.replaceAll('\r\n', '\n').trim();
    if (normalized.isEmpty) return const [];

    // Detect delimiter (; or ,)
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

      // Skip header row if detected
      final firstCell = row[0].toLowerCase();
      if (rowIndex == 0 &&
          (firstCell == 'tipo' ||
              firstCell == 'type' ||
              firstCell == 'formato')) {
        continue;
      }

      final detectedType = NfcContentType.fromCsvKey(row[0]);
      if (detectedType != null && row.length >= 2) {
        // Structured row: tipo, [titulo], campo1, campo2...
        // If only 2 columns (tipo, valor1), auto-generate title.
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
        // Plain list: 1 column = value, or 2 columns = title, value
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
        item.status.label,
        item.tagUid ?? '',
        item.writtenAt?.toIso8601String() ?? '',
      ]);
    }

    return const ListToCsvConverter(eol: '\n').convert(rows);
  }

  /// Exports the queue in the exact headerless CSV format accepted by
  /// **NFC TagWriter by NXP** ("Write tags -> Write from CSV") on iPhone/Android.
  static NxpCsvExportResult exportToNxpTagWriterCsv(
    List<NfcBatchItem> items, {
    String delimiter = ',',
  }) {
    final rows = <List<String>>[];
    final fallbackLabels = <String>[];

    for (final item in items) {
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
          final uri = NdefEncoder.previewText(item.type, item.fields).trim();
          rows.add(['LINK', uri]);

        case NfcContentType.text:
          final text = (item.fields['text'] ?? '')
              .replaceAll('\r\n', ' ')
              .replaceAll('\n', ' ')
              .trim();
          final lang = (item.fields['lang']?.trim().isNotEmpty ?? false)
              ? item.fields['lang']!.trim()
              : 'pt';
          rows.add(['TEXT_RECORD', text, lang]);

        case NfcContentType.pix:
          final payload = (item.fields['payload'] ?? '')
              .replaceAll('\r\n', '')
              .replaceAll('\n', '')
              .trim();
          rows.add(['TEXT_RECORD', payload, 'pt']);

        case NfcContentType.wifi:
          final ssid = (item.fields['ssid'] ?? '').trim();
          final password = item.fields['password'] ?? '';
          final auth = item.fields['auth'] ?? 'WPA2-Personal';
          final authCode = switch (auth) {
            'Aberta' => 'nopass',
            'WEP' => 'WEP',
            _ => 'WPA',
          };
          rows.add(['WIFI:T:$authCode;S:$ssid;P:$password;;']);

        case NfcContentType.vcard:
        case NfcContentType.bluetooth:
        case NfcContentType.androidApp:
        case NfcContentType.mime:
        case NfcContentType.externalRecord:
          final compact = NdefEncoder.previewText(item.type, item.fields)
              .replaceAll('\r\n', ' | ')
              .replaceAll('\n', ' | ')
              .trim();
          rows.add(['TEXT_RECORD', compact, 'pt']);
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
}
