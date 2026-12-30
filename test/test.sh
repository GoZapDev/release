#!/bin/sh
# Roda DENTRO de um contêiner descartável (test/docker.sh): apaga arquivos do HOME.
set -eu
[ -e /.dockerenv ] || { echo "só em contêiner" >&2; exit 1; }
S=/src/install.sh
command -v curl >/dev/null || { echo "  FALHA sem curl"; exit 1; }
fails=0
ok() { if eval "$2"; then echo "  ok   $1"; else echo "  FALHA $1"; fails=$((fails + 1)); fi; }
w=$(mktemp -d)
export HOME="$w/ho me" && mkdir -p "$HOME"
D=$HOME/.local/opt/gochat
E=$HOME/.local/share/applications/dev.gozap.gochat.desktop

# Pacote falso, para os casos de erro sem rede.
fake() { # pasta versao
  mkdir -p "$1/p/gochat"
  printf '#!/bin/sh\necho %s\n' "$2" >"$1/p/gochat/gochat.sh"
  chmod +x "$1/p/gochat/gochat.sh"
  : >"$1/p/gochat/icon.png"
  for a in x64 arm64; do tar -czf "$1/gochat-linux-$a.tar.gz" -C "$1/p" gochat; done
  echo dmg >"$1/gochat-macos.dmg"
  (cd "$1" && sha256sum gochat-* >SHA256SUMS)
}
fake "$w/v1" 1
fake "$w/v2" 2
run() { rel=$1; shift; GOCHAT_URL="file://$w/$rel" sh "$S" "$@" >"$w/log" 2>&1; }
libc=$(getconf GNU_LIBC_VERSION 2>/dev/null | awk '{split($2,v,"."); print (v[1]>2||v[2]>=38)?"novo":"velho"}')

ok "argumento inválido falha" '! run v1 bobagem'
if [ "$libc" != novo ]; then
  ok "sistema incompatível é recusado" '! run v1 && grep -q glibc "$w/log"'
  ok "nada foi criado" '[ ! -e "$HOME/.local" ]'
else
  ok "instala" 'run v1'
  ok "script no lugar e executável" '[ "$("$D/gochat.sh")" = 1 ]'
  ok "atalho aponta para o app" 'grep -qF "Exec=\"$D/gochat.sh\" %u" "$E"'
  ok "atualiza" 'run v2 && [ "$("$D/gochat.sh")" = 2 ]'
  cp -r "$w/v1" "$w/bad" && echo x >>"$w/bad/gochat-linux-x64.tar.gz" && echo x >>"$w/bad/gochat-linux-arm64.tar.gz"
  ok "checksum errado é recusado" '! run bad && grep -q "não confere" "$w/log"'
  mkdir "$w/semsum" && cp "$w/v1/"gochat-* "$w/semsum/" && : >"$w/semsum/SHA256SUMS"
  ok "sem entrada no SHA256SUMS é recusado" '! run semsum'
  ok "download ausente falha" '! run nada'
  ok "falhas preservam a versão instalada" '[ "$("$D/gochat.sh")" = 2 ]'
  ok "sem restos de preparação" '[ "$(ls -A "$HOME/.local/opt")" = gochat ]'
  mkdir -p "$HOME/.local/share/dev.gozap.gochat" "$HOME/.cache/dev.gozap.gochat" "$HOME/.local/share/outro" "$HOME/.local/opt/.gochat-update-x" "$HOME/.local/opt/.gochat.y" "$HOME/.local/opt/outro"
  ok "desinstala" 'run v1 uninstall'
  ok "app, atalho, dados e cache apagados" '[ ! -e "$D" ] && [ ! -e "$E" ] && [ ! -e "$HOME/.local/share/dev.gozap.gochat" ] && [ ! -e "$HOME/.cache/dev.gozap.gochat" ]'
  ok "o resto fica" '[ -d "$HOME/.local/share/outro" ] && [ "$(ls -A "$HOME/.local/opt")" = outro ]'
  rmdir "$HOME/.local/opt/outro"
  ok "desinstalar de novo não falha" 'run v1 uninstall'
  OLD=$PATH
  mkdir "$w/root" "$w/mvf" "$w/dev" "$w/st"
  printf '#!/bin/sh\necho 0\n' >"$w/root/id"
  # mv que falha só na troca da versão nova.
  printf '#!/bin/sh\ncase $1 in */.gochat.*/gochat) exit 1 ;; esac\nexec %s "$@"\n' "$(command -v mv)" >"$w/mvf/mv"
  printf '#!/bin/sh\necho glibc 2.42.9000\n' >"$w/dev/getconf"
  printf '#!/bin/sh\nexit 0\n' >"$w/st/pgrep"
  printf '#!/bin/sh\necho "$*" >>"%s/st.log"\n' "$w" >"$w/st/secret-tool"
  printf '#!/bin/sh\necho "$*" >>"%s/kill.log"\n' "$w" >"$w/st/pkill"
  printf '#!/bin/sh\nexit 0\n' >"$w/st/sleep"
  # mv que manda TERM ao script logo depois de tirar a versão instalada do lugar.
  mkdir "$w/sig"
  printf '#!/bin/sh\n%s "$@" || exit 1\ncase $2 in */old) kill -TERM $PPID ;; esac\n' "$(command -v mv)" >"$w/sig/mv"
  chmod +x "$w/sig/mv" "$w/root/id" "$w/mvf/mv" "$w/dev/getconf" "$w/st/"*
  PATH=$w/root:$OLD
  ok "sudo é recusado" '! SUDO_USER=alguem run v1 && grep -q "sem sudo" "$w/log"'
  PATH=$OLD; run v2
  PATH=$w/mvf:$OLD
  ok "falha na troca devolve a anterior" '! run v1 && [ "$("$D/gochat.sh")" = 2 ] && [ "$(ls -A "$HOME/.local/opt")" = gochat ]'
  PATH=$w/sig:$OLD
  ok "sinal no meio da troca devolve a anterior" '! run v1 && [ "$("$D/gochat.sh")" = 2 ] && [ "$(ls -A "$HOME/.local/opt")" = gochat ]'
  PATH=$w/dev:$OLD
  ok "glibc de desenvolvimento é aceita" 'run v1'
  PATH=$w/st:$OLD
  ok "avisa para reabrir o app aberto" 'run v2 && grep -q "Feche e abra" "$w/log"'
  : >/tmp/gochat_voice_1.m4a; : >/tmp/colado-1.png; : >/tmp/ligacao-a.ogg
  ok "limpa chaveiro e temporários" 'run v2 uninstall && grep -qx "clear account dev.gozap.gochat.secureStorage" "$w/st.log" && grep -q -- "-x -u .* gochat$" "$w/kill.log" && [ ! -e /tmp/gochat_voice_1.m4a ] && [ ! -e /tmp/colado-1.png ] && [ ! -e /tmp/ligacao-a.ogg ] && ! grep -q Atenção "$w/log"'
  PATH=$OLD
  export XDG_DATA_HOME="$w/xd" XDG_CACHE_HOME="$w/xc"
  ok "respeita XDG" 'run v1 && [ -f "$w/xd/applications/dev.gozap.gochat.desktop" ] && mkdir -p "$w/xd/dev.gozap.gochat" && run v1 uninstall && [ ! -e "$w/xd/dev.gozap.gochat" ]'
  unset XDG_DATA_HOME XDG_CACHE_HOME
