import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:nfc_manager/ndef_record.dart';
import 'package:nfc_manager/nfc_manager.dart';
import 'package:nfc_manager/nfc_manager_android.dart';
import 'package:nfc_manager/nfc_manager_ios.dart';
import 'package:nfc_manager_ndef/nfc_manager_ndef.dart';

import 'ndef_encoder.dart';

class TagInspectionResult {
  const TagInspectionResult({
    required this.uid,
    required this.isWritable,
    required this.maxSize,
    required this.records,
    required this.scannedAt,
    this.isSimulated = false,
  });

  final String uid;
  final bool isWritable;
  final int maxSize;
  final List<DecodedRecordPreview> records;
  final DateTime scannedAt;
  final bool isSimulated;
}

class TagWriteOutcome {
  const TagWriteOutcome({
    required this.success,
    this.tagUid,
    this.errorMessage,
    this.wasDuplicateUid = false,
  });

  final bool success;
  final String? tagUid;
  final String? errorMessage;
  final bool wasDuplicateUid;
}

class NfcWriterService {
  bool get isNativeNfcPlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.android);

  Future<NfcAvailability> checkAvailability() async {
    if (!isNativeNfcPlatform) {
      return NfcAvailability.unsupported;
    }
    try {
      return await NfcManager.instance.checkAvailability();
    } catch (_) {
      return NfcAvailability.unsupported;
    }
  }

  /// Starts a continuous sequential batch-writing NFC session.
  ///
  /// - On **iOS**, uses `NfcManagerIos.instance.tagSessionBegin` with
  ///   `invalidateAfterFirstRead: false`, updates the native CoreNFC alert
  ///   banner live, waits [cooldownMs], and calls `tagSessionRestartPolling()`
  ///   to write multiple tags inside the same session without closing the sheet.
  /// - On **Android**, keeps the foreground NFC session active across tags with
  ///   a cooldown guard so consecutive tags are written one by one.
  Future<void> startBatchSession({
    required NdefMessage? Function() getNextMessage,
    required String Function() getPromptMessage,
    required bool Function() shouldLockReadOnly,
    required bool Function() shouldPreventDuplicateUid,
    required String? Function() getLastWrittenUid,
    required int Function() getCooldownMs,
    required void Function(TagWriteOutcome outcome) onTagProcessed,
    required void Function(String reason, {bool isTimeout}) onSessionEnded,
  }) async {
    if (!isNativeNfcPlatform) {
      onSessionEnded(
        'Chip NFC indisponível nesta plataforma. Use o Modo Simulação para testar.',
      );
      return;
    }

    var isBusy = false;
    DateTime? lastHandledAt;

    Future<void> handleDiscoveredTag(NfcTag tag) async {
      if (isBusy) return;
      final now = DateTime.now();
      final cooldown = Duration(milliseconds: getCooldownMs());
      if (lastHandledAt != null && now.difference(lastHandledAt!) < cooldown) {
        return;
      }

      final message = getNextMessage();
      if (message == null) {
        await stopSession(alertMessageIos: 'Lote concluído com sucesso!');
        onSessionEnded('Todas as tags da fila foram gravadas!');
        return;
      }

      isBusy = true;
      try {
        final uid = extractTagUid(tag);
        final lastUid = getLastWrittenUid();
        if (shouldPreventDuplicateUid() &&
            uid != null &&
            uid.isNotEmpty &&
            lastUid == uid) {
          onTagProcessed(
            TagWriteOutcome(
              success: false,
              tagUid: uid,
              wasDuplicateUid: true,
              errorMessage:
                  'Mesma tag detectada ($uid). Afaste-a e aproxime uma nova tag.',
            ),
          );
          if (defaultTargetPlatform == TargetPlatform.iOS) {
            await NfcManagerIos.instance.tagSessionSetAlertMessage(
              alertMessage: 'Afaste a tag já gravada e aproxime a próxima...',
            );
            await Future<void>.delayed(cooldown);
            await NfcManagerIos.instance.tagSessionRestartPolling();
          }
          return;
        }

        final ndef = Ndef.from(tag);
        if (ndef != null) {
          if (!ndef.isWritable) {
            onTagProcessed(
              TagWriteOutcome(
                success: false,
                tagUid: uid,
                errorMessage: 'Tag protegida contra gravação (somente leitura).',
              ),
            );
          } else if (ndef.maxSize > 0 && message.byteLength > ndef.maxSize) {
            onTagProcessed(
              TagWriteOutcome(
                success: false,
                tagUid: uid,
                errorMessage:
                    'Conteúdo (${message.byteLength} B) excede capacidade da tag (${ndef.maxSize} B).',
              ),
            );
          } else {
            await ndef.write(message: message);
            if (shouldLockReadOnly()) {
              await ndef.writeLock();
            }
            lastHandledAt = DateTime.now();
            onTagProcessed(TagWriteOutcome(success: true, tagUid: uid));
          }
        } else if (defaultTargetPlatform == TargetPlatform.android) {
          // On Android, try formatting blank non-NDEF tags automatically.
          final formatable = NdefFormatableAndroid.from(tag);
          if (formatable != null) {
            if (shouldLockReadOnly()) {
              await formatable.formatReadOnly(message);
            } else {
              await formatable.format(message);
            }
            lastHandledAt = DateTime.now();
            onTagProcessed(TagWriteOutcome(success: true, tagUid: uid));
          } else {
            onTagProcessed(
              TagWriteOutcome(
                success: false,
                tagUid: uid,
                errorMessage: 'Tag incompatível com formato NDEF.',
              ),
            );
          }
        } else {
          onTagProcessed(
            TagWriteOutcome(
              success: false,
              tagUid: uid,
              errorMessage: 'Tag incompatível com formato NDEF.',
            ),
          );
        }

        // Check if queue still has pending items
        final hasMore = getNextMessage() != null;
        if (!hasMore) {
          await stopSession(alertMessageIos: 'Todas as tags gravadas!');
          onSessionEnded('Lote concluído com sucesso!');
        } else if (defaultTargetPlatform == TargetPlatform.iOS) {
          await NfcManagerIos.instance.tagSessionSetAlertMessage(
            alertMessage: getPromptMessage(),
          );
          await Future<void>.delayed(cooldown);
          await NfcManagerIos.instance.tagSessionRestartPolling();
        }
      } catch (e) {
        onTagProcessed(
          TagWriteOutcome(
            success: false,
            errorMessage: 'Falha ao gravar: $e',
          ),
        );
        if (defaultTargetPlatform == TargetPlatform.iOS) {
          try {
            await NfcManagerIos.instance.tagSessionSetAlertMessage(
              alertMessage: 'Erro na gravação. Tente aproximar novamente...',
            );
            await Future<void>.delayed(const Duration(milliseconds: 1200));
            await NfcManagerIos.instance.tagSessionRestartPolling();
          } catch (_) {}
        }
      } finally {
        isBusy = false;
      }
    }

    const pollingOptions = {
      NfcPollingOption.iso14443,
      NfcPollingOption.iso15693,
      NfcPollingOption.iso18092,
    };

    if (defaultTargetPlatform == TargetPlatform.iOS) {
      await NfcManagerIos.instance.tagSessionBegin(
        pollingOptions: pollingOptions,
        alertMessage: getPromptMessage(),
        invalidateAfterFirstRead: false,
        didDetectTag: handleDiscoveredTag,
        didInvalidateWithError: (error) {
          final isTimeout = error.code ==
              NfcReaderErrorCodeIos.readerSessionInvalidationErrorSessionTimeout;
          final isCanceled = error.code ==
              NfcReaderErrorCodeIos.readerSessionInvalidationErrorUserCanceled;
          if (isTimeout) {
            onSessionEnded(
              'Tempo da sessão iOS (60s) expirou. Toque em "Continuar Lote" para seguir da próxima tag.',
              isTimeout: true,
            );
          } else if (isCanceled) {
            onSessionEnded('Sessão NFC pausada pelo usuário.');
          } else {
            onSessionEnded('Sessão NFC encerrada: ${error.message}');
          }
        },
      );
    } else {
      await NfcManager.instance.startSession(
        pollingOptions: pollingOptions,
        onDiscovered: handleDiscoveredTag,
      );
    }
  }

  Future<void> stopSession({
    String? alertMessageIos,
    String? errorMessageIos,
  }) async {
    if (!isNativeNfcPlatform) return;
    try {
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        await NfcManagerIos.instance.tagSessionInvalidate(
          alertMessage: alertMessageIos,
          errorMessage: errorMessageIos,
        );
      } else {
        await NfcManager.instance.stopSession();
      }
    } catch (_) {
      // Session already stopped
    }
  }

  /// Reads and decodes a single NFC tag for verification/inspection.
  Future<void> readSingleTag({
    required void Function(TagInspectionResult result) onRead,
    required void Function(String error) onError,
  }) async {
    if (!isNativeNfcPlatform) {
      onError('Leitura real requer iPhone ou Android com NFC.');
      return;
    }

    try {
      await NfcManager.instance.startSession(
        pollingOptions: const {
          NfcPollingOption.iso14443,
          NfcPollingOption.iso15693,
          NfcPollingOption.iso18092,
        },
        alertMessageIos: 'Aproxime uma tag NFC para inspecionar seu conteúdo.',
        invalidateAfterFirstReadIos: true,
        onSessionErrorIos: (err) {
          if (err.code !=
              NfcReaderErrorCodeIos.readerSessionInvalidationErrorUserCanceled) {
            onError(err.message);
          }
        },
        onDiscovered: (NfcTag tag) async {
          try {
            final uid = extractTagUid(tag) ?? 'Desconhecido';
            final ndef = Ndef.from(tag);
            if (ndef == null) {
              await stopSession(errorMessageIos: 'Tag sem suporte a NDEF.');
              onError('Tag detectada (UID: $uid), mas não possui formato NDEF.');
              return;
            }
            final message = ndef.cachedMessage ?? await ndef.read();
            final decoded = message != null
                ? NdefEncoder.decodeMessage(message)
                : const <DecodedRecordPreview>[];
            await stopSession(alertMessageIos: 'Tag lida com sucesso!');
            onRead(
              TagInspectionResult(
                uid: uid,
                isWritable: ndef.isWritable,
                maxSize: ndef.maxSize,
                records: decoded,
                scannedAt: DateTime.now(),
              ),
            );
          } catch (e) {
            await stopSession(errorMessageIos: 'Erro na leitura.');
            onError('Erro ao ler tag: $e');
          }
        },
      );
    } catch (e) {
      onError('Não foi possível iniciar leitura NFC: $e');
    }
  }

  static String? extractTagUid(NfcTag tag) {
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        final androidTag = NfcTagAndroid.from(tag);
        if (androidTag != null && androidTag.id.isNotEmpty) {
          return _bytesToHex(androidTag.id);
        }
      } else if (defaultTargetPlatform == TargetPlatform.iOS) {
        final mifare = MiFareIos.from(tag);
        if (mifare != null && mifare.identifier.isNotEmpty) {
          return _bytesToHex(mifare.identifier);
        }
        final iso7816 = Iso7816Ios.from(tag);
        if (iso7816 != null && iso7816.identifier.isNotEmpty) {
          return _bytesToHex(iso7816.identifier);
        }
        final iso15693 = Iso15693Ios.from(tag);
        if (iso15693 != null && iso15693.identifier.isNotEmpty) {
          return _bytesToHex(iso15693.identifier);
        }
        final felica = FeliCaIos.from(tag);
        if (felica != null && felica.currentIDm.isNotEmpty) {
          return _bytesToHex(felica.currentIDm);
        }
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  static String _bytesToHex(Uint8List bytes) {
    return bytes
        .map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase())
        .join(':');
  }
}
