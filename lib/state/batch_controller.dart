import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nfc_manager/nfc_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/nfc_batch_item.dart';
import '../models/nfc_chip_catalog.dart';
import '../models/nfc_content_type.dart';
import '../services/csv_batch_service.dart';
import '../services/ndef_encoder.dart';
import '../services/nfc_writer_service.dart';
import '../services/poker_nfc_engine.dart';
import '../services/web_nfc_bridge.dart';

class BatchLogEntry {
  const BatchLogEntry({
    required this.timestamp,
    required this.message,
    required this.isError,
  });

  final DateTime timestamp;
  final String message;
  final bool isError;
}

class QueueMatchResult {
  const QueueMatchResult({
    required this.index,
    required this.item,
  });

  final int index;
  final NfcBatchItem item;
}

class BatchController extends ChangeNotifier {
  BatchController({NfcWriterService? nfcService})
      : _nfcService = nfcService ?? NfcWriterService();

  static const _storageKey = 'nfc_batch_queue_v1';
  static const _themeKey = 'nfc_studio_theme_v1';

  final NfcWriterService _nfcService;
  final List<NfcBatchItem> _items = [];
  final List<BatchLogEntry> _logs = [];
  final List<TagInspectionResult> _scanHistory = [];

  ThemeMode _themeMode = ThemeMode.system;
  NfcAvailability _nfcAvailability = NfcAvailability.unsupported;
  bool _isSessionActive = false;
  bool _simulationMode = false;
  bool _preventDuplicateUid = true;
  bool _verifyAfterWrite = true;
  bool _hapticsEnabled = true;
  bool _lockReadOnly = false;
  int _cooldownMs = 1500;
  int _simulatedChipBytes = 504; // NTAG215 default
  String? _lastWrittenUid;
  String _statusBanner = 'Pronto para iniciar a gravação em lote.';
  TagInspectionResult? _lastInspectedTag;
  bool _isReadingTag = false;
  bool _isAuditModeActive = false;
  String? _readerError;

  // Live production telemetry (tags/min & ETA)
  DateTime? _sessionStartedAt;
  int _sessionWrittenCount = 0;

  // Pro Utility session state (Clone / Erase / Lock in batch)
  NfcUtilityMode? _activeUtilityMode;
  int _utilityProcessedCount = 0;
  String _utilityStatus = '';

  // Live Poker NFC Table state
  int _pokerPlayerCount = 4;
  int _pokerDealTarget = 0; // 0..N-1 = Player index, -1 = Community Board
  final List<PokerCard> _pokerBoard = [];
  final Map<int, List<PokerCard>> _pokerPlayerHands = {
    0: [],
    1: [],
    2: [],
    3: [],
  };
  int _pokerPot = 0;
  final List<PokerChipTag> _pokerPotChips = [];
  final Set<String> _pokerCountedChipUids = {};
  String _pokerBanner =
      'Pronto! Encoste cartas NFC (ou simule) para distribuir na mesa e fichas NFC para somar ao pote.';
  bool _isPokerScanning = false;

  ThemeMode get themeMode => _themeMode;
  List<NfcBatchItem> get items => List.unmodifiable(_items);
  List<BatchLogEntry> get logs => List.unmodifiable(_logs);
  List<TagInspectionResult> get scanHistory => List.unmodifiable(_scanHistory);
  NfcAvailability get nfcAvailability => _nfcAvailability;
  bool get isSessionActive => _isSessionActive;
  bool get simulationMode => _simulationMode;
  bool get preventDuplicateUid => _preventDuplicateUid;
  bool get verifyAfterWrite => _verifyAfterWrite;
  bool get hapticsEnabled => _hapticsEnabled;
  bool get lockReadOnly => _lockReadOnly;
  int get cooldownMs => _cooldownMs;
  int get simulatedChipBytes => _simulatedChipBytes;
  String? get lastWrittenUid => _lastWrittenUid;
  String get statusBanner => _statusBanner;
  TagInspectionResult? get lastInspectedTag => _lastInspectedTag;
  bool get isReadingTag => _isReadingTag;
  bool get isAuditModeActive => _isAuditModeActive;
  String? get readerError => _readerError;
  bool get isNativeNfcPlatform => _nfcService.isNativeNfcPlatform;
  bool get isWebNfcSupported => WebNfcBridge.isSupported;
  bool get hasRealNfcAccess => isNativeNfcPlatform || isWebNfcSupported;
  NfcUtilityMode? get activeUtilityMode => _activeUtilityMode;
  int get utilityProcessedCount => _utilityProcessedCount;
  String get utilityStatus => _utilityStatus;

  int get pokerPlayerCount => _pokerPlayerCount;
  int get pokerDealTarget => _pokerDealTarget;
  List<PokerCard> get pokerBoard => List.unmodifiable(_pokerBoard);
  List<PokerCard> pokerHandFor(int seatIndex) =>
      List.unmodifiable(_pokerPlayerHands[seatIndex] ?? const []);
  int get pokerPot => _pokerPot;
  List<PokerChipTag> get pokerPotChips => List.unmodifiable(_pokerPotChips);
  String get pokerBanner => _pokerBanner;
  bool get isPokerScanning => _isPokerScanning;

  int get totalCount => _items.length;
  int get writtenCount =>
      _items.where((i) => i.status == BatchItemStatus.written).length;
  int get pendingCount => _items
      .where(
        (i) =>
            i.status == BatchItemStatus.pending ||
            i.status == BatchItemStatus.error ||
            i.status == BatchItemStatus.writing,
      )
      .length;
  int get errorCount =>
      _items.where((i) => i.status == BatchItemStatus.error).length;

