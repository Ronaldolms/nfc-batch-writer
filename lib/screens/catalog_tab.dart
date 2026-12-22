import 'package:flutter/material.dart';

import '../models/nfc_batch_item.dart';
import '../models/nfc_content_type.dart';
import '../state/batch_controller.dart';
import '../widgets/content_editor_sheet.dart';
import '../widgets/csv_import_dialog.dart';

class CatalogTab extends StatefulWidget {
  const CatalogTab({
    super.key,
    required this.controller,
    required this.onAddedToQueue,
    required this.onGoToTools,
  });

  final BatchController controller;
  final VoidCallback onAddedToQueue;
  final VoidCallback onGoToTools;

  @override
  State<CatalogTab> createState() => _CatalogTabState();
}

class _CatalogTabState extends State<CatalogTab> {
  String _search = '';
  NfcContentCategory? _selectedCategory;
  bool? _forceTableMode;

  List<NfcContentType> get _filteredTypes {
    final query = _search.trim().toLowerCase();
    return NfcContentType.values.where((type) {
      if (_selectedCategory != null && type.category != _selectedCategory) {
        return false;
      }
      if (query.isEmpty) return true;
      return type.name.toLowerCase().contains(query) ||
          type.description.toLowerCase().contains(query) ||
          type.ndefFormat.toLowerCase().contains(query) ||
          type.csvKey.toLowerCase().contains(query) ||
          type.category.label.toLowerCase().contains(query);
    }).toList();
  }

