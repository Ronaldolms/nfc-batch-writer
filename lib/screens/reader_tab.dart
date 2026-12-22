import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/nfc_chip_catalog.dart';
import '../services/file_downloader.dart';
import '../services/poker_nfc_engine.dart';
import '../state/batch_controller.dart';
import '../widgets/content_editor_sheet.dart';

class ReaderTab extends StatelessWidget {
  const ReaderTab({
    super.key,
    required this.controller,
    required this.onClonedToQueue,
    required this.onGoToPoker,
  });

  final BatchController controller;
  final VoidCallback onClonedToQueue;
  final VoidCallback onGoToPoker;

  void _copy(BuildContext context, String text, String label) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$label copiado!')),
    );
  }

  void _exportInventory(BuildContext context) {
    final csv = controller.exportScanHistoryCsv();
    final downloaded = downloadTextFile(
      filename: 'inventario_tags_nfc.csv',
      content: csv,
    );
    if (!downloaded) {
      Clipboard.setData(ClipboardData(text: csv));
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          downloaded
              ? 'Inventário de ${controller.scanHistory.length} tag(s) baixado em "inventario_tags_nfc.csv"!'
              : 'Inventário CSV copiado para a área de transferência!',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final result = controller.lastInspectedTag;
    final history = controller.scanHistory;
    final uniqueUids = history.map((e) => e.uid).toSet().length;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Scan controls card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(
                  Icons.document_scanner_rounded,
                  size: 46,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(height: 8),
                Text(
                  'Analisador Profundo & Auditoria NFC',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Identifica fabricante, chip (NTAG213/215/216), uso de memória, UID em 4 formatos, todos os registros NDEF e Hex Dump completo.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    FilledButton.icon(
                      onPressed: controller.isReadingTag
                          ? null
                          : () => controller.startReadSingleTag(),
                      icon: controller.isReadingTag &&
                              !controller.isAuditModeActive
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.nfc),
                      label: Text(
                        controller.simulationMode
                            ? 'Analisar Tag Simulada'
                            : 'Analisar 1 Tag',
                      ),
                    ),
                    if (!controller.isAuditModeActive)
                      FilledButton.tonalIcon(
                        onPressed: controller.isReadingTag
                            ? null
                            : () => controller.startReadSingleTag(
                                  continuous: true,
                                ),
                        icon: const Icon(Icons.fact_check_rounded),
                        label: const Text('Auditoria em Lote'),
                      )
                    else
                      OutlinedButton.icon(
                        onPressed: controller.stopAuditScan,
                        icon: const Icon(Icons.stop_rounded),
                        label: const Text('Parar Auditoria'),
                      ),
                  ],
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

        // Detailed analysis of last inspected tag
        if (result != null) ...[
          const SizedBox(height: 16),
          Builder(
            builder: (context) {
              final uidFmt = NfcChipCatalog.formatUid(result.uid);
              final qaMatch = controller.findMatchingQueueItem(result);
              final primaryText = result.records.isNotEmpty
                  ? result.records.first.content
                  : '';
              final pokerCard = PokerNfcEngine.parseCardPayload(
                primaryText,
                uid: result.uid,
              );
              final pokerChip = PokerNfcEngine.parseChipPayload(
                primaryText,
                uid: result.uid,
              );
              final pctLabel =
                  '${(result.usageRatio * 100).toStringAsFixed(0)}%';
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (pokerCard != null || pokerChip != null) ...[
                        Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0B4F3A),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.casino_rounded,
                                color: Colors.amberAccent,
                                size: 28,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  pokerCard != null
                                      ? 'Carta de Poker detectada: ${pokerCard.display} (${pokerCard.fullName}) • Baralho ${pokerCard.deckId}'
                                      : 'Ficha de Poker detectada: Valor ${pokerChip!.value} • Clube ${pokerChip.clubId} (${pokerChip.serial})',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              FilledButton(
                                onPressed: () {
                                  if (pokerCard != null) {
                                    controller.applyPokerCard(pokerCard);
                                  } else if (pokerChip != null) {
                                    controller.applyPokerChip(pokerChip);
                                  }
                                  onGoToPoker();
                                },
                                child: Text(
                                  pokerCard != null
                                      ? 'Enviar à Mesa'
                                      : 'Somar ao Pote',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (qaMatch != null) ...[
                        Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.green.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: Colors.green.withValues(alpha: 0.5),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.verified_rounded,
                                color: Colors.green,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Auditoria QA OK: corresponde ao item #${qaMatch.index + 1} ("${qaMatch.item.label}") da sua Fila!',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      Row(
                        children: [
                          Text(
                            'Diagnóstico Completo da Tag',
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
                      const SizedBox(height: 10),

                      // Memory usage gauge
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Memória usada: ${result.usedBytes} / ${result.maxSize} bytes ($pctLabel)',
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '${result.freeBytes} B livres',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: Colors.green,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: result.usageRatio,
                          minHeight: 10,
                        ),
                      ),
                      const SizedBox(height: 12),

                      _InfoRow(
                        label: 'Chip Estimado',
                        value: result.chipEstimate,
                      ),
                      _InfoRow(
                        label: 'Fabricante',
                        value: result.manufacturer,
                      ),
                      _InfoRow(
                        label: 'Status',
                        value: result.isWritable
                            ? 'Gravável (Desbloqueada)'
                            : 'Somente Leitura (Bloqueada)',
                      ),
                      if (result.technologies.isNotEmpty)
                        _InfoRow(
                          label: 'Tecnologias',
                          value: result.technologies.join(' • '),
                        ),

                      const Divider(height: 22),
                      Text(
                        'UID / Número de Série (${uidFmt.byteLength} bytes)',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 6),
                      _CopyableInfoRow(
                        label: 'Hex (:)',
                        value: uidFmt.colonHex,
                        onCopy: () => _copy(context, uidFmt.colonHex, 'UID Hex'),
                      ),
                      _CopyableInfoRow(
                        label: 'Hex Limpo',
                        value: uidFmt.plainHex,
                        onCopy: () =>
                            _copy(context, uidFmt.plainHex, 'UID Limpo'),
                      ),
                      _CopyableInfoRow(
                        label: 'Reverso (LE)',
                        value: uidFmt.reversedHex,
                        onCopy: () => _copy(
                          context,
                          uidFmt.reversedHex,
                          'UID Little-Endian',
                        ),
                      ),
                      _CopyableInfoRow(
                        label: 'Decimal',
                        value: uidFmt.decimal,
                        onCopy: () =>
                            _copy(context, uidFmt.decimal, 'UID Decimal'),
                      ),

                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          FilledButton.tonalIcon(
                            onPressed: () {
                              controller.cloneInspectedTagToQueue(copies: 1);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: const Text(
                                    'Tag clonada para a Fila!',
                                  ),
                                  action: SnackBarAction(
                                    label: 'Ver Fila',
                                    onPressed: onClonedToQueue,
                                  ),
                                ),
                              );
                            },
                            icon: const Icon(Icons.copy_rounded, size: 18),
                            label: const Text('Clonar 1× p/ Fila'),
                          ),
                          FilledButton.tonalIcon(
                            onPressed: () {
                              controller.cloneInspectedTagToQueue(copies: 10);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: const Text(
                                    '10 cópias adicionadas à Fila!',
                                  ),
                                  action: SnackBarAction(
                                    label: 'Ver Fila',
                                    onPressed: onClonedToQueue,
                                  ),
                                ),
                              );
                            },
                            icon: const Icon(Icons.copy_all_rounded, size: 18),
                            label: const Text('Clonar 10× p/ Fila'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () async {
                              final base = controller.cloneInspectedTagToQueue(
                                copies: 1,
                              );
                              if (base == 0 || controller.items.isEmpty) return;
                              final added = controller.items.last;
                              final edited = await showModalBottomSheet(
                                context: context,
                                isScrollControlled: true,
                                useSafeArea: true,
                                builder: (_) => ContentEditorSheet(
                                  contentType: added.type,
                                  existingItem: added,
                                ),
                              );
                              if (edited != null &&
                                  edited is List &&
                                  edited.isNotEmpty) {
                                controller.updateItem(edited.first);
                                onClonedToQueue();
                              }
                            },
                            icon: const Icon(Icons.edit_rounded, size: 18),
                            label: const Text('Editar & Regravar'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => _copy(
                              context,
                              controller.buildTechnicalReport(result),
                              'Relatório Técnico Completo',
                            ),
                            icon: const Icon(
                              Icons.assignment_outlined,
                              size: 18,
                            ),
                            label: const Text('Copiar Laudo Técnico'),
                          ),
                        ],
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
                        const Text(
                          'Tag vazia (nenhum registro NDEF encontrado).',
                        )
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
                                    Expanded(
                                      child: Text(
                                        '#${i + 1} ${result.records[i].formatLabel} (${result.records[i].typeLabel})',
                                        style: theme.textTheme.labelMedium
                                            ?.copyWith(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      '${result.records[i].byteLength} B',
                                      style: theme.textTheme.labelSmall,
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.copy, size: 16),
                                      tooltip: 'Copiar conteúdo',
                                      onPressed: () => _copy(
                                        context,
                                        result.records[i].content,
                                        'Conteúdo',
                                      ),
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
                                ExpansionTile(
                                  tilePadding: EdgeInsets.zero,
                                  dense: true,
                                  title: Text(
                                    'Inspetor Hex / ASCII Dump (TNF: ${result.records[i].tnfName})',
                                    style: theme.textTheme.labelSmall,
                                  ),
                                  children: [
                                    Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: theme.colorScheme.surface,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: SelectableText(
                                        result.records[i].hexDump,
                                        style: const TextStyle(
                                          fontFamily: 'monospace',
                                          fontSize: 11,
                                        ),
                                      ),
                                    ),
                                  ],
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
        ],

        // Inventory / Audit history
        if (history.isNotEmpty) ...[
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Inventário / Histórico (${history.length} leituras • $uniqueUids UIDs únicos)',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _exportInventory(context),
                        icon: const Icon(Icons.download_rounded, size: 16),
                        label: const Text('CSV'),
                      ),
                      IconButton(
                        tooltip: 'Limpar histórico',
                        onPressed: controller.clearScanHistory,
                        icon: const Icon(Icons.delete_outline, size: 20),
                      ),
                    ],
                  ),
                  const Divider(),
                  for (final scan in history.take(20))
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        scan.isWritable
                            ? Icons.nfc_rounded
                            : Icons.lock_rounded,
                        size: 18,
                      ),
                      title: Text(
                        '${scan.uid} • ${scan.chipEstimate}',
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        scan.records.isNotEmpty
                            ? scan.records.first.content
                            : '(vazia)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: Text(
                        '${scan.usedBytes}/${scan.maxSize}B',
                        style: theme.textTheme.labelSmall,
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
            width: 112,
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

class _CopyableInfoRow extends StatelessWidget {
  const _CopyableInfoRow({
    required this.label,
    required this.value,
    required this.onCopy,
  });

  final String label;
  final String value;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          SizedBox(
            width: 96,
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
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.copy_rounded, size: 15),
            onPressed: onCopy,
          ),
        ],
      ),
    );
  }
}