  double get progress => totalCount == 0 ? 0 : writtenCount / totalCount;

  /// Maximum NDEF byte length across all items currently in the queue.
  int get maxQueueBytes {
    int maxB = 0;
    for (final item in _items) {
      try {
        final b = NdefEncoder.encodeItem(item).byteLength;
        if (b > maxB) maxB = b;
      } catch (_) {}
    }
    return maxB;
  }

  /// Current write throughput in tags/minute during an active session.
  double get tagsPerMinute {
    if (_sessionStartedAt == null || _sessionWrittenCount == 0) return 0;
    final elapsedSec =
        DateTime.now().difference(_sessionStartedAt!).inMilliseconds / 1000.0;
    if (elapsedSec <= 0.5) return 0;
    return (_sessionWrittenCount / elapsedSec) * 60.0;
  }

  /// Estimated remaining time to finish all pending tags at current speed.
  Duration? get estimatedRemaining {
    final tpm = tagsPerMinute;
    if (tpm <= 0.1 || pendingCount <= 0) return null;
    final remainingSeconds = ((pendingCount / tpm) * 60).round();
    return Duration(seconds: remainingSeconds);
  }

  int get currentIndex => _items.indexWhere(
        (i) =>
            i.status == BatchItemStatus.writing ||
            i.status == BatchItemStatus.pending ||
            i.status == BatchItemStatus.error,
      );

  NfcBatchItem? get currentItem {
    final idx = currentIndex;
    return idx >= 0 ? _items[idx] : null;
  }

  NfcBatchItem? get nextPendingAfterCurrent {
    final idx = currentIndex;
    if (idx < 0) return null;
    for (int i = idx + 1; i < _items.length; i++) {
      if (_items[i].status == BatchItemStatus.pending ||
          _items[i].status == BatchItemStatus.error) {
        return _items[i];
      }
    }
    return null;
  }

  Future<void> init() async {
    _nfcAvailability = await _nfcService.checkAvailability();
    // Never auto-enable simulation mode; real NFC hardware is always preferred.
    _simulationMode = false;
    await _loadFromStorage();
    notifyListeners();
  }

  Future<void> refreshNfcAvailability() async {
    _nfcAvailability = await _nfcService.checkAvailability();
    notifyListeners();
  }

  void cycleThemeMode() {
    _themeMode = switch (_themeMode) {
      ThemeMode.system => ThemeMode.dark,
      ThemeMode.dark => ThemeMode.light,
      ThemeMode.light => ThemeMode.system,
    };
    _saveTheme();
    notifyListeners();
  }

  void setSimulationMode(bool enabled) {
    _simulationMode = enabled;
    notifyListeners();
  }

  void setSimulatedChipBytes(int bytes) {
    _simulatedChipBytes = bytes;
    notifyListeners();
  }

  void setPreventDuplicateUid(bool enabled) {
    _preventDuplicateUid = enabled;
    notifyListeners();
  }

  void setVerifyAfterWrite(bool enabled) {
    _verifyAfterWrite = enabled;
    notifyListeners();
  }

  void setHapticsEnabled(bool enabled) {
    _hapticsEnabled = enabled;
    notifyListeners();
  }

  void setLockReadOnly(bool enabled) {
    _lockReadOnly = enabled;
    notifyListeners();
  }

  void setCooldownMs(int ms) {
    _cooldownMs = ms.clamp(500, 5000);
    notifyListeners();
  }

  void addItems(List<NfcBatchItem> newItems) {
    if (newItems.isEmpty) return;
    _items.addAll(newItems);
    _addLog('Adicionado(s) ${newItems.length} item(ns) à fila.');
    _saveToStorage();
    notifyListeners();
  }

  void updateItem(NfcBatchItem updated) {
    final idx = _items.indexWhere((i) => i.id == updated.id);
    if (idx < 0) return;
    _items[idx] = updated;
    _saveToStorage();
    notifyListeners();
  }

  void duplicateItem(String id) {
    final idx = _items.indexWhere((i) => i.id == id);
    if (idx < 0) return;
    final original = _items[idx];
    final copy = original.copyWith(
      id: '${DateTime.now().microsecondsSinceEpoch}_dup',
      label: '${original.label} (cópia)',
      status: BatchItemStatus.pending,
      clearError: true,
      clearTagUid: true,
      clearWrittenAt: true,
    );
    _items.insert(idx + 1, copy);
    _saveToStorage();
    notifyListeners();
  }

  void removeItem(String id) {
    _items.removeWhere((i) => i.id == id);
    _saveToStorage();
    notifyListeners();
  }

  void reorderItems(int oldIndex, int newIndex) {
    if (oldIndex < newIndex) newIndex -= 1;
    final item = _items.removeAt(oldIndex);
    _items.insert(newIndex, item);
    _saveToStorage();
    notifyListeners();
  }

  void skipCurrentItem() {
    final idx = currentIndex;
    if (idx < 0) return;
    _items[idx] = _items[idx].copyWith(
      status: BatchItemStatus.skipped,
      clearError: true,
    );
    _addLog('Item "${_items[idx].label}" pulado.');
    _saveToStorage();
    notifyListeners();
  }

