import 'package:flutter/material.dart';

enum NfcContentCategory {
  webSocial('Web & Social'),
  textData('Texto & Dados'),
  communication('Comunicação'),
  network('Conexão & Rede'),
  locationApps('Localização & Apps'),
  advanced('Avançado / Bruto');

  const NfcContentCategory(this.label);
  final String label;
}

class NfcFieldSpec {
  const NfcFieldSpec({
    required this.key,
    required this.label,
    required this.hint,
    this.required = true,
    this.multiline = false,
    this.defaultValue = '',
    this.options,
    this.keyboardType = TextInputType.text,
  });

  final String key;
  final String label;
  final String hint;
  final bool required;
  final bool multiline;
  final String defaultValue;
  final List<String>? options;
  final TextInputType keyboardType;
}

enum NfcContentType {
  url(
    csvKey: 'url',
    name: 'URL / Link Web',
    category: NfcContentCategory.webSocial,
    ndefFormat: 'Well-Known URI (U)',
    compatibility: 'iOS + Android',
    iosAutoOpen: true,
    icon: Icons.link_rounded,
    description: 'Abre qualquer site ou página automaticamente ao aproximar.',
    fields: [
      NfcFieldSpec(
        key: 'url',
        label: 'URL completa',
        hint: 'https://meusite.com/item-{n:3}',
        keyboardType: TextInputType.url,
      ),
    ],
  ),
  text(
    csvKey: 'text',
    name: 'Texto Simples',
    category: NfcContentCategory.textData,
    ndefFormat: 'Well-Known Text (T)',
    compatibility: 'iOS + Android',
    iosAutoOpen: false,
    icon: Icons.notes_rounded,
    description: 'Grava texto livre em UTF-8 com código de idioma (ex.: pt).',
    fields: [
      NfcFieldSpec(
        key: 'text',
        label: 'Texto',
        hint: 'Patrimônio #{n:4}',
        multiline: true,
      ),
      NfcFieldSpec(
        key: 'lang',
        label: 'Idioma (ISO 639-1)',
        hint: 'pt',
        required: false,
        defaultValue: 'pt',
      ),
    ],
  ),
  whatsapp(
    csvKey: 'whatsapp',
    name: 'WhatsApp',
    category: NfcContentCategory.communication,
    ndefFormat: 'Well-Known URI (wa.me)',
    compatibility: 'iOS + Android',
    iosAutoOpen: true,
    icon: Icons.chat_rounded,
    description: 'Abre conversa no WhatsApp com número e mensagem opcional.',
    fields: [
      NfcFieldSpec(
        key: 'phone',
        label: 'Número com DDI + DDD',
        hint: '5511999999999',
        keyboardType: TextInputType.phone,
      ),
      NfcFieldSpec(
        key: 'message',
        label: 'Mensagem inicial (opcional)',
        hint: 'Olá! Vim pela tag #{n}',
        required: false,
        multiline: true,
      ),
    ],
  ),
  phone(
    csvKey: 'phone',
    name: 'Telefone (Chamada)',
    category: NfcContentCategory.communication,
    ndefFormat: 'Well-Known URI (tel:)',
    compatibility: 'iOS + Android',
    iosAutoOpen: true,
    icon: Icons.call_rounded,
    description: 'Inicia discagem telefônica direta para o número gravado.',
    fields: [
      NfcFieldSpec(
        key: 'phone',
        label: 'Número de telefone',
        hint: '+5511999999999',
        keyboardType: TextInputType.phone,
      ),
    ],
  ),
  sms(
    csvKey: 'sms',
    name: 'SMS',
    category: NfcContentCategory.communication,
    ndefFormat: 'Well-Known URI (sms:)',
    compatibility: 'iOS + Android',
    iosAutoOpen: true,
    icon: Icons.sms_rounded,
    description: 'Abre o app de mensagens com destinatário e texto prontos.',
    fields: [
      NfcFieldSpec(
        key: 'phone',
        label: 'Destinatário',
        hint: '+5511999999999',
        keyboardType: TextInputType.phone,
      ),
      NfcFieldSpec(
        key: 'body',
        label: 'Corpo da mensagem',
        hint: 'Check-in tag {n}',
        required: false,
        multiline: true,
      ),
    ],
  ),
  email(
    csvKey: 'email',
    name: 'E-mail',
    category: NfcContentCategory.communication,
    ndefFormat: 'Well-Known URI (mailto:)',
    compatibility: 'iOS + Android',
    iosAutoOpen: true,
    icon: Icons.email_rounded,
    description: 'Abre composição de e-mail com destinatário, assunto e corpo.',
    fields: [
      NfcFieldSpec(
        key: 'to',
        label: 'Para (e-mail)',
        hint: 'contato@empresa.com',
        keyboardType: TextInputType.emailAddress,
      ),
      NfcFieldSpec(
        key: 'subject',
        label: 'Assunto (opcional)',
        hint: 'Contato via Tag #{n}',
        required: false,
      ),
      NfcFieldSpec(
        key: 'body',
        label: 'Mensagem (opcional)',
        hint: 'Olá, gostaria de mais informações.',
        required: false,
        multiline: true,
      ),
    ],
  ),
  vcard(
    csvKey: 'vcard',
    name: 'Contato (vCard)',
    category: NfcContentCategory.communication,
    ndefFormat: 'MIME (text/vcard)',
    compatibility: 'iOS + Android',
    iosAutoOpen: false,
    icon: Icons.contact_page_rounded,
    description: 'Cartão de visita digital padrão vCard 3.0 para salvar contato.',
    fields: [
      NfcFieldSpec(key: 'name', label: 'Nome completo', hint: 'Maria Silva'),
      NfcFieldSpec(
        key: 'phone',
        label: 'Telefone',
        hint: '+5511999999999',
        required: false,
        keyboardType: TextInputType.phone,
      ),
      NfcFieldSpec(
        key: 'email',
        label: 'E-mail',
        hint: 'maria@empresa.com',
        required: false,
        keyboardType: TextInputType.emailAddress,
      ),
      NfcFieldSpec(
        key: 'org',
        label: 'Empresa (opcional)',
        hint: 'Studio Criativo',
        required: false,
      ),
      NfcFieldSpec(
        key: 'title',
        label: 'Cargo (opcional)',
        hint: 'Diretora',
        required: false,
      ),
      NfcFieldSpec(
        key: 'website',
        label: 'Site (opcional)',
        hint: 'https://empresa.com',
        required: false,
        keyboardType: TextInputType.url,
      ),
    ],
  ),
  wifi(
    csvKey: 'wifi',
    name: 'Rede Wi-Fi',
    category: NfcContentCategory.network,
    ndefFormat: 'MIME (application/vnd.wfa.wsc)',
    compatibility: 'Android (nativo) / iOS (leitura)',
    iosAutoOpen: false,
    icon: Icons.wifi_rounded,
    description:
        'Credenciais Wi-Fi no formato padrão WSC/WPS (SSID, senha e segurança).',
    fields: [
      NfcFieldSpec(key: 'ssid', label: 'Nome da Rede (SSID)', hint: 'WiFi_Clientes'),
      NfcFieldSpec(
        key: 'password',
        label: 'Senha',
        hint: 'MinhaSenha123',
        required: false,
      ),
      NfcFieldSpec(
        key: 'auth',
        label: 'Segurança',
        hint: 'WPA2-Personal',
        defaultValue: 'WPA2-Personal',
        options: ['WPA2-Personal', 'WPA-Personal', 'WEP', 'Aberta'],
      ),
    ],
  ),
  location(
    csvKey: 'location',
    name: 'Localização GPS',
    category: NfcContentCategory.locationApps,
    ndefFormat: 'Well-Known URI (geo: / Maps)',
    compatibility: 'iOS + Android',
    iosAutoOpen: true,
    icon: Icons.location_on_rounded,
    description: 'Abre coordenadas geográficas no app de mapas.',
    fields: [
      NfcFieldSpec(
        key: 'lat',
        label: 'Latitude',
        hint: '-1.455833',
        keyboardType: TextInputType.numberWithOptions(signed: true, decimal: true),
      ),
      NfcFieldSpec(
        key: 'lng',
        label: 'Longitude',
        hint: '-48.504444',
        keyboardType: TextInputType.numberWithOptions(signed: true, decimal: true),
      ),
      NfcFieldSpec(
        key: 'mode',
        label: 'Formato',
        hint: 'Maps Universal (iOS + Android)',
        defaultValue: 'Maps Universal (iOS + Android)',
        options: [
          'Maps Universal (iOS + Android)',
          'Apple Maps (iOS)',
          'geo: URI padrão',
        ],
      ),
    ],
  ),
  social(
    csvKey: 'social',
    name: 'Redes Sociais',
    category: NfcContentCategory.webSocial,
    ndefFormat: 'Well-Known URI (U)',
    compatibility: 'iOS + Android',
    iosAutoOpen: true,
    icon: Icons.alternate_email_rounded,
    description: 'Link direto para Instagram, TikTok, YouTube, LinkedIn, X ou Facebook.',
    fields: [
      NfcFieldSpec(
        key: 'platform',
        label: 'Plataforma',
        hint: 'Instagram',
        defaultValue: 'Instagram',
        options: [
          'Instagram',
          'TikTok',
          'YouTube',
          'LinkedIn',
          'X (Twitter)',
          'Facebook',
          'Telegram',
        ],
      ),
      NfcFieldSpec(
        key: 'handle',
        label: 'Usuário / @handle',
        hint: 'meuusuario_{n}',
      ),
    ],
  ),
  pix(
    csvKey: 'pix',
    name: 'Pix (Copia e Cola / Chave)',
    category: NfcContentCategory.textData,
    ndefFormat: 'Well-Known Text (T)',
    compatibility: 'iOS + Android',
    iosAutoOpen: false,
    icon: Icons.pix_rounded,
    description: 'Armazena código Pix Copia e Cola (BR Code) ou chave Pix.',
    fields: [
      NfcFieldSpec(
        key: 'payload',
        label: 'Código Pix Copia e Cola ou Chave',
        hint: '00020126580014BR.GOV.BCB.PIX...',
        multiline: true,
      ),
    ],
  ),
  iosShortcut(
    csvKey: 'shortcut',
    name: 'Atalho do iPhone (Shortcuts)',
    category: NfcContentCategory.locationApps,
    ndefFormat: 'Well-Known URI (shortcuts://)',
    compatibility: 'iOS (iPhone)',
    iosAutoOpen: true,
    icon: Icons.bolt_rounded,
    description: 'Dispara um Atalho específico do app Atalhos do iOS com entrada opcional.',
    fields: [
      NfcFieldSpec(
        key: 'name',
        label: 'Nome exato do Atalho',
        hint: 'Registrar Ponto',
      ),
      NfcFieldSpec(
        key: 'input',
        label: 'Texto de entrada (opcional)',
        hint: 'POSTO-{n:3}',
        required: false,
      ),
    ],
  ),
  facetime(
    csvKey: 'facetime',
    name: 'FaceTime',
    category: NfcContentCategory.communication,
    ndefFormat: 'Well-Known URI (facetime://)',
    compatibility: 'iOS (iPhone)',
    iosAutoOpen: true,
    icon: Icons.video_call_rounded,
    description: 'Inicia chamada FaceTime de vídeo ou áudio no iPhone.',
    fields: [
      NfcFieldSpec(
        key: 'target',
        label: 'Telefone ou Apple ID',
        hint: '+5511999999999',
      ),
      NfcFieldSpec(
        key: 'audioOnly',
        label: 'Tipo de chamada',
        hint: 'Vídeo',
        defaultValue: 'Vídeo',
        options: ['Vídeo', 'Somente Áudio'],
      ),
    ],
  ),
  deepLink(
    csvKey: 'deeplink',
    name: 'Deep Link / URI Customizada',
    category: NfcContentCategory.locationApps,
    ndefFormat: 'Well-Known URI (U)',
    compatibility: 'iOS + Android',
    iosAutoOpen: true,
    icon: Icons.open_in_new_rounded,
    description: 'Qualquer esquema personalizado (spotify://, myapp://, etc.).',
    fields: [
      NfcFieldSpec(
        key: 'uri',
        label: 'URI personalizada',
        hint: 'myapp://abrir/produto/{n:4}',
        keyboardType: TextInputType.url,
      ),
    ],
  ),
  bluetooth(
    csvKey: 'bluetooth',
    name: 'Bluetooth (Emparelhamento)',
    category: NfcContentCategory.network,
    ndefFormat: 'MIME (bluetooth.ep.oob)',
    compatibility: 'Android (nativo) / iOS (leitura)',
    iosAutoOpen: false,
    icon: Icons.bluetooth_rounded,
    description: 'Grava endereço MAC Bluetooth OOB para pareamento rápido.',
    fields: [
      NfcFieldSpec(
        key: 'mac',
        label: 'Endereço MAC (XX:XX:XX:XX:XX:XX)',
        hint: 'AA:BB:CC:DD:EE:FF',
      ),
    ],
  ),
  androidApp(
    csvKey: 'android_app',
    name: 'Abrir App Android (AAR)',
    category: NfcContentCategory.locationApps,
    ndefFormat: 'External (android.com:pkg)',
    compatibility: 'Android',
    iosAutoOpen: false,
    icon: Icons.android_rounded,
    description: 'Android Application Record — abre o app ou a Play Store.',
    fields: [
      NfcFieldSpec(
        key: 'packageName',
        label: 'Package Name',
        hint: 'com.whatsapp',
      ),
    ],
  ),
  mime(
    csvKey: 'mime',
    name: 'MIME / JSON Personalizado',
    category: NfcContentCategory.advanced,
    ndefFormat: 'MIME Media (TNF 0x02)',
    compatibility: 'iOS + Android',
    iosAutoOpen: false,
    icon: Icons.data_object_rounded,
    description: 'Grava qualquer MIME type e conteúdo (ex.: application/json).',
    fields: [
      NfcFieldSpec(
        key: 'mimeType',
        label: 'MIME Type',
        hint: 'application/json',
        defaultValue: 'application/json',
      ),
      NfcFieldSpec(
        key: 'data',
        label: 'Conteúdo (UTF-8)',
        hint: '{"id": {n}, "ativo": true}',
        multiline: true,
      ),
    ],
  ),
  externalRecord(
    csvKey: 'external',
    name: 'Registro Externo (Custom)',
    category: NfcContentCategory.advanced,
    ndefFormat: 'External (TNF 0x04)',
    compatibility: 'iOS + Android',
    iosAutoOpen: false,
    icon: Icons.extension_rounded,
    description: 'Registro NDEF externo personalizado (domínio:tipo + payload).',
    fields: [
      NfcFieldSpec(
        key: 'domain',
        label: 'Domínio',
        hint: 'empresa.com',
      ),
      NfcFieldSpec(
        key: 'type',
        label: 'Tipo',
        hint: 'cracha',
      ),
      NfcFieldSpec(
        key: 'payload',
        label: 'Payload (UTF-8)',
        hint: 'USER-{n:5}',
        multiline: true,
      ),
    ],
  );

