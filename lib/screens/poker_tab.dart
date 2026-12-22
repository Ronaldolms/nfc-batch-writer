import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/nfc_content_type.dart';
import '../services/csv_batch_service.dart';
import '../services/file_downloader.dart';
import '../services/poker_nfc_engine.dart';
import '../state/batch_controller.dart';

class PokerTab extends StatefulWidget {
  const PokerTab({
    super.key,
    required this.controller,
    required this.onGoToQueue,
  });

  final BatchController controller;
  final VoidCallback onGoToQueue;

  @override
  State<PokerTab> createState() => _PokerTabState();
}

class _PokerTabState extends State<PokerTab> {
  final TextEditingController _deckIdCtrl = TextEditingController(text: 'DECK01');
  bool _includeJokers = false;

  final TextEditingController _clubIdCtrl = TextEditingController(text: 'CLUB01');
  final TextEditingController _chipCountCtrl = TextEditingController(text: '100');
  int _selectedChipValue = 100;

  @override
  void dispose() {
    _deckIdCtrl.dispose();
    _clubIdCtrl.dispose();
    _chipCountCtrl.dispose();
    super.dispose();
  }

  void _addDeckToQueue() {
    final items = PokerNfcEngine.generateFullDeckItems(
      deckId: _deckIdCtrl.text.trim(),
      includeJokers: _includeJokers,
    );
    widget.controller.addItems(items);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '${items.length} cartas do baralho "${_deckIdCtrl.text.trim()}" adicionadas à Fila!',
        ),
        action: SnackBarAction(
          label: 'Ver Fila',
          onPressed: widget.onGoToQueue,
        ),
      ),
    );
  }

  void _downloadDeckNxpCsv() {
    final items = PokerNfcEngine.generateFullDeckItems(
      deckId: _deckIdCtrl.text.trim(),
      includeJokers: _includeJokers,
    );
    final nxp = CsvBatchService.exportToNxpTagWriterCsv(items);
    final deck =
        _deckIdCtrl.text.trim().isEmpty ? 'DECK01' : _deckIdCtrl.text.trim();
    final filename = 'poker_baralho_${deck}_${items.length}cartas_nxp.csv';
    final ok = downloadTextFile(filename: filename, content: nxp.csvContent);
    if (!ok) {
      Clipboard.setData(ClipboardData(text: nxp.csvContent));
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Baralho (${items.length} cartas) baixado em "$filename"! Abra no NXP TagWriter (iPhone).'
              : 'CSV das ${items.length} cartas copiado!',
        ),
      ),
    );
  }

  void _generateChips({required bool downloadCsv}) {
    final count =
        (int.tryParse(_chipCountCtrl.text.trim()) ?? 100).clamp(1, 5000);
    final club =
        _clubIdCtrl.text.trim().isEmpty ? 'CLUB01' : _clubIdCtrl.text.trim();
    final items = CsvBatchService.generateSequence(
      type: NfcContentType.pokerChip,
      labelTemplate: 'Ficha $_selectedChipValue #{n:4}',
      fieldTemplates: {
        'clubId': club,
        'value': _selectedChipValue.toString(),
        'serial': 'SN{n:5}',
        'token': '{rand6}',
      },
      count: count,
    );

    if (downloadCsv) {
      final nxp = CsvBatchService.exportToNxpTagWriterCsv(items);
      final filename = 'poker_fichas_${club}_V${_selectedChipValue}_${count}x_nxp.csv';
      final ok = downloadTextFile(filename: filename, content: nxp.csvContent);
      if (!ok) {
        Clipboard.setData(ClipboardData(text: nxp.csvContent));
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? '$count fichas de $_selectedChipValue baixadas em "$filename"!'
                : 'CSV das $count fichas copiado!',
          ),
        ),
      );
    } else {
      widget.controller.addItems(items);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '$count fichas NFC de valor $_selectedChipValue adicionadas à Fila!',
          ),
          action: SnackBarAction(
            label: 'Ver Fila',
            onPressed: widget.onGoToQueue,
          ),
        ),
      );
    }
  }

  void _dealFullSimulatedHand() {
    final ctrl = widget.controller;
    ctrl.resetPokerHand(resetPot: false);
    final cardsNeeded = (ctrl.pokerPlayerCount * 2) + 5;
    for (int i = 0; i < cardsNeeded; i++) {
      ctrl.simulatePokerCardScan();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ctrl = widget.controller;
    final evals = ctrl.evaluatePokerTableHands();
    final winners = ctrl.currentPokerWinners();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // === 1. LIVE POKER NFC TABLE ===
        Card(
          clipBehavior: Clip.antiAlias,
          elevation: 3,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Emerald Felt Table Header + Board
              Container(
                padding: const EdgeInsets.all(16),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF0B4F3A), Color(0xFF147A56)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.casino_rounded,
                          color: Colors.amberAccent,
                          size: 26,
                        ),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'Mesa Poker NFC Ao Vivo (Texas Hold\'em)',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.35),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: Colors.amberAccent.withValues(alpha: 0.7),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.monetization_on_rounded,
                                color: Colors.amberAccent,
                                size: 16,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'POTE: ${ctrl.pokerPot}',
                                style: const TextStyle(
                                  color: Colors.amberAccent,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      ctrl.pokerBanner,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.92),
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Community Board (Flop / Turn / River)
                    Row(
                      children: [
                        const Text(
                          'BOARD COMUNITÁRIO (Flop • Turn • River)',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.6,
                          ),
                        ),
                        const Spacer(),
                        TextButton(
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.amberAccent,
                            visualDensity: VisualDensity.compact,
                          ),
                          onPressed: () => ctrl.setPokerDealTarget(-1),
                          child: Text(
                            ctrl.pokerDealTarget == -1
                                ? '● Recebendo Board'
                                : 'Selecionar Board',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: List.generate(5, (slot) {
                        if (slot < ctrl.pokerBoard.length) {
                          return _PlayingCardChip(card: ctrl.pokerBoard[slot]);
                        }
                        final label = switch (slot) {
                          0 || 1 || 2 => 'FLOP',
                          3 => 'TURN',
                          _ => 'RIVER',
                        };
                        return _EmptyCardSlot(label: label);
                      }),
                    ),
                  ],
                ),
              ),

              // Table Controls & Players Grid
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            if (!ctrl.isPokerScanning)
                              FilledButton.icon(
                                onPressed: ctrl.startPokerLiveScan,
                                icon: Icon(
                                  ctrl.simulationMode
                                      ? Icons.style_rounded
                                      : Icons.nfc_rounded,
                                ),
                                label: Text(
                                  ctrl.simulationMode
                                      ? 'Simular Carta NFC'
                                      : 'Ler Cartas & Fichas NFC',
                                ),
                              )
                            else
                              FilledButton.tonalIcon(
                                onPressed: ctrl.stopPokerLiveScan,
                                icon: const Icon(Icons.stop_rounded),
                                label: const Text('Pausar Leitura'),
                              ),
                            if (ctrl.simulationMode)
                              FilledButton.tonalIcon(
                                onPressed: _dealFullSimulatedHand,
                                icon: const Icon(Icons.auto_awesome_rounded),
                                label: const Text('Distribuir Mão Completa'),
                              ),
                            OutlinedButton.icon(
                              onPressed: () => ctrl.resetPokerHand(),
                              icon: const Icon(Icons.refresh_rounded, size: 18),
                              label: const Text('Nova Mão'),
                            ),
                          ],
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text('Jogadores: '),
                            DropdownButton<int>(
                              value: ctrl.pokerPlayerCount,
                              isDense: true,
                              items: [2, 3, 4, 5, 6, 7, 8, 9]
                                  .map(
                                    (n) => DropdownMenuItem(
                                      value: n,
                                      child: Text('$n'),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) {
                                if (v != null) ctrl.setPokerPlayerCount(v);
                              },
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Players list with live Texas Hold'em hand evaluation
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: List.generate(ctrl.pokerPlayerCount, (seat) {
                        final hand = ctrl.pokerHandFor(seat);
                        final eval = evals[seat];
                        final isWinner = winners.contains(seat);
                        final isTarget = ctrl.pokerDealTarget == seat;

                        return InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => ctrl.setPokerDealTarget(seat),
                          child: Container(
                            width: 175,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              color: isWinner
                                  ? Colors.amber.withValues(alpha: 0.16)
                                  : isTarget
                                      ? theme.colorScheme.primaryContainer
                                          .withValues(alpha: 0.45)
                                      : theme.colorScheme.surfaceContainerHighest
                                          .withValues(alpha: 0.6),
                              border: Border.all(
                                color: isWinner
                                    ? Colors.amber
                                    : isTarget
                                        ? theme.colorScheme.primary
                                        : theme.colorScheme.outlineVariant,
                                width: isWinner || isTarget ? 2 : 1,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      'Jogador ${seat + 1}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                      ),
                                    ),
                                    const Spacer(),
                                    if (isWinner)
                                      const Text(
                                        '🏆',
                                        style: TextStyle(fontSize: 15),
                                      )
                                    else if (isTarget)
                                      Icon(
                                        Icons.radio_button_checked,
                                        size: 14,
                                        color: theme.colorScheme.primary,
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    if (hand.isNotEmpty)
                                      _PlayingCardChip(
                                        card: hand[0],
                                        compact: true,
                                      )
                                    else
                                      const _EmptyCardSlot(
                                        label: 'C1',
                                        compact: true,
                                      ),
                                    const SizedBox(width: 6),
                                    if (hand.length >= 2)
                                      _PlayingCardChip(
                                        card: hand[1],
                                        compact: true,
                                      )
                                    else
                                      const _EmptyCardSlot(
                                        label: 'C2',
                                        compact: true,
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  eval != null
                                      ? (isWinner
                                          ? 'VENCEU: ${eval.handName}'
                                          : eval.handName)
                                      : hand.length < 2
                                          ? 'Aguardando cartas...'
                                          : 'Aguardando Flop...',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    fontWeight: isWinner
                                        ? FontWeight.bold
                                        : FontWeight.normal,
                                    color: isWinner
                                        ? Colors.amber.shade800
                                        : theme.colorScheme.onSurfaceVariant,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                    ),

                    const Divider(height: 22),

                    // Pot Chip Counter bar
                    Row(
                      children: [
                        Text(
                          'Contador de Fichas NFC no Pote (${ctrl.pokerPotChips.length} fichas)',
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const Spacer(),
                        if (ctrl.pokerPot > 0)
                          TextButton(
                            onPressed: ctrl.clearPokerPot,
                            child: const Text('Zerar Pote'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final v in [25, 100, 500, 1000, 5000])
                          ActionChip(
                            avatar: const Icon(
                              Icons.add_circle_outline,
                              size: 16,
                            ),
                            label: Text('+$v'),
                            onPressed: () => ctrl.simulatePokerChipScan(v),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // === 2. ONE-CLICK 52-CARD DECK GENERATOR ===
        Card(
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
                        Icons.style_rounded,
                        color: theme.colorScheme.onPrimaryContainer,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Gerador de Baralho Completo (52 Cartas NFC)',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            'Gera em 1 clique as 52 cartas (A♠ até 2♣) em formato ultracompacto (~16 bytes) que cabe em qualquer tag NFC.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _deckIdCtrl,
                        decoration: const InputDecoration(
                          labelText: 'ID do Baralho (ex.: DECK01, MESA-VIP)',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    FilterChip(
                      label: const Text('+2 Coringas (54)'),
                      selected: _includeJokers,
                      onSelected: (v) => setState(() => _includeJokers = v),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: _addDeckToQueue,
                      icon: const Icon(Icons.playlist_add_rounded),
                      label: Text(
                        'Adicionar ${_includeJokers ? 54 : 52} Cartas à Fila',
                      ),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: _downloadDeckNxpCsv,
                      icon: const Icon(Icons.phone_iphone_rounded),
                      label: const Text('Baixar CSV NXP (iPhone)'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        // === 3. POKER CHIPS BATCH GENERATOR ===
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: theme.colorScheme.secondaryContainer,
                      child: Icon(
                        Icons.monetization_on_rounded,
                        color: theme.colorScheme.onSecondaryContainer,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Gerador de Fichas de Poker NFC (Anti-Fraude)',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            'Cada ficha recebe Clube + Valor + Serial único {n:5} + Token {rand6} para impedir fichas falsas e somar o pote automaticamente.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final d in PokerNfcEngine.standardChipDenominations)
                      ChoiceChip(
                        label: Text(d.label),
                        selected: _selectedChipValue == d.value,
                        onSelected: (_) =>
                            setState(() => _selectedChipValue = d.value),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _clubIdCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Clube / Torneio',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _chipCountCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Quantidade de Fichas',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: () => _generateChips(downloadCsv: false),
                      icon: const Icon(Icons.playlist_add_rounded),
                      label: const Text('Adicionar Fichas à Fila'),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: () => _generateChips(downloadCsv: true),
                      icon: const Icon(Icons.phone_iphone_rounded),
                      label: const Text('Baixar CSV NXP (iPhone)'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _PlayingCardChip extends StatelessWidget {
  const _PlayingCardChip({required this.card, this.compact = false});

  final PokerCard card;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final suitColor = card.suit.isRed ? const Color(0xFFD32F2F) : Colors.black87;
    return Container(
      width: compact ? 48 : 58,
      height: compact ? 64 : 78,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.28),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            card.rankDisplay,
            style: TextStyle(
              color: suitColor,
              fontWeight: FontWeight.w900,
              fontSize: compact ? 16 : 20,
              height: 1.0,
            ),
          ),
          Text(
            card.suit.symbol,
            style: TextStyle(
              color: suitColor,
              fontSize: compact ? 18 : 22,
              height: 1.05,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyCardSlot extends StatelessWidget {
  const _EmptyCardSlot({required this.label, this.compact = false});

  final String label;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: compact ? 48 : 58,
      height: compact ? 64 : 78,
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.35),
        ),
      ),
      alignment: Alignment.center,
      child: Text(
        label,
        style: TextStyle(
          color: Colors.white70,
          fontSize: compact ? 10 : 11,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
