# Release

Downloads e atualizações dos apps GoZAP. Todas as versões ficam em [Releases](https://github.com/GoZapDev/release/releases).

## GoChat

O GoChat está em **beta** (versões abaixo de 1.0.0). Para usar é preciso ter conta no painel GoZAP.

### Linux e macOS por um comando

Instalar ou atualizar (rode o mesmo comando para atualizar):

```sh
curl -fsSL https://raw.githubusercontent.com/GoZapDev/release/HEAD/install.sh | sh
```

Remover o app, os dados locais e o login guardado (saia da conta no app antes, para desconectar o aparelho):

```sh
curl -fsSL https://raw.githubusercontent.com/GoZapDev/release/HEAD/install.sh | sh -s -- uninstall
```

No Linux é preciso glibc 2.38 ou mais nova (Ubuntu 24.04, Debian 13, Fedora 39) e um ambiente gráfico com GTK 3 e WebKitGTK 4.1.

### iPhone e iPad (iOS 15 ou mais novo), pelo eSign

A loja GoZAP é uma **fonte de apps** do eSign. Adicione uma vez:

```
https://github.com/GoZapDev/release/releases/download/gochat-beta/esign.json
```

1. No eSign, abra a área de fontes de apps (*App Source*), toque em adicionar e cole o endereço acima.
2. Abra a fonte **GoZAP**, baixe o **GoChat**.
3. Assine com o seu certificado e instale.

**Para atualizar:** abra a fonte de novo, baixe, assine com o **mesmo certificado** e instale por cima. Assim o login e as conversas são mantidos.

Na beta o número da versão pode se repetir entre envios; baixe de novo para pegar o mais recente.

Quando sair a 1.0.0, o endereço estável passa a ser `.../releases/download/gochat-latest/esign.json`.

### Android (7 ou mais novo)

Baixe [gochat-android.apk](https://github.com/GoZapDev/release/releases/download/gochat-beta/gochat-android.apk), abra e permita a instalação.

### Mac (macOS 12 ou mais novo, Apple Silicon e Intel)

Baixe [gochat-macos.dmg](https://github.com/GoZapDev/release/releases/download/gochat-beta/gochat-macos.dmg) e arraste o GoChat para Aplicativos. Na primeira vez, como o app não tem certificado da Apple, libere em *Ajustes do Sistema → Privacidade e Segurança → Abrir Mesmo Assim*. Quando o sistema pedir acesso ao chaveiro, escolha *Sempre Permitir*.

### Linux

Baixe [x64](https://github.com/GoZapDev/release/releases/download/gochat-beta/gochat-linux-x64.tar.gz) ou [arm64](https://github.com/GoZapDev/release/releases/download/gochat-beta/gochat-linux-arm64.tar.gz), extraia e execute `gochat/gochat.sh`.

### Conferir os arquivos

Cada versão traz um `SHA256SUMS`: `sha256sum -c SHA256SUMS --ignore-missing`.