  /// Reverts the most recently written item back to Pending so it can be re-written.
  bool undoLastWritten() {
    for (int i = _items.length - 1; i >= 0; i--) {
      if (_items[i].status == BatchItemStatus.written) {
        _revertWritingToPending();
        _items[i] = _items[i].copyWith(
          status: BatchItemStatus.pending,
          clearError: true,
          clearTagUid: true,
          clearWrittenAt: true,
        );
        _lastWrittenUid = null;
        if (_isSessionActive) {
          _markCurrentAsWriting();
        }
        _statusBanner =
            'Desfeito: "${_items[i].label}" voltou para a fila para regravação.';
        _addLog(_statusBanner);
        _saveToStorage();
        notifyListeners();
        return true;
      }
    }
    return false;
  }

  /// Inserts a quick single item at the front of the queue and starts writing immediately.
  Future<void> quickWriteSingleItem(NfcBatchItem item) async {
    _revertWritingToPending();
    _items.insert(0, item);
    _addLog('Escrita rápida adicionada: "${item.label}".');
    _saveToStorage();
    notifyListeners();
    if (!_isSessionActive) {
      await startBatchWriting();
    } else {
      _markCurrentAsWriting();
      notifyListeners();
    }
  }

  // === POKER NFC LIVE TABLE ACTIONS ===

  void setPokerPlayerCount(int count) {
    _pokerPlayerCount = count.clamp(2, 9);
    for (int i = 0; i < _pokerPlayerCount; i++) {
      _pokerPlayerHands.putIfAbsent(i, () => []);
    }
    if (_pokerDealTarget >= _pokerPlayerCount) {
      _pokerDealTarget = -1;
    }
    notifyListeners();
  }

  void setPokerDealTarget(int target) {
    _pokerDealTarget = target;
    notifyListeners();
  }

  void resetPokerHand({bool resetPot = true}) {
    _pokerBoard.clear();
    for (int i = 0; i < _pokerPlayerCount; i++) {
      _pokerPlayerHands[i] = [];
    }
    _pokerDealTarget = 0;
    if (resetPot) {
      _pokerPot = 0;
      _pokerPotChips.clear();
      _pokerCountedChipUids.clear();
    }
    _pokerBanner = 'Nova mão iniciada! Distribua as cartas para o Jogador 1.';
    notifyListeners();
  }

  void clearPokerPot() {
    _pokerPot = 0;
    _pokerPotChips.clear();
    _pokerCountedChipUids.clear();
    _pokerBanner = 'Pote zerado.';
    notifyListeners();
  }

  /// Applies a scanned NFC Poker card to the current deal target (auto-advances seats!).
  bool applyPokerCard(PokerCard card) {
    final alreadyOnTable = _pokerBoard.contains(card) ||
        _pokerPlayerHands.values.any((hand) => hand.contains(card));
    if (alreadyOnTable) {
      _pokerBanner =
          'Carta ${card.display} já está na mesa! (Proteção contra duplicidade)';
      _triggerHaptic(isError: true);
      notifyListeners();
      return false;
    }

    if (_pokerDealTarget == -1) {
      if (_pokerBoard.length >= 5) {
        _pokerBanner = 'Board comunitário já possui as 5 cartas (Flop/Turn/River).';
        notifyListeners();
        return false;
      }
      _pokerBoard.add(card);
      final stage = switch (_pokerBoard.length) {
        1 || 2 || 3 => 'Flop',
        4 => 'Turn',
        _ => 'River',
      };
      _pokerBanner = 'Board ($stage): ${card.display} (${card.fullName})';
    } else {
      final hand = _pokerPlayerHands.putIfAbsent(_pokerDealTarget, () => []);
      if (hand.length >= 2) {
        // Find next player with < 2 cards or switch to Board
        int nextSeat = -1;
        for (int i = 0; i < _pokerPlayerCount; i++) {
          if ((_pokerPlayerHands[i]?.length ?? 0) < 2) {
            nextSeat = i;
            break;
          }
        }
        _pokerDealTarget = nextSeat;
        return applyPokerCard(card);
      }
      hand.add(card);
      _pokerBanner =
          'Jogador ${_pokerDealTarget + 1} recebeu ${card.display} (${card.fullName})';
      if (hand.length >= 2) {
        if (_pokerDealTarget + 1 < _pokerPlayerCount) {
          _pokerDealTarget++;
        } else {
          _pokerDealTarget = -1; // All players dealt -> move to Flop/Board!
        }
      }
    }

    _triggerHaptic(isError: false);
    notifyListeners();
    return true;
  }

  /// Counts a scanned NFC Poker chip into the live table pot (guards duplicate UID).
  bool applyPokerChip(PokerChipTag chip) {
    if (chip.tagUid != null && _pokerCountedChipUids.contains(chip.tagUid)) {
      _pokerBanner =
          'Ficha ${chip.serial} (valor ${chip.value}) já contada neste pote!';
      _triggerHaptic(isError: true);
      notifyListeners();
      return false;
    }
    if (chip.tagUid != null) {
      _pokerCountedChipUids.add(chip.tagUid!);
    }
    _pokerPot += chip.value;
    _pokerPotChips.insert(0, chip);
    _pokerBanner =
        '+${chip.value} no pote! (Ficha ${chip.serial} • Total: $_pokerPot)';
    _triggerHaptic(isError: false);
    notifyListeners();
    return true;
  }

  /// Processes any decoded NFC string on the Poker Table (card or chip).
  bool processPokerPayload(String payload, {String? uid}) {
    final card = PokerNfcEngine.parseCardPayload(payload, uid: uid);
    if (card != null) return applyPokerCard(card);
    final chip = PokerNfcEngine.parseChipPayload(payload, uid: uid);
    if (chip != null) return applyPokerChip(chip);
    _pokerBanner = 'Tag lida não é carta (PKR:...) nem ficha (CHIP:...): "$payload"';
    notifyListeners();
    return false;
  }

