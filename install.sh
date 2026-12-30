#!/bin/sh
# GoChat: instala, atualiza e remove no Linux e no macOS.
#   curl -fsSL https://raw.githubusercontent.com/GoZapDev/release/HEAD/install.sh | sh
#   curl -fsSL .../install.sh | sh -s -- uninstall
set -eu

ID=dev.gozap.gochat
# ponytail: canal fixo; na 1.0.0 troca para gochat-latest.
URL=${GOCHAT_URL:-https://github.com/GoZapDev/release/releases/download/gochat-beta}
tmp='' stage='' mnt='' dest=''

say() { printf '%s\n' "$*"; }
die() { printf 'erro: %s\n' "$*" >&2; exit 1; }
has() { command -v "$1" >/dev/null 2>&1; }

cleanup() { # restaurar primeiro; nenhuma falha aqui pode interromper o resto
  trap '' INT TERM HUP # um segundo Ctrl+C não corta a limpeza
  if [ -n "$stage" ]; then
    # Troca interrompida: devolve a versão anterior; se nem isso der, a pasta com ela não é apagada.
    if [ -e "$stage/old" ] && [ ! -e "$dest" ] && ! mv "$stage/old" "$dest"; then
      say "A versão anterior ficou em $stage/old"
    else
      rm -rf "$stage" || :
    fi
  fi
  [ -z "$mnt" ] || hdiutil detach -quiet "$mnt" || hdiutil detach -quiet -force "$mnt" || :
  [ -z "$tmp" ] || rm -rf "$tmp" || :
}

swap() { # novo destino
  dest=$2
  [ ! -e "$dest" ] || mv "$dest" "$stage/old" || die "não consegui mover a versão instalada"
  mv "$1" "$dest" || die "falha ao trocar a versão"
}

running() { has pgrep && pgrep -x -u "$(id -u)" "$1" >/dev/null 2>&1; }

stop() { # processo
  if has pkill; then pkill -x -u "$(id -u)" "$1" || :; fi
  for _ in 1 2 3 4 5; do
    running "$1" || return 0
    sleep 1
  done
}

reopen() { # processo
  if running "$1"; then say "Feche e abra o GoChat para usar a nova versão."; fi
}

fetch() { # nome destino
  if has curl; then curl -fsSL --retry 3 -o "$2" "$URL/$1"
  elif has wget; then wget -qO "$2" "$URL/$1"
  else die "instale curl ou wget"; fi || die "falha ao baixar $1"
}

download() { # nome -> $tmp/nome, conferido
  tmp=$(mktemp -d)
  say "Baixando $1..."
  fetch SHA256SUMS "$tmp/SHA256SUMS"
  fetch "$1" "$tmp/$1"
  want=$(awk -v f="$1" '$2 == f || $2 == "*" f {print $1}' "$tmp/SHA256SUMS")
  [ -n "$want" ] || die "$1 não está no SHA256SUMS"
  if has sha256sum; then got=$(sha256sum "$tmp/$1"); else got=$(shasum -a 256 "$tmp/$1"); fi
  [ "${got%% *}" = "$want" ] || die "o arquivo baixado não confere com o SHA256SUMS"
}

linux_paths() {
  dir=$HOME/.local/opt/gochat
  data=${XDG_DATA_HOME:-$HOME/.local/share}
  cache=${XDG_CACHE_HOME:-$HOME/.cache}
  desktop=$data/applications/$ID.desktop
}

refresh_menu() {
  if has update-desktop-database; then update-desktop-database "$data/applications" 2>/dev/null || :; fi
}

linux_install() {
  case $(uname -m) in
    x86_64 | amd64) arch=x64 ;;
    aarch64 | arm64) arch=arm64 ;;
    *) die "arquitetura não suportada: $(uname -m)" ;;
  esac
  # O binário é compilado contra glibc 2.38.
  libc=$(getconf GNU_LIBC_VERSION 2>/dev/null) || die "precisa de glibc (Alpine e outros musl não são suportados)"
  libc=${libc##* }
  minor=${libc#*.}
  [ "${libc%%.*}" -gt 2 ] || [ "${minor%%.*}" -ge 38 ] ||
    die "precisa de glibc 2.38 ou mais nova (Ubuntu 24.04, Debian 13, Fedora 39); este sistema tem $libc"
  { has tar && has gzip; } || die "instale tar e gzip"

  download "gochat-linux-$arch.tar.gz"
  # Extrai ao lado e troca no fim: uma falha deixa a versão instalada como estava.
  mkdir -p "$HOME/.local/opt" "$data/applications"
  stage=$(mktemp -d "$HOME/.local/opt/.gochat.XXXXXX")
  tar -xzf "$tmp/gochat-linux-$arch.tar.gz" -C "$stage" || die "arquivo corrompido ou disco cheio"
  [ -x "$stage/gochat/gochat.sh" ] || die "pacote sem gochat.sh"
  swap "$stage/gochat" "$dir"

  cat >"$desktop" <<EOF
[Desktop Entry]
Type=Application
Name=GoChat
Comment=Suas conversas em um só lugar
Exec="$dir/gochat.sh" %u
Icon=$dir/icon.png
Terminal=false
Categories=Network;InstantMessaging;
MimeType=x-scheme-handler/$ID;
StartupWMClass=$ID
EOF
  refresh_menu
  say "GoChat instalado em $dir (está no menu de aplicativos)."

  if has ldd; then
    missing=$(LD_LIBRARY_PATH="$dir/lib:$dir/deps" ldd "$dir/gochat" "$dir"/lib/*.so 2>/dev/null |
      awk '/not found/ && $1 != "libjvm.so" {print $1}' | sort -u)
    # shellcheck disable=SC2086 # uma palavra por biblioteca
    [ -z "$missing" ] || say "Atenção: instale as bibliotecas que faltam para abrir:" $missing
  fi
  reopen gochat
}

linux_uninstall() {
  stop gochat
  # Login guardado no chaveiro pelo flutter_secure_storage; antes dos arquivos, para não ficar para trás.
  if has secret-tool; then secret-tool clear account "$ID.secureStorage" 2>/dev/null || :; fi
  if ! has secret-tool || [ -n "$(secret-tool search --all account "$ID.secureStorage" 2>&1)" ]; then
    say "Atenção: confira o chaveiro e apague o item \"$ID/FlutterSecureStorage\" se existir."
  fi
  # Áudios, edições, figurinhas, imagens coladas e gravações que o app deixa na pasta temporária.
  t=${TMPDIR:-/tmp}
  rm -f "$t"/gochat_voice_* "$t"/gochat-edit-* "$t"/gochat_sticker_* \
    "$t"/colado-[0-9]*.png "$t"/colado-[0-9]*.jpg \
    "$t"/ligacao-*.ogg "$t"/ligacao-*.mp3 "$t"/ligacao-*.wav "$t"/ligacao-*.m4a 2>/dev/null || :
  rm -rf "$dir" "$desktop" "${data:?}/$ID" "${cache:?}/$ID" \
    "$HOME/.local/opt"/.gochat.* "$HOME/.local/opt"/.gochat-update-* || die "não consegui apagar tudo; rode de novo"
  refresh_menu
  say "GoChat removido."
}

mac_install() {
  download gochat-macos.dmg
  mkdir "$tmp/mnt"
  mnt=$tmp/mnt # antes do attach: um sinal durante ele ainda desmonta
  hdiutil attach -quiet -nobrowse -readonly -mountpoint "$tmp/mnt" "$tmp/gochat-macos.dmg" || die "não abriu o .dmg"
  apps=/Applications
  [ -w "$apps" ] || apps=$HOME/Applications
  mkdir -p "$apps"
  stage=$(mktemp -d "$apps/.gochat.XXXXXX")
  ditto "$mnt/GoChat.app" "$stage/GoChat.app" || die "falha ao copiar o app"
  swap "$stage/GoChat.app" "$apps/GoChat.app"
  say "GoChat instalado em $apps/GoChat.app."
  reopen GoChat
}

mac_uninstall() {
  stop GoChat
  lib=$HOME/Library
  left=
  for path in /Applications/GoChat.app "$HOME/Applications/GoChat.app" \
    "$lib/Application Scripts/$ID" "$lib/Containers/$ID" "$lib/Application Support/$ID" "$lib/Caches/$ID" "$lib/HTTPStorages/$ID" \
    "$lib/WebKit/$ID" "$lib/Preferences/$ID.plist" "$lib/Saved Application State/$ID.savedState"; do
    rm -rf "$path" 2>/dev/null || left="$left
  $path"
  done
  # Só as chaves do GoChat: o nome do serviço é comum a outros apps Flutter.
  for key in gochat.accounts gochat.panel gochat.lock; do
    security delete-generic-password -s flutter_secure_storage_service -a "$key" >/dev/null 2>&1 || :
    if security find-generic-password -s flutter_secure_storage_service -a "$key" >/dev/null 2>&1; then
      say "Atenção: apague \"$key\" no app Acesso às Chaves."
    fi
  done
  [ -z "$left" ] || die "o macOS não deixou apagar:$left"
  say "GoChat removido."
}

main() {
  action=${1:-install}
  case $action in install | uninstall) ;; *) die "uso: install.sh [install|uninstall]" ;; esac
  [ "$(id -u)" != 0 ] || [ -z "${SUDO_USER:-}" ] || die "rode sem sudo: o GoChat é instalado para o seu usuário"
  [ -n "${HOME:-}" ] || die "HOME não definido"
  trap cleanup EXIT
  trap 'exit 130' INT TERM HUP
  case $(uname -s) in
    Linux) linux_paths && "linux_$action" ;;
    Darwin) "mac_$action" ;;
    *) die "sistema não suportado: $(uname -s)" ;;
  esac
}

# Tudo dentro de funções: um download cortado no meio do "curl | sh" não executa pela metade.
main "$@"
