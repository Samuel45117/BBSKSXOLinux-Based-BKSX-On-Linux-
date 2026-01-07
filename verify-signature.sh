#!/usr/bin/env bash
set -euo pipefail

# Verifica uma assinatura ASCII-armored criada por gpg --detach-sign
# Uso: ./verify-signature.sh <arquivo> [assinatura.asc]

if [ $# -lt 1 ]; then
  echo "Uso: $0 <arquivo> [assinatura.asc]" >&2
  exit 2
fi

FILE="$1"
SIG="${2:-$1.asc}"

if [ ! -f "$FILE" ]; then
  echo "Arquivo não encontrado: $FILE" >&2
  exit 2
fi
if [ ! -f "$SIG" ]; then
  echo "Assinatura não encontrada: $SIG" >&2
  exit 2
fi

if ! command -v gpg >/dev/null 2>&1; then
  echo "gpg não encontrado." >&2
  exit 1
fi

echo "Verificando assinatura $SIG para $FILE..."
gpg --verify "$SIG" "$FILE"

echo "Se gpg não reconhecer a chave, importe a chave pública do autor antes de verificar."
