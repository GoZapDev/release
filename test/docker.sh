#!/bin/sh
# Testa o install.sh em várias distros, com usuário comum. Uso: test/docker.sh [imagem...]
cd "$(dirname "$0")/.." || exit 1
[ $# -gt 0 ] || set -- ubuntu:24.04 ubuntu:22.04 debian:13 debian:12 fedora:latest archlinux:latest \
  opensuse/tumbleweed rockylinux:9 alpine:latest
failed=
for img in "$@"; do
  echo "== $img"
  # As imagens mínimas não trazem curl/tar; instala só o que o usuário já teria num desktop.
  docker run --rm -v "$PWD:/src:ro" -e E2E="${E2E:-1}" "$img" sh -c '
    { if command -v apt-get >/dev/null; then apt-get update -qq && apt-get install -yqq curl ca-certificates
      elif command -v pacman >/dev/null; then :
      elif command -v dnf >/dev/null; then command -v curl && command -v tar && command -v gzip || dnf install -yq curl tar gzip
      elif command -v zypper >/dev/null; then zypper -n -q install curl tar gzip gawk
      else apk add -q curl; fi; } >/dev/null 2>&1
    # chroot troca para um usuário sem privilégio sem depender de su/useradd.
    if command -v setpriv >/dev/null && setpriv --help 2>&1 | grep -q reuid; then
      exec setpriv --reuid=1000 --regid=1000 --clear-groups sh /src/test/test.sh
    fi
    exec sh /src/test/test.sh' || failed="$failed $img"
done
[ -z "$failed" ] || { echo "falharam:$failed"; exit 1; }
echo "todas as distros passaram"