  /// Simulates scanning a random undealt card on the Poker Table.
  void simulatePokerCardScan() {
    final used = <PokerCard>{
      ..._pokerBoard,
      for (final h in _pokerPlayerHands.values) ...h,
    };
    final remaining = <PokerCard>[];
    for (final suit in PokerSuit.values) {
      for (final rank in PokerCard.allRanks) {
        final c = PokerCard(rank: rank, suit: suit, deckId: 'SIM01');
        if (!used.contains(c)) remaining.add(c);
      }
    }
    if (remaining.isEmpty) {
      _pokerBanner = 'Todas as 52 cartas já foram distribuídas!';
      notifyListeners();
      return;
    }
    final picked = remaining[Random().nextInt(remaining.length)];
    applyPokerCard(picked);
  }

  /// Simulates scanning a poker chip of [value] into the pot.
  void simulatePokerChipScan(int value) {
    final uid = _randomNxpUid();
    final chip = PokerChipTag(
      clubId: 'CLUB01',
      value: value,
      serial: 'SN${(_pokerPotChips.length + 1).toString().padLeft(4, '0')}',
      token: CsvBatchService.randomAlnum(6),
      tagUid: uid,
    );
    applyPokerChip(chip);
  }

  /// Evaluates each player's best Texas Hold'em hand (player 2 cards + board).
  Map<int, PokerHandEvaluation> evaluatePokerTableHands() {
    final results = <int, PokerHandEvaluation>{};
    if (_pokerBoard.length < 3) return results;
    for (int i = 0; i < _pokerPlayerCount; i++) {
      final hand = _pokerPlayerHands[i] ?? const [];
      if (hand.length == 2) {
        final eval = PokerNfcEngine.evaluateBestHand([...hand, ..._pokerBoard]);
        if (eval != null) results[i] = eval;
      }
    }
    return results;
  }

  /// Returns indices of winning seat(s) on the current Poker Table.
  Set<int> currentPokerWinners() {
    final evals = evaluatePokerTableHands();
    if (evals.isEmpty) return const {};
    PokerHandEvaluation? best;
    for (final e in evals.values) {
      if (best == null || e.compareTo(best) > 0) best = e;
    }
    return evals.entries
        .where((entry) => entry.value.compareTo(best!) == 0)
        .map((e) => e.key)
        .toSet();
  }

  Future<void> startPokerLiveScan() async {
    if (_isPokerScanning) return;
    if (_simulationMode) {
      simulatePokerCardScan();
      return;
    }
    if (!_nfcService.isNativeNfcPlatform && WebNfcBridge.isSupported) {
      _isPokerScanning = true;
      _pokerBanner = 'Web NFC ativo — encoste uma carta ou ficha NFC física...';
      notifyListeners();
      try {
        final result = await WebNfcBridge.readSingleTag();
        _recordInspection(result);
        if (result.records.isNotEmpty) {
          processPokerPayload(result.records.first.content, uid: result.uid);
        }
      } catch (e) {
        _pokerBanner = 'Erro ao ler tag Poker: $e';
      } finally {
        _isPokerScanning = false;
        notifyListeners();
      }
      return;
    }
    if (!_nfcService.isNativeNfcPlatform) {
      _pokerBanner =
          'Leitura NFC real requer Chrome no Android ou o app instalado (.apk Android / .ipa iOS).';
      notifyListeners();
      return;
    }
    _isPokerScanning = true;
    _pokerBanner = 'Mesa Poker NFC ativa — encoste cartas ou fichas...';
    notifyListeners();

    await _nfcService.readTags(
      continuous: true,
      onRead: (result) {
        _recordInspection(result);
        if (result.records.isNotEmpty) {
          processPokerPayload(result.records.first.content, uid: result.uid);
        }
      },
      onError: (err) {
        _pokerBanner = err;
        notifyListeners();
      },
      onEnded: () {
        _isPokerScanning = false;
        notifyListeners();
      },
    );
  }

  Future<void> stopPokerLiveScan() async {
    _isPokerScanning = false;
    await _nfcService.stopSession(alertMessageIos: 'Mesa Poker pausada.');
    notifyListeners();
  }

  void resetItemToPending(String id) {
    final idx = _items.indexWhere((i) => i.id == id);
    if (idx < 0) return;
    _items[idx] = _items[idx].copyWith(
      status: BatchItemStatus.pending,
      clearError: true,
      clearTagUid: true,
      clearWrittenAt: true,
    );
    _saveToStorage();
    notifyListeners();
  }

  void resetAllStatuses() {
    for (int i = 0; i < _items.length; i++) {
      _items[i] = _items[i].copyWith(
        status: BatchItemStatus.pending,
        clearError: true,
        clearTagUid: true,
        clearWrittenAt: true,
      );
    }
    _lastWrittenUid = null;
    _addLog('Status de toda a fila resetado para Pendente.');
    _saveToStorage();
    notifyListeners();
  }

  void clearWrittenItems() {
    _items.removeWhere((i) => i.status == BatchItemStatus.written);
    _saveToStorage();
    notifyListeners();
  }

  void clearAllItems() {
    _items.clear();
    _lastWrittenUid = null;
    _addLog('Fila limpa.');
    _saveToStorage();
    notifyListeners();
  }

