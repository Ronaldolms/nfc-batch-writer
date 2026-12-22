import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/nfc_batch_item.dart';
import '../services/csv_batch_service.dart';
import '../services/file_downloader.dart';

class NxpExportDialog extends StatefulWidget {
  const NxpExportDialog({
    super.key,
    required this.items,
  });

  final List<NfcBatchItem> items;

  @override
  State<NxpExportDialog> createState() => _NxpExportDialogState();
}

class _NxpExportDialogState extends State<NxpExportDialog> {
  String _delimiter = ',';
  bool _onlyPending = false;

  List<NfcBatchItem> get _selectedItems {
    if (!_onlyPending) return widget.items;
    return widget.items
        .where((i) => i.status != BatchItemStatus.written)
        .toList();
  }

  NxpCsvExportResult get _result => CsvBatchService.exportToNxpTagWriterCsv(
        _selectedItems,
        delimiter: _delimiter,
      );

  Future<void> _downloadCsv() async {
    final res = _result;
    if (res.exportedCount == 0) return;

    final now = DateTime.now();
    final stamp =
        '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}_${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}';
    final filename = 'nfc_tags_nxp_$stamp.csv';

    final downloaded = downloadTextFile(
      filename: filename,
      content: res.csvContent,
    );

    if (!mounted) return;
    if (downloaded) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Arquivo "$filename" baixado (${res.exportedCount} tags)! Abra no NFC TagWriter by NXP.',
          ),
        ),
      );
    } else {
      await _copyCsv();
    }
  }

  Future<void> _copyCsv() async {
    final res = _result;
    if (res.exportedCount == 0) return;
    await Clipboard.setData(ClipboardData(text: res.csvContent));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'CSV copiado (${res.exportedCount} tags)! Cole em um arquivo .csv e abra no NFC TagWriter.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final res = _result;
    final hasWritten =
        widget.items.any((i) => i.status == BatchItemStatus.written);

    return AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.phone_iphone_rounded),
          SizedBox(width: 8),
          Expanded(
            child: Text('Gravar grátis no iPhone (NXP TagWriter)'),
          ),
        ],
      ),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer.withValues(
                    alpha: 0.45,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Passo a passo no iPhone (100% gratuito):',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      '1. Instale o app gratuito "NFC TagWriter by NXP" na App Store.\n'
                      '2. Toque em "Baixar arquivo .csv" abaixo (no Safari, salve em Arquivos → Downloads).\n'
                      '3. Abra o NFC TagWriter → Write tags → Write from CSV e selecione o arquivo.\n'
                      '4. Aproxime suas tags NFC uma atrás da outra no topo do iPhone!',
                      style: TextStyle(fontSize: 13, height: 1.4),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(
                        value: ',',
                        label: Text('Vírgula (,) — Padrão'),
                      ),
                      ButtonSegment(
                        value: ';',
                        label: Text('Ponto e vírgula (;)'),
                      ),
                    ],
                    selected: {_delimiter},
                    onSelectionChanged: (sel) =>
                        setState(() => _delimiter = sel.first),
                  ),
                  if (hasWritten)
                    FilterChip(
                      label: const Text('Apenas pendentes'),
                      selected: _onlyPending,
                      onSelected: (v) => setState(() => _onlyPending = v),
                    ),
                ],
              ),
              if (res.fallbackTextLabels.isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.tertiaryContainer.withValues(
                      alpha: 0.55,
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'Nota: ${res.fallbackTextLabels.length} item(ns) avançado(s) '
                    '(${res.fallbackTextLabels.take(3).join(', ')}) foram '
                    'convertidos como TEXT_RECORD para compatibilidade com CSV.',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Text(
                'Prévia do arquivo NXP (${res.exportedCount} linha(s), sem cabeçalho):',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                constraints: const BoxConstraints(maxHeight: 200),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: SingleChildScrollView(
                  child: SelectableText(
                    res.exportedCount == 0
                        ? '(Nenhum item selecionado)'
                        : res.csvContent,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Fechar'),
        ),
        OutlinedButton.icon(
          onPressed: res.exportedCount == 0 ? null : _copyCsv,
          icon: const Icon(Icons.copy_rounded, size: 18),
          label: const Text('Copiar CSV'),
        ),
        FilledButton.icon(
          onPressed: res.exportedCount == 0 ? null : _downloadCsv,
          icon: const Icon(Icons.download_rounded, size: 18),
          label: const Text('Baixar arquivo .csv'),
        ),
      ],
    );
  }
}