  Future<void> _openEditor(
    NfcContentType type, {
    NfcQuickPreset? preset,
  }) async {
    final result = await showModalBottomSheet<List<NfcBatchItem>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => ContentEditorSheet(
        contentType: type,
        preset: preset,
      ),
    );
    if (result != null && result.isNotEmpty) {
      widget.controller.addItems(result);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${result.length} tag(s) de "${type.name}" adicionada(s) à fila!',
          ),
          action: SnackBarAction(
            label: 'Ver Fila',
            onPressed: widget.onAddedToQueue,
          ),
        ),
      );
    }
  }

  Future<void> _openCsvImport() async {
    final result = await showDialog<CsvImportResult>(
      context: context,
      builder: (_) => const CsvImportDialog(),
    );
    if (result == null) return;
    final count = widget.controller.importFromCsvText(
      result.rawText,
      fallbackType: result.fallbackType,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$count tag(s) importada(s) para a fila sequencial!'),
        action: SnackBarAction(
          label: 'Ver Fila',
          onPressed: widget.onAddedToQueue,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final types = _filteredTypes;
    final screenWidth = MediaQuery.of(context).size.width;
    final useTable = _forceTableMode ?? (screenWidth >= 760);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Search + Import CSV + View toggle
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    hintText:
                        'Buscar entre ${NfcContentType.values.length} tipos (Google, Pix, Wi-Fi, Selo, Smart Poster...)',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    isDense: true,
                    suffixIcon: _search.isEmpty
                        ? null
                        : IconButton(
                            onPressed: () => setState(() => _search = ''),
                            icon: const Icon(Icons.clear),
                          ),
                  ),
                  onChanged: (v) => setState(() => _search = v),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                tooltip: useTable
                    ? 'Alternar para Cards (fácil no celular)'
                    : 'Alternar para Tabela Completa',
                onPressed: () => setState(() => _forceTableMode = !useTable),
                icon: Icon(
                  useTable
                      ? Icons.grid_view_rounded
                      : Icons.table_rows_rounded,
                ),
              ),
              const SizedBox(width: 6),
              FilledButton.tonalIcon(
                onPressed: _openCsvImport,
                icon: const Icon(Icons.table_chart_outlined, size: 18),
                label: const Text('Importar CSV'),
              ),
            ],
          ),
        ),

        // 1-Click Quick Presets Strip
        if (_search.isEmpty && _selectedCategory == null) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 4),
            child: Row(
              children: [
                Text(
                  'Modelos Prontos (1 Clique)',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: widget.onGoToTools,
                  icon: const Icon(Icons.factory_rounded, size: 16),
                  label: const Text('Fábrica 1M Tags'),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 76,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              itemCount: NfcQuickPreset.all.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, idx) {
                final preset = NfcQuickPreset.all[idx];
                return InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => _openEditor(preset.type, preset: preset),
                  child: Container(
                    width: 196,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.secondaryContainer
                          .withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: theme.colorScheme.outlineVariant,
                      ),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 18,
                          backgroundColor: theme.colorScheme.primary,
                          child: Icon(
                            preset.icon,
                            size: 18,
                            color: theme.colorScheme.onPrimary,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                preset.title,
                                style: theme.textTheme.labelMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                preset.subtitle,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 6),
        ],

        // Category filter chips
        SizedBox(
          height: 44,
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: FilterChip(
                  label: Text('Todos (${NfcContentType.values.length})'),
                  selected: _selectedCategory == null,
                  onSelected: (_) => setState(() => _selectedCategory = null),
                ),
              ),
              for (final cat in NfcContentCategory.values)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: Text(cat.label),
                    selected: _selectedCategory == cat,
                    onSelected: (_) => setState(
                      () => _selectedCategory =
                          _selectedCategory == cat ? null : cat,
                    ),
                  ),
                ),
            ],
          ),
        ),

        // Main Catalog View (Cards on mobile / DataTable on desktop)
        Expanded(
          child: types.isEmpty
              ? const Center(
                  child: Text(
                    'Nenhum tipo de conteúdo encontrado para essa busca.',
                  ),
                )
              : useTable
                  ? _buildDataTable(context, theme, types)
                  : _buildCardList(context, theme, types),
        ),
      ],
    );
  }

  Widget _buildCardList(
    BuildContext context,
    ThemeData theme,
    List<NfcContentType> types,
  ) {
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 16),
      itemCount: types.length,
      itemBuilder: (context, idx) {
        final type = types[idx];
        return Card(
          margin: const EdgeInsets.symmetric(vertical: 4),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: theme.colorScheme.primaryContainer,
              child: Icon(
                type.icon,
                color: theme.colorScheme.onPrimaryContainer,
              ),
            ),
            title: Row(
              children: [
                Expanded(
                  child: Text(
                    type.name,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                if (type.iosAutoOpen)
                  const Icon(Icons.check_circle, size: 15, color: Colors.green),
              ],
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  type.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  '${type.category.label} • ${type.ndefFormat} • CSV: ${type.csvKey}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            isThreeLine: true,
            trailing: FilledButton.tonal(
              onPressed: () => _openEditor(type),
              child: const Text('Usar'),
            ),
            onTap: () => _openEditor(type),
          ),
        );
      },
    );
  }

  Widget _buildDataTable(
    BuildContext context,
    ThemeData theme,
    List<NfcContentType> types,
  ) {
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: MediaQuery.of(context).size.width - 24,
            ),
            child: DataTable(
              showCheckboxColumn: false,
              dataRowMinHeight: 60,
              dataRowMaxHeight: 74,
              headingRowColor: WidgetStatePropertyAll(
                theme.colorScheme.surfaceContainerHighest,
              ),
              columns: const [
                DataColumn(label: Text('Tipo de Conteúdo')),
                DataColumn(label: Text('Categoria')),
                DataColumn(label: Text('Formato NDEF')),
                DataColumn(label: Text('Compatibilidade')),
                DataColumn(label: Text('Chave CSV')),
                DataColumn(label: Text('Ação')),
              ],
              rows: types.map((type) {
                return DataRow(
                  onSelectChanged: (_) => _openEditor(type),
                  cells: [
                    DataCell(
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircleAvatar(
                            radius: 18,
                            backgroundColor: theme.colorScheme.primaryContainer,
                            child: Icon(
                              type.icon,
                              size: 18,
                              color: theme.colorScheme.onPrimaryContainer,
                            ),
                          ),
                          const SizedBox(width: 10),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 240),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  type.name,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  type.description,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    DataCell(
                      Chip(
                        label: Text(
                          type.category.label,
                          style: theme.textTheme.labelSmall,
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                    DataCell(
                      Text(
                        type.ndefFormat,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12,
                        ),
                      ),
                    ),
                    DataCell(
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            type.iosAutoOpen
                                ? Icons.check_circle
                                : Icons.info_outline,
                            size: 16,
                            color: type.iosAutoOpen
                                ? Colors.green
                                : theme.colorScheme.secondary,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            type.compatibility,
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    DataCell(
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          type.csvKey,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
                    DataCell(
                      FilledButton.tonalIcon(
                        onPressed: () => _openEditor(type),
                        icon: const Icon(Icons.add, size: 16),
                        label: const Text('Escolher'),
                      ),
                    ),
                  ],
                );
              }).toList(),
            ),
          ),
        ),
      ),
    );
  }
}
