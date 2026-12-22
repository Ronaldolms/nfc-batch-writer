import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/nfc_chip_catalog.dart';
import '../models/nfc_content_type.dart';
import '../services/csv_batch_service.dart';
import '../services/file_downloader.dart';
import '../services/ndef_encoder.dart';
import '../services/nfc_writer_service.dart';
import '../state/batch_controller.dart';

class ToolsTab extends StatefulWidget {
  const ToolsTab({
    super.key,
    required this.controller,
    required this.onGoToReader,
    required this.onGoToQueue,
  });

  final BatchController controller;
  final VoidCallback onGoToReader;
  final VoidCallback onGoToQueue;

  @override
  State<ToolsTab> createState() => _ToolsTabState();
}

class _ToolsTabState extends State<ToolsTab> {
  // Industrial 1M-tag CSV Factory state
  NfcContentType _factoryType = NfcContentType.antiCounterfeit;
  final TextEditingController _totalProdCtrl =
      TextEditingController(text: '1000000');
  final TextEditingController _chunkSizeCtrl =
      TextEditingController(text: '10000');
  final TextEditingController _startNumCtrl = TextEditingController(text: '1');
  final TextEditingController _labelTplCtrl =
      TextEditingController(text: 'Tag #{n:7}');
  final Map<String, TextEditingController> _factoryFieldCtrls = {};
  bool _factoryNxpFormat = true;
  String _factoryDelimiter = ',';

  // Chip calculator state
  final TextEditingController _calcSampleCtrl = TextEditingController(
    text: 'https://verify.minhamarca.com/check?lote=L01&sn=0000001&t=K8M4P9X2',
  );

  @override
  void initState() {
    super.initState();
    _initFactoryFields(_factoryType);
  }

  void _initFactoryFields(NfcContentType type) {
    for (final c in _factoryFieldCtrls.values) {
      c.dispose();
    }
    _factoryFieldCtrls.clear();
    for (final spec in type.fields) {
      final initial = spec.defaultValue.isNotEmpty
          ? spec.defaultValue
          : (spec.hint.isNotEmpty ? spec.hint : '');
      _factoryFieldCtrls[spec.key] = TextEditingController(text: initial);
    }
  }

