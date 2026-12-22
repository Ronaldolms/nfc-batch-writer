# NFC Studio Pro — Batch Writer (iOS, Android e Web)

Suíte profissional completa para **escrever, ler, analisar, clonar, apagar, travar e auditar tags NFC em massa** — preparada para desde 1 tag até operações industriais de **1.000.000+ tags**.

## Funcionalidades
- **Catálogo com 40 Aplicações NFC + Modelos Prontos (1 Clique):**
  - *Poker & Jogos:* Carta de Poker NFC (52 cartas em 1 clique), Ficha de Poker Anti-Fraude (valor + serial + token), Assento/Jogador Poker e Itens RPG/Jogos.
  - *Web & Social:* URL, Redes Sociais (9 plataformas), Smart Poster composto (`Sp`), Música/Podcast.
  - *Negócios & Marketing:* Avaliação Google 5★, Cardápio Digital/Mesa, Link com UTM, Cupom/Sorteio, Pix, Crypto (BTC/ETH/SOL).
  - *Texto & Dados:* Texto UTF-8, Evento de Calendário (iCal), Ficha Médica/Emergência (ICE).
  - *Comunicação:* WhatsApp, Telefone, SMS, E-mail, Contato vCard 3.0, FaceTime, Pet Tag (Coleira Inteligente).
  - *Conexão & Rede:* Wi-Fi (WSC/WPS binário), Bluetooth (OOB).
  - *Localização & Apps:* GPS/Maps, Atalho do iPhone (`shortcuts://`), App Store/Google Play, Android App (AAR), Deep Link.
  - *Indústria & Segurança:* Selo de Autenticidade/Anti-Pirataria (`{n:6}` + `{rand8}`/`{uuid}`), Patrimônio/Estoque JSON, Webhook/IoT, Ingresso/Acesso VIP, Ronda de Segurança, Passaporte Digital (DPP).
  - *Avançado:* MIME/JSON, Registro Externo e Registro Hexadecimal Bruto (Raw NDEF).
- **Poker NFC Studio (Aba Dedicada):** Gerador de baralho completo de 52/54 cartas NFC em 1 clique, gerador de fichas anti-fraude, **Mesa Texas Hold'em Ao Vivo** com leitura de cartas, **Avaliador Automático de Mãos** (Royal Flush até Carta Alta) e **Contador de Pote por Fichas NFC**.
- **Escrita & Leitura Pro:** Escrita Rápida 1-Tag, Verificação Pós-Gravação byte-a-byte (QA), Vibração Tátil, Desfazer Última, Velocímetro/ETA, Reconhecimento Inteligente na Leitura e Editar & Regravar.
- **Multi-Registro NDEF na mesma tag** (ex.: URL + Texto + Android App juntos).
- **Fábrica Industrial de Lotes (1.000.000+ tags):** gera blocos CSV paginados (até 100.000 tags/arquivo) com `{n:7}`, `{rand8}`, `{uuid}`, `{hex8}`, `{date}` prontos para **NFC TagWriter by NXP (iPhone)** ou gravação industrial.
- **Analisador Profundo & Auditoria:** identifica fabricante ISO, estima chip (NTAG213/215/216/424 DNA), barra visual de memória, UID em 4 formatos, Hex/ASCII Dump por registro, clonagem 1→N e exportação CSV de inventário.
- **Ferramentas Pro:** Clonar Tag (1→N), Apagar/Formatar em Lote, Bloquear Somente-Leitura em Lote e Calculadora/Comparador de Chips NFC.

---

## Usar 100% GRÁTIS no iPhone (Web + NXP TagWriter)

Você **não precisa pagar US$ 99/ano da Apple Developer nem NFC Tools Pro** para gravar lotes de tags NFC no iPhone:

1. Instale o app gratuito **NFC TagWriter by NXP** na App Store do seu iPhone.
2. Abra a versão Web publicada deste app no Safari do iPhone (ou no Mac):
   **https://ronaldolms.github.io/nfc-batch-writer/**
3. Escolha o tipo de conteúdo na tabela de 18 tipos, gere sua sequência automática (`{n}`, `{n:3}`) ou importe sua lista.
4. Na aba **Fila** (ou **Gravar**), toque em **NXP TagWriter (iPhone) → Baixar arquivo `.csv`** e salve em *Arquivos → Downloads*.
5. Abra o **NFC TagWriter by NXP → Write tags → Write from CSV**, selecione o arquivo baixado e aproxime suas tags uma atrás da outra!

---

## Como rodar a interface agora neste Mac (Chrome)

```bash
export PATH="$HOME/development/flutter/bin:$PATH"
cd /Users/ronaldomoraes/Projetos/nfc_batch_writer
flutter run -d chrome
```

*(Dica: para deixar o `flutter` sempre disponível no terminal, adicione `export PATH="$HOME/development/flutter/bin:$PATH"` ao seu `~/.zshrc`.)*

---

## Como gerar e instalar no iPhone sem precisar do Xcode local (Codemagic)

Como o macOS 12 Monterey não suporta Xcode 15/16 para iPhones com iOS 17+, o projeto já vem com `codemagic.yaml` configurado para compilar o `.ipa` na nuvem:

1. Suba este projeto para um repositório no **GitHub** (privado ou público).
2. Crie uma conta gratuita em **codemagic.io** (500 min/mês grátis em Mac M2 com Xcode atualizado) e conecte o repositório.
3. No **Apple Developer Portal** (conta paga US$ 99/ano exigida pela Apple para CoreNFC):
   - Crie o App ID `com.nfcwriter.nfcBatchWriter` marcando a capability **NFC Tag Reading**.
   - Gere uma **App Store Connect API Key** e cadastre-a em *Codemagic → Team Settings → Integrations → App Store Connect* com o nome `codemagic_asc`.
4. Rode o workflow **`ios-release`** na Codemagic: o app será compilado, assinado e enviado direto para o seu **TestFlight** (ou gere `ad_hoc` para baixar o `.ipa`).
5. Para **Android**, basta rodar o workflow **`android-release`** na Codemagic ou no GitHub Actions e baixar o `.apk` pronto!

---

## Formato de CSV aceito

```csv
tipo,titulo,valor1,valor2,valor3
url,Mesa 01,https://meusite.com/cardapio/mesa-01,,
whatsapp,Atendimento,5511999999999,Olá! Vim pela tag NFC,
wifi,Wi-Fi Loja,Loja_Clientes,Senha2026,WPA2-Personal
text,Patrimônio 001,PAT-001,pt,
vcard,João Silva,João Silva,+5511988887777,joao@empresa.com
```

Também aceita uma lista simples com **1 URL ou texto por linha** (sem precisar informar colunas).
