# NFC Batch Writer (Flutter — iOS, Android e Web)

App para gravação de **múltiplas tags NFC em sequência** com conteúdos diferentes (lista, CSV ou contador automático `{n}` / `{n:3}`) e **tabela completa de 18 tipos NDEF**.

## Funcionalidades
- **Tabela de Escolha de Conteúdo (18 tipos NDEF):** URL, Texto, WhatsApp, Telefone, SMS, E-mail, Contato vCard 3.0, Rede Wi-Fi (WSC/WPS), Localização GPS, Redes Sociais, Pix, Atalho do iPhone (`shortcuts://`), FaceTime, Deep Link, Bluetooth OOB, App Android (AAR), MIME/JSON e Registro Externo.
- **Criação em Lote:**
  - **1 Tag**
  - **Sequência Automática (`{n}`, `{n:3}`):** ex.: `https://meusite.com/mesa-{n:3}` gera `mesa-001` até `mesa-050`.
  - **Repetir N×:** grava o mesmo conteúdo em várias tags seguidas.
  - **Importação / Exportação CSV:** importe `.csv`/`.txt` ou cole linhas diretamente; exporte o log final com status e UID de cada tag.
- **Gravação Contínua (iOS e Android):**
  - No **iPhone (CoreNFC)**, mantém a sessão aberta com `invalidateAfterFirstRead: false` e `restartPolling()` para gravar várias tags seguidas, retomando automaticamente caso o limite de 60s da Apple expire.
  - Proteção contra gravar a mesma tag 2× seguidas (comparação por UID) + pausa configurável entre tags + cálculo de bytes (NTAG213/215/216).
  - **Modo Simulação** integrado para testar todo o fluxo no navegador Chrome no Mac.
- **Leitor / Inspetor NFC:** confira UID, capacidade, bloqueio e registros NDEF gravados.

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
