import 'package:flutter/material.dart';

import '../models/nfc_batch_item.dart';
import '../models/nfc_content_type.dart';
import '../services/csv_batch_service.dart';
import '../services/ndef_encoder.dart';

enum _CreationMode { single, sequence, repeat }

class ContentEditorSheet extends StatefulWidget {
  const ContentEditorSheet({
    super.key,
    required this.contentType,
    this.existingItem,
  });

  final NfcContentType contentType;
  final NfcBatchItem? existingItem;

  @override
  State<ContentEditorSheet> createState() => _ContentEditorSheetState();
}

class _ContentEditorSheetState extends State<ContentEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _labelController;
  final Map<String, TextEditingController> _fieldControllers = {};
  final Map<String, String> _dropdownValues = {};

  _CreationMode _mode = _CreationMode.single;
  final TextEditingController _countController = TextEditingController(text: '10');
  final TextEditingController _startController = TextEditingController(text: '1');
  final TextEditingController _stepController = TextEditingController(text: '1');

  bool get _isEditing => widget.existingItem != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingItem;
    _labelController = TextEditingController(
      text: existing?.label ?? widget.contentType.name,
    );

    for (final spec in widget.contentType.fields) {
      final initial = existing?.fields[spec.key] ?? spec.defaultValue;
      if (spec.options != null) {
        _dropdownValues[spec.key] =
            spec.options!.contains(initial) ? initial : spec.options!.first;
      } else {
        final ctrl = TextEditingController(text: initial);
        ctrl.addListener(_onFormChanged);
        _fieldControllers[spec.key] = ctrl;
      }
    }
    _labelController.addListener(_onFormChanged);
    _countController.addListener(_onFormChanged);
    _startController.addListener(_onFormChanged);
    _stepController.addListener(_onFormChanged);
  }

  void _onFormChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _labelController.dispose();
    _countController.dispose();
    _startController.dispose();
    _stepController.dispose();
    for (final c in _fieldControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Map<String, String> _collectFields() {
    final map = <String, String>{};
    for (final spec in widget.contentType.fields) {
      if (spec.options != null) {
        map[spec.key] = _dropdownValues[spec.key] ?? spec.defaultValue;
      } else {
        map[spec.key] = _fieldControllers[spec.key]?.text ?? '';
      }
    }
    return map;
  }

  ({String preview, int bytes, String chip, String? error}) _computePreview() {
    final start = int.tryParse(_startController.text.trim()) ?? 1;
    final rawFields = _collectFields();
    final sampleFields = _mode == _CreationMode.sequence
        ? rawFields.map(
            (k, v) => MapEntry(
              k,
              CsvBatchService.applyCounterTemplate(v, number: start, index: 0),
            ),
          )
        : rawFields;

    try {
      final msg = NdefEncoder.encodeFields(widget.contentType, sampleFields);
      final bytes = msg.byteLength;
      return (
        preview: NdefEncoder.previewText(widget.contentType, sampleFields),
        bytes: bytes,
        chip: NdefEncoder.recommendedTagChip(bytes),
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

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final fields = _collectFields();

    // Validate encoding of first item before adding
    final start = int.tryParse(_startController.text.trim()) ?? 1;
    final testFields = _mode == _CreationMode.sequence
        ? fields.map(
            (k, v) => MapEntry(
              k,
              CsvBatchService.applyCounterTemplate(v, number: start, index: 0),
            ),
          )
        : fields;

    try {
      NdefEncoder.encodeFields(widget.contentType, testFields);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro no formato: $e')),
      );
      return;
    }

    if (_isEditing) {
      final updated = widget.existingItem!.copyWith(
        label: _labelController.text.trim().isEmpty
            ? widget.contentType.name
            : _labelController.text.trim(),
        fields: fields,
        status: BatchItemStatus.pending,
        clearError: true,
      );
      Navigator.of(context).pop(<NfcBatchItem>[updated]);
      return;
    }

    final count = _mode == _CreationMode.single
        ? 1
        : (int.tryParse(_countController.text.trim()) ?? 1).clamp(1, 500);
    final step = _mode == _CreationMode.sequence
        ? (int.tryParse(_stepController.text.trim()) ?? 1)
        : 0;

    final generated = CsvBatchService.generateSequence(
      type: widget.contentType,
      labelTemplate: _labelController.text.trim(),
      fieldTemplates: fields,
      count: count,
      startNumber: _mode == _CreationMode.sequence ? start : 1,
      step: _mode == _CreationMode.sequence ? step : 1,
    );

    // For repeat mode, keep exact fields without counter substitution
    final finalItems = _mode == _CreationMode.repeat
        ? List.generate(
            count,
            (i) => NfcBatchItem(
              id: '${DateTime.now().microsecondsSinceEpoch}_rep_$i',
              type: widget.contentType,
              label: count > 1
                  ? '${_labelController.text.trim()} #${i + 1}'
                  : _labelController.text.trim(),
              fields: Map<String, String>.from(fields),
            ),
          )
        : generated;

    Navigator.of(context).pop(finalItems);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final preview = _computePreview();
    final type = widget.contentType;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 16,
          bottom: MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: theme.colorScheme.primaryContainer,
                      child: Icon(
                        type.icon,
                        color: theme.colorScheme.onPrimaryContainer,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _isEditing ? 'Editar ${type.name}' : type.name,
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '${type.ndefFormat} • ${type.compatibility}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (!_isEditing) ...[
                  SegmentedButton<_CreationMode>(
                    segments: const [
                      ButtonSegment(
                        value: _CreationMode.single,
                        label: Text('1 Tag'),
                        icon: Icon(Icons.nfc),
                      ),
                      ButtonSegment(
                        value: _CreationMode.sequence,
                        label: Text('Sequência {n}'),
                        icon: Icon(Icons.format_list_numbered),
                      ),
                      ButtonSegment(
                        value: _CreationMode.repeat,
                        label: Text('Repetir N×'),
                        icon: Icon(Icons.copy_all),
                      ),
                    ],
                    selected: {_mode},
                    onSelectionChanged: (sel) {
                      setState(() => _mode = sel.first);
                    },
                  ),
                  const SizedBox(height: 12),
                ],
                if (!_isEditing && _mode != _CreationMode.single) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.secondaryContainer
                          .withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _countController,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'Quantidade',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                                validator: (v) {
                                  final n = int.tryParse(v ?? '');
                                  if (n == null || n < 1 || n > 500) {
                                    return '1 a 500';
                                  }
                                  return null;
                                },
                              ),
                            ),
                            if (_mode == _CreationMode.sequence) ...[
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextFormField(
                                  controller: _startController,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                    labelText: 'Início',
                                    border: OutlineInputBorder(),
                                    isDense: true,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextFormField(
                                  controller: _stepController,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                    labelText: 'Passo',
                                    border: OutlineInputBorder(),
                                    isDense: true,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (_mode == _CreationMode.sequence) ...[
                          const SizedBox(height: 8),
                          Text(
                            'Dica: use {n} para 1, 2, 3... ou {n:3} para 001, 002, 003... em qualquer campo.',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                TextFormField(
                  controller: _labelController,
                  decoration: InputDecoration(
                    labelText: _mode == _CreationMode.sequence
                        ? 'Nome na fila (ex.: Mesa {n:2})'
                        : 'Nome identificador na fila',
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                for (final spec in type.fields) ...[
                  if (spec.options != null)
                    DropdownButtonFormField<String>(
                      initialValue: _dropdownValues[spec.key],
                      decoration: InputDecoration(
                        labelText: spec.label,
                        border: const OutlineInputBorder(),
                      ),
                      items: spec.options!
                          .map(
                            (opt) => DropdownMenuItem(
                              value: opt,
                              child: Text(opt),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setState(() => _dropdownValues[spec.key] = value);
                        }
                      },
                    )
                  else
                    TextFormField(
                      controller: _fieldControllers[spec.key],
                      keyboardType: spec.keyboardType,
                      maxLines: spec.multiline ? 3 : 1,
                      decoration: InputDecoration(
                        labelText: spec.label,
                        hintText: spec.hint,
                        border: const OutlineInputBorder(),
                      ),
                      validator: (v) {
                        if (spec.required && (v == null || v.trim().isEmpty)) {
                          return 'Campo obrigatório';
                        }
                        return null;
                      },
                    ),
                  const SizedBox(height: 12),
                ],
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.memory_rounded,
                            size: 18,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Prévia NDEF (${preview.bytes} bytes • ${preview.chip})',
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      if (preview.error != null)
                        Text(
                          preview.error!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.error,
                          ),
                        )
                      else
                        Text(
                          preview.preview.isEmpty
                              ? 'Preencha os campos acima para visualizar o conteúdo.'
                              : preview.preview,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontFamily: 'monospace',
                          ),
                          maxLines: 4,
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _submit,
                  icon: Icon(_isEditing ? Icons.save_rounded : Icons.add_task),
                  label: Text(
                    _isEditing
                        ? 'Salvar alterações'
                        : _mode == _CreationMode.single
                            ? 'Adicionar à Fila'
                            : 'Gerar ${_countController.text.trim()} tags na Fila',
                  ),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
