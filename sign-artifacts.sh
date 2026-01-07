#!/usr/bin/env bash
set -euo pipefail

# Assina um arquivo com GPG (detached ASCII-armored signature)
# Uso: ./sign-artifacts.sh path/to/artifact.tar.gz

if [ $# -ne 1 ]; then
  echo "Uso: $0 <arquivo>" >&2
  exit 2
fi

FILE="$1"
if [ ! -f "$FILE" ]; then
  echo "Arquivo não encontrado: $FILE" >&2
  exit 2
fi

if ! command -v gpg >/dev/null 2>&1; then
  echo "gpg não encontrado, instale GnuPG para assinar arquivos." >&2
  exit 1
fi

echo "Assinando $FILE com GPG (detached ASCII)..."

gpg --armor --detach-sign "$FILE"

echo "Assinatura criada: $FILE.asc"

echo "DICA: compartilhe o arquivo e o .asc; verifique com './verify-signature.sh <arquivo> <assinatura>'"
