import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:nfc_manager/ndef_record.dart';
import 'package:nfc_manager/nfc_manager.dart';
import 'package:nfc_manager/nfc_manager_android.dart';
import 'package:nfc_manager/nfc_manager_ios.dart';
import 'package:nfc_manager_ndef/nfc_manager_ndef.dart';

import '../models/nfc_chip_catalog.dart';
import 'ndef_encoder.dart';

enum NfcUtilityMode {
  clone('Clonar Tag (1 → N)'),
  erase('Apagar / Formatar em Lote'),
  lockReadOnly('Bloquear Somente-Leitura em Lote');

  const NfcUtilityMode(this.label);
  final String label;
}

class TagInspectionResult {
  const TagInspectionResult({
    required this.uid,
    required this.isWritable,
    required this.maxSize,
    required this.records,
    required this.scannedAt,
    this.technologies = const [],
    this.manufacturer = 'Desconhecido',
    this.chipEstimate = 'Tag NFC',
    this.usedBytes = 0,
    this.rawMessage,
    this.isSimulated = false,
  });

  final String uid;
  final bool isWritable;
  final int maxSize;
  final List<DecodedRecordPreview> records;
  final DateTime scannedAt;
  final List<String> technologies;
  final String manufacturer;
  final String chipEstimate;
  final int usedBytes;
  final NdefMessage? rawMessage;
  final bool isSimulated;