  @override
  void dispose() {
    _totalProdCtrl.dispose();
    _chunkSizeCtrl.dispose();
    _startNumCtrl.dispose();
    _labelTplCtrl.dispose();
    _calcSampleCtrl.dispose();
    for (final c in _factoryFieldCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _generateAndDownloadChunk() {
    final start = int.tryParse(_startNumCtrl.text.trim()) ?? 1;
    final chunkSize =
        (int.tryParse(_chunkSizeCtrl.text.trim()) ?? 10000).clamp(1, 100000);
    final total =
        (int.tryParse(_totalProdCtrl.text.trim()) ?? 1000000).clamp(1, 10000000);
    final remaining = (total - start + 1).clamp(1, chunkSize);
    final end = start + remaining - 1;

    final fieldTemplates = <String, String>{
      for (final spec in _factoryType.fields)
        spec.key: _factoryFieldCtrls[spec.key]?.text ?? spec.defaultValue,
    };

    final csv = CsvBatchService.generateIndustrialCsvChunk(
      type: _factoryType,
      labelTemplate: _labelTplCtrl.text.trim(),
      fieldTemplates: fieldTemplates,
      startNumber: start,
      count: remaining,
      nxpTagWriterFormat: _factoryNxpFormat,
      delimiter: _factoryDelimiter,
    );

    final prefix = _factoryNxpFormat ? 'nxp_lote' : 'nfc_industrial';
    final filename = '${prefix}_${start}_a_$end.csv';

    final downloaded = downloadTextFile(filename: filename, content: csv);
    if (!downloaded) {
      Clipboard.setData(ClipboardData(text: csv));
    }

    // Auto-advance start number to the next chunk for seamless 1M production!
    if (end < total) {
      setState(() {
        _startNumCtrl.text = '${end + 1}';
      });
    }

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          downloaded
              ? 'Lote $start a $end ($remaining tags) baixado em "$filename"! Próximo bloco já posicionado.'
              : 'Lote $start a $end ($remaining tags) copiado para a área de transferência!',
        ),
      ),
    );
  }

  Future<void> _confirmAndRunUtility(NfcUtilityMode mode) async {
    if (mode == NfcUtilityMode.clone &&
        widget.controller.lastInspectedTag == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Leia primeiro uma tag modelo na aba "Analisar" antes de clonar.',
          ),
          action: SnackBarAction(
            label: 'Ir para Analisar',
            onPressed: widget.onGoToReader,
          ),
        ),
      );
      return;
    }

    if (mode == NfcUtilityMode.lockReadOnly) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('Bloquear Tags Permanentemente?'),
          content: const Text(
            'ATENÇÃO: Bloquear uma tag como Somente-Leitura é IRREVERSÍVEL. '
            'As tags encostadas nunca mais poderão ser apagadas ou regravadas. Continuar?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Sim, iniciar bloqueio'),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }

    await widget.controller.startUtilityOperation(mode);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ctrl = widget.controller;
    final sampleMsg = NdefEncoder.encodeFields(
      _calcSampleCtrl.text.trim().contains('://')
          ? NfcContentType.url
          : NfcContentType.text,
      _calcSampleCtrl.text.trim().contains('://')
          ? {'url': _calcSampleCtrl.text.trim()}
          : {'text': _calcSampleCtrl.text.trim(), 'lang': 'pt'},
    );
    final sampleBytes = sampleMsg.byteLength;

    final start = int.tryParse(_startNumCtrl.text.trim()) ?? 1;
    final chunkSize =
        (int.tryParse(_chunkSizeCtrl.text.trim()) ?? 10000).clamp(1, 100000);
    final total =
        (int.tryParse(_totalProdCtrl.text.trim()) ?? 1000000).clamp(1, 10000000);
    final totalChunks = (total / chunkSize).ceil();
    final currentChunk = ((start - 1) ~/ chunkSize) + 1;
    final fieldTemplates = <String, String>{
      for (final spec in _factoryType.fields)
        spec.key: _factoryFieldCtrls[spec.key]?.text ?? spec.defaultValue,
    };
    final samplePreviewCsv = CsvBatchService.generateIndustrialCsvChunk(
      type: _factoryType,
      labelTemplate: _labelTplCtrl.text.trim(),
      fieldTemplates: fieldTemplates,
      startNumber: start,
      count: 3,
      nxpTagWriterFormat: _factoryNxpFormat,
      delimiter: _factoryDelimiter,
    ).trim();
    int factoryFirstBytes = 0;
    try {
      final firstResolved = fieldTemplates.map(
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
      );
      factoryFirstBytes =
          NdefEncoder.encodeFields(_factoryType, firstResolved).byteLength;
    } catch (_) {}
    final estHoursOnePhone = (total / (20 * 60)).toStringAsFixed(1);
    final estHoursFivePhones = (total / (20 * 60 * 5)).toStringAsFixed(1);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // === 1. INDUSTRIAL 1,000,000 TAG FACTORY ===
        Card(
          elevation: 2,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: theme.colorScheme.primaryContainer,
                      child: Icon(
                        Icons.factory_rounded,
                        color: theme.colorScheme.onPrimaryContainer,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Fábrica Industrial de Lotes (até 1.000.000+ tags)',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            'Gera arquivos CSV em blocos (ex.: 10.000 tags/arquivo) com {n:7}, {rand8}, {uuid}, {hex8} prontos para NXP TagWriter (iPhone) ou gravação industrial.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<NfcContentType>(
                  initialValue: _factoryType,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Tipo de Aplicação NFC (32 disponíveis)',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: NfcContentType.values
                      .map(
                        (t) => DropdownMenuItem(
                          value: t,
                          child: Text(
                            '${t.name} (${t.category.label})',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setState(() {
                        _factoryType = val;
                        _initFactoryFields(val);
                      });
                    }
                  },
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _totalProdCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Meta Total (ex.: 1000000)',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _chunkSizeCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Tags por arquivo',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _startNumCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Iniciar no Nº',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                for (final spec in _factoryType.fields) ...[
                  TextField(
                    controller: _factoryFieldCtrls[spec.key],
                    decoration: InputDecoration(
                      labelText: spec.label,
                      hintText: spec.hint,
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 8),
                ],
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment(
                          value: true,
                          label: Text('NXP TagWriter (iPhone)'),
                          icon: Icon(Icons.phone_iphone, size: 16),
                        ),
                        ButtonSegment(
                          value: false,
                          label: Text('CSV Completo (Fábrica)'),
                          icon: Icon(Icons.table_chart, size: 16),
                        ),
                      ],
                      selected: {_factoryNxpFormat},
                      onSelectionChanged: (s) =>
                          setState(() => _factoryNxpFormat = s.first),
                    ),
                    ChoiceChip(
                      label: const Text('Vírgula (,)'),
                      selected: _factoryDelimiter == ',',
                      onSelected: (_) =>
                          setState(() => _factoryDelimiter = ','),
                    ),
                    ChoiceChip(
                      label: const Text('Ponto e vírgula (;)'),
                      selected: _factoryDelimiter == ';',
                      onSelected: (_) =>
                          setState(() => _factoryDelimiter = ';'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Bloco $currentChunk de $totalChunks • Tags #$start até #${(start + chunkSize - 1).clamp(start, total)} '
                        '• $factoryFirstBytes B (${NdefEncoder.recommendedTagChip(factoryFirstBytes)})',
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Estimativa para $total tags (~20 tags/min): ~${estHoursOnePhone}h (1 aparelho) ou ~${estHoursFivePhones}h (5 aparelhos em paralelo).',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const Divider(height: 12),
                      Text(
                        'Prévia ao vivo (3 primeiras linhas do CSV):',
                        style: theme.textTheme.labelSmall,
                      ),
                      const SizedBox(height: 4),
                      SelectableText(
                        samplePreviewCsv,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _generateAndDownloadChunk,
                  icon: const Icon(Icons.download_for_offline_rounded),
                  label: Text(
                    'Gerar & Baixar Bloco #$currentChunk (${(start + chunkSize - 1).clamp(start, total) - start + 1} tags .csv)',
                  ),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        // === 2. BATCH HARDWARE OPERATIONS (CLONE / ERASE / LOCK) ===
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Operações Rápidas em Lote (Tag por Tag)',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Clone 1 tag para centenas, apague tags usadas ou trave lotes inteiros como somente-leitura.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                if (ctrl.activeUtilityMode != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'ATIVO: ${ctrl.activeUtilityMode!.label}',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(ctrl.utilityStatus),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            if (ctrl.simulationMode)
                              FilledButton.icon(
                                onPressed: ctrl.simulateUtilityTagTap,
                                icon: const Icon(Icons.touch_app_rounded),
                                label: const Text('Simular Encostar Tag'),
                              ),
                            OutlinedButton.icon(
                              onPressed: ctrl.stopUtilityOperation,
                              icon: const Icon(Icons.stop_rounded),
                              label: const Text('Parar Operação'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ] else ...[
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      FilledButton.tonalIcon(
                        onPressed: () =>
                            _confirmAndRunUtility(NfcUtilityMode.clone),
                        icon: const Icon(Icons.copy_all_rounded),
                        label: const Text('Clonar Tag (1 → N)'),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: () =>
                            _confirmAndRunUtility(NfcUtilityMode.erase),
                        icon: const Icon(Icons.cleaning_services_rounded),
                        label: const Text('Apagar / Zerar Lote'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () =>
                            _confirmAndRunUtility(NfcUtilityMode.lockReadOnly),
                        icon: Icon(
                          Icons.lock_outline_rounded,
                          color: theme.colorScheme.error,
                        ),
                        label: Text(
                          'Travar Somente-Leitura',
                          style: TextStyle(color: theme.colorScheme.error),
                        ),
                      ),
                    ],
                  ),
                  if (ctrl.lastInspectedTag != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      'Tag modelo carregada para clonagem: UID ${ctrl.lastInspectedTag!.uid} '
                      '(${ctrl.lastInspectedTag!.records.length} registro(s), ${ctrl.lastInspectedTag!.usedBytes} B)',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        // === 3. NFC CHIP CALCULATOR & COMPARATOR ===
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Calculadora & Comparador de Chips NFC',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Cole um exemplo do seu conteúdo para descobrir na hora o tamanho exato em bytes NDEF e quais chips comprar para seu lote:',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _calcSampleCtrl,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: 'Conteúdo de teste (URL ou texto)',
                    border: const OutlineInputBorder(),
                    suffixIcon: Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: Center(
                        widthFactor: 1,
                        child: Chip(
                          label: Text(
                            '$sampleBytes B',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 8),
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  dense: true,
                  title: Text(
                    'Ver Hex / ASCII Dump NDEF ao vivo ($sampleBytes B)',
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: SelectableText(
                        NdefEncoder.formatHexDump(
                          sampleMsg.records.first.payload,
                        ),
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                for (final chip in NfcChipCatalog.chips) ...[
                  Builder(
                    builder: (context) {
                      final fits = sampleBytes <= chip.usableBytes;
                      final pct =
                          (sampleBytes / chip.usableBytes).clamp(0.0, 1.0);
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: fits
                                ? Colors.green.withValues(alpha: 0.5)
                                : theme.colorScheme.error.withValues(
                                    alpha: 0.4,
                                  ),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  fits ? Icons.check_circle : Icons.cancel,
                                  size: 18,
                                  color: fits
                                      ? Colors.green
                                      : theme.colorScheme.error,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    '${chip.name} — ${chip.usableBytes} B úteis',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                if (chip.iosCompatible)
                                  const Padding(
                                    padding: EdgeInsets.only(left: 4),
                                    child: Chip(
                                      label: Text(
                                        'iOS ✓',
                                        style: TextStyle(fontSize: 11),
                                      ),
                                      visualDensity: VisualDensity.compact,
                                    ),
                                  )
                                else
                                  Padding(
                                    padding: const EdgeInsets.only(left: 4),
                                    child: Chip(
                                      label: Text(
                                        'Só Android',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: theme.colorScheme.error,
                                        ),
                                      ),
                                      visualDensity: VisualDensity.compact,
                                    ),
                                  ),
                                if (chip.hasAesCrypto)
                                  const Padding(
                                    padding: EdgeInsets.only(left: 4),
                                    child: Chip(
                                      label: Text(
                                        'AES-128',
                                        style: TextStyle(fontSize: 11),
                                      ),
                                      visualDensity: VisualDensity.compact,
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${chip.standard} • ${chip.bestFor}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 6),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: pct,
                                minHeight: 6,
                                color: fits
                                    ? Colors.green
                                    : theme.colorScheme.error,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