  void clearScanHistory() {
    _scanHistory.clear();
    notifyListeners();
  }

  /// Checks whether an inspected tag matches any expected item in the batch queue (QA verification).
  QueueMatchResult? findMatchingQueueItem(TagInspectionResult tag) {
    if (tag.records.isEmpty || _items.isEmpty) return null;
    final scannedFirst = tag.records.first.content.trim();
    for (int i = 0; i < _items.length; i++) {
      final item = _items[i];
      if (item.tagUid != null && item.tagUid == tag.uid) {
        return QueueMatchResult(index: i, item: item);
      }
      try {
        final expected = NdefEncoder.previewText(item.type, item.fields).trim();
        if (expected == scannedFirst) {
          return QueueMatchResult(index: i, item: item);
        }
      } catch (_) {}
    }
    return null;
  }

  /// Generates a comprehensive shareable technical report for an inspected tag.
  String buildTechnicalReport(TagInspectionResult tag) {
    final uidFmt = NfcChipCatalog.formatUid(tag.uid);
    final match = findMatchingQueueItem(tag);
    final buf = StringBuffer()
      ..writeln('=== RELATÓRIO TÉCNICO NFC STUDIO PRO ===')
      ..writeln('Data/Hora: ${tag.scannedAt.toIso8601String()}')
      ..writeln('Fabricante: ${tag.manufacturer}')
      ..writeln('Chip Estimado: ${tag.chipEstimate}')
      ..writeln(
        'Status: ${tag.isWritable ? "Gravável (Desbloqueada)" : "Somente-Leitura (Bloqueada)"}',
      )
      ..writeln(
        'Memória: ${tag.usedBytes}/${tag.maxSize} bytes (${tag.freeBytes} B livres)',
      )
      ..writeln('Tecnologias: ${tag.technologies.join(", ")}')
      ..writeln('UID (Hex): ${uidFmt.colonHex}')
      ..writeln('UID (Limpo): ${uidFmt.plainHex}')
      ..writeln('UID (Reverso LE): ${uidFmt.reversedHex}')
      ..writeln('UID (Decimal): ${uidFmt.decimal}');
    if (match != null) {
      buf.writeln(
        'Auditoria QA: VALIDADA (corresponde ao item #${match.index + 1} "${match.item.label}")',
      );
    }
    buf.writeln('\n--- Registros NDEF (${tag.records.length}) ---');
    for (int i = 0; i < tag.records.length; i++) {
      final r = tag.records[i];
      buf
        ..writeln('#${i + 1} ${r.formatLabel} [${r.typeLabel}] (${r.byteLength} B)')
        ..writeln('Conteúdo: ${r.content}')
        ..writeln('Hex: ${r.payloadHex}');
    }
    return buf.toString().trim();
  }

  /// Adds copies of the currently inspected tag directly to the batch queue.
  int cloneInspectedTagToQueue({int copies = 1}) {
    final tag = _lastInspectedTag;
    if (tag == null) return 0;
    final safeCopies = copies.clamp(1, 500);
    final base = NdefEncoder.decodedToBatchItem(
      tag.records,
      label: 'Clone ${tag.uid.length > 8 ? tag.uid.substring(0, 8) : tag.uid}',
    );
    final generated = List.generate(
      safeCopies,
      (i) => base.copyWith(
        id: '${DateTime.now().microsecondsSinceEpoch}_clone_$i',
        label: safeCopies > 1 ? '${base.label} #${i + 1}' : base.label,
      ),
    );
    addItems(generated);
    return generated.length;
  }

  String exportScanHistoryCsv() {
    final buf = StringBuffer();
    buf.writeln(
      'data_hora,uid,fabricante,chip_estimado,bytes_usados,capacidade_bytes,gravavel,registros,conteudo_principal',
    );
    for (final scan in _scanHistory) {
      final primary = scan.records.isNotEmpty
          ? scan.records.first.content
              .replaceAll('\n', ' ')
              .replaceAll('"', '""')
          : '(vazia)';
      buf.writeln(
        '${scan.scannedAt.toIso8601String()},${scan.uid},"${scan.manufacturer}","${scan.chipEstimate}",${scan.usedBytes},${scan.maxSize},${scan.isWritable ? "Sim" : "Bloqueada"},${scan.records.length},"$primary"',
      );
    }
    return buf.toString();
  }

