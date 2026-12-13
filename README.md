# YoruCord

![YoruCord](assets/yorucord-wordmark.png)

**v1.0 (beta)** · Criado por **Hans** sobre a base do **EndCord**.

YoruCord é um mod para o Discord no desktop e no navegador com uma interface escura em vermelho, plugins, temas e ferramentas de áudio e perfil. Hans criou o YoruCord como um fork do EndCord 4.1.3, com identidade própria, launcher e adaptações para o servidor da comunidade.

[GitHub](https://github.com/yorucord/YoruCord) · [Servidor do YoruCord](https://discord.gg/MqbzQtDUMM) · [Reportar um problema](https://github.com/yorucord/YoruCord/issues)

## Instalar no aplicativo de desktop

Instale o Discord oficial, abra-o pelo menos uma vez e depois feche-o por completo, inclusive na bandeja. Extraia o projeto em uma pasta e mantenha os launchers junto de `dist/`. A versão pronta já inclui os quatro arquivos que o mod usa e dispensa Node.js e pnpm para a instalação.

### Linux

Na pasta do YoruCord, rode `sh YoruCord.sh` para abrir o menu interativo ou instale direto com:

```sh
sh YoruCord.sh --install
```

Se houver mais de uma instalação do Discord, escolha a que você abre no dia a dia, como **Discord (Flatpak)**. O instalador guarda o `app.asar` original para restaurar o cliente depois. Em instalações do sistema, ele pode pedir a senha do `sudo` ao modificar os arquivos do Discord. Execute o launcher como usuário normal.

Para abrir o YoruCord depois da instalação:

```sh
sh YoruCord.sh --open
```

O launcher também inicia a ponte de voz se `pw-loopback` estiver disponível. O Discord e a ponte continuam funcionando quando o terminal fecha. Se a abertura falhar, confira o log em `~/.local/state/YoruCord/discord.log` (ou em `$XDG_STATE_HOME/YoruCord/discord.log`, se configurado).

### Windows

1. Abra `YoruCord.cmd` para ver o menu interativo do launcher.
2. Escolha **Instalar ou reparar** e selecione Discord, PTB ou Canary, se o menu perguntar.
3. Para abrir novamente, use o mesmo launcher e escolha **Abrir**.

O launcher usa o PowerShell e instala os arquivos locais. Mantenha `YoruCord.cmd`, `YoruCord.ps1` e `dist/` na mesma pasta.

## Atualizar, reparar ou remover

| Operação | Linux | Windows |
| --- | --- | --- |
| Atualizar após baixar uma versão nova | Feche o Discord e rode `sh install.sh --refresh-files`. Depois abra com `sh YoruCord.sh --open`. | Abra o launcher da versão nova e escolha **Instalar ou reparar**. |
| Reaplicar após uma atualização do Discord | Rode `sh YoruCord.sh --repair`. | Abra `YoruCord.cmd` e escolha **Instalar ou reparar**. |
| Restaurar o Discord oficial | Rode `sh YoruCord.sh --uninstall`. | Abra `YoruCord.cmd` e escolha **Desinstalar**. |

Se o Discord continuar sem abrir, tente **Reparar**. Se o problema persistir, use **Desinstalar** para voltar ao cliente oficial e reporte o erro com seu sistema e o tipo de instalação do Discord. Remova dados de login, tokens e informações pessoais antes de anexar logs.

## Instalar no navegador do computador

Use esta opção para abrir o YoruCord no Discord Web em Windows, Linux ou macOS. Basta ter a extensão do seu navegador e acesso ao [Discord Web](https://discord.com/app).

### Chrome, Chromium, Edge e Brave

1. Localize a pasta `dist/chromium-unpacked`. Se você baixou apenas `extension-chrome.zip`, extraia o ZIP em uma pasta que possa manter no computador.
2. Abra a página de extensões pela barra de endereços. Use `chrome://extensions` no Chrome ou Chromium, `edge://extensions` no Edge ou `brave://extensions` no Brave.
3. Ative **Modo do desenvolvedor**, clique em **Carregar sem compactação** e selecione a **pasta** que contém o `manifest.json`.
4. Confira se **YoruCord Web** está ativado e recarregue a aba do Discord.

Para atualizar, substitua os arquivos na mesma pasta, clique no botão de recarregar do cartão da extensão e atualize a aba do Discord. Para desinstalar, clique em **Remover** nesse cartão.

### Firefox

1. Localize `dist/firefox-unpacked/manifest.json`. Se você baixou `extension-firefox.zip`, extraia o ZIP primeiro.
2. Digite `about:debugging#/runtime/this-firefox` na barra de endereços. Em **Este Firefox**, clique em **Carregar extensão temporária…**.
3. Selecione o **arquivo** `manifest.json` da versão Firefox. Confira se **YoruCord Web** aparece na lista e recarregue a aba do Discord.

Essa instalação dura até o Firefox fechar. Na próxima sessão, carregue o manifesto de novo. Para testar uma atualização na mesma sessão, substitua os arquivos e clique em **Recarregar**. Use **Inspecionar** para ver o console da extensão ou **Remover** para desativá-la nessa sessão.

### Se as pastas de extensão estiverem faltando

Com Node.js 22 ou superior e o pnpm indicado em `package.json`, abra um terminal na pasta que contém esse arquivo e execute:

```sh
pnpm install --frozen-lockfile
pnpm buildWeb
```

O build web gera as pastas `dist/chromium-unpacked/` e `dist/firefox-unpacked/`, além de `dist/extension-chrome.zip` e `dist/extension-firefox.zip` para distribuição. Se o navegador disser que o manifesto está ausente, confira se ele está diretamente na pasta escolhida. A pasta `browser/` contém o código-fonte.

## Usar no celular

| Onde você quer usar | Situação na v1.0 (beta) |
| --- | --- |
| Aplicativo do Discord no Android | O projeto ainda precisa de uma versão mobile. Os arquivos distribuídos hoje não incluem APK nem plugin para instalar dentro do app. |
| Firefox no Android | O Firefox aceita extensões, mas a compatibilidade deste pacote com Android ainda precisa ser testada. |
| Aplicativo do Discord no iPhone ou iPad | O projeto ainda não distribui uma versão para o app de iOS. |
| Firefox no iPhone ou iPad | O Firefox para iOS não carrega as extensões do Firefox de desktop. |

Para desenvolver uma versão dentro do app Android, o caminho é criar um plugin para um cliente mobile compatível. Os ícones, nomes e IDs de cargo do YoruCord podem ser reaproveitados. As telas de configuração e as badges precisam de integração com a interface mobile, e o VoiceChanger depende de acesso ao áudio da chamada. Instalar um cliente mobile de terceiros, por si só, não adiciona esses recursos do YoruCord.

Consulte a documentação da Mozilla sobre extensões no [Firefox para Android](https://support.mozilla.org/en-US/kb/find-and-install-add-ons-firefox-android) e no [Firefox para iOS](https://support.mozilla.org/en-US/kb/add-ons-firefox-ios).

## VoiceChanger no desktop

Abra **Configurações do Discord → Plugins → VoiceChanger → engrenagem**. O plugin vem ativado, com pitch neutro. Você pode ajustar de **−12 a +12 semitons** ou escolher um dos presets.

- **Na call:** deixe **Aplicar ao entrar na call** ligado. O plugin procura a entrada virtual, envia a voz processada e confirma se o Discord selecionou essa entrada. Ao sair da call, ele para a captura e restaura a entrada que você usava.
- **No teste:** clique em **Testar microfone** para ouvir a voz localmente. Se estiver em call, o retorno só começa depois que o Discord confirma o microfone no mudo. Ao encerrar o teste na mesma call, o plugin restaura o estado anterior do mudo. Use fones para evitar retorno.
- **No Linux:** abra pelo launcher para usar a ponte de áudio do PipeWire. Se ela estiver ausente, confira se `pw-loopback` está disponível. No plugin, escolha o microfone físico e deixe a saída em **Detectar automaticamente** ou selecione a saída do YoruCord.
- **No Windows:** o teste local funciona com o microfone físico. Para chamadas pelo motor nativo do Discord, instale o [VB-CABLE](https://vb-audio.com/Cable/), reinicie e selecione **CABLE Input** como saída da call no plugin. O Discord recebe a voz por **CABLE Output**.

O áudio é processado no seu computador. O VoiceChanger não grava a voz.

## CustomProfile e badges de cargo

O **CustomProfile** permite personalizar o perfil. As mudanças são salvas localmente e podem ser compartilhadas com outros membros do servidor que usam o YoruCord e ativaram a leitura de perfis.

- O compartilhamento usa o canal de texto `#yorucord-profiles` do [servidor do YoruCord](https://discord.gg/MqbzQtDUMM). Os membros precisam ler o histórico e enviar mensagens. Imagens anexadas também exigem permissão para anexar arquivos.
- Em **Personalizar perfil → YoruCord**, você pode ativar as badges dos cargos que possui: **Owner**, **Administrator**, **Moderator**, **Colaborator**, **Supporter** e **Yoru's Best Friend**. Outros usuários do YoruCord veem as badges compartilhadas quando o cargo pode ser verificado.

## Compilar a partir do código-fonte

Com Node.js 22 ou mais recente e a versão do pnpm indicada em `package.json`, rode na raiz:

```sh
pnpm install --frozen-lockfile
pnpm build
```

Para atualizar uma instalação Linux com o resultado da sua compilação, feche o Discord e use `sh install.sh --refresh-files`. No Windows, abra `YoruCord.cmd` e escolha **Instalar ou reparar**.

## Colocar o projeto no GitHub

A raiz do repositório é a pasta que contém este `README.md`, `package.json`, `src/`, `dist/` e os launchers. Se usar o ZIP completo, extraia antes e envie o conteúdo dessa pasta para a raiz do repositório.

Se o [repositório do YoruCord](https://github.com/yorucord/YoruCord) estiver vazio, abra o terminal nessa pasta e rode:

```sh
git init -b main
git add .
git status --short
git commit -m "Publica YoruCord v1.0 beta"
git remote add origin https://github.com/yorucord/YoruCord.git
git push -u origin main
```

Se o repositório já tiver commits, clone-o, copie os arquivos do projeto para a cópia local e revise as alterações antes de fazer o commit e o push. Mantenha os arquivos de `dist/` que vêm com o projeto para que as pessoas consigam instalar pelo launcher logo após baixar. Os ZIPs das extensões acompanham o repositório em `dist/`. Ao publicar uma **Release**, anexe `dist/extension-chrome.zip` e `dist/extension-firefox.zip` para download individual. Você também pode publicar um ZIP extraível com os launchers, o código-fonte, a licença e os arquivos de instalação.

## Créditos e licença

**Hans** é o criador do projeto YoruCord e o responsável pelas adaptações, pela identidade visual e pelo launcher do fork.

A base do cliente, o sistema de plugins e parte dos recursos vêm do **EndCord**, por sua vez baseado no **Vencord**. O código herdado mantém os avisos de copyright e os créditos dos autores originais. A documentação de origem acompanha o projeto em [README-Endcord.md](README-Endcord.md).

Código distribuído sob [GPL-3.0-or-later](LICENSE). YoruCord é um projeto independente e não tem afiliação oficial com o Discord.