  const NfcContentType({
    required this.csvKey,
    required this.name,
    required this.category,
    required this.ndefFormat,
    required this.compatibility,
    required this.iosAutoOpen,
    required this.icon,
    required this.description,
    required this.fields,
  });

  final String csvKey;
  final String name;
  final NfcContentCategory category;
  final String ndefFormat;
  final String compatibility;
  final bool iosAutoOpen;
  final IconData icon;
  final String description;
  final List<NfcFieldSpec> fields;

  static NfcContentType? fromCsvKey(String raw) {
    final normalized = raw.trim().toLowerCase();
    for (final value in NfcContentType.values) {
      if (value.csvKey == normalized || value.name.toLowerCase() == normalized) {
        return value;
      }
    }
    return switch (normalized) {
      'link' || 'uri' || 'web' || 'site' => NfcContentType.url,
      'texto' || 'txt' => NfcContentType.text,
      'zap' || 'wpp' => NfcContentType.whatsapp,
      'tel' || 'telefone' => NfcContentType.phone,
      'mail' || 'mailto' => NfcContentType.email,
      'contato' || 'contact' => NfcContentType.vcard,
      'wi-fi' => NfcContentType.wifi,
      'gps' || 'geo' || 'mapa' || 'maps' => NfcContentType.location,
      'instagram' || 'tiktok' || 'youtube' || 'linkedin' => NfcContentType.social,
      'atalho' || 'shortcuts' => NfcContentType.iosShortcut,
      'aar' || 'app' => NfcContentType.androidApp,
      'json' => NfcContentType.mime,
      _ => null,
    };
  }
}
