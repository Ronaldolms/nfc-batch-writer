import 'package:flutter_test/flutter_test.dart';
import 'package:nfc_batch_writer/main.dart';
import 'package:nfc_batch_writer/models/nfc_batch_item.dart';
import 'package:nfc_batch_writer/models/nfc_content_type.dart';
import 'package:nfc_batch_writer/services/csv_batch_service.dart';
import 'package:nfc_batch_writer/services/ndef_encoder.dart';
import 'package:nfc_batch_writer/state/batch_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('NdefEncoder', () {
    test('codifica e decodifica URL com compressão de prefixo https://', () {
      final msg = NdefEncoder.encodeFields(
        NfcContentType.url,
        {'url': 'https://meusite.com/mesa-001'},
      );
      expect(msg.records.length, 1);
      expect(msg.records.first.payload.first, 0x04); // https:// prefix
      final decoded = NdefEncoder.decodeMessage(msg);
      expect(decoded.first.content, 'https://meusite.com/mesa-001');
    });

    test('codifica e decodifica Texto com idioma pt', () {
      final msg = NdefEncoder.encodeFields(
        NfcContentType.text,
        {'text': 'Patrimônio #001', 'lang': 'pt'},
      );
      final decoded = NdefEncoder.decodeMessage(msg);
      expect(decoded.first.typeLabel, 'T (pt)');
      expect(decoded.first.content, 'Patrimônio #001');
    });

    test('codifica e decodifica Wi-Fi WSC TLV binário', () {
      final msg = NdefEncoder.encodeFields(
        NfcContentType.wifi,
        {
          'ssid': 'MinhaRede',
          'password': 'SenhaSecreta123',
          'auth': 'WPA2-Personal',
        },
      );
      final decoded = NdefEncoder.decodeMessage(msg);
      expect(decoded.first.formatLabel, 'MIME Wi-Fi WSC');
      expect(decoded.first.content, contains('MinhaRede'));
      expect(decoded.first.content, contains('SenhaSecreta123'));
    });

    test('codifica e decodifica Bluetooth OOB MAC', () {
      final msg = NdefEncoder.encodeFields(
        NfcContentType.bluetooth,
        {'mac': 'AA:BB:CC:DD:EE:FF'},
      );
      final decoded = NdefEncoder.decodeMessage(msg);
      expect(decoded.first.content, 'MAC: AA:BB:CC:DD:EE:FF');
    });

    test('codifica todos os 18 tipos NDEF sem erro', () {
      final sampleData = <NfcContentType, Map<String, String>>{
        NfcContentType.url: {'url': 'https://exemplo.com'},
        NfcContentType.text: {'text': 'Olá NFC', 'lang': 'pt'},
        NfcContentType.whatsapp: {'phone': '5511999999999', 'message': 'Oi'},
        NfcContentType.phone: {'phone': '+5511999999999'},
        NfcContentType.sms: {'phone': '+5511999999999', 'body': 'Check-in'},
        NfcContentType.email: {
          'to': 'a@b.com',
          'subject': 'Oi',
          'body': 'Teste',
        },
        NfcContentType.vcard: {'name': 'Ana', 'phone': '+5511999999999'},
        NfcContentType.wifi: {
          'ssid': 'Loja',
          'password': '123',
          'auth': 'WPA2-Personal',
        },
        NfcContentType.location: {
          'lat': '-1.45',
          'lng': '-48.50',
          'mode': 'geo: URI padrão',
        },
        NfcContentType.social: {'platform': 'Instagram', 'handle': '@teste'},
        NfcContentType.pix: {'payload': '00020126580014BR.GOV.BCB.PIX'},
        NfcContentType.iosShortcut: {'name': 'Ponto', 'input': 'TAG-1'},
        NfcContentType.facetime: {
          'target': '+5511999999999',
          'audioOnly': 'Vídeo',
        },
        NfcContentType.deepLink: {'uri': 'myapp://item/1'},
        NfcContentType.bluetooth: {'mac': '11:22:33:44:55:66'},
        NfcContentType.androidApp: {'packageName': 'com.whatsapp'},
        NfcContentType.mime: {
          'mimeType': 'application/json',
          'data': '{"ok":true}',
        },
        NfcContentType.externalRecord: {
          'domain': 'empresa.com',
          'type': 'id',
          'payload': '001',
        },
      };

      expect(sampleData.length, NfcContentType.values.length);
      for (final entry in sampleData.entries) {
        final msg = NdefEncoder.encodeFields(entry.key, entry.value);
        expect(msg.records.isNotEmpty, isTrue);
        expect(msg.byteLength, greaterThan(3));
      }
    });
  });

  group('CsvBatchService', () {
    test('gera sequência automática com zero à esquerda {n:3}', () {
      final items = CsvBatchService.generateSequence(
        type: NfcContentType.url,
        labelTemplate: 'Mesa {n:2}',
        fieldTemplates: {'url': 'https://meusite.com/mesa-{n:3}'},
        count: 3,
        startNumber: 5,
        step: 2,
      );

      expect(items.length, 3);
      expect(items[0].label, 'Mesa 05');
      expect(items[0].fields['url'], 'https://meusite.com/mesa-005');
      expect(items[1].fields['url'], 'https://meusite.com/mesa-007');
      expect(items[2].fields['url'], 'https://meusite.com/mesa-009');
    });

    test('importa CSV estruturado e lista simples e exporta de volta', () {
      final parsed = CsvBatchService.parseCsvOrLines(CsvBatchService.sampleCsv);
      expect(parsed.length, 6);
      expect(parsed[0].type, NfcContentType.url);
      expect(parsed[2].type, NfcContentType.whatsapp);
      expect(parsed[3].type, NfcContentType.wifi);

      final plainList = CsvBatchService.parseCsvOrLines(
        'https://a.com/1\nhttps://a.com/2\nCodigo-003',
      );
      expect(plainList.length, 3);
      expect(plainList[0].type, NfcContentType.url);
      expect(plainList[2].type, NfcContentType.text);

      final exported = CsvBatchService.exportToCsv(parsed);
      expect(exported, contains('tipo,titulo'));
      expect(exported, contains('Mesa 01'));
    });

    test('exporta CSV sem cabeçalho no formato NXP TagWriter (iPhone)', () {
      final items = CsvBatchService.parseCsvOrLines(CsvBatchService.sampleCsv);
      final nxp = CsvBatchService.exportToNxpTagWriterCsv(items);

      expect(nxp.exportedCount, 6);
      final lines = nxp.csvContent.trim().split('\n');
      expect(lines.length, 6);
      // Sem cabeçalho
      expect(lines[0], 'LINK,https://meusite.com/cardapio/mesa-01');
      expect(lines[2], startsWith('LINK,https://wa.me/5511999999999?text='));
      expect(lines[3], 'WIFI:T:WPA;S:Loja_Clientes;P:Senha2026;;');
      expect(lines[4], 'TEXT_RECORD,PAT-001,pt');
      // vCard usa fallback para texto e reporta aviso
      expect(nxp.fallbackTextLabels.length, 1);

      final semi = CsvBatchService.exportToNxpTagWriterCsv(
        items.take(2).toList(),
        delimiter: ';',
      );
      expect(semi.csvContent, contains('LINK;https://meusite.com/cardapio/mesa-01'));
    });
  });

  group('BatchController', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('grava lote em sequência no modo simulação e bloqueia UID repetido',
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
      expect(controller.isSessionActive, isTrue);

      controller.simulateTagTap();
      expect(controller.writtenCount, 1);

      // Duplicate UID should be blocked when preventDuplicateUid is true
      controller.simulateTagTap(forceDuplicate: true);
      expect(controller.writtenCount, 1);

      // New distinct tag finishes the batch
      controller.simulateTagTap();
      expect(controller.writtenCount, 2);
      expect(controller.isSessionActive, isFalse);
      expect(controller.items.every((i) => i.status == BatchItemStatus.written),
          isTrue);
    });
  });

  testWidgets('renderiza app principal com tabela de conteúdos',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const NfcBatchWriterApp());
    await tester.pumpAndSettle();

    expect(find.text('Tabela de Conteúdos NFC'), findsOneWidget);
    expect(find.text('URL / Link Web'), findsOneWidget);
    expect(find.text('Importar CSV'), findsOneWidget);
  });
}
