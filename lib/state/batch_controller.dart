import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:nfc_manager/nfc_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/nfc_batch_item.dart';
import '../models/nfc_content_type.dart';
import '../services/csv_batch_service.dart';
import '../services/ndef_encoder.dart';
import '../services/nfc_writer_service.dart';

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

class BatchController extends ChangeNotifier {
  BatchController({NfcWriterService? nfcService})
      : _nfcService = nfcService ?? NfcWriterService();

  static const _storageKey = 'nfc_batch_queue_v1';

  final NfcWriterService _nfcService;
  final List<NfcBatchItem> _items = [];
  final List<BatchLogEntry> _logs = [];

  NfcAvailability _nfcAvailability = NfcAvailability.unsupported;
  bool _isSessionActive = false;
  bool _simulationMode = false;
  bool _preventDuplicateUid = true;
  bool _lockReadOnly = false;
  int _cooldownMs = 1500;
  String? _lastWrittenUid;
  String _statusBanner = 'Pronto para iniciar a gravação em lote.';
  TagInspectionResult? _lastInspectedTag;
  bool _isReadingTag = false;
  String? _readerError;

  List<NfcBatchItem> get items => List.unmodifiable(_items);
  List<BatchLogEntry> get logs => List.unmodifiable(_logs);
  NfcAvailability get nfcAvailability => _nfcAvailability;
  bool get isSessionActive => _isSessionActive;
  bool get simulationMode => _simulationMode;
  bool get preventDuplicateUid => _preventDuplicateUid;
  bool get lockReadOnly => _lockReadOnly;
  int get cooldownMs => _cooldownMs;
  String? get lastWrittenUid => _lastWrittenUid;
  String get statusBanner => _statusBanner;
  TagInspectionResult? get lastInspectedTag => _lastInspectedTag;
  bool get isReadingTag => _isReadingTag;
  String? get readerError => _readerError;
  bool get isNativeNfcPlatform => _nfcService.isNativeNfcPlatform;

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
    if (_nfcAvailability != NfcAvailability.enabled) {
      _simulationMode = !_nfcService.isNativeNfcPlatform;
    }
    await _loadFromStorage();
    notifyListeners();
  }

  Future<void> refreshNfcAvailability() async {
    _nfcAvailability = await _nfcService.checkAvailability();
    notifyListeners();
  }

  void setSimulationMode(bool enabled) {
    _simulationMode = enabled;
    notifyListeners();
  }

  void setPreventDuplicateUid(bool enabled) {
    _preventDuplicateUid = enabled;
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

  int importFromCsvText(
    String rawText, {
    NfcContentType fallbackType = NfcContentType.text,
  }) {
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
    _lastWrittenUid = null;

    if (_simulationMode || !_nfcService.isNativeNfcPlatform) {
      _statusBanner =
          'Modo Simulação ativo — clique em "Simular Encostar Tag" para gravar "${first.label}".';
      _addLog('Sessão de gravação em lote iniciada (Simulação).');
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

  /// Simulates tapping a physical NFC tag during Simulation Mode (for testing on Mac/Web).
  void simulateTagTap({bool forceDuplicate = false, int simulatedMaxBytes = 144}) {
    if (!_isSessionActive) return;
    final item = currentItem;
    if (item == null) return;

    try {
      final msg = NdefEncoder.encodeItem(item);
      final random = Random();
      final uid = forceDuplicate && _lastWrittenUid != null
          ? _lastWrittenUid!
          : List.generate(
              7,
              (_) => random
                  .nextInt(256)
                  .toRadixString(16)
                  .padLeft(2, '0')
                  .toUpperCase(),
            ).join(':');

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

      if (msg.byteLength > simulatedMaxBytes) {
        _handleTagOutcome(
          TagWriteOutcome(
            success: false,
            tagUid: uid,
            errorMessage:
                'Conteúdo (${msg.byteLength} B) excede tag simulada ($simulatedMaxBytes B).',
          ),
        );
        return;
      }

      _handleTagOutcome(TagWriteOutcome(success: true, tagUid: uid));
      // Save simulated tag as last inspected for convenience
      _lastInspectedTag = TagInspectionResult(
        uid: uid,
        isWritable: !_lockReadOnly,
        maxSize: simulatedMaxBytes,
        records: NdefEncoder.decodeMessage(msg),
        scannedAt: DateTime.now(),
        isSimulated: true,
      );

      if (currentItem == null) {
        _isSessionActive = false;
        _statusBanner = 'Lote concluído com sucesso! ($writtenCount/$totalCount)';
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

  Future<void> startReadSingleTag() async {
    if (_isReadingTag) return;
    _readerError = null;
    if (_simulationMode || !_nfcService.isNativeNfcPlatform) {
      // Inspect last written item in simulation mode if available
      final lastWritten = _items.lastWhere(
        (i) => i.status == BatchItemStatus.written,
        orElse: () => _items.isNotEmpty
            ? _items.first
            : NfcBatchItem(
                id: 'demo',
                type: NfcContentType.url,
                label: 'Demo Tag',
                fields: const {'url': 'https://exemplo.com/tag-001'},
              ),
      );
      final msg = NdefEncoder.encodeItem(lastWritten);
      _lastInspectedTag = TagInspectionResult(
        uid: lastWritten.tagUid ?? '04:A1:B2:C3:D4:E5:F6',
        isWritable: !_lockReadOnly,
        maxSize: 504,
        records: NdefEncoder.decodeMessage(msg),
        scannedAt: DateTime.now(),
        isSimulated: true,
      );
      notifyListeners();
      return;
    }

    _isReadingTag = true;
    notifyListeners();

    await _nfcService.readSingleTag(
      onRead: (result) {
        _isReadingTag = false;
        _lastInspectedTag = result;
        _readerError = null;
        notifyListeners();
      },
      onError: (err) {
        _isReadingTag = false;
        _readerError = err;
        notifyListeners();
      },
    );
  }

  void _handleTagOutcome(TagWriteOutcome outcome) {
    final idx = currentIndex;
    if (idx < 0) return;
    final item = _items[idx];

    if (outcome.success) {
      _lastWrittenUid = outcome.tagUid;
      _items[idx] = item.copyWith(
        status: BatchItemStatus.written,
        tagUid: outcome.tagUid,
        writtenAt: DateTime.now(),
        clearError: true,
      );
      _addLog(
        'Gravada #${idx + 1}: "${item.label}"${outcome.tagUid != null ? ' (UID ${outcome.tagUid})' : ''}',
      );
      _markCurrentAsWriting();
      _statusBanner = currentItem != null
          ? '✓ "${item.label}" gravada! Agora aproxime a próxima: "${currentItem!.label}".'
          : '✓ Todas as $totalCount tags da fila foram gravadas!';
    } else if (outcome.wasDuplicateUid) {
      _statusBanner = outcome.errorMessage ?? 'Mesma tag detectada.';
      _addLog(_statusBanner, isError: true);
    } else {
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
    if (_logs.length > 100) {
      _logs.removeLast();
    }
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
