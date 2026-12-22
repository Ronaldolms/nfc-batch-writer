import 'package:flutter/material.dart';

enum NfcContentCategory {
  pokerGames('Poker & Jogos'),
  webSocial('Web & Social'),
  businessMarketing('Negócios & Marketing'),
  textData('Texto & Dados'),
  communication('Comunicação'),
  network('Conexão & Rede'),
  locationApps('Localização & Apps'),
  industrySecurity('Indústria & Segurança'),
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
  // === POKER & JOGOS ===
  pokerCard(
    csvKey: 'poker_card',
    name: 'Carta de Poker NFC (♠♥♦♣)',
    category: NfcContentCategory.pokerGames,
    ndefFormat: 'Compact PKR (16 B)',
    compatibility: 'iOS + Android + Mesa Poker',
    iosAutoOpen: false,
    icon: Icons.style_rounded,
    description:
        'Etiqueta ultrarrápida para cartas de baralho NFC (ex.: PKR:DECK01:AS).',
    fields: [
      NfcFieldSpec(
        key: 'deckId',
        label: 'ID do Baralho / Mesa',
        hint: 'DECK01',
        defaultValue: 'DECK01',
      ),
      NfcFieldSpec(
        key: 'rank',
        label: 'Valor da Carta',
        hint: 'A',
        defaultValue: 'A',
        options: [
          'A', 'K', 'Q', 'J', '10', '9', '8', '7', '6', '5', '4', '3', '2',
        ],
      ),
      NfcFieldSpec(
        key: 'suit',
        label: 'Naipe',
        hint: '♠ Espadas (S)',
        defaultValue: '♠ Espadas (S)',
        options: [
          '♠ Espadas (S)',
          '♥ Copas (H)',
          '♦ Ouros (D)',
          '♣ Paus (C)',
        ],
      ),
    ],
  ),
  pokerChip(
    csvKey: 'poker_chip',
    name: 'Ficha de Poker / Cassino NFC',
    category: NfcContentCategory.pokerGames,
    ndefFormat: 'Compact CHIP + Anti-Fraude',
    compatibility: 'iOS + Android + Mesa Poker',
    iosAutoOpen: false,
    icon: Icons.monetization_on_rounded,
    description:
        'Grava valor da ficha, clube, serial {n:5} e token anti-falsificação {rand6}.',
    fields: [
      NfcFieldSpec(
        key: 'clubId',
        label: 'Clube / Torneio',
        hint: 'CLUB01',
        defaultValue: 'CLUB01',
      ),
      NfcFieldSpec(
        key: 'value',
        label: 'Valor da Ficha',
        hint: '100',
        defaultValue: '100',
        options: ['5', '10', '25', '100', '500', '1000', '5000', '25000'],
      ),
      NfcFieldSpec(
        key: 'serial',
        label: 'Serial ({n:5})',
        hint: 'SN{n:5}',
        defaultValue: 'SN{n:5}',
      ),
      NfcFieldSpec(
        key: 'token',
        label: 'Token Anti-Fraude ({rand6})',
        hint: '{rand6}',
        defaultValue: '{rand6}',
        required: false,
      ),
    ],
  ),
  pokerPlayer(
    csvKey: 'poker_player',
    name: 'Cartão de Jogador / Assento Poker',
    category: NfcContentCategory.pokerGames,
    ndefFormat: 'Well-Known Text (SEAT)',
    compatibility: 'iOS + Android + Mesa Poker',
    iosAutoOpen: false,
    icon: Icons.badge_rounded,
    description:
        'Crachá NFC do jogador: mesa, assento, nome e buy-in inicial.',
    fields: [
      NfcFieldSpec(
        key: 'tableId',
        label: 'Mesa / Torneio',
        hint: 'MESA-01',
        defaultValue: 'MESA-01',
      ),
      NfcFieldSpec(
        key: 'seat',
        label: 'Assento',
        hint: 'P{n:2}',
        defaultValue: 'P{n:2}',
      ),
      NfcFieldSpec(
        key: 'playerName',
        label: 'Nome do Jogador',
        hint: 'Jogador {n}',
        defaultValue: 'Jogador {n}',
      ),
      NfcFieldSpec(
        key: 'buyIn',
        label: 'Buy-in / Stack Inicial',
        hint: '10000',
        defaultValue: '10000',
        keyboardType: TextInputType.number,
      ),
    ],
  ),
  gameItem(
    csvKey: 'game_item',
    name: 'Jogo / RPG / Caça ao Tesouro',
    category: NfcContentCategory.pokerGames,
    ndefFormat: 'MIME (application/json)',
    compatibility: 'iOS + Android',
    iosAutoOpen: false,
    icon: Icons.sports_esports_rounded,
    description:
        'Cartas colecionáveis, peças de tabuleiro, itens RPG e pistas interativas.',
    fields: [
      NfcFieldSpec(key: 'game', label: 'Nome do Jogo', hint: 'Aventura NFC'),
      NfcFieldSpec(
        key: 'itemName',
        label: 'Nome do Item / Carta',
        hint: 'Espada Lendária #{n}',
      ),
      NfcFieldSpec(
        key: 'rarity',
        label: 'Raridade',
        hint: 'Épico',
        defaultValue: 'Raro',
        options: ['Comum', 'Raro', 'Épico', 'Lendário', 'Mítico'],
      ),
      NfcFieldSpec(
        key: 'power',
        label: 'Pontos / Poder / Ação',
        hint: '100',
        defaultValue: '100',
      ),
    ],
  ),

