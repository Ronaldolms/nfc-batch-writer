import 'package:flutter/material.dart';
import 'package:nfc_manager/nfc_manager.dart';

import '../models/nfc_batch_item.dart';
import '../models/nfc_content_type.dart';
import '../services/csv_batch_service.dart';
import '../services/ndef_encoder.dart';
import '../state/batch_controller.dart';
import '../widgets/content_editor_sheet.dart';
import '../widgets/csv_import_dialog.dart';
import '../widgets/nxp_export_dialog.dart';

enum _WriteQuantityMode { single, repeat, sequence }

/// Clean, 3-step primary screen:
/// 1. Pick what to write
/// 2. Fill the content
/// 3. Tap the NFC tag to write immediately
class QuickWriteHomeTab extends StatefulWidget {
  const QuickWriteHomeTab({
    super.key,
    required this.controller,
    required this.onOpenQueueManager,
  });

  final BatchController controller;
  final VoidCallback onOpenQueueManager;

  @override
  State<QuickWriteHomeTab> createState() => _QuickWriteHomeTabState();
}

class _QuickWriteHomeTabState extends State<QuickWriteHomeTab> {
  static const List<NfcContentType> _featuredTypes = [
    NfcContentType.url,
    NfcContentType.text,
    NfcContentType.whatsapp,
    NfcContentType.wifi,
    NfcContentType.vcard,
    NfcContentType.googleReview,
    NfcContentType.pix,
    NfcContentType.pokerCard,
    NfcContentType.pokerChip,
    NfcContentType.phone,
    NfcContentType.location,
  ];

  NfcContentType _selectedType = NfcContentType.url;
  final Map<String, TextEditingController> _fieldCtrls = {};
  final Map<String, String> _dropdownValues = {};

  _WriteQuantityMode _quantityMode = _WriteQuantityMode.single;
  final TextEditingController _countCtrl = TextEditingController(text: '10');
  final TextEditingController _startCtrl = TextEditingController(text: '1');

  @override
  void initState() {
    super.initState();
    _initFieldsFor(_selectedType);
  }

  void _initFieldsFor(NfcContentType type, {Map<String, String>? presetFields}) {
    for (final c in _fieldCtrls.values) {
      c.dispose();
    }
    _fieldCtrls.clear();
    _dropdownValues.clear();

    for (final spec in type.fields) {
      final initial = presetFields?[spec.key] ?? spec.defaultValue;
      if (spec.options != null) {
        _dropdownValues[spec.key] =
            spec.options!.contains(initial) ? initial : spec.options!.first;
      } else {
        final ctrl = TextEditingController(text: initial);
        ctrl.addListener(_onChanged);
        _fieldCtrls[spec.key] = ctrl;
      }
    }
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _countCtrl.dispose();
    _startCtrl.dispose();
    for (final c in _fieldCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _selectType(NfcContentType type, {NfcQuickPreset? preset}) {
    setState(() {
      _selectedType = type;
      _initFieldsFor(type, presetFields: preset?.fields);
      if (preset != null) {
        _quantityMode = preset.isSequence
            ? _WriteQuantityMode.sequence
            : _WriteQuantityMode.repeat;
        _countCtrl.text = preset.defaultCount.toString();
      }
    });
  }

  Map<String, String> _collectFields() {
    final map = <String, String>{};
    for (final spec in _selectedType.fields) {
      if (spec.options != null) {
        map[spec.key] = _dropdownValues[spec.key] ?? spec.defaultValue;
      } else {
        map[spec.key] = _fieldCtrls[spec.key]?.text ?? '';
      }
    }
    return map;
  }

  ({String preview, int bytes, String chip, String? error}) _computePreview() {
    final fields = _collectFields();
    final start = int.tryParse(_startCtrl.text.trim()) ?? 1;
    final sample = _quantityMode == _WriteQuantityMode.sequence
        ? fields.map(
            (k, v) => MapEntry(
              k,
              CsvBatchService.applyCounterTemplate(
                v,
                number: start,
                index: 0,
                sharedUuid: '550e8400-e29b-41d4-a716-446655440000',
                sharedRand8: 'K8M4P9X2',
              ),
            ),
          )
        : fields;

    try {
      final msg = NdefEncoder.encodeFields(_selectedType, sample);
      return (
        preview: NdefEncoder.previewText(_selectedType, sample),
        bytes: msg.byteLength,
        chip: NdefEncoder.recommendedTagChip(msg.byteLength),
        error: null,
      );
    } catch (e) {
      return (
        preview: '',
        bytes: 0,
        chip: '-',
        error: e.toString().replaceFirst('FormatException: ', ''),
      );
    }
  }

  List<NfcBatchItem>? _buildItemsFromForm() {
    final fields = _collectFields();
    for (final spec in _selectedType.fields) {
      if (spec.required && (fields[spec.key]?.trim().isEmpty ?? true)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Preencha o campo "${spec.label}" primeiro.')),
        );
        return null;
      }
    }

    final start = int.tryParse(_startCtrl.text.trim()) ?? 1;
    final preview = _computePreview();
    if (preview.error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Verifique o formato: ${preview.error}')),
      );
      return null;
    }

    if (_quantityMode == _WriteQuantityMode.single) {
      return [
        NfcBatchItem(
          id: '${DateTime.now().microsecondsSinceEpoch}_single',
          type: _selectedType,
          label: _selectedType.name,
          fields: fields,
        ),
      ];
    }

    final count = (int.tryParse(_countCtrl.text.trim()) ?? 10).clamp(1, 5000);
    if (_quantityMode == _WriteQuantityMode.repeat) {
      final now = DateTime.now().microsecondsSinceEpoch;
      return List.generate(
        count,
        (i) => NfcBatchItem(
          id: '${now}_rep_$i',
          type: _selectedType,
          label: '${_selectedType.name} #${i + 1}',
          fields: Map<String, String>.from(fields),
        ),
      );
    }

    return CsvBatchService.generateSequence(
      type: _selectedType,
      labelTemplate: '${_selectedType.name} #{n}',
      fieldTemplates: fields,
      count: count,
      startNumber: start,
    );
  }