fi

# macOS simulado: só a lógica do script (hdiutil/ditto/security são falsos).
mkdir "$w/mac"
printf '#!/bin/sh\n[ "$1" = -s ] && echo Darwin || echo arm64\n' >"$w/mac/uname"
cat >"$w/mac/hdiutil" <<EOF
#!/bin/sh
echo "\$*" >>"$w/hdi"
[ "\$1" = attach ] || exit 0
while [ \$# -gt 1 ]; do [ "\$1" = -mountpoint ] && mkdir -p "\$2/GoChat.app/Contents"; shift; done
EOF
printf '#!/bin/sh\ncp -R "$1" "$2"\n' >"$w/mac/ditto"
printf '#!/bin/sh\necho "$*" >>"%s/sec"\n' "$w" >"$w/mac/security"
chmod +x "$w/mac/"*
OLD=$PATH
PATH=$w/mac:$PATH
A=/Applications
[ -w "$A" ] 2>/dev/null || A=$HOME/Applications
ok "mac: instala" 'run v1 && [ -d "$A/GoChat.app/Contents" ]'
ok "mac: desmonta o dmg" 'grep -q detach "$w/hdi"'
mkdir -p "$HOME/Library/Containers/dev.gozap.gochat" "$HOME/Library/Application Scripts/dev.gozap.gochat" "$HOME/Library/Application Support/dev.gozap.gochat" "$HOME/Library/Caches/outro"
ok "mac: desinstala" 'run v1 uninstall && [ ! -e "$A/GoChat.app" ] && [ ! -e "$HOME/Library/Containers/dev.gozap.gochat" ] && [ ! -e "$HOME/Library/Application Scripts/dev.gozap.gochat" ] && [ ! -e "$HOME/Library/Application Support/dev.gozap.gochat" ] && [ -d "$HOME/Library/Caches/outro" ]'
ok "mac: apaga só as chaves do GoChat" '[ "$(sed -n "s/^delete-.*-a //p" "$w/sec" | tr "\n" " ")" = "gochat.accounts gochat.panel gochat.lock " ]'
  # dmg que não desmonta e temporário que não sai: a versão anterior tem de voltar.
  mkdir "$w/busy"
  printf '#!/bin/sh\n[ "$1" = detach ] && exit 16\nexec "%s/mac/hdiutil" "$@"\n' "$w" >"$w/busy/hdiutil"
  printf '#!/bin/sh\ncase $2 in /tmp/tmp.*) exit 1 ;; esac\nexec %s "$@"\n' "$(command -v rm)" >"$w/busy/rm"
  printf '#!/bin/sh\ncase $1 in */.gochat.*/GoChat.app) exit 1 ;; esac\nexec %s "$@"\n' "$(command -v mv)" >"$w/busy/mv"
  chmod +x "$w/busy/"*
  run v1
  : >"$A/GoChat.app/antigo"
  PATH=$w/busy:$PATH
  ok "mac: dmg preso não impede a restauração" '! run v1 && [ -e "$A/GoChat.app/antigo" ]'
PATH=$OLD

# Ponta a ponta com o release real.
if [ "${E2E:-}" = 1 ] && [ "$libc" = novo ]; then
  if sh "$S" >"$w/log" 2>&1; then
    ok "real: binário, atalho e libs no lugar" '[ -x "$D/gochat" ] && [ -x "$D/gochat.sh" ] && [ -f "$D/icon.png" ] && [ -f "$E" ]'
    ok "real: não pede Java" '! grep -q libjvm "$w/log"'
    ok "real: desinstala" 'sh "$S" uninstall >"$w/log" 2>&1 && [ ! -e "$D" ] && [ ! -e "$E" ]'
  else
    echo "  FALHA real"; cat "$w/log"; fails=$((fails + 1))
  fi
fi
[ "$fails" = 0 ] || { echo "$fails falha(s)"; exit 1; }
