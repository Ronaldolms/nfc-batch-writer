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
              ? 'Inventário (${controller.scanHistory.length} tags) baixado!'
              : 'Inventário CSV copiado!',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final result = controller.lastInspectedTag;
    final history = controller.scanHistory;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // === BIG SIMPLE READ BUTTON ===
        FilledButton.icon(
          onPressed: controller.isReadingTag
              ? null
              : () => controller.startReadSingleTag(),
          icon: controller.isReadingTag && !controller.isAuditModeActive
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.nfc_rounded, size: 28),
          label: Text(
            controller.isReadingTag
                ? 'ENCOSTE A TAG NO CELULAR...'
                : controller.simulationMode
                    ? 'LER TAG (SIMULAR LEITURA)'
                    : 'ENCOSTAR TAG E LER',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 18),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (!controller.isAuditModeActive)
              TextButton.icon(
                onPressed: controller.isReadingTag
                    ? null
                    : () => controller.startReadSingleTag(continuous: true),
                icon: const Icon(Icons.fact_check_rounded, size: 18),
                label: const Text('Leitura Contínua (Auditoria em Lote)'),
              )
            else
              FilledButton.tonalIcon(
                onPressed: controller.stopAuditScan,
                icon: const Icon(Icons.stop_rounded, size: 18),
                label: const Text('Parar Leitura Contínua'),
              ),
          ],
        ),
        if (controller.readerError != null) ...[
          const SizedBox(height: 8),
          Text(
            controller.readerError!,
            style: TextStyle(color: theme.colorScheme.error),
            textAlign: TextAlign.center,
          ),
        ],

        // === CLEAN PRIMARY RESULT CARD ===
        if (result == null) ...[
          const SizedBox(height: 28),
          Center(
            child: Column(
              children: [
                Icon(
                  Icons.document_scanner_outlined,
                  size: 64,
                  color: theme.colorScheme.outline,
                ),
                const SizedBox(height: 10),
                Text(
                  'Toque no botão acima e encoste qualquer tag NFC',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ] else ...[
          const SizedBox(height: 12),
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

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (pokerCard != null || pokerChip != null) ...[
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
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
                            size: 26,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              pokerCard != null
                                  ? 'Carta: ${pokerCard.display} (${pokerCard.fullName})'
                                  : 'Ficha Poker: Valor ${pokerChip!.value} (${pokerChip.serial})',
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
                              pokerCard != null ? 'Enviar à Mesa' : 'Pote',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  if (qaMatch != null) ...[
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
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
                              'Conferida! Bate com item #${qaMatch.index + 1} ("${qaMatch.item.label}") da Fila.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  // Main Content Card (Easy to read at a glance!)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                'Conteúdo da Tag',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const Spacer(),
                              Chip(
                                label: Text(
                                  result.isWritable ? 'Gravável' : 'Bloqueada',
                                  style: const TextStyle(fontSize: 11),
                                ),
                                visualDensity: VisualDensity.compact,
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          if (result.records.isEmpty)
                            const Text('Tag vazia (sem conteúdo gravado).')
                          else
                            for (int i = 0; i < result.records.length; i++)
                              Container(
                                width: double.infinity,
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: theme
                                      .colorScheme.surfaceContainerHighest,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Text(
                                          result.records[i].formatLabel,
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
                                            color: theme.colorScheme.primary,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        const Spacer(),
                                        IconButton(
                                          visualDensity: VisualDensity.compact,
                                          icon: const Icon(
                                            Icons.copy_rounded,
                                            size: 16,
                                          ),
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
                                        fontSize: 15,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          const SizedBox(height: 6),
                          Text(
                            '${result.chipEstimate} • ${result.usedBytes}/${result.maxSize} B usados • UID ${result.uid}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              FilledButton.tonalIcon(
                                onPressed: () {
                                  controller.cloneInspectedTagToQueue(copies: 1);
                                  onClonedToQueue();
                                },
                                icon: const Icon(Icons.copy_rounded, size: 18),
                                label: const Text('Clonar Tag'),
                              ),
                              OutlinedButton.icon(
                                onPressed: () async {
                                  final base = controller
                                      .cloneInspectedTagToQueue(copies: 1);
                                  if (base == 0 || controller.items.isEmpty) {
                                    return;
                                  }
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
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Expandable Deep Technical Analysis (Chip, Memory, 4 UID formats, Hex Dump)
                  Card(
                    child: ExpansionTile(
                      leading: const Icon(Icons.memory_rounded),
                      title: const Text(
                        'Análise Técnica (Chip, Memória, UID & Hex Dump)',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: result.usageRatio,
                            minHeight: 8,
                          ),
                        ),
                        const SizedBox(height: 8),
                        _InfoRow(label: 'Fabricante', value: result.manufacturer),
                        _InfoRow(label: 'Chip', value: result.chipEstimate),
                        _InfoRow(
                          label: 'Memória',
                          value:
                              '${result.usedBytes}/${result.maxSize} B (${result.freeBytes} B livres)',
                        ),
                        if (result.technologies.isNotEmpty)
                          _InfoRow(
                            label: 'Tecnologias',
                            value: result.technologies.join(' • '),
                          ),
                        const Divider(height: 16),
                        _InfoRow(label: 'UID Hex (:)', value: uidFmt.colonHex),
                        _InfoRow(label: 'UID Limpo', value: uidFmt.plainHex),
                        _InfoRow(label: 'UID Reverso', value: uidFmt.reversedHex),
                        _InfoRow(label: 'UID Decimal', value: uidFmt.decimal),
                        if (result.records.isNotEmpty) ...[
                          const Divider(height: 16),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              'Hex / ASCII Dump (Registro #1):',
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: SelectableText(
                              result.records.first.hexDump,
                              style: const TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),
                        Align(
                          alignment: Alignment.centerRight,
                          child: OutlinedButton.icon(
                            onPressed: () => _copy(
                              context,
                              controller.buildTechnicalReport(result),
                              'Laudo Técnico',
                            ),
                            icon: const Icon(Icons.assignment_outlined, size: 16),
                            label: const Text('Copiar Laudo Técnico'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ],

        // Expandable Scan History / Inventory
        if (history.isNotEmpty) ...[
          const SizedBox(height: 10),
          Card(
            child: ExpansionTile(
              leading: const Icon(Icons.history_rounded),
              title: Text(
                'Histórico de Leituras (${history.length})',
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
              trailing: OutlinedButton.icon(
                onPressed: () => _exportInventory(context),
                icon: const Icon(Icons.download_rounded, size: 15),
                label: const Text('CSV'),
              ),
              childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
              children: [
                for (final scan in history.take(15))
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      scan.records.isNotEmpty
                          ? scan.records.first.content
                          : '(vazia)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      '${scan.uid} • ${scan.chipEstimate}',
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11,
                      ),
                    ),
                  ),
              ],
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
        ],
      ),
    );
  }
}
