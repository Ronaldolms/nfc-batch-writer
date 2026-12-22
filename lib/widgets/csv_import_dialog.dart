import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/nfc_content_type.dart';
import '../services/csv_batch_service.dart';

class CsvImportResult {
  const CsvImportResult({
    required this.rawText,
    required this.fallbackType,
  });

  final String rawText;
  final NfcContentType fallbackType;
}

class CsvImportDialog extends StatefulWidget {
  const CsvImportDialog({super.key});

  @override
  State<CsvImportDialog> createState() => _CsvImportDialogState();
}

class _CsvImportDialogState extends State<CsvImportDialog> {
  final TextEditingController _textController = TextEditingController();
  NfcContentType _fallbackType = NfcContentType.text;
  int _previewCount = 0;

  @override
  void initState() {
    super.initState();
    _textController.addListener(_recalculate);
  }

  void _recalculate() {
    final parsed = CsvBatchService.parseCsvOrLines(
      _textController.text,
      fallbackType: _fallbackType,
    );
    if (mounted) {
      setState(() => _previewCount = parsed.length);
    }
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['csv', 'txt'],
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;
      final bytes = result.files.first.bytes;
      if (bytes != null) {
        _textController.text = utf8.decode(bytes, allowMalformed: true);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Não foi possível abrir o arquivo: $e')),
      );
    }
  }

  void _loadExample() {
    _textController.text = CsvBatchService.sampleCsv;
  }

  Future<void> _copyExample() async {
    await Clipboard.setData(const ClipboardData(text: CsvBatchService.sampleCsv));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Modelo CSV copiado para a área de transferência!')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: const Text('Importar CSV ou Lista em Lote'),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Cole um CSV (tipo,titulo,valor1,valor2...) ou uma lista simples com 1 link/texto por linha. Também aceita ponto e vírgula (;).',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: _pickFile,
                    icon: const Icon(Icons.upload_file),
                    label: const Text('Abrir .CSV / .TXT'),
                  ),
                  TextButton.icon(
                    onPressed: _loadExample,
                    icon: const Icon(Icons.auto_fix_high),
                    label: const Text('Carregar exemplo'),
                  ),
                  TextButton.icon(
                    onPressed: _copyExample,
                    icon: const Icon(Icons.copy),
                    label: const Text('Copiar modelo'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<NfcContentType>(
                initialValue: _fallbackType,
                decoration: const InputDecoration(
                  labelText: 'Tipo padrão (para linhas sem coluna "tipo")',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: NfcContentType.values
                    .map(
                      (t) => DropdownMenuItem(
                        value: t,
                        child: Text('${t.name} (${t.csvKey})'),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) {
                    setState(() => _fallbackType = v);
                    _recalculate();
                  }
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _textController,
                maxLines: 9,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  hintText:
                      'url,Mesa 01,https://meusite.com/mesa-01\nwhatsapp,Vendas,5511999999999,Olá!\nhttps://link-direto-sem-tipo.com',
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _previewCount == 0
                    ? 'Nenhum item detectado ainda.'
                    : '$_previewCount tag(s) pronta(s) para importar.',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: _previewCount > 0
                      ? theme.colorScheme.primary
                      : theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton.icon(
          onPressed: _previewCount == 0
              ? null
              : () => Navigator.of(context).pop(
                    CsvImportResult(
                      rawText: _textController.text,
                      fallbackType: _fallbackType,
                    ),
                  ),
          icon: const Icon(Icons.playlist_add),
          label: Text('Importar ($_previewCount)'),
        ),
      ],
    );
  }
}