  // === WEB & SOCIAL ===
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
  social(
    csvKey: 'social',
    name: 'Redes Sociais',
    category: NfcContentCategory.webSocial,
    ndefFormat: 'Well-Known URI (U)',
    compatibility: 'iOS + Android',
    iosAutoOpen: true,
    icon: Icons.alternate_email_rounded,
    description:
        'Link direto para Instagram, TikTok, YouTube, LinkedIn, X, Facebook ou Telegram.',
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
          'Threads',
          'Pinterest',
        ],
      ),
      NfcFieldSpec(
        key: 'handle',
        label: 'Usuário / @handle ou URL',
        hint: 'meuusuario_{n}',
      ),
    ],
  ),
  smartPoster(
    csvKey: 'smart_poster',
    name: 'Smart Poster (Título + URL)',
    category: NfcContentCategory.webSocial,
    ndefFormat: 'Well-Known Sp (U + T)',
    compatibility: 'iOS + Android',
    iosAutoOpen: true,
    icon: Icons.campaign_rounded,
    description:
        'Registro composto oficial NFC Forum com URL + título multilíngue na mesma tag.',
    fields: [
      NfcFieldSpec(
        key: 'title',
        label: 'Título do Cartaz',
        hint: 'Promoção Loja #{n}',
      ),
      NfcFieldSpec(
        key: 'url',
        label: 'URL de destino',
        hint: 'https://meusite.com/promo-{n:3}',
        keyboardType: TextInputType.url,
      ),
      NfcFieldSpec(
        key: 'lang',
        label: 'Idioma',
        hint: 'pt',
        required: false,
        defaultValue: 'pt',
      ),
    ],
  ),
  music(
    csvKey: 'music',
    name: 'Música / Podcast / Vídeo',
    category: NfcContentCategory.webSocial,
    ndefFormat: 'Well-Known URI (U)',
    compatibility: 'iOS + Android',
    iosAutoOpen: true,
    icon: Icons.music_note_rounded,
    description:
        'Abre faixa, álbum, playlist ou episódio no Spotify, Apple Music, YouTube Music ou Deezer.',
    fields: [
      NfcFieldSpec(
        key: 'service',
        label: 'Plataforma',
        hint: 'Spotify',
        defaultValue: 'Spotify',
        options: [
          'Spotify',
          'Apple Music',
          'YouTube Music',
          'Deezer',
          'SoundCloud',
          'Link Direto',
        ],
      ),
      NfcFieldSpec(
        key: 'url',
        label: 'URL ou ID do conteúdo',
        hint: 'https://open.spotify.com/track/...',
        keyboardType: TextInputType.url,
      ),
    ],
  ),

  // === NEGÓCIOS & MARKETING ===
  googleReview(
    csvKey: 'google_review',
    name: 'Avaliação Google (Reviews)',
    category: NfcContentCategory.businessMarketing,
    ndefFormat: 'Well-Known URI (Google)',
    compatibility: 'iOS + Android',
    iosAutoOpen: true,
    icon: Icons.star_rate_rounded,
    description:
        'Abre direto a janela de 5 estrelas no Google para placas de balcão e atendimento.',
    fields: [
      NfcFieldSpec(
        key: 'placeId',
        label: 'Google Place ID ou Link de Avaliação',
        hint: 'ChIJ... ou https://g.page/r/.../review',
        keyboardType: TextInputType.url,
      ),
    ],
  ),
  menu(
    csvKey: 'menu',
    name: 'Cardápio Digital / Mesa',
    category: NfcContentCategory.businessMarketing,
    ndefFormat: 'Well-Known URI (U)',
    compatibility: 'iOS + Android',
    iosAutoOpen: true,
    icon: Icons.restaurant_menu_rounded,
    description:
        'Ideal para restaurantes e bares: associa cada tag a uma mesa/comanda numerada.',
    fields: [
      NfcFieldSpec(
        key: 'baseUrl',
        label: 'URL base do cardápio',
        hint: 'https://meurestaurante.com/cardapio',
        keyboardType: TextInputType.url,
      ),
      NfcFieldSpec(
        key: 'tableParam',
        label: 'Parâmetro / Número da Mesa',
        hint: 'mesa-{n:2}',
        defaultValue: 'mesa-{n:2}',
      ),
    ],
  ),
  utmUrl(
    csvKey: 'utm_url',
    name: 'Link com UTM / Campanha',
    category: NfcContentCategory.businessMarketing,
    ndefFormat: 'Well-Known URI (UTM)',
    compatibility: 'iOS + Android',
    iosAutoOpen: true,
    icon: Icons.analytics_rounded,
    description:
        'Adiciona parâmetros UTM automáticos para medir cada lote no Google Analytics.',
    fields: [
      NfcFieldSpec(
        key: 'url',
        label: 'URL de destino',
        hint: 'https://minhaloja.com/oferta',
        keyboardType: TextInputType.url,
      ),
      NfcFieldSpec(
        key: 'source',
        label: 'utm_source',
        hint: 'nfc',
        defaultValue: 'nfc',
      ),
      NfcFieldSpec(
        key: 'medium',
        label: 'utm_medium',
        hint: 'tag_fisica',
        defaultValue: 'tag_fisica',
      ),
      NfcFieldSpec(
        key: 'campaign',
        label: 'utm_campaign',
        hint: 'lote_{n:4}',
        defaultValue: 'campanha_nfc',
      ),
      NfcFieldSpec(
        key: 'content',
        label: 'utm_content (opcional)',
        hint: 'tag_{n:6}',
        required: false,
      ),
    ],
  ),
  coupon(
    csvKey: 'coupon',
    name: 'Cupom / Sorteio / Resgate',
    category: NfcContentCategory.businessMarketing,
    ndefFormat: 'Well-Known URI / Text',
    compatibility: 'iOS + Android',
    iosAutoOpen: true,
    icon: Icons.confirmation_number_rounded,
    description:
        'Gera links ou códigos únicos ({rand8} / {uuid}) para cupons, brindes e raspadinhas NFC.',
    fields: [
      NfcFieldSpec(
        key: 'baseUrl',
        label: 'URL de resgate (vazio = só texto)',
        hint: 'https://promo.site.com/resgatar?code=',
        required: false,
        keyboardType: TextInputType.url,
      ),
      NfcFieldSpec(
        key: 'code',
        label: 'Código do Cupom (suporta {rand8}, {n:5})',
        hint: 'VIP-{rand8}',
        defaultValue: 'VIP-{rand8}',
      ),
    ],
  ),
  pix(
    csvKey: 'pix',
    name: 'Pix (Copia e Cola / Chave)',
    category: NfcContentCategory.businessMarketing,
    ndefFormat: 'Well-Known Text (T)',
    compatibility: 'iOS + Android',
    iosAutoOpen: false,
    icon: Icons.pix_rounded,
    description:
        'Armazena código Pix Copia e Cola (BR Code) ou chave Pix para pagamentos rápidos.',
    fields: [
      NfcFieldSpec(
        key: 'payload',
        label: 'Código Pix Copia e Cola ou Chave',
        hint: '00020126580014BR.GOV.BCB.PIX...',
        multiline: true,
      ),
    ],
  ),
  crypto(
    csvKey: 'crypto',
    name: 'Carteira Crypto (BTC/ETH/SOL)',
    category: NfcContentCategory.businessMarketing,
    ndefFormat: 'Well-Known URI (crypto:)',
    compatibility: 'iOS + Android',
    iosAutoOpen: true,
    icon: Icons.currency_bitcoin_rounded,
    description:
        'URI de pagamento para Bitcoin, Ethereum, Solana ou Lightning Network.',
    fields: [
      NfcFieldSpec(
        key: 'network',
        label: 'Rede',
        hint: 'bitcoin',
        defaultValue: 'bitcoin',
        options: ['bitcoin', 'ethereum', 'solana', 'lightning'],
      ),
      NfcFieldSpec(
        key: 'address',
        label: 'Endereço da carteira',
        hint: 'bc1q...',
      ),
      NfcFieldSpec(
        key: 'amount',
        label: 'Valor (opcional)',
        hint: '0.001',
        required: false,
        keyboardType: TextInputType.numberWithOptions(decimal: true),
      ),
    ],
  ),

  // === TEXTO & DADOS ===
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
  calendarEvent(
    csvKey: 'calendar',
    name: 'Evento de Calendário (iCal)',
    category: NfcContentCategory.textData,
    ndefFormat: 'MIME (text/calendar)',
    compatibility: 'iOS + Android',
    iosAutoOpen: false,
    icon: Icons.event_rounded,
    description:
        'Convite vEvent (.ics) com data, hora e local para adicionar na agenda.',
    fields: [
      NfcFieldSpec(
        key: 'summary',
        label: 'Título do Evento',
        hint: 'Feira Tech NFC 2026',
      ),
      NfcFieldSpec(
        key: 'start',
        label: 'Início (AAAAMMDDTHHMMSS)',
        hint: '20261225T140000',
        defaultValue: '20261225T140000',
      ),
      NfcFieldSpec(
        key: 'end',
        label: 'Fim (AAAAMMDDTHHMMSS)',
        hint: '20261225T180000',
        defaultValue: '20261225T180000',
      ),
      NfcFieldSpec(
        key: 'location',
        label: 'Local (opcional)',
        hint: 'Centro de Convenções',
        required: false,
      ),
      NfcFieldSpec(
        key: 'description',
        label: 'Descrição (opcional)',
        hint: 'Credenciamento na entrada principal.',
        required: false,
        multiline: true,
      ),
    ],
  ),
  medicalIce(
    csvKey: 'medical_ice',
    name: 'Emergência / Ficha Médica (ICE)',
    category: NfcContentCategory.textData,
    ndefFormat: 'Well-Known Text (T)',
    compatibility: 'iOS + Android',
    iosAutoOpen: false,
    icon: Icons.medical_information_rounded,
    description:
        'Pulseiras, capacetes ou coleiras: nome, tipo sanguíneo, alergias e telefone ICE.',
    fields: [
      NfcFieldSpec(key: 'name', label: 'Nome / Pet', hint: 'Carlos Souza'),
      NfcFieldSpec(
        key: 'bloodType',
        label: 'Tipo Sanguíneo',
        hint: 'O+',
        required: false,
        defaultValue: 'O+',
        options: ['O+', 'O-', 'A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'Não informado'],
      ),
      NfcFieldSpec(
        key: 'allergies',
        label: 'Alergias / Condições',
        hint: 'Nenhuma conhecida',
        required: false,
      ),
      NfcFieldSpec(
        key: 'emergencyPhone',
        label: 'Contato de Emergência (ICE)',
        hint: '+5511999999999 (Mãe)',
        keyboardType: TextInputType.phone,
      ),
    ],
  ),

  // === COMUNICAÇÃO ===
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
    name: 'Contato (vCard 3.0)',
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

  // === CONEXÃO & REDE ===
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
      NfcFieldSpec(
        key: 'ssid',
        label: 'Nome da Rede (SSID)',
        hint: 'WiFi_Clientes',
      ),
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

  // === LOCALIZAÇÃO & APPS ===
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
        keyboardType:
            TextInputType.numberWithOptions(signed: true, decimal: true),
      ),
      NfcFieldSpec(
        key: 'lng',
        label: 'Longitude',
        hint: '-48.504444',
        keyboardType:
            TextInputType.numberWithOptions(signed: true, decimal: true),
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
  iosShortcut(
    csvKey: 'shortcut',
    name: 'Atalho do iPhone (Shortcuts)',
    category: NfcContentCategory.locationApps,
    ndefFormat: 'Well-Known URI (shortcuts://)',
    compatibility: 'iOS (iPhone)',
    iosAutoOpen: true,
    icon: Icons.bolt_rounded,
    description:
        'Dispara um Atalho específico do app Atalhos do iOS com entrada opcional.',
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
  appStore(
    csvKey: 'app_store',
    name: 'App Store / Google Play',
    category: NfcContentCategory.locationApps,
    ndefFormat: 'Well-Known URI (Loja)',
    compatibility: 'iOS + Android',
    iosAutoOpen: true,
    icon: Icons.shop_rounded,
    description: 'Abre diretamente a página de download do seu app na loja.',
    fields: [
      NfcFieldSpec(
        key: 'store',
        label: 'Loja',
        hint: 'Apple App Store (iOS)',
        defaultValue: 'Apple App Store (iOS)',
        options: ['Apple App Store (iOS)', 'Google Play (Android)'],
      ),
      NfcFieldSpec(
        key: 'appId',
        label: 'App ID (ex.: id123456789 ou com.meu.app)',
        hint: 'id310633997',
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

  // === INDÚSTRIA, AUTOMAÇÃO & SEGURANÇA (1M TAGS!) ===
  antiCounterfeit(
    csvKey: 'authenticity',
    name: 'Selo Autenticidade / Anti-Pirataria',
    category: NfcContentCategory.industrySecurity,
    ndefFormat: 'Well-Known URI (Serial/UUID)',
    compatibility: 'iOS + Android',
    iosAutoOpen: true,
    icon: Icons.verified_user_rounded,
    description:
        'Gera URL única por unidade com Lote + Serial {n:6} + Token {rand8}/{uuid}.',
    fields: [
      NfcFieldSpec(
        key: 'verifyUrl',
        label: 'URL de verificação',
        hint: 'https://verify.minhamarca.com/check',
        keyboardType: TextInputType.url,
      ),
      NfcFieldSpec(
        key: 'batchCode',
        label: 'Código do Lote',
        hint: 'LOTE2026A',
        defaultValue: 'LOTE2026A',
      ),
      NfcFieldSpec(
        key: 'serial',
        label: 'Serial (use {n:6}, {hex8})',
        hint: 'SN-{n:6}',
        defaultValue: 'SN-{n:6}',
      ),
      NfcFieldSpec(
        key: 'token',
        label: 'Token de Segurança ({rand8} ou {uuid})',
        hint: '{rand8}',
        defaultValue: '{rand8}',
      ),
    ],
  ),
  assetTag(
    csvKey: 'asset',
    name: 'Patrimônio / Estoque / Logística',
    category: NfcContentCategory.industrySecurity,
    ndefFormat: 'MIME (application/json)',
    compatibility: 'iOS + Android',
    iosAutoOpen: false,
    icon: Icons.inventory_2_rounded,
    description:
        'Etiqueta JSON padronizada para rastreio industrial, SKU, setor e inventário.',
    fields: [
      NfcFieldSpec(
        key: 'sku',
        label: 'Código / SKU / Patrimônio',
        hint: 'PAT-{n:6}',
        defaultValue: 'PAT-{n:6}',
      ),
      NfcFieldSpec(
        key: 'lot',
        label: 'Lote / Série',
        hint: 'L01',
        defaultValue: 'L01',
      ),
      NfcFieldSpec(
        key: 'sector',
        label: 'Setor / Depósito (opcional)',
        hint: 'GALPAO-A',
        required: false,
      ),
      NfcFieldSpec(
        key: 'note',
        label: 'Observação (opcional)',
        hint: 'Data {date}',
        required: false,
      ),
    ],
  ),
  webhook(
    csvKey: 'webhook',
    name: 'Webhook / IoT / Automação API',
    category: NfcContentCategory.industrySecurity,
    ndefFormat: 'Well-Known URI (Webhook)',
    compatibility: 'iOS + Android',
    iosAutoOpen: true,
    icon: Icons.hub_rounded,
    description:
        'Dispara Make, Zapier, n8n ou Home Assistant com ID de tag e evento.',
    fields: [
      NfcFieldSpec(
        key: 'endpoint',
        label: 'Endpoint URL',
        hint: 'https://hook.meusistema.com/nfc',
        keyboardType: TextInputType.url,
      ),
      NfcFieldSpec(
        key: 'tagId',
        label: 'ID do Ponto / Tag',
        hint: 'PONTO-{n:4}',
        defaultValue: 'PONTO-{n:4}',
      ),
      NfcFieldSpec(
        key: 'action',
        label: 'Ação / Evento (opcional)',
        hint: 'checkin',
        required: false,
        defaultValue: 'checkin',
      ),
    ],
  ),
  accessPass(
    csvKey: 'access_pass',
    name: 'Ingresso / Credencial / Acesso VIP',
    category: NfcContentCategory.industrySecurity,
    ndefFormat: 'Well-Known URI (Ticket)',
    compatibility: 'iOS + Android',
    iosAutoOpen: true,
    icon: Icons.qr_code_2_rounded,
    description:
        'Pulseiras e credenciais de eventos com setor, número {n:5} e token {rand8}.',
    fields: [
      NfcFieldSpec(
        key: 'checkinUrl',
        label: 'URL de validação / portaria',
        hint: 'https://evento.com/checkin',
        keyboardType: TextInputType.url,
      ),
      NfcFieldSpec(
        key: 'sector',
        label: 'Setor / Categoria',
        hint: 'VIP',
        defaultValue: 'VIP',
        options: ['VIP', 'Pista', 'Backstage', 'Staff', 'Imprensa'],
      ),
      NfcFieldSpec(
        key: 'ticketId',
        label: 'ID do Ingresso',
        hint: 'TKT-{n:5}-{rand6}',
        defaultValue: 'TKT-{n:5}-{rand6}',
      ),
    ],
  ),
  patrolPoint(
    csvKey: 'patrol',
    name: 'Ronda de Segurança / Ponto NFC',
    category: NfcContentCategory.industrySecurity,
    ndefFormat: 'Well-Known URI (Check-in)',
    compatibility: 'iOS + Android',
    iosAutoOpen: true,
    icon: Icons.shield_rounded,
    description:
        'Checkpoints de vigilância, limpeza, manutenção predial ou registro de ponto.',
    fields: [
      NfcFieldSpec(
        key: 'baseUrl',
        label: 'URL do sistema de ronda',
        hint: 'https://ronda.empresa.com/check',
        keyboardType: TextInputType.url,
      ),
      NfcFieldSpec(
        key: 'checkpoint',
        label: 'Código do Posto',
        hint: 'POSTO-{n:3}',
        defaultValue: 'POSTO-{n:3}',
      ),
      NfcFieldSpec(
        key: 'zone',
        label: 'Andar / Bloco (opcional)',
        hint: 'BLOCO-A',
        required: false,
      ),
    ],
  ),
  productPassport(
    csvKey: 'passport',
    name: 'Passaporte Digital / Garantia',
    category: NfcContentCategory.industrySecurity,
    ndefFormat: 'Well-Known URI (DPP)',
    compatibility: 'iOS + Android',
    iosAutoOpen: true,
    icon: Icons.workspace_premium_rounded,
    description:
        'Manual, certificado de garantia, origem e rastreio unitário do produto.',
    fields: [
      NfcFieldSpec(
        key: 'portalUrl',
        label: 'URL do portal do produto',
        hint: 'https://garantia.marca.com/dpp',
        keyboardType: TextInputType.url,
      ),
      NfcFieldSpec(
        key: 'model',
        label: 'Modelo / SKU',
        hint: 'MOD-PRO-2026',
      ),
      NfcFieldSpec(
        key: 'serial',
        label: 'Número de Série',
        hint: 'SN-{n:6}',
        defaultValue: 'SN-{n:6}',
      ),
    ],
  ),
  petTag(
    csvKey: 'pet_tag',
    name: 'Pet Tag (Coleira Inteligente)',
    category: NfcContentCategory.communication,
    ndefFormat: 'Well-Known URI (WhatsApp)',
    compatibility: 'iOS + Android',
    iosAutoOpen: true,
    icon: Icons.pets_rounded,
    description:
        'Quem encontrar seu pet encosta o celular e já abre WhatsApp com aviso pronto.',
    fields: [
      NfcFieldSpec(key: 'petName', label: 'Nome do Pet', hint: 'Thor'),
      NfcFieldSpec(
        key: 'ownerPhone',
        label: 'WhatsApp do Tutor (DDI+DDD)',
        hint: '5511999999999',
        keyboardType: TextInputType.phone,
      ),
      NfcFieldSpec(
        key: 'note',
        label: 'Aviso / Recompensa (opcional)',
        hint: 'Estou perdido! Por favor me devolva ao meu tutor.',
        required: false,
      ),
    ],
  ),

  // === AVANÇADO / BRUTO ===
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
        hint: '{"id": {n}, "uid": "{rand8}", "ativo": true}',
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
  ),
  rawHex(
    csvKey: 'raw_hex',
    name: 'Registro Hexadecimal Bruto (Raw)',
    category: NfcContentCategory.advanced,
    ndefFormat: 'Raw NDEF (Hex)',
    compatibility: 'iOS + Android',
    iosAutoOpen: false,
    icon: Icons.memory_rounded,
    description:
        'Controle total de baixo nível: defina TNF, Type e Payload diretamente em HEX.',
    fields: [
      NfcFieldSpec(
        key: 'tnf',
        label: 'Type Name Format (TNF)',
        hint: 'wellKnown',
        defaultValue: 'wellKnown',
        options: ['wellKnown', 'media', 'absoluteUri', 'external', 'unknown'],
      ),
      NfcFieldSpec(
        key: 'typeHex',
        label: 'Type em HEX (ex.: 54 para T, 55 para U)',
        hint: '54',
        defaultValue: '54',
      ),
      NfcFieldSpec(
        key: 'payloadHex',
        label: 'Payload em HEX (espaços opcionais)',
        hint: '02 70 74 4F 6C 61',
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
      'instagram' || 'tiktok' || 'youtube' || 'linkedin' =>
        NfcContentType.social,
      'atalho' || 'shortcuts' => NfcContentType.iosShortcut,
      'aar' || 'app' => NfcContentType.androidApp,
      'json' => NfcContentType.mime,
      'review' || 'google' => NfcContentType.googleReview,
      'cardapio' || 'mesa' => NfcContentType.menu,
      'utm' => NfcContentType.utmUrl,
      'cupom' || 'promo' => NfcContentType.coupon,
      'btc' || 'eth' || 'wallet' => NfcContentType.crypto,
      'ical' || 'evento' || 'vevent' => NfcContentType.calendarEvent,
      'ice' || 'medico' => NfcContentType.medicalIce,
      'sp' || 'poster' => NfcContentType.smartPoster,
      'musica' || 'spotify' => NfcContentType.music,
      'store' || 'playstore' || 'appstore' => NfcContentType.appStore,
      'selo' || 'serial' || 'anti_counterfeit' =>
        NfcContentType.antiCounterfeit,
      'patrimonio' || 'estoque' || 'sku' => NfcContentType.assetTag,
      'iot' || 'api' => NfcContentType.webhook,
      'hex' || 'raw' => NfcContentType.rawHex,
      'poker' || 'carta' || 'card' => NfcContentType.pokerCard,
      'ficha' || 'chip' => NfcContentType.pokerChip,
      'jogador' || 'seat' => NfcContentType.pokerPlayer,
      'jogo' || 'rpg' => NfcContentType.gameItem,
      'ingresso' || 'ticket' || 'vip' => NfcContentType.accessPass,
      'ronda' || 'checkpoint' => NfcContentType.patrolPoint,
      'garantia' || 'dpp' => NfcContentType.productPassport,
      'pet' || 'coleira' => NfcContentType.petTag,
      _ => null,
    };
  }
}

/// Ready-to-use 1-click recipes for the most popular NFC deployments.
class NfcQuickPreset {
  const NfcQuickPreset({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.type,
    required this.labelTemplate,
    required this.fields,
    this.defaultCount = 10,
    this.isSequence = true,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final NfcContentType type;
  final String labelTemplate;
  final Map<String, String> fields;
  final int defaultCount;
  final bool isSequence;

  static const List<NfcQuickPreset> all = [
    NfcQuickPreset(
      title: 'Fichas de Poker 100',
      subtitle: 'Lote c/ serial + anti-fraude',
      icon: Icons.monetization_on_rounded,
      type: NfcContentType.pokerChip,
      labelTemplate: 'Ficha 100 #{n:4}',
      fields: {
        'clubId': 'CLUB01',
        'value': '100',
        'serial': 'SN{n:5}',
        'token': '{rand6}',
      },
      defaultCount: 50,
    ),
    NfcQuickPreset(
      title: 'Avaliação Google 5★',
      subtitle: 'Placa de balcão / reviews',
      icon: Icons.star_rate_rounded,
      type: NfcContentType.googleReview,
      labelTemplate: 'Placa Google #{n:2}',
      fields: {'placeId': 'ChIJN1t_tDeuEmsRUsoyG83frY4'},
      defaultCount: 10,
      isSequence: false,
    ),
    NfcQuickPreset(
      title: 'Selo Autenticidade',
      subtitle: 'Lote + Serial + Token único',
      icon: Icons.verified_user_rounded,
      type: NfcContentType.antiCounterfeit,
      labelTemplate: 'Selo #{n:6}',
      fields: {
        'verifyUrl': 'https://verify.minhamarca.com/check',
        'batchCode': 'LOTE2026A',
        'serial': 'SN-{n:6}',
        'token': '{rand8}',
      },
      defaultCount: 50,
    ),
    NfcQuickPreset(
      title: 'Cardápio Mesas',
      subtitle: 'Mesa 01 até Mesa 50',
      icon: Icons.restaurant_menu_rounded,
      type: NfcContentType.menu,
      labelTemplate: 'Mesa {n:2}',
      fields: {
        'baseUrl': 'https://meurestaurante.com/cardapio',
        'tableParam': 'mesa-{n:2}',
      },
      defaultCount: 20,
    ),
    NfcQuickPreset(
      title: 'Cartão de Visita',
      subtitle: 'vCard 3.0 completo',
      icon: Icons.contact_page_rounded,
      type: NfcContentType.vcard,
      labelTemplate: 'Cartão NFC #{n}',
      fields: {
        'name': 'Seu Nome',
        'phone': '+5511999999999',
        'email': 'contato@empresa.com',
        'org': 'Minha Empresa',
        'title': 'Diretor',
        'website': 'https://empresa.com',
      },
      defaultCount: 5,
      isSequence: false,
    ),
    NfcQuickPreset(
      title: 'Wi-Fi Clientes',
      subtitle: 'Conectar sem digitar senha',
      icon: Icons.wifi_rounded,
      type: NfcContentType.wifi,
      labelTemplate: 'Wi-Fi Loja #{n}',
      fields: {
        'ssid': 'WiFi_Clientes',
        'password': 'Senha2026',
        'auth': 'WPA2-Personal',
      },
      defaultCount: 5,
      isSequence: false,
    ),
    NfcQuickPreset(
      title: 'WhatsApp Atendimento',
      subtitle: 'Mensagem pronta por tag',
      icon: Icons.chat_rounded,
      type: NfcContentType.whatsapp,
      labelTemplate: 'WhatsApp #{n:2}',
      fields: {
        'phone': '5511999999999',
        'message': 'Olá! Vim pela tag NFC #{n:2}',
      },
      defaultCount: 10,
    ),
    NfcQuickPreset(
      title: 'Cupons / Sorteio',
      subtitle: 'Códigos aleatórios únicos',
      icon: Icons.confirmation_number_rounded,
      type: NfcContentType.coupon,
      labelTemplate: 'Cupom #{n:4}',
      fields: {
        'baseUrl': 'https://promo.minhaloja.com/resgatar?code=',
        'code': 'VIP-{rand8}',
      },
      defaultCount: 50,
    ),
    NfcQuickPreset(
      title: 'Patrimônio / SKU',
      subtitle: 'JSON industrial em série',
      icon: Icons.inventory_2_rounded,
      type: NfcContentType.assetTag,
      labelTemplate: 'PAT-{n:6}',
      fields: {
        'sku': 'PAT-{n:6}',
        'lot': 'L01',
        'sector': 'ESTOQUE-A',
        'note': 'Cadastrado em {date}',
      },
      defaultCount: 50,
    ),
  ];
}