  double get usageRatio =>
      maxSize <= 0 ? 0 : (usedBytes / maxSize).clamp(0.0, 1.0);
  int get freeBytes => (maxSize - usedBytes).clamp(0, maxSize);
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
  Future<void> startBatchSession({
    required NdefMessage? Function() getNextMessage,
    required String Function() getPromptMessage,
    required bool Function() shouldLockReadOnly,
    required bool Function() shouldVerifyAfterWrite,
    required bool Function() shouldPreventDuplicateUid,
    required String? Function() getLastWrittenUid,
    required int Function() getCooldownMs,
    required void Function(TagWriteOutcome outcome) onTagProcessed,
    required void Function(String reason, {bool isTimeout}) onSessionEnded,
  }) async {
    if (!isNativeNfcPlatform) {
      onSessionEnded(
        'Chip NFC indisponível nesta plataforma. Use o Modo Simulação ou exporte CSV para NXP TagWriter.',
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
            if (shouldVerifyAfterWrite()) {
              final readBack = await ndef.read();
              if (readBack == null || !_messagesMatch(message, readBack)) {
                onTagProcessed(
                  TagWriteOutcome(
                    success: false,
                    tagUid: uid,
                    errorMessage:
                        'Falha na verificação pós-gravação: dados lidos diferem do esperado.',
                  ),
                );
                return;
              }
            }
            if (shouldLockReadOnly()) {
              await ndef.writeLock();
            }
            lastHandledAt = DateTime.now();
            onTagProcessed(TagWriteOutcome(success: true, tagUid: uid));
          }
        } else if (defaultTargetPlatform == TargetPlatform.android) {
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

  /// Starts a continuous Pro utility session: Clone 1->N, Batch Erase, or Batch Lock.
  Future<void> startUtilityBatchSession({
    required NfcUtilityMode mode,
    NdefMessage? cloneSourceMessage,
    required void Function(TagWriteOutcome outcome) onTagProcessed,
    required void Function(String reason) onSessionEnded,
  }) async {
    if (!isNativeNfcPlatform) {
      onSessionEnded('Modo nativo requer iPhone ou Android com NFC.');
      return;
    }
    if (mode == NfcUtilityMode.clone && cloneSourceMessage == null) {
      onSessionEnded('Leia primeiro uma tag modelo antes de clonar.');
      return;
    }

    String? lastUid;
    var isBusy = false;

    Future<void> handleTag(NfcTag tag) async {
      if (isBusy) return;
      isBusy = true;
      try {
        final uid = extractTagUid(tag);
        if (uid != null && uid == lastUid) {
          onTagProcessed(
            TagWriteOutcome(
              success: false,
              tagUid: uid,
              wasDuplicateUid: true,
              errorMessage: 'Mesma tag ($uid). Encoste a próxima tag.',
            ),
          );
          if (defaultTargetPlatform == TargetPlatform.iOS) {
            await Future<void>.delayed(const Duration(milliseconds: 1200));
            await NfcManagerIos.instance.tagSessionRestartPolling();
          }
          return;
        }

        final ndef = Ndef.from(tag);
        if (ndef == null) {
          onTagProcessed(
            TagWriteOutcome(
              success: false,
              tagUid: uid,
              errorMessage: 'Tag sem suporte NDEF.',
            ),
          );
        } else if (!ndef.isWritable) {
          onTagProcessed(
            TagWriteOutcome(
              success: false,
              tagUid: uid,
              errorMessage: 'Tag bloqueada (somente leitura).',
            ),
          );
        } else {
          switch (mode) {
            case NfcUtilityMode.clone:
              await ndef.write(message: cloneSourceMessage!);
            case NfcUtilityMode.erase:
              await ndef.write(message: NdefEncoder.createEmptyMessage());
            case NfcUtilityMode.lockReadOnly:
              await ndef.writeLock();
          }
          lastUid = uid;
          onTagProcessed(TagWriteOutcome(success: true, tagUid: uid));
        }

        if (defaultTargetPlatform == TargetPlatform.iOS) {
          await NfcManagerIos.instance.tagSessionSetAlertMessage(
            alertMessage: '✓ Sucesso! Aproxime a próxima tag...',
          );
          await Future<void>.delayed(const Duration(milliseconds: 1200));
          await NfcManagerIos.instance.tagSessionRestartPolling();
        }
      } catch (e) {
        onTagProcessed(
          TagWriteOutcome(success: false, errorMessage: 'Erro: $e'),
        );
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
        alertMessage: '${mode.label}: aproxime a tag NFC...',
        invalidateAfterFirstRead: false,
        didDetectTag: handleTag,
        didInvalidateWithError: (error) =>
            onSessionEnded('Sessão encerrada: ${error.message}'),
      );
    } else {
      await NfcManager.instance.startSession(
        pollingOptions: pollingOptions,
        onDiscovered: handleTag,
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
    } catch (_) {}
  }

  /// Reads and deeply analyzes a single NFC tag (or continuous audit scan if [continuous] is true).
  Future<void> readTags({
    bool continuous = false,
    required void Function(TagInspectionResult result) onRead,
    required void Function(String error) onError,
    void Function()? onEnded,
  }) async {
    if (!isNativeNfcPlatform) {
      onError('Leitura real requer iPhone ou Android com NFC.');
      return;
    }

    var isBusy = false;

    Future<void> handleRead(NfcTag tag) async {
      if (isBusy) return;
      isBusy = true;
      try {
        final uid = extractTagUid(tag) ?? 'Desconhecido';
        final techs = extractTechnologies(tag);
        final ndef = Ndef.from(tag);
        if (ndef == null) {
          final partial = TagInspectionResult(
            uid: uid,
            isWritable: false,
            maxSize: 0,
            records: const [],
            scannedAt: DateTime.now(),
            technologies: techs,
            manufacturer: NfcChipCatalog.identifyManufacturer(uid),
            chipEstimate: NfcChipCatalog.estimateChipModel(
              uidHex: uid,
              maxSize: 0,
              technologies: techs,
            ),
            usedBytes: 0,
          );
          if (!continuous) {
            await stopSession(alertMessageIos: 'Tag detectada (sem NDEF).');
          }
          onRead(partial);
          return;
        }

        final message = ndef.cachedMessage ?? await ndef.read();
        final decoded = message != null
            ? NdefEncoder.decodeMessage(message)
            : const <DecodedRecordPreview>[];
        final used = message?.byteLength ?? 0;

        final result = TagInspectionResult(
          uid: uid,
          isWritable: ndef.isWritable,
          maxSize: ndef.maxSize,
          records: decoded,
          scannedAt: DateTime.now(),
          technologies: techs,
          manufacturer: NfcChipCatalog.identifyManufacturer(uid),
          chipEstimate: NfcChipCatalog.estimateChipModel(
            uidHex: uid,
            maxSize: ndef.maxSize,
            technologies: techs,
          ),
          usedBytes: used,
          rawMessage: message,
        );

        if (!continuous) {
          await stopSession(alertMessageIos: 'Tag analisada com sucesso!');
        } else if (defaultTargetPlatform == TargetPlatform.iOS) {
          await NfcManagerIos.instance.tagSessionSetAlertMessage(
            alertMessage: '✓ Lida ($uid)! Aproxime a próxima...',
          );
          await Future<void>.delayed(const Duration(milliseconds: 1000));
          await NfcManagerIos.instance.tagSessionRestartPolling();
        }
        onRead(result);
      } catch (e) {
        if (!continuous) {
          await stopSession(errorMessageIos: 'Erro na leitura.');
        }
        onError('Erro ao ler tag: $e');
      } finally {
        isBusy = false;
      }
    }

    const pollingOptions = {
      NfcPollingOption.iso14443,
      NfcPollingOption.iso15693,
      NfcPollingOption.iso18092,
    };

    try {
      if (continuous && defaultTargetPlatform == TargetPlatform.iOS) {
        await NfcManagerIos.instance.tagSessionBegin(
          pollingOptions: pollingOptions,
          alertMessage: 'Auditoria contínua: aproxime as tags em sequência...',
          invalidateAfterFirstRead: false,
          didDetectTag: handleRead,
          didInvalidateWithError: (_) => onEnded?.call(),
        );
      } else {
        await NfcManager.instance.startSession(
          pollingOptions: pollingOptions,
          alertMessageIos: 'Aproxime uma tag NFC para análise profunda.',
          invalidateAfterFirstReadIos: !continuous,
          onSessionErrorIos: (err) {
            if (err.code !=
                NfcReaderErrorCodeIos
                    .readerSessionInvalidationErrorUserCanceled) {
              onError(err.message);
            }
            onEnded?.call();
          },
          onDiscovered: handleRead,
        );
      }
    } catch (e) {
      onError('Não foi possível iniciar leitura NFC: $e');
      onEnded?.call();
    }
  }

  static List<String> extractTechnologies(NfcTag tag) {
    final techs = <String>[];
    try {
      if (Ndef.from(tag) != null) techs.add('NDEF');
      if (defaultTargetPlatform == TargetPlatform.android) {
        final androidTag = NfcTagAndroid.from(tag);
        if (androidTag != null) {
          techs.addAll(
            androidTag.techList.map((t) => t.split('.').last),
          );
        }
      } else if (defaultTargetPlatform == TargetPlatform.iOS) {
        if (MiFareIos.from(tag) != null) techs.add('MiFare / ISO14443-A');
        if (Iso7816Ios.from(tag) != null) techs.add('ISO7816 (Type 4)');
        if (Iso15693Ios.from(tag) != null) techs.add('ISO15693 (Type 5)');
        if (FeliCaIos.from(tag) != null) techs.add('FeliCa (Type 3)');
      }
    } catch (_) {}
    return techs.toSet().toList();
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

  static bool _messagesMatch(NdefMessage a, NdefMessage b) {
    if (a.records.length != b.records.length) return false;
    for (int i = 0; i < a.records.length; i++) {
      final ra = a.records[i];
      final rb = b.records[i];
      if (ra.typeNameFormat != rb.typeNameFormat) return false;
      if (!listEquals(ra.type, rb.type)) return false;
      if (!listEquals(ra.payload, rb.payload)) return false;
    }
    return true;
  }

  static String _bytesToHex(Uint8List bytes) {
    return bytes
        .map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase())
        .join(':');
  }
}
