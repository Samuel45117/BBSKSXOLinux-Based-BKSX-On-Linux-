#!/usr/bin/env bash
set -euo pipefail

# Cria um release contendo os .deb em artifacts/, o SHA256SUMS e logs relevantes
# Uso: ./make-release.sh [versão-opcional]

VER="${1:-linux-6.8-$(date +%Y%m%d-%H%M%S)}"
OUTDIR="releases"
mkdir -p "$OUTDIR"
RELEASE_TGZ="$OUTDIR/$VER.tar.gz"

echo "Criando release: $RELEASE_TGZ"

# Incluir artifacts, checksums e logs
tar -C . -czf "$RELEASE_TGZ" \
  artifacts/SHA256SUMS \
  artifacts/*.deb \
  kernel-build.log bindeb-pkg.log BUILD-KERNEL.md README.md

# Gera SHA256 do release
sha256sum "$RELEASE_TGZ" > "$RELEASE_TGZ".sha256

# Mostrar resultado
ls -lh "$RELEASE_TGZ" "$RELEASE_TGZ".sha256

echo "Release criado: $RELEASE_TGZ"

echo "DICA: Rode ./sign-artifacts.sh '$RELEASE_TGZ' para assinar com GPG (se disponível)."