  /// Full lossless JSON backup of the entire queue (including multi-records & statuses).
  String exportQueueJson() {
    final payload = {
      'app': 'NFC Studio Pro',
      'version': 2,
      'exportedAt': DateTime.now().toIso8601String(),
      'count': _items.length,
      'items': _items.map((e) => e.toJson()).toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// Restores items from a JSON backup exported by [exportQueueJson].
  int importQueueJson(String rawJson) {
    final decoded = jsonDecode(rawJson);
    final List<dynamic> list;
    if (decoded is Map<String, dynamic> && decoded['items'] is List) {
      list = decoded['items'] as List<dynamic>;
    } else if (decoded is List) {
      list = decoded;
    } else {
      throw const FormatException('JSON de backup inválido.');
    }
    final restored = list
        .whereType<Map<dynamic, dynamic>>()
        .map((e) => NfcBatchItem.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    addItems(restored);
    return restored.length;
  }

  /// Exports resolved primary content of every item (1 line per tag).
  String exportPlainTextList() {
    return _items
        .map(
          (item) => NdefEncoder.previewText(item.type, item.fields)
              .replaceAll('\n', ' '),
        )
        .join('\n');
  }

  int importFromCsvText(
    String rawText, {
    NfcContentType fallbackType = NfcContentType.text,
  }) {
    final trimmed = rawText.trim();
    if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
      try {
        return importQueueJson(trimmed);
      } catch (_) {}
    }
    final parsed = CsvBatchService.parseCsvOrLines(
      rawText,
      fallbackType: fallbackType,
    );
    addItems(parsed);
    return parsed.length;
  }

  String exportQueueCsv() => CsvBatchService.exportToCsv(_items);

  Future<void> startBatchWriting() async {
    if (_isSessionActive) return;
    final first = currentItem;
    if (first == null) {
      _statusBanner = 'Não há tags pendentes na fila.';
      notifyListeners();
      return;
    }

    _markCurrentAsWriting();
    _isSessionActive = true;
    _sessionStartedAt = DateTime.now();
    _sessionWrittenCount = 0;
    _lastWrittenUid = null;

    if (_simulationMode) {
      _statusBanner =
          'Modo Simulação (manual) — clique em "Simular Encostar Tag" para gravar "${first.label}".';
      _addLog('Sessão de gravação em lote iniciada (Simulação manual).');
      notifyListeners();
      return;
    }

    // Real Web NFC hardware write (Chrome on Android over HTTPS)
    if (!_nfcService.isNativeNfcPlatform && WebNfcBridge.isSupported) {
      _statusBanner =
          'Web NFC real ativo! Encoste a tag física para gravar "${first.label}"...';
      _addLog('Sessão Web NFC real iniciada.');
      notifyListeners();
      _runWebNfcBatchLoop();
      return;
    }

    if (!_nfcService.isNativeNfcPlatform) {
      _isSessionActive = false;
      _revertWritingToPending();
      _statusBanner =
          'Este navegador (Mac ou Safari iPhone) não libera a antena NFC para sites. Para gravar de verdade: instale o APK no Android, abra este link no Chrome Android ou baixe o CSV para NFC TagWriter no iPhone.';
      _addLog(_statusBanner, isError: true);
      notifyListeners();
      return;
    }

    _statusBanner = _buildPromptMessage();
    _addLog('Sessão NFC em lote iniciada.');
    notifyListeners();

    await _nfcService.startBatchSession(
      getNextMessage: () {
        final item = currentItem;
        if (item == null) return null;
        return NdefEncoder.encodeItem(item);
      },
      getPromptMessage: _buildPromptMessage,
      shouldLockReadOnly: () => _lockReadOnly,
      shouldVerifyAfterWrite: () => _verifyAfterWrite,
      shouldPreventDuplicateUid: () => _preventDuplicateUid,
      getLastWrittenUid: () => _lastWrittenUid,
      getCooldownMs: () => _cooldownMs,
      onTagProcessed: _handleTagOutcome,
      onSessionEnded: (reason, {bool isTimeout = false}) {
        _isSessionActive = false;
        _revertWritingToPending();
        _statusBanner = reason;
        _addLog(reason, isError: isTimeout);
        notifyListeners();
      },
    );
  }

  Future<void> stopBatchWriting() async {
    if (!_isSessionActive) return;
    _isSessionActive = false;
    _revertWritingToPending();
    await _nfcService.stopSession(alertMessageIos: 'Gravação pausada.');
    _statusBanner = 'Sessão pausada. Você pode retomar de onde parou.';
    _addLog('Sessão de gravação pausada.');
    notifyListeners();
  }

  Future<void> _runWebNfcBatchLoop() async {
    while (_isSessionActive) {
      final item = currentItem;
      if (item == null) {
        _isSessionActive = false;
        _statusBanner = 'Lote concluído com sucesso! ($writtenCount/$totalCount)';
        notifyListeners();
        return;
      }

      _statusBanner =
          'Encoste a tag física no celular para gravar "${item.label}" (${currentIndex + 1}/$totalCount)...';
      notifyListeners();

      try {
        final msg = NdefEncoder.encodeItem(item);
        final outcome = await WebNfcBridge.writeMessage(msg);
        if (!_isSessionActive) return;
        _handleTagOutcome(outcome);
        if (!outcome.success) {
          _isSessionActive = false;
          _revertWritingToPending();
          notifyListeners();
          return;
        }
        if (currentItem != null) {
          await Future<void>.delayed(Duration(milliseconds: _cooldownMs));
        }
      } catch (e) {
        _handleTagOutcome(
          TagWriteOutcome(success: false, errorMessage: 'Erro Web NFC: $e'),
        );
        _isSessionActive = false;
        _revertWritingToPending();
        notifyListeners();
        return;
      }
    }
  }

  /// Simulates tapping a physical NFC tag during Simulation Mode.
  void simulateTagTap({bool forceDuplicate = false, int? simulatedMaxBytes}) {
    if (!_isSessionActive) return;
    final item = currentItem;
    if (item == null) return;
    final capBytes = simulatedMaxBytes ?? _simulatedChipBytes;

    try {
      final msg = NdefEncoder.encodeItem(item);
      final uid = forceDuplicate && _lastWrittenUid != null
          ? _lastWrittenUid!
          : _randomNxpUid();

      if (_preventDuplicateUid && _lastWrittenUid == uid) {
        _handleTagOutcome(
          TagWriteOutcome(
            success: false,
            tagUid: uid,
            wasDuplicateUid: true,
            errorMessage:
                'Mesma tag detectada ($uid). Afaste-a e encoste uma nova tag.',
          ),
        );
        return;
      }

      if (msg.byteLength > capBytes) {
        _handleTagOutcome(
          TagWriteOutcome(
            success: false,
            tagUid: uid,
            errorMessage:
                'Conteúdo (${msg.byteLength} B) excede chip simulado ($capBytes B).',
          ),
        );
        return;
      }

      _handleTagOutcome(TagWriteOutcome(success: true, tagUid: uid));
      final inspected = TagInspectionResult(
        uid: uid,
        isWritable: !_lockReadOnly,
        maxSize: capBytes,
        usedBytes: msg.byteLength,
        records: NdefEncoder.decodeMessage(msg),
        technologies: const ['NDEF', 'NfcA / ISO 14443-A', 'MifareUltralight'],
        manufacturer: NfcChipCatalog.identifyManufacturer(uid),
        chipEstimate: NfcChipCatalog.estimateChipModel(
          uidHex: uid,
          maxSize: capBytes,
        ),
        rawMessage: msg,
        scannedAt: DateTime.now(),
        isSimulated: true,
      );
      _recordInspection(inspected);

      if (currentItem == null) {
        _isSessionActive = false;
        _statusBanner =
            'Lote concluído com sucesso! ($writtenCount/$totalCount)';
        _addLog('Lote simulado finalizado.');
      }
      notifyListeners();
    } catch (e) {
      _handleTagOutcome(
        TagWriteOutcome(
          success: false,
          errorMessage: 'Erro ao codificar NDEF: $e',
        ),
      );
    }
  }

  Future<void> startReadSingleTag({bool continuous = false}) async {
    if (_isReadingTag) return;
    _readerError = null;

    if (_simulationMode) {
      final lastWritten = _items.lastWhere(
        (i) => i.status == BatchItemStatus.written,
        orElse: () => _items.isNotEmpty
            ? _items.first
            : NfcBatchItem(
                id: 'demo',
                type: NfcContentType.antiCounterfeit,
                label: 'Selo Demo #000001',
                fields: const {
                  'verifyUrl': 'https://verify.minhamarca.com/check',
                  'batchCode': 'LOTE2026A',
                  'serial': 'SN-000001',
                  'token': 'K8M4P9X2',
                },
              ),
      );
      final msg = NdefEncoder.encodeItem(lastWritten);
      final uid = lastWritten.tagUid ?? _randomNxpUid();
      final capBytes = _simulatedChipBytes;
      final inspected = TagInspectionResult(
        uid: uid,
        isWritable: !_lockReadOnly,
        maxSize: capBytes,
        usedBytes: msg.byteLength,
        records: NdefEncoder.decodeMessage(msg),
        technologies: const ['NDEF', 'NfcA / ISO 14443-A'],
        manufacturer: NfcChipCatalog.identifyManufacturer(uid),
        chipEstimate: NfcChipCatalog.estimateChipModel(
          uidHex: uid,
          maxSize: capBytes,
        ),
        rawMessage: msg,
        scannedAt: DateTime.now(),
        isSimulated: true,
      );
      _recordInspection(inspected);
      notifyListeners();
      return;
    }

    if (!_nfcService.isNativeNfcPlatform && WebNfcBridge.isSupported) {
      _isReadingTag = true;
      notifyListeners();
      try {
        final result = await WebNfcBridge.readSingleTag();
        _isReadingTag = false;
        _recordInspection(result);
        _triggerHaptic(isError: false);
        _readerError = null;
      } catch (e) {
        _isReadingTag = false;
        _readerError = 'Erro na leitura Web NFC: $e';
      }
      notifyListeners();
      return;
    }

    if (!_nfcService.isNativeNfcPlatform) {
      _readerError =
          'Este navegador (Mac ou Safari iPhone) não libera o chip NFC para sites. Para ler tags reais: abra no Chrome do Android, instale o APK Android ou use o app nativo iOS.';
      notifyListeners();
      return;
    }

    _isReadingTag = true;
    _isAuditModeActive = continuous;
    notifyListeners();

    await _nfcService.readTags(
      continuous: continuous,
      onRead: (result) {
        if (!continuous) _isReadingTag = false;
        _recordInspection(result);
        _triggerHaptic(isError: false);
        _readerError = null;
        notifyListeners();
      },
      onError: (err) {
        if (!continuous) _isReadingTag = false;
        _triggerHaptic(isError: true);
        _readerError = err;
        notifyListeners();
      },
      onEnded: () {
        _isReadingTag = false;
        _isAuditModeActive = false;
        notifyListeners();
      },
    );
  }

  Future<void> stopAuditScan() async {
    _isReadingTag = false;
    _isAuditModeActive = false;
    await _nfcService.stopSession(alertMessageIos: 'Auditoria finalizada.');
    notifyListeners();
  }

  Future<void> startUtilityOperation(NfcUtilityMode mode) async {
    _activeUtilityMode = mode;
    _utilityProcessedCount = 0;

    if (_simulationMode || !_nfcService.isNativeNfcPlatform) {
      _utilityStatus =
          'Modo Simulação: clique em "Simular Tag" para testar ${mode.label}.';
      notifyListeners();
      return;
    }

    _utilityStatus = '${mode.label} ativo — aproxime as tags em sequência...';
    notifyListeners();

    await _nfcService.startUtilityBatchSession(
      mode: mode,
      cloneSourceMessage: _lastInspectedTag?.rawMessage,
      onTagProcessed: (outcome) {
        if (outcome.success) {
          _utilityProcessedCount++;
          _triggerHaptic(isError: false);
          _utilityStatus =
              '✓ ${mode.label}: $_utilityProcessedCount tag(s) processada(s) (última UID ${outcome.tagUid ?? '-'})';
          _addLog(_utilityStatus);
        } else {
          _triggerHaptic(isError: true);
          _utilityStatus = outcome.errorMessage ?? 'Erro na tag.';
          _addLog(_utilityStatus, isError: true);
        }
        notifyListeners();
      },
      onSessionEnded: (reason) {
        _activeUtilityMode = null;
        _utilityStatus = reason;
        notifyListeners();
      },
    );
  }

  void simulateUtilityTagTap() {
    if (_activeUtilityMode == null) return;
    _utilityProcessedCount++;
    final uid = _randomNxpUid();
    _utilityStatus =
        '✓ [Simulado] ${_activeUtilityMode!.label}: $_utilityProcessedCount tag(s) (UID $uid)';
    _addLog(_utilityStatus);
    notifyListeners();
  }

  Future<void> stopUtilityOperation() async {
    _activeUtilityMode = null;
    await _nfcService.stopSession(alertMessageIos: 'Operação encerrada.');
    _utilityStatus = 'Operação pausada ($_utilityProcessedCount processadas).';
    notifyListeners();
  }

  void _triggerHaptic({required bool isError}) {
    if (!_hapticsEnabled) return;
    try {
      if (isError) {
        HapticFeedback.heavyImpact();
      } else {
        HapticFeedback.mediumImpact();
      }
    } catch (_) {}
  }

  void _recordInspection(TagInspectionResult result) {
    _lastInspectedTag = result;
    _scanHistory.insert(0, result);
    if (_scanHistory.length > 500) {
      _scanHistory.removeLast();
    }
  }

  String _randomNxpUid() {
    final random = Random();
    final rest = List.generate(
      6,
      (_) => random
          .nextInt(256)
          .toRadixString(16)
          .padLeft(2, '0')
          .toUpperCase(),
    ).join(':');
    return '04:$rest';
  }

  void _handleTagOutcome(TagWriteOutcome outcome) {
    final idx = currentIndex;
    if (idx < 0) return;
    final item = _items[idx];

    if (outcome.success) {
      _sessionWrittenCount++;
      _lastWrittenUid = outcome.tagUid;
      _triggerHaptic(isError: false);
      _items[idx] = item.copyWith(
        status: BatchItemStatus.written,
        tagUid: outcome.tagUid,
        writtenAt: DateTime.now(),
        clearError: true,
      );
      _addLog(
        'Gravada #${idx + 1}: "${item.label}"${_verifyAfterWrite ? ' [Verificada ✓]' : ''}${outcome.tagUid != null ? ' (UID ${outcome.tagUid})' : ''}',
      );
      _markCurrentAsWriting();
      _statusBanner = currentItem != null
          ? '✓ "${item.label}" gravada! Agora aproxime a próxima: "${currentItem!.label}".'
          : '✓ Todas as $totalCount tags da fila foram gravadas!';
    } else if (outcome.wasDuplicateUid) {
      _triggerHaptic(isError: true);
      _statusBanner = outcome.errorMessage ?? 'Mesma tag detectada.';
      _addLog(_statusBanner, isError: true);
    } else {
      _triggerHaptic(isError: true);
      _items[idx] = item.copyWith(
        status: BatchItemStatus.error,
        errorMessage: outcome.errorMessage,
        tagUid: outcome.tagUid,
      );
      _statusBanner =
          'Erro em "${item.label}": ${outcome.errorMessage ?? 'desconhecido'}';
      _addLog(_statusBanner, isError: true);
    }

    _saveToStorage();
    notifyListeners();
  }

  void _markCurrentAsWriting() {
    final idx = currentIndex;
    if (idx >= 0) {
      _items[idx] = _items[idx].copyWith(status: BatchItemStatus.writing);
    }
  }

  void _revertWritingToPending() {
    for (int i = 0; i < _items.length; i++) {
      if (_items[i].status == BatchItemStatus.writing) {
        _items[i] = _items[i].copyWith(status: BatchItemStatus.pending);
      }
    }
  }

  String _buildPromptMessage() {
    final idx = currentIndex;
    final item = currentItem;
    if (item == null) return 'Lote finalizado!';
    return 'Tag ${idx + 1}/$totalCount: ${item.label}\nAproxime a tag NFC...';
  }

  void _addLog(String message, {bool isError = false}) {
    _logs.insert(
      0,
      BatchLogEntry(
        timestamp: DateTime.now(),
        message: message,
        isError: isError,
      ),
    );
    if (_logs.length > 200) {
      _logs.removeLast();
    }
  }

  Future<void> _saveTheme() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_themeKey, _themeMode.name);
    } catch (_) {}
  }

  Future<void> _saveToStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(_items.map((e) => e.toJson()).toList());
      await prefs.setString(_storageKey, encoded);
    } catch (_) {}
  }

  Future<void> _loadFromStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final themeName = prefs.getString(_themeKey);
      if (themeName != null) {
        _themeMode = ThemeMode.values.firstWhere(
          (m) => m.name == themeName,
          orElse: () => ThemeMode.system,
        );
      }
      final raw = prefs.getString(_storageKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw) as List<dynamic>;
      _items
        ..clear()
        ..addAll(
          decoded
              .whereType<Map<dynamic, dynamic>>()
              .map((e) => NfcBatchItem.fromJson(Map<String, dynamic>.from(e))),
        );
    } catch (_) {}
  }
}
