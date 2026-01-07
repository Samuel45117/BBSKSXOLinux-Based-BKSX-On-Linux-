#!/usr/bin/env bash
set -euo pipefail

# Script seguro para instalar os pacotes do kernel gerados em ./artifacts
# Ele pede confirmação antes de executar e não reinicia automaticamente.

ARTIFACT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/artifacts"

if [ ! -d "$ARTIFACT_DIR" ]; then
  echo "Pasta de artifacts não encontrada: $ARTIFACT_DIR" >&2
  exit 1
fi

PKGS=("$ARTIFACT_DIR"/linux-*.deb)

if [ ${#PKGS[@]} -eq 0 ]; then
  echo "Nenhum pacote linux-*.deb encontrado em $ARTIFACT_DIR" >&2
  exit 1
fi

echo "Os seguintes pacotes serão instalados no host:" 
printf '  %s\n' "${PKGS[@]}"

read -rp "Confirma instalar estes pacotes no host? [y/N] " confirm
case "$confirm" in
  y|Y) ;;
  *) echo "Instalação abortada."; exit 0 ;;
esac

# Instala com sudo (pede senha se necessário)
sudo dpkg -i "${PKGS[@]}" || true
sudo apt-get -f install -y

echo
echo "Instalação concluída (se não houve erros graves)."
echo "Para ativar o novo kernel, execute manualmente (se aplicável):"
echo "  sudo update-grub"
echo "e então reinicie o sistema quando estiver pronto."

echo "DICA: verifique os checksums em $ARTIFACT_DIR/SHA256SUMS" 

exit 0
