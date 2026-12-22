import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/nfc_batch_item.dart';
import '../services/file_downloader.dart';
import '../services/ndef_encoder.dart';
import '../state/batch_controller.dart';
import '../widgets/content_editor_sheet.dart';
import '../widgets/csv_import_dialog.dart';
import '../widgets/nxp_export_dialog.dart';

class QueueTab extends StatelessWidget {
  const QueueTab({
    super.key,
    required this.controller,
    required this.onGoToCatalog,
    required this.onGoToWriter,
  });

  final BatchController controller;
  final VoidCallback onGoToCatalog;
  final VoidCallback onGoToWriter;

  Future<void> _editItem(BuildContext context, NfcBatchItem item) async {
    final result = await showModalBottomSheet<List<NfcBatchItem>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => ContentEditorSheet(
        contentType: item.type,
        existingItem: item,
      ),
    );
    if (result != null && result.isNotEmpty) {
      controller.updateItem(result.first);
    }
  }

  Future<void> _importCsv(BuildContext context) async {
    final result = await showDialog<CsvImportResult>(
      context: context,
      builder: (_) => const CsvImportDialog(),
    );
    if (result == null) return;
    final count = controller.importFromCsvText(
      result.rawText,
      fallbackType: result.fallbackType,
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$count tag(s) importada(s) na fila!')),
    );
  }

  Future<void> _exportNxpCsv(BuildContext context) async {
    await showDialog<void>(
      context: context,
      builder: (_) => NxpExportDialog(items: controller.items),
    );
  }

  Future<void> _exportCsv(BuildContext context) async {
    final csv = controller.exportQueueCsv();
    await Clipboard.setData(ClipboardData(text: csv));
    if (!context.mounted) return;
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('CSV Exportado (Copiado!)'),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: SelectableText(
              csv,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Fechar'),
          ),
          FilledButton.icon(
            onPressed: () {
              final downloaded = downloadTextFile(
                filename: 'nfc_batch_fila.csv',
                content: csv,
              );
              if (downloaded && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Arquivo "nfc_batch_fila.csv" baixado!'),
                  ),
                );
              }
            },
            icon: const Icon(Icons.download_rounded, size: 18),
            label: const Text('Baixar .csv'),
          ),
        ],
      ),
    );
  }

  Color _statusColor(BatchItemStatus status, ThemeData theme) {
    return switch (status) {
      BatchItemStatus.pending => theme.colorScheme.outline,
      BatchItemStatus.writing => theme.colorScheme.primary,
      BatchItemStatus.written => Colors.green,
      BatchItemStatus.error => theme.colorScheme.error,
      BatchItemStatus.skipped => Colors.orange,
    };
  }

  IconData _statusIcon(BatchItemStatus status) {
    return switch (status) {
      BatchItemStatus.pending => Icons.schedule,
      BatchItemStatus.writing => Icons.nfc,
      BatchItemStatus.written => Icons.check_circle,
      BatchItemStatus.error => Icons.error,
      BatchItemStatus.skipped => Icons.skip_next,
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final items = controller.items;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  Chip(
                    avatar: const Icon(Icons.layers, size: 16),
                    label: Text('Total: ${controller.totalCount}'),
                  ),
                  Chip(
                    avatar: const Icon(
                      Icons.check_circle,
                      size: 16,
                      color: Colors.green,
                    ),
                    label: Text('Gravadas: ${controller.writtenCount}'),
                  ),
                  Chip(
                    avatar: const Icon(Icons.pending_actions, size: 16),
                    label: Text('Pendentes: ${controller.pendingCount}'),
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _importCsv(context),
                    icon: const Icon(Icons.upload_file, size: 18),
                    label: const Text('Importar CSV'),
                  ),
                  if (items.isNotEmpty)
                    FilledButton.tonalIcon(
                      onPressed: () => _exportNxpCsv(context),
                      icon: const Icon(Icons.phone_iphone_rounded, size: 18),
                      label: const Text('NXP TagWriter (iPhone)'),
                    ),
                  if (items.isNotEmpty)
                    OutlinedButton.icon(
                      onPressed: () => _exportCsv(context),
                      icon: const Icon(Icons.download, size: 18),
                      label: const Text('Exportar CSV'),
                    ),
                  if (items.isNotEmpty)
                    PopupMenuButton<String>(
                      icon: const Icon(Icons.more_vert),
                      onSelected: (value) {
                        switch (value) {
                          case 'reset':
                            controller.resetAllStatuses();
                          case 'clear_written':
                            controller.clearWrittenItems();
                          case 'clear_all':
                            controller.clearAllItems();
                        }
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                          value: 'reset',
                          child: Text('Resetar status de todas'),
                        ),
                        PopupMenuItem(
                          value: 'clear_written',
                          child: Text('Remover já gravadas'),
                        ),
                        PopupMenuItem(
                          value: 'clear_all',
                          child: Text('Limpar toda a fila'),
                        ),
                      ],
                    ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: items.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.playlist_add_rounded,
                          size: 64,
                          color: theme.colorScheme.outline,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Sua fila sequencial está vazia',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Escolha um tipo na Tabela de Conteúdos, gere uma sequência automática ({n}) ou importe uma lista CSV.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 12,
                          runSpacing: 8,
                          alignment: WrapAlignment.center,
                          children: [
                            FilledButton.icon(
                              onPressed: onGoToCatalog,
                              icon: const Icon(Icons.table_rows),
                              label: const Text('Abrir Tabela de Tipos'),
                            ),
                            OutlinedButton.icon(
                              onPressed: () => _importCsv(context),
                              icon: const Icon(Icons.upload_file),
                              label: const Text('Importar CSV'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                )
              : ReorderableListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 84),
                  itemCount: items.length,
                  onReorder: controller.reorderItems,
                  itemBuilder: (context, index) {
                    final item = items[index];
                    int bytes = 0;
                    try {
                      bytes = NdefEncoder.encodeItem(item).byteLength;
                    } catch (_) {}
                    final statusColor = _statusColor(item.status, theme);

                    return Card(
                      key: ValueKey(item.id),
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: statusColor.withValues(alpha: 0.14),
                          child: Text(
                            '${index + 1}',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: statusColor,
                            ),
                          ),
                        ),
                        title: Row(
                          children: [
                            Icon(item.type.icon, size: 16),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                item.label,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Icon(
                              _statusIcon(item.status),
                              size: 18,
                              color: statusColor,
                            ),
                          ],
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.summary,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${item.type.name} • $bytes B${item.tagUid != null ? ' • UID ${item.tagUid}' : ''}',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            if (item.errorMessage != null)
                              Text(
                                item.errorMessage!,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.error,
                                ),
                              ),
                          ],
                        ),
                        isThreeLine: true,
                        onTap: () => _editItem(context, item),
                        trailing: PopupMenuButton<String>(
                          onSelected: (action) {
                            switch (action) {
                              case 'edit':
                                _editItem(context, item);
                              case 'duplicate':
                                controller.duplicateItem(item.id);
                              case 'reset':
                                controller.resetItemToPending(item.id);
                              case 'delete':
                                controller.removeItem(item.id);
                            }
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(value: 'edit', child: Text('Editar')),
                            PopupMenuItem(
                              value: 'duplicate',
                              child: Text('Duplicar'),
                            ),
                            PopupMenuItem(
                              value: 'reset',
                              child: Text('Marcar como pendente'),
                            ),
                            PopupMenuItem(
                              value: 'delete',
                              child: Text('Remover'),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
        if (controller.pendingCount > 0)
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: FilledButton.icon(
                onPressed: onGoToWriter,
                icon: const Icon(Icons.nfc),
                label: Text(
                  'Ir para Gravação em Lote (${controller.pendingCount} pendente(s))',
                ),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
