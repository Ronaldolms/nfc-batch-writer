import 'package:flutter/material.dart';
import 'package:nfc_manager/nfc_manager.dart';

import '../models/nfc_batch_item.dart';
import '../models/nfc_content_type.dart';
import '../services/ndef_encoder.dart';
import '../state/batch_controller.dart';
import '../widgets/nxp_export_dialog.dart';

class WriterTab extends StatefulWidget {
  const WriterTab({
    super.key,
    required this.controller,
    required this.onGoToQueue,
  });

  final BatchController controller;
  final VoidCallback onGoToQueue;

  @override
  State<WriterTab> createState() => _WriterTabState();
}

class _WriterTabState extends State<WriterTab> {
  final TextEditingController _quickInputCtrl = TextEditingController();
  String _quickKind = 'url';

  @override
  void dispose() {
    _quickInputCtrl.dispose();
    super.dispose();
  }

  Future<void> _runQuickWrite() async {
    final val = _quickInputCtrl.text.trim();
    if (val.isEmpty) return;
    final now = DateTime.now().microsecondsSinceEpoch;
    final NfcBatchItem item;
    if (_quickKind == 'url') {
      item = NfcBatchItem(
        id: '${now}_quick',
        type: NfcContentType.url,
        label: 'Rápida: $val',
        fields: {'url': val},
      );
    } else if (_quickKind == 'whatsapp') {
      item = NfcBatchItem(
        id: '${now}_quick',
        type: NfcContentType.whatsapp,
        label: 'WhatsApp: $val',
        fields: {'phone': val, 'message': ''},
      );
    } else {
      item = NfcBatchItem(
        id: '${now}_quick',
        type: NfcContentType.text,
        label: 'Texto: $val',
        fields: {'text': val, 'lang': 'pt'},
      );
    }
    _quickInputCtrl.clear();
    await widget.controller.quickWriteSingleItem(item);
  }