  Future<void> _startWriteNow() async {
    final built = _buildItemsFromForm();
    if (built == null || built.isEmpty) return;

    final ctrl = widget.controller;
    if (built.length == 1) {
      await ctrl.quickWriteSingleItem(built.first);
    } else {
      ctrl.addItems(built);
      if (!ctrl.isSessionActive) {
        await ctrl.startBatchWriting();
      }
    }
  }

  Future<void> _exportCurrentForNxpIphone() async {
    final ctrl = widget.controller;
    final built = _buildItemsFromForm();
    final itemsToExport = (built != null && built.isNotEmpty)
        ? built
        : ctrl.items;
    if (itemsToExport.isEmpty) return;
    await showDialog<void>(
      context: context,
      builder: (_) => NxpExportDialog(items: itemsToExport),
    );
  }

  Future<void> _openAllTypesPicker() async {
    String query = '';
    NfcContentCategory? cat;

    final picked = await showModalBottomSheet<NfcContentType>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final filtered = NfcContentType.values.where((t) {
            if (cat != null && t.category != cat) return false;
            if (query.trim().isEmpty) return true;
            final q = query.trim().toLowerCase();
            return t.name.toLowerCase().contains(q) ||
                t.description.toLowerCase().contains(q) ||
                t.category.label.toLowerCase().contains(q);
          }).toList();

          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.85,
            minChildSize: 0.5,
            maxChildSize: 0.95,
            builder: (_, scrollCtrl) => Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
                  child: Row(
                    children: [
                      Text(
                        'Escolher Tipo NFC (${NfcContentType.values.length} opções)',
                        style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                      const Spacer(),
                      IconButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: TextField(
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search),
                      hintText: 'Buscar (Google, Poker, Wi-Fi, Pix, Selo...)',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      isDense: true,
                    ),
                    onChanged: (v) => setSheetState(() => query = v),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 40,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: FilterChip(
                          label: const Text('Todos'),
                          selected: cat == null,
                          onSelected: (_) => setSheetState(() => cat = null),
                        ),
                      ),
                      for (final c in NfcContentCategory.values)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: FilterChip(
                            label: Text(c.label),
                            selected: cat == c,
                            onSelected: (_) => setSheetState(
                              () => cat = cat == c ? null : c,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const Divider(),
                Expanded(
                  child: ListView.builder(
                    controller: scrollCtrl,
                    itemCount: filtered.length,
                    itemBuilder: (_, idx) {
                      final type = filtered[idx];
                      return ListTile(
                        leading: CircleAvatar(
                          child: Icon(type.icon, size: 18),
                        ),
                        title: Text(
                          type.name,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          type.description,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.of(ctx).pop(type),
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );

    if (picked != null) {
      _selectType(picked);
    }
  }

  Future<void> _openMultiRecordBuilder() async {
    final result = await showModalBottomSheet<List<NfcBatchItem>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => ContentEditorSheet(contentType: _selectedType),
    );
    if (result != null && result.isNotEmpty) {
      widget.controller.addItems(result);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${result.length} tag(s) adicionada(s) à fila!'),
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
      SnackBar(content: Text('$count tag(s) importada(s)!')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ctrl = widget.controller;
    final preview = _computePreview();
    final isSelectedFeatured = _featuredTypes.contains(_selectedType);
    final activeItem = ctrl.currentItem;

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            children: [
              // === LIVE WRITING OR ERROR BANNER ===
              if (ctrl.isSessionActive) ...[
                Card(
                  elevation: 4,
                  color: theme.colorScheme.primaryContainer,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(color: theme.colorScheme.primary, width: 2),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.nfc_rounded,
                              size: 32,
                              color: theme.colorScheme.primary,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Encoste a tag NFC no celular agora!',
                                    style: theme.textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    activeItem != null
                                        ? 'Gravando: ${activeItem.label} (${ctrl.writtenCount}/${ctrl.totalCount})'
                                        : ctrl.statusBanner,
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        if (ctrl.simulationMode) ...[
                          FilledButton.icon(
                            onPressed: () => ctrl.simulateTagTap(),
                            icon: const Icon(Icons.touch_app_rounded),
                            label: const Text('Simular Encostar Tag NFC Agora'),
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                          ),
                          const SizedBox(height: 8),
                        ],
                        Row(
                          children: [
                            if (ctrl.writtenCount > 0) ...[
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: ctrl.undoLastWritten,
                                  icon: const Icon(Icons.undo_rounded, size: 18),
                                  label: const Text('Desfazer'),
                                ),
                              ),
                              const SizedBox(width: 8),
                            ],
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: ctrl.skipCurrentItem,
                                icon:
                                    const Icon(Icons.skip_next_rounded, size: 18),
                                label: const Text('Pular'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: FilledButton.tonalIcon(
                                onPressed: ctrl.stopBatchWriting,
                                icon: const Icon(Icons.stop_rounded, size: 18),
                                label: const Text('Parar'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
              ] else if (ctrl.statusBanner.contains('não libera') ||
                  ctrl.statusBanner.startsWith('Erro')) ...[
                Card(
                  color: theme.colorScheme.errorContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          ctrl.statusBanner,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onErrorContainer,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 8),
                        FilledButton.tonalIcon(
                          onPressed: _exportCurrentForNxpIphone,
                          icon: const Icon(Icons.phone_iphone_rounded, size: 18),
                          label: const Text(
                            'Baixar CSV para Gravar no iPhone (NXP TagWriter)',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],

        // === STEP 1: PICK WHAT TO WRITE ===
        Row(
          children: [
            CircleAvatar(
              radius: 13,
              backgroundColor: theme.colorScheme.primary,
              child: Text(
                '1',
                style: TextStyle(
                  color: theme.colorScheme.onPrimary,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Escolha o que gravar na tag',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            TextButton.icon(
              onPressed: _openAllTypesPicker,
              icon: const Icon(Icons.apps_rounded, size: 18),
              label: Text('Ver todos (${NfcContentType.values.length})'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final type in _featuredTypes)
              ChoiceChip(
                avatar: Icon(type.icon, size: 16),
                label: Text(_shortLabel(type)),
                selected: _selectedType == type,
                onSelected: (_) => _selectType(type),
              ),
            if (!isSelectedFeatured)
              ChoiceChip(
                avatar: Icon(_selectedType.icon, size: 16),
                label: Text(_selectedType.name),
                selected: true,
                onSelected: (_) => _openAllTypesPicker(),
              ),
            ActionChip(
              avatar: const Icon(Icons.add_circle_outline, size: 16),
              label: const Text('Mais opções...'),
              onPressed: _openAllTypesPicker,
            ),
          ],
        ),
        const SizedBox(height: 18),

        // === STEP 2: FILL THE CONTENT ===
        Row(
          children: [
            CircleAvatar(
              radius: 13,
              backgroundColor: theme.colorScheme.primary,
              child: Text(
                '2',
                style: TextStyle(
                  color: theme.colorScheme.onPrimary,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Preencha: ${_selectedType.name}',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            Chip(
              label: Text(
                '${preview.bytes} B • ${preview.chip}',
                style: theme.textTheme.labelSmall,
              ),
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
        const SizedBox(height: 10),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final spec in _selectedType.fields) ...[
                  if (spec.options != null)
                    DropdownButtonFormField<String>(
                      initialValue: _dropdownValues[spec.key],
                      decoration: InputDecoration(
                        labelText: spec.label,
                        border: const OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: spec.options!
                          .map(
                            (opt) => DropdownMenuItem(
                              value: opt,
                              child: Text(opt),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) {
                          setState(() => _dropdownValues[spec.key] = v);
                        }
                      },
                    )
                  else
                    TextField(
                      controller: _fieldCtrls[spec.key],
                      keyboardType: spec.keyboardType,
                      maxLines: spec.multiline ? 3 : 1,
                      decoration: InputDecoration(
                        labelText: spec.label,
                        hintText: spec.hint,
                        border: const OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  const SizedBox(height: 10),
                ],

                // Simple toggle: 1 Tag vs Repeat vs Sequence
                SegmentedButton<_WriteQuantityMode>(
                  segments: const [
                    ButtonSegment(
                      value: _WriteQuantityMode.single,
                      label: Text('1 Tag'),
                      icon: Icon(Icons.nfc, size: 16),
                    ),
                    ButtonSegment(
                      value: _WriteQuantityMode.repeat,
                      label: Text('Repetir N×'),
                      icon: Icon(Icons.copy_all, size: 16),
                    ),
                    ButtonSegment(
                      value: _WriteQuantityMode.sequence,
                      label: Text('Sequência {n}'),
                      icon: Icon(Icons.format_list_numbered, size: 16),
                    ),
                  ],
                  selected: {_quantityMode},
                  onSelectionChanged: (s) =>
                      setState(() => _quantityMode = s.first),
                ),

                if (_quantityMode != _WriteQuantityMode.single) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _countCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Quantas tags?',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      if (_quantityMode == _WriteQuantityMode.sequence) ...[
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: _startCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Começar no Nº',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (_quantityMode == _WriteQuantityMode.sequence) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Use {n} (1, 2, 3), {n:3} (001, 002) ou {rand8} (código único) no campo acima.',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],

                if (preview.error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    preview.error!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Continue existing queue shortcut if there are pending items
        if (!ctrl.isSessionActive && ctrl.pendingCount > 0) ...[
          Card(
            color: theme.colorScheme.secondaryContainer.withValues(alpha: 0.5),
            child: ListTile(
              leading: const Icon(Icons.queue_rounded),
              title: Text(
                'Fila salva: ${ctrl.pendingCount} pendente(s) (${ctrl.writtenCount}/${ctrl.totalCount})',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                ctrl.currentItem != null
                    ? 'Próxima: ${ctrl.currentItem!.label}'
                    : 'Todas gravadas',
              ),
              trailing: Wrap(
                spacing: 6,
                children: [
                  TextButton(
                    onPressed: widget.onOpenQueueManager,
                    child: const Text('Ver Fila'),
                  ),
                  FilledButton.tonal(
                    onPressed: ctrl.startBatchWriting,
                    child: const Text('Continuar'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],

        // === ADVANCED OPTIONS (collapsed by default to keep screen ultra-clean!) ===
        Card(
          child: ExpansionTile(
            leading: const Icon(Icons.tune_rounded),
            title: const Text(
              'Opções Avançadas (Multi-Registro, CSV, QA, Bloqueio)',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
            ),
            childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: _openMultiRecordBuilder,
                    icon: const Icon(Icons.layers_rounded, size: 18),
                    label: const Text('Multi-Registro na Mesma Tag'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _openCsvImport,
                    icon: const Icon(Icons.upload_file_rounded, size: 18),
                    label: const Text('Importar CSV / JSON'),
                  ),
                  OutlinedButton.icon(
                    onPressed: widget.onOpenQueueManager,
                    icon: const Icon(Icons.list_alt_rounded, size: 18),
                    label: Text('Gerenciar Fila (${ctrl.totalCount})'),
                  ),
                ],
              ),
              const Divider(height: 18),
              SwitchListTile(
                dense: true,
                title: const Text('Verificar leitura após gravar (QA)'),
                value: ctrl.verifyAfterWrite,
                onChanged: ctrl.setVerifyAfterWrite,
              ),
              SwitchListTile(
                dense: true,
                title: const Text('Evitar gravar mesma tag 2× seguidas'),
                value: ctrl.preventDuplicateUid,
                onChanged: ctrl.setPreventDuplicateUid,
              ),
              SwitchListTile(
                dense: true,
                title: const Text('Vibração tátil ao gravar'),
                value: ctrl.hapticsEnabled,
                onChanged: ctrl.setHapticsEnabled,
              ),
              SwitchListTile(
                dense: true,
                title: const Text('Modo Simulação (apenas testes sem chip NFC)'),
                value: ctrl.simulationMode,
                onChanged: ctrl.setSimulationMode,
              ),
              SwitchListTile(
                dense: true,
                title: Text(
                  'Bloquear tag (Somente Leitura — irreversível)',
                  style: TextStyle(color: theme.colorScheme.error),
                ),
                value: ctrl.lockReadOnly,
                onChanged: (val) async {
                  if (!val) {
                    ctrl.setLockReadOnly(false);
                    return;
                  }
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (_) => AlertDialog(
                      title: const Text('Ativar Bloqueio Permanente?'),
                      content: const Text(
                        'Tags bloqueadas nunca mais podem ser apagadas ou regravadas. Confirmar?',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(false),
                          child: const Text('Cancelar'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.of(context).pop(true),
                          child: const Text('Ativar'),
                        ),
                      ],
                    ),
                  );
                  if (ok == true) ctrl.setLockReadOnly(true);
                },
              ),
              if (ctrl.nfcAvailability != NfcAvailability.enabled &&
                  ctrl.isNativeNfcPlatform)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'Aviso: ative o NFC nas configurações do celular para gravar tags físicas.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                ),
            ],
          ),
        ),
            ],
          ),
        ),

        // === STEP 3: ALWAYS-VISIBLE PINNED BOTTOM WRITE BAR ===
        Material(
          elevation: 6,
          color: theme.colorScheme.surface,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilledButton.icon(
                    onPressed: _startWriteNow,
                    icon: const Icon(Icons.nfc_rounded, size: 26),
                    label: Text(
                      _quantityMode == _WriteQuantityMode.single
                          ? 'ENCOSTAR TAG E GRAVAR'
                          : 'GRAVAR ${_countCtrl.text.trim()} TAGS EM SEQUÊNCIA',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                  if (!ctrl.hasRealNfcAccess) ...[
                    const SizedBox(height: 6),
                    TextButton.icon(
                      onPressed: _exportCurrentForNxpIphone,
                      icon: const Icon(Icons.phone_iphone_rounded, size: 17),
                      label: const Text(
                        'Gravar grátis no iPhone via NFC TagWriter (.csv)',
                      ),
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  String _shortLabel(NfcContentType type) => switch (type) {
        NfcContentType.url => 'Site / URL',
        NfcContentType.text => 'Texto',
        NfcContentType.whatsapp => 'WhatsApp',
        NfcContentType.wifi => 'Wi-Fi',
        NfcContentType.vcard => 'Contato',
        NfcContentType.googleReview => 'Avaliação Google',
        NfcContentType.pix => 'Pix',
        NfcContentType.pokerCard => 'Carta Poker',
        NfcContentType.pokerChip => 'Ficha Poker',
        NfcContentType.phone => 'Telefone',
        NfcContentType.location => 'Mapa / GPS',
        _ => type.name,
      };
}
