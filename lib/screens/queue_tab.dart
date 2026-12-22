import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/nfc_batch_item.dart';
import '../services/file_downloader.dart';
import '../services/ndef_encoder.dart';
import '../state/batch_controller.dart';
import '../widgets/content_editor_sheet.dart';
import '../widgets/csv_import_dialog.dart';
import '../widgets/nxp_export_dialog.dart';

enum _QueueFilter { all, pending, written, error }

class QueueTab extends StatefulWidget {
  const QueueTab({
    super.key,
    required this.controller,
    required this.onGoToCatalog,
    required this.onGoToWriter,
  });

  final BatchController controller;
  final VoidCallback onGoToCatalog;
  final VoidCallback onGoToWriter;

  @override
  State<QueueTab> createState() => _QueueTabState();
}

class _QueueTabState extends State<QueueTab> {
  String _search = '';
  _QueueFilter _filter = _QueueFilter.all;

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
      widget.controller.updateItem(result.first);
    }
  }

  Future<void> _importCsvOrJson(BuildContext context) async {
    final result = await showDialog<CsvImportResult>(
      context: context,
      builder: (_) => const CsvImportDialog(),
    );
    if (result == null) return;
    final count = widget.controller.importFromCsvText(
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
      builder: (_) => NxpExportDialog(items: widget.controller.items),
    );
  }

  Future<void> _exportFile(
    BuildContext context, {
    required String title,
    required String filename,
    required String content,
    String mimeType = 'text/csv;charset=utf-8',
  }) async {
    await Clipboard.setData(ClipboardData(text: content));
    if (!context.mounted) return;
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('$title (Copiado!)'),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: SelectableText(
              content,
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
                filename: filename,
                content: content,
                mimeType: mimeType,
              );
              if (downloaded && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Arquivo "$filename" baixado!')),
                );
              }
            },
            icon: const Icon(Icons.download_rounded, size: 18),
            label: Text('Baixar $filename'),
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

  List<NfcBatchItem> _filteredItems(List<NfcBatchItem> all) {
    final q = _search.trim().toLowerCase();
    return all.where((item) {
      final statusOk = switch (_filter) {
        _QueueFilter.all => true,
        _QueueFilter.pending => item.status == BatchItemStatus.pending ||
            item.status == BatchItemStatus.writing,
        _QueueFilter.written => item.status == BatchItemStatus.written,
        _QueueFilter.error => item.status == BatchItemStatus.error,
      };
      if (!statusOk) return false;
      if (q.isEmpty) return true;
      return item.label.toLowerCase().contains(q) ||
          item.summary.toLowerCase().contains(q) ||
          item.type.name.toLowerCase().contains(q) ||
          (item.tagUid?.toLowerCase().contains(q) ?? false);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final controller = widget.controller;
    final allItems = controller.items;
    final visibleItems = _filteredItems(allItems);
    final isFiltered = _search.isNotEmpty || _filter != _QueueFilter.all;
    final maxBytes = controller.maxQueueBytes;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  ChoiceChip(
                    label: Text('Todas (${controller.totalCount})'),
                    selected: _filter == _QueueFilter.all,
                    onSelected: (_) =>
                        setState(() => _filter = _QueueFilter.all),
                  ),
                  ChoiceChip(
                    label: Text('Pendentes (${controller.pendingCount})'),
                    selected: _filter == _QueueFilter.pending,
                    onSelected: (_) =>
                        setState(() => _filter = _QueueFilter.pending),
                  ),
                  ChoiceChip(
                    label: Text('Gravadas (${controller.writtenCount})'),
                    selected: _filter == _QueueFilter.written,
                    onSelected: (_) =>
                        setState(() => _filter = _QueueFilter.written),
                  ),
                  if (controller.errorCount > 0)
                    ChoiceChip(
                      label: Text('Erros (${controller.errorCount})'),
                      selected: _filter == _QueueFilter.error,
                      onSelected: (_) =>
                          setState(() => _filter = _QueueFilter.error),
                    ),
                ],
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _importCsvOrJson(context),
                    icon: const Icon(Icons.upload_file, size: 18),
                    label: const Text('Importar CSV/JSON'),
                  ),
                  if (allItems.isNotEmpty)
                    FilledButton.tonalIcon(
                      onPressed: () => _exportNxpCsv(context),
                      icon: const Icon(Icons.phone_iphone_rounded, size: 18),
                      label: const Text('NXP TagWriter (iPhone)'),
                    ),
                  if (allItems.isNotEmpty)
                    PopupMenuButton<String>(
                      tooltip: 'Mais opções e exportações',
                      icon: const Icon(Icons.more_vert),
                      onSelected: (value) {
                        switch (value) {
                          case 'export_csv':
                            _exportFile(
                              context,
                              title: 'Relatório CSV',
                              filename: 'nfc_batch_fila.csv',
                              content: controller.exportQueueCsv(),
                            );
                          case 'export_json':
                            _exportFile(
                              context,
                              title: 'Backup Completo JSON',
                              filename: 'nfc_studio_backup.json',
                              content: controller.exportQueueJson(),
                              mimeType: 'application/json;charset=utf-8',
                            );
                          case 'export_txt':
                            _exportFile(
                              context,
                              title: 'Lista Simples TXT',
                              filename: 'nfc_lista.txt',
                              content: controller.exportPlainTextList(),
                              mimeType: 'text/plain;charset=utf-8',
                            );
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
                          value: 'export_csv',
                          child: Text('Exportar Relatório (.csv)'),
                        ),
                        PopupMenuItem(
                          value: 'export_json',
                          child: Text('Salvar Backup Completo (.json)'),
                        ),
                        PopupMenuItem(
                          value: 'export_txt',
                          child: Text('Exportar Lista Simples (.txt)'),
                        ),
                        PopupMenuDivider(),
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
        if (allItems.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search, size: 18),
                      hintText: 'Filtrar fila por nome, conteúdo ou UID...',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      isDense: true,
                      suffixIcon: _search.isEmpty
                          ? null
                          : IconButton(
                              onPressed: () => setState(() => _search = ''),
                              icon: const Icon(Icons.clear, size: 18),
                            ),
                    ),
                    onChanged: (v) => setState(() => _search = v),
                  ),
                ),
                const SizedBox(width: 8),
                Chip(
                  avatar: const Icon(Icons.memory_rounded, size: 16),
                  label: Text(
                    'Máx $maxBytes B • ${NdefEncoder.recommendedTagChip(maxBytes)}',
                    style: theme.textTheme.labelSmall,
                  ),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
          ),
        Expanded(
          child: allItems.isEmpty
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
                          'Escolha um Modelo Pronto ou qualquer um dos 32 tipos no Catálogo, ou importe CSV/JSON.',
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
                              onPressed: widget.onGoToCatalog,
                              icon: const Icon(Icons.apps_rounded),
                              label: const Text('Abrir Catálogo (32 Tipos)'),
                            ),
                            OutlinedButton.icon(
                              onPressed: () => _importCsvOrJson(context),
                              icon: const Icon(Icons.upload_file),
                              label: const Text('Importar CSV / JSON'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                )
              : visibleItems.isEmpty
                  ? const Center(
                      child: Text('Nenhum item corresponde ao filtro atual.'),
                    )
                  : isFiltered
                      ? ListView.builder(
                          padding: const EdgeInsets.fromLTRB(12, 4, 12, 84),
                          itemCount: visibleItems.length,
                          itemBuilder: (context, index) => _buildQueueCard(
                            context,
                            theme,
                            visibleItems[index],
                            allItems.indexOf(visibleItems[index]),
                          ),
                        )
                      : ReorderableListView.builder(
                          padding: const EdgeInsets.fromLTRB(12, 4, 12, 84),
                          itemCount: allItems.length,
                          onReorder: controller.reorderItems,
                          itemBuilder: (context, index) => _buildQueueCard(
                            context,
                            theme,
                            allItems[index],
                            index,
                          ),
                        ),
        ),
        if (controller.pendingCount > 0)
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: FilledButton.icon(
                onPressed: widget.onGoToWriter,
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

  Widget _buildQueueCard(
    BuildContext context,
    ThemeData theme,
    NfcBatchItem item,
    int index,
  ) {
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
                style: const TextStyle(fontWeight: FontWeight.w600),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Icon(_statusIcon(item.status), size: 18, color: statusColor),
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              item.summary,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            ),
            const SizedBox(height: 2),
            Text(
              '${item.type.name} • $bytes B'
              '${item.extraRecords.isNotEmpty ? ' • ${item.totalRecordCount} registros' : ''}'
              '${item.tagUid != null ? ' • UID ${item.tagUid}' : ''}',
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
                widget.controller.duplicateItem(item.id);
              case 'reset':
                widget.controller.resetItemToPending(item.id);
              case 'delete':
                widget.controller.removeItem(item.id);
            }
          },
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'edit', child: Text('Editar')),
            PopupMenuItem(value: 'duplicate', child: Text('Duplicar')),
            PopupMenuItem(
              value: 'reset',
              child: Text('Marcar como pendente'),
            ),
            PopupMenuItem(value: 'delete', child: Text('Remover')),
          ],
        ),
      ),
    );
  }
}