  String _formatDuration(Duration d) {
    final m = d.inMinutes;
    final s = d.inSeconds % 60;
    if (m >= 60) {
      final h = m ~/ 60;
      return '${h}h ${m % 60}m';
    }
    if (m > 0) return '${m}m ${s}s';
    return '${s}s';
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final theme = Theme.of(context);
    final current = controller.currentItem;
    final next = controller.nextPendingAfterCurrent;
    final currentIdx = controller.currentIndex;

    int currentBytes = 0;
    String currentPreview = '';
    if (current != null) {
      try {
        currentBytes = NdefEncoder.encodeItem(current).byteLength;
        currentPreview = NdefEncoder.previewText(current.type, current.fields);
      } catch (e) {
        currentPreview = 'Erro no conteúdo: $e';
      }
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Quick 1-Tag Instant Writer
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.flash_on_rounded,
                      color: theme.colorScheme.primary,
                      size: 20,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Escrita Rápida (1 Tag Instantânea)',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    DropdownButton<String>(
                      value: _quickKind,
                      isDense: true,
                      items: const [
                        DropdownMenuItem(value: 'url', child: Text('URL')),
                        DropdownMenuItem(value: 'text', child: Text('Texto')),
                        DropdownMenuItem(
                          value: 'whatsapp',
                          child: Text('WhatsApp'),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _quickKind = v);
                      },
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _quickInputCtrl,
                        decoration: InputDecoration(
                          hintText: _quickKind == 'url'
                              ? 'https://meusite.com'
                              : _quickKind == 'whatsapp'
                                  ? '5511999999999'
                                  : 'Digite o texto ou PKR:DECK01:AS...',
                          border: const OutlineInputBorder(),
                          isDense: true,
                        ),
                        onSubmitted: (_) => _runQuickWrite(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: _runQuickWrite,
                      child: const Text('Gravar'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Free iPhone NXP TagWriter shortcut banner on Web
        if (!controller.isNativeNfcPlatform && controller.items.isNotEmpty) ...[
          Card(
            color: theme.colorScheme.secondaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.phone_iphone_rounded, size: 26),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Gravar grátis no iPhone (sem pagar Apple/NFC Tools)',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Baixe o CSV já formatado e importe no app gratuito "NFC TagWriter by NXP" (Write from CSV).',
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (_) => NxpExportDialog(items: controller.items),
                    ),
                    icon: const Icon(Icons.download_rounded),
                    label: Text(
                      'Exportar ${controller.totalCount} tag(s) para NXP TagWriter (iPhone)',
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],

        // Hardware & Mode banner
        Card(
          color: controller.simulationMode
              ? theme.colorScheme.tertiaryContainer
              : controller.nfcAvailability == NfcAvailability.enabled
                  ? theme.colorScheme.primaryContainer
                  : theme.colorScheme.errorContainer,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Icon(
                  controller.simulationMode
                      ? Icons.science_rounded
                      : controller.nfcAvailability == NfcAvailability.enabled
                          ? Icons.nfc_rounded
                          : Icons.portable_wifi_off_rounded,
                  size: 28,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        controller.simulationMode
                            ? 'Modo Simulação Ativo'
                            : controller.nfcAvailability ==
                                    NfcAvailability.enabled
                                ? 'Chip NFC Pronto (iOS/Android)'
                                : 'NFC indisponível ou desativado',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        controller.statusBanner,
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Progress + Telemetry card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Progresso do Lote',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      '${controller.writtenCount} / ${controller.totalCount} gravadas',
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: controller.progress,
                    minHeight: 12,
                  ),
                ),
                if (controller.tagsPerMinute > 0) ...[
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Velocidade: ${controller.tagsPerMinute.toStringAsFixed(1)} tags/min',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      if (controller.estimatedRemaining != null)
                        Text(
                          'ETA restante: ${_formatDuration(controller.estimatedRemaining!)}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Active / Current tag card
        if (current != null)
          Card(
            elevation: controller.isSessionActive ? 4 : 1,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(
                color: controller.isSessionActive
                    ? theme.colorScheme.primary
                    : theme.colorScheme.outlineVariant,
                width: controller.isSessionActive ? 2 : 1,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Chip(
                        avatar: Icon(current.type.icon, size: 16),
                        label: Text(
                          'TAG ATUAL #${currentIdx + 1} de ${controller.totalCount}',
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '$currentBytes B • ${NdefEncoder.recommendedTagChip(currentBytes)}',
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    current.label,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${current.type.name} (${current.type.ndefFormat})'
                    '${current.extraRecords.isNotEmpty ? ' • ${current.totalRecordCount} registros' : ''}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: SelectableText(
                      currentPreview,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 13,
                      ),
                    ),
                  ),
                  if (next != null) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const Icon(Icons.arrow_forward, size: 16),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Próxima na fila: ${next.label} (${next.summary})',
                            style: theme.textTheme.bodySmall,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          )
        else
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  Icon(
                    controller.totalCount > 0
                        ? Icons.celebration_rounded
                        : Icons.inbox_rounded,
                    size: 54,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    controller.totalCount > 0
                        ? 'Todas as tags foram gravadas!'
                        : 'Nenhuma tag na fila',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 10,
                    children: [
                      OutlinedButton.icon(
                        onPressed: widget.onGoToQueue,
                        icon: const Icon(Icons.list),
                        label: const Text('Ver Fila'),
                      ),
                      if (controller.totalCount > 0)
                        FilledButton.tonalIcon(
                          onPressed: controller.resetAllStatuses,
                          icon: const Icon(Icons.replay),
                          label: const Text('Regravar Tudo'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 14),

        // Main action buttons
        if (!controller.isSessionActive)
          FilledButton.icon(
            onPressed: current == null ? null : controller.startBatchWriting,
            icon: const Icon(Icons.play_arrow_rounded, size: 26),
            label: Text(
              controller.writtenCount > 0 && current != null
                  ? 'Continuar Gravação em Lote'
                  : 'Iniciar Gravação em Lote',
              style: const TextStyle(fontSize: 16),
            ),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
          )
        else ...[
          if (controller.simulationMode) ...[
            FilledButton.icon(
              onPressed: () => controller.simulateTagTap(),
              icon: const Icon(Icons.touch_app_rounded),
              label: const Text('Simular Encostar Nova Tag NFC'),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => controller.simulateTagTap(forceDuplicate: true),
              icon: const Icon(Icons.warning_amber_rounded),
              label: const Text('Simular Mesma Tag Repetida (Testar Proteção)'),
            ),
            const SizedBox(height: 8),
          ],
          Row(
            children: [
              if (controller.writtenCount > 0) ...[
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: controller.undoLastWritten,
                    icon: const Icon(Icons.undo_rounded),
                    label: const Text('Desfazer'),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: controller.skipCurrentItem,
                  icon: const Icon(Icons.skip_next_rounded),
                  label: const Text('Pular'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: controller.stopBatchWriting,
                  icon: const Icon(Icons.stop_rounded),
                  label: const Text('Pausar'),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 16),

        // Production Options Card
        Card(
          child: Column(
            children: [
              SwitchListTile(
                title: const Text('Verificação pós-gravação (QA Byte-a-Byte)'),
                subtitle: const Text(
                  'Relê a tag imediatamente após gravar para garantir 100% de integridade.',
                ),
                value: controller.verifyAfterWrite,
                onChanged: controller.setVerifyAfterWrite,
              ),
              const Divider(height: 1),
              SwitchListTile(
                title: const Text('Evitar gravar a mesma tag 2× seguidas'),
                subtitle: const Text(
                  'Bloqueia a gravação se detectar o mesmo UID imediatamente após gravar.',
                ),
                value: controller.preventDuplicateUid,
                onChanged: controller.setPreventDuplicateUid,
              ),
              const Divider(height: 1),
              SwitchListTile(
                title: const Text('Feedback tátil / vibração'),
                subtitle: const Text(
                  'Vibra ao gravar com sucesso ou alertar erro (ideal para produção contínua).',
                ),
                value: controller.hapticsEnabled,
                onChanged: controller.setHapticsEnabled,
              ),
              const Divider(height: 1),
              SwitchListTile(
                title: const Text('Modo Simulação (testar sem chip NFC)'),
                subtitle: Text(
                  controller.isNativeNfcPlatform
                      ? 'Útil para validar sua sequência antes de gravar nas tags físicas.'
                      : 'Ativado automaticamente na Web/Mac para testar toda a interface.',
                ),
                value: controller.simulationMode,
                onChanged: controller.isNativeNfcPlatform
                    ? controller.setSimulationMode
                    : null,
              ),
              if (controller.simulationMode) ...[
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Chip simulado (capacidade máxima):',
                        style: theme.textTheme.labelMedium,
                      ),
                      const SizedBox(height: 6),
                      SegmentedButton<int>(
                        segments: const [
                          ButtonSegment(
                            value: 137,
                            label: Text('NTAG213 (137B)'),
                          ),
                          ButtonSegment(
                            value: 504,
                            label: Text('NTAG215 (504B)'),
                          ),
                          ButtonSegment(
                            value: 872,
                            label: Text('NTAG216 (872B)'),
                          ),
                        ],
                        selected: {controller.simulatedChipBytes},
                        onSelectionChanged: (s) =>
                            controller.setSimulatedChipBytes(s.first),
                      ),
                    ],
                  ),
                ),
              ],
              const Divider(height: 1),
              ListTile(
                title: Text(
                  'Pausa entre tags: ${(controller.cooldownMs / 1000).toStringAsFixed(1)}s',
                ),
                subtitle: Slider(
                  value: controller.cooldownMs.toDouble(),
                  min: 500,
                  max: 4000,
                  divisions: 7,
                  label: '${(controller.cooldownMs / 1000).toStringAsFixed(1)}s',
                  onChanged: (v) => controller.setCooldownMs(v.round()),
                ),
              ),
              const Divider(height: 1),
              SwitchListTile(
                title: const Text('Bloquear tag (Somente Leitura)'),
                subtitle: Text(
                  'ATENÇÃO: Ação irreversível! A tag nunca mais poderá ser regravada.',
                  style: TextStyle(color: theme.colorScheme.error),
                ),
                value: controller.lockReadOnly,
                onChanged: (val) async {
                  if (!val) {
                    controller.setLockReadOnly(false);
                    return;
                  }
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (_) => AlertDialog(
                      title: const Text('Ativar Bloqueio Permanente?'),
                      content: const Text(
                        'Tags bloqueadas como somente leitura NÃO podem ser apagadas nem regravadas no futuro. Tem certeza?',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(false),
                          child: const Text('Cancelar'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.of(context).pop(true),
                          child: const Text('Sim, ativar'),
                        ),
                      ],
                    ),
                  );
                  if (confirmed == true) {
                    controller.setLockReadOnly(true);
                  }
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Recent Log
        if (controller.logs.isNotEmpty) ...[
          Text(
            'Histórico da Sessão',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Card(
            child: Column(
              children: controller.logs.take(15).map((entry) {
                final hh = entry.timestamp.hour.toString().padLeft(2, '0');
                final mm = entry.timestamp.minute.toString().padLeft(2, '0');
                final ss = entry.timestamp.second.toString().padLeft(2, '0');
                return ListTile(
                  dense: true,
                  leading: Icon(
                    entry.isError
                        ? Icons.warning_amber
                        : Icons.check_circle_outline,
                    size: 18,
                    color: entry.isError ? theme.colorScheme.error : Colors.green,
                  ),
                  title: Text(entry.message, style: theme.textTheme.bodySmall),
                  trailing: Text(
                    '$hh:$mm:$ss',
                    style: theme.textTheme.labelSmall,
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ],
    );
  }
}
