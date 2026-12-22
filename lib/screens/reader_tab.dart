import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../state/batch_controller.dart';

class ReaderTab extends StatelessWidget {
  const ReaderTab({super.key, required this.controller});

  final BatchController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final result = controller.lastInspectedTag;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(
                  Icons.document_scanner_rounded,
                  size: 48,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(height: 10),
                Text(
                  'Ler & Conferir Tag NFC',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Inspecione UID, capacidade livre, status de bloqueio e todos os registros NDEF gravados na tag.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: controller.isReadingTag
                      ? null
                      : controller.startReadSingleTag,
                  icon: controller.isReadingTag
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.nfc),
                  label: Text(
                    controller.isReadingTag
                        ? 'Aguardando aproximar tag...'
                        : controller.simulationMode
                            ? 'Inspecionar Última Tag Simulada'
                            : 'Ler Tag NFC',
                  ),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
                if (controller.readerError != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    controller.readerError!,
                    style: TextStyle(color: theme.colorScheme.error),
                    textAlign: TextAlign.center,
                  ),
                ],
              ],
            ),
          ),
        ),
        if (result != null) ...[
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'Detalhes da Tag',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const Spacer(),
                      if (result.isSimulated)
                        const Chip(
                          label: Text('Simulada'),
                          visualDensity: VisualDensity.compact,
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _InfoRow(label: 'UID', value: result.uid),
                  _InfoRow(
                    label: 'Capacidade',
                    value: '${result.maxSize} bytes',
                  ),
                  _InfoRow(
                    label: 'Gravação',
                    value: result.isWritable
                        ? 'Gravável (Desbloqueada)'
                        : 'Somente Leitura (Bloqueada)',
                  ),
                  const Divider(height: 24),
                  Text(
                    'Registros NDEF (${result.records.length})',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (result.records.isEmpty)
                    const Text('Tag vazia (nenhum registro NDEF encontrado).')
                  else
                    for (int i = 0; i < result.records.length; i++)
                      Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  '#${i + 1} ${result.records[i].formatLabel} (${result.records[i].typeLabel})',
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  '${result.records[i].byteLength} B',
                                  style: theme.textTheme.labelSmall,
                                ),
                                IconButton(
                                  icon: const Icon(Icons.copy, size: 16),
                                  tooltip: 'Copiar conteúdo',
                                  onPressed: () {
                                    Clipboard.setData(
                                      ClipboardData(
                                        text: result.records[i].content,
                                      ),
                                    );
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('Conteúdo copiado!'),
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                            SelectableText(
                              result.records[i].content,
                              style: const TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: SelectableText(
              value,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
