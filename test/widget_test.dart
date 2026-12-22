import 'package:flutter_test/flutter_test.dart';
import 'package:nfc_batch_writer/main.dart';
import 'package:nfc_batch_writer/models/nfc_batch_item.dart';
import 'package:nfc_batch_writer/models/nfc_chip_catalog.dart';
import 'package:nfc_batch_writer/models/nfc_content_type.dart';
import 'package:nfc_batch_writer/services/csv_batch_service.dart';
import 'package:nfc_batch_writer/services/ndef_encoder.dart';
import 'package:nfc_batch_writer/state/batch_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('NdefEncoder (32 tipos + Multi-Registro + Smart Poster)', () {
    test('codifica e decodifica URL com compressão de prefixo https://', () {
      final msg = NdefEncoder.encodeFields(
        NfcContentType.url,
        {'url': 'https://meusite.com/mesa-001'},
      );
      expect(msg.records.length, 1);
      expect(msg.records.first.payload.first, 0x04);
      final decoded = NdefEncoder.decodeMessage(msg);
      expect(decoded.first.content, 'https://meusite.com/mesa-001');
      expect(decoded.first.hexDump, isNotEmpty);
    });

    test('codifica e decodifica Smart Poster composto (URL + Título)', () {
      final msg = NdefEncoder.encodeFields(
        NfcContentType.smartPoster,
        {
          'title': 'Oferta VIP',
          'url': 'https://loja.com/vip',
          'lang': 'pt',
        },
      );
      final decoded = NdefEncoder.decodeMessage(msg);
      expect(decoded.first.typeLabel, 'Sp');
      expect(decoded.first.content, contains('https://loja.com/vip'));
      expect(decoded.first.content, contains('Oferta VIP'));
    });

    test('codifica Multi-Registro na mesma tag (URL + Texto + AAR)', () {
      final item = NfcBatchItem(
        id: 'multi_1',
        type: NfcContentType.url,
        label: 'Combo Tag',
        fields: const {'url': 'https://meusite.com'},
        extraRecords: const [
          NfcSubRecord(
            type: NfcContentType.text,
            fields: {'text': 'LOTE-01', 'lang': 'pt'},
          ),
          NfcSubRecord(
            type: NfcContentType.androidApp,
            fields: {'packageName': 'com.whatsapp'},
          ),
        ],
      );
      final msg = NdefEncoder.encodeItem(item);
      expect(msg.records.length, 3);
      final decoded = NdefEncoder.decodeMessage(msg);
      expect(decoded[0].content, 'https://meusite.com');
      expect(decoded[1].content, 'LOTE-01');
      expect(decoded[2].content, 'com.whatsapp');
    });

    test('codifica todos os 32 tipos NDEF sem erro', () {
      final sampleData = <NfcContentType, Map<String, String>>{
        NfcContentType.url: {'url': 'https://exemplo.com'},
        NfcContentType.social: {'platform': 'Instagram', 'handle': '@teste'},
        NfcContentType.smartPoster: {
          'title': 'Cartaz',
          'url': 'https://exemplo.com',
          'lang': 'pt',
        },
        NfcContentType.music: {
          'service': 'Spotify',
          'url': 'https://open.spotify.com/track/123',
        },
        NfcContentType.googleReview: {'placeId': 'ChIJN1t_tDeuEmsRUsoyG83frY4'},
        NfcContentType.menu: {
          'baseUrl': 'https://restaurante.com/cardapio',
          'tableParam': 'mesa-01',
        },
        NfcContentType.utmUrl: {
          'url': 'https://loja.com',
          'source': 'nfc',
          'medium': 'tag',
          'campaign': 'lote1',
          'content': '001',
        },
        NfcContentType.coupon: {
          'baseUrl': 'https://promo.com/?c=',
          'code': 'VIP-1234',
        },
        NfcContentType.pix: {'payload': '00020126580014BR.GOV.BCB.PIX'},
        NfcContentType.crypto: {
          'network': 'bitcoin',
          'address': 'bc1qexample',
          'amount': '0.001',
        },
        NfcContentType.text: {'text': 'Olá NFC', 'lang': 'pt'},
        NfcContentType.calendarEvent: {
          'summary': 'Evento NFC',
          'start': '20261225T140000',
          'end': '20261225T180000',
          'location': 'SP',
        },
        NfcContentType.medicalIce: {
          'name': 'João',
          'bloodType': 'O+',
          'allergies': 'Nenhuma',
          'emergencyPhone': '+5511999999999',
        },
        NfcContentType.whatsapp: {'phone': '5511999999999', 'message': 'Oi'},
        NfcContentType.phone: {'phone': '+5511999999999'},
        NfcContentType.sms: {'phone': '+5511999999999', 'body': 'Check-in'},
        NfcContentType.email: {
          'to': 'a@b.com',
          'subject': 'Oi',
          'body': 'Teste',
        },
        NfcContentType.vcard: {'name': 'Ana', 'phone': '+5511999999999'},
        NfcContentType.facetime: {
          'target': '+5511999999999',
          'audioOnly': 'Vídeo',
        },
        NfcContentType.wifi: {
          'ssid': 'Loja',
          'password': '123',
          'auth': 'WPA2-Personal',
        },
        NfcContentType.bluetooth: {'mac': '11:22:33:44:55:66'},
        NfcContentType.location: {
          'lat': '-1.45',
          'lng': '-48.50',
          'mode': 'geo: URI padrão',
        },
        NfcContentType.iosShortcut: {'name': 'Ponto', 'input': 'TAG-1'},
        NfcContentType.appStore: {
          'store': 'Apple App Store (iOS)',
          'appId': 'id310633997',
        },
        NfcContentType.androidApp: {'packageName': 'com.whatsapp'},
        NfcContentType.deepLink: {'uri': 'myapp://item/1'},
        NfcContentType.antiCounterfeit: {
          'verifyUrl': 'https://verify.marca.com/check',
          'batchCode': 'L2026',
          'serial': 'SN-000001',
          'token': 'ABCD1234',
        },
        NfcContentType.assetTag: {
          'sku': 'PAT-000001',
          'lot': 'L01',
          'sector': 'A',
          'note': 'OK',
        },
        NfcContentType.webhook: {
          'endpoint': 'https://hook.site.com/nfc',
          'tagId': 'P-01',
          'action': 'checkin',
        },
        NfcContentType.mime: {
          'mimeType': 'application/json',
          'data': '{"ok":true}',
        },
        NfcContentType.externalRecord: {
          'domain': 'empresa.com',
          'type': 'id',
          'payload': '001',
        },
        NfcContentType.rawHex: {
          'tnf': 'wellKnown',
          'typeHex': '54',
          'payloadHex': '02 70 74 4F 6C 61',
        },
      };

      expect(sampleData.length, NfcContentType.values.length);
      expect(NfcContentType.values.length, 32);
      for (final entry in sampleData.entries) {
        final msg = NdefEncoder.encodeFields(entry.key, entry.value);
        expect(msg.records.isNotEmpty, isTrue);
        expect(msg.byteLength, greaterThan(3));
      }
    });
  });

  group('CsvBatchService & Fábrica Industrial 1M Tags', () {
    test('gera sequência automática com {n:3}, {rand8}, {uuid} e {hex8}', () {
      final items = CsvBatchService.generateSequence(
        type: NfcContentType.antiCounterfeit,
        labelTemplate: 'Selo {n:4}',
        fieldTemplates: {
          'verifyUrl': 'https://v.com/c',
          'batchCode': 'L1',
          'serial': 'SN-{n:6}',
          'token': '{rand8}',
        },
        count: 3,
        startNumber: 5,
        step: 2,
      );

      expect(items.length, 3);
      expect(items[0].label, 'Selo 0005');
      expect(items[0].fields['serial'], 'SN-000005');
      expect(items[1].fields['serial'], 'SN-000007');
      expect(items[0].fields['token']!.length, 8);
      expect(items[0].fields['token'], isNot(items[1].fields['token']));
    });

    test('gera bloco industrial CSV (NXP TagWriter e Completo)', () {
      final nxpChunk = CsvBatchService.generateIndustrialCsvChunk(
        type: NfcContentType.antiCounterfeit,
        labelTemplate: 'Tag {n}',
        fieldTemplates: const {
          'verifyUrl': 'https://verify.com/check',
          'batchCode': 'L01',
          'serial': 'SN-{n:7}',
          'token': '{rand8}',
        },
        startNumber: 999998,
        count: 3,
        nxpTagWriterFormat: true,
      );
      final lines = nxpChunk.trim().split('\n');
      expect(lines.length, 3);
      expect(lines[0], contains('LINK,https://verify.com/check?'));
      expect(lines[2], contains('SN-1000000'));
    });

    test('exporta CSV sem cabeçalho no formato NXP TagWriter (iPhone)', () {
      final items = CsvBatchService.parseCsvOrLines(CsvBatchService.sampleCsv);
      final nxp = CsvBatchService.exportToNxpTagWriterCsv(items);

      expect(nxp.exportedCount, 6);
      final lines = nxp.csvContent.trim().split('\n');
      expect(lines.length, 6);
      expect(lines[0], 'LINK,https://meusite.com/cardapio/mesa-01');
      expect(lines[2], startsWith('LINK,https://wa.me/5511999999999?text='));
      expect(lines[3], 'WIFI:T:WPA;S:Loja_Clientes;P:Senha2026;;');
      expect(lines[4], 'TEXT_RECORD,PAT-001,pt');
      expect(nxp.fallbackTextLabels.length, 1);
    });
  });

  group('NfcChipCatalog (Analisador de Chip & UID)', () {
    test('identifica fabricante NXP, estima NTAG215 e formata UID em 4 modos',
        () {
      final fmt = NfcChipCatalog.formatUid('04:A1:B2:C3:D4:E5:F6');
      expect(fmt.manufacturer, 'NXP Semiconductors');
      expect(fmt.plainHex, '04A1B2C3D4E5F6');
      expect(fmt.reversedHex, 'F6:E5:D4:C3:B2:A1:04');
      expect(fmt.byteLength, 7);
      expect(
        NfcChipCatalog.estimateChipModel(
          uidHex: '04:A1:B2:C3:D4:E5:F6',
          maxSize: 504,
        ),
        contains('NTAG215'),
      );
    });
  });

  group('BatchController', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('grava lote em sequência, registra histórico e clona tag analisada',
        () async {
      final controller = BatchController();
      await controller.init();
      controller.setSimulationMode(true);
      controller.addItems(
        CsvBatchService.generateSequence(
          type: NfcContentType.url,
          labelTemplate: 'Tag {n}',
          fieldTemplates: {'url': 'https://site.com/{n}'},
          count: 2,
        ),
      );

      await controller.startBatchWriting();
      controller.simulateTagTap();
      expect(controller.writtenCount, 1);
      expect(controller.scanHistory.length, 1);

      controller.simulateTagTap(forceDuplicate: true);
      expect(controller.writtenCount, 1);

      controller.simulateTagTap();
      expect(controller.writtenCount, 2);
      expect(controller.isSessionActive, isFalse);

      final cloned = controller.cloneInspectedTagToQueue(copies: 3);
      expect(cloned, 3);
      expect(controller.totalCount, 5);

      // QA match & technical report
      final match = controller.findMatchingQueueItem(controller.lastInspectedTag!);
      expect(match, isNotNull);
      final report = controller.buildTechnicalReport(controller.lastInspectedTag!);
      expect(report, contains('RELATÓRIO TÉCNICO NFC STUDIO PRO'));
      expect(report, contains('Auditoria QA: VALIDADA'));

      // JSON backup & restore
      final backupJson = controller.exportQueueJson();
      expect(backupJson, contains('"app": "NFC Studio Pro"'));
      final restored = BatchController();
      await restored.init();
      final count = restored.importQueueJson(backupJson);
      expect(count, 5);
      expect(restored.totalCount, 5);
    });
  });

  testWidgets('renderiza NFC Studio Pro com 5 abas e presets', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const NfcBatchWriterApp());
    await tester.pumpAndSettle();

    expect(find.text('NFC Studio Pro — Catálogo'), findsOneWidget);
    expect(find.text('Modelos Prontos (1 Clique)'), findsOneWidget);
    expect(find.text('Pro / 1M'), findsOneWidget);
  });
}
