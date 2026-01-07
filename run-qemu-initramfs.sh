#!/usr/bin/env bash
set -euo pipefail

# Roda o kernel compilado com um initramfs criado por build-initramfs.sh
# Uso: ./run-qemu-initramfs.sh [--run]

BZIMAGE="linux-6.8/arch/x86/boot/bzImage"
INITRD="initramfs.cpio.gz"
MEM="1024"

if [ ! -f "$BZIMAGE" ]; then
  echo "bzImage não encontrado: $BZIMAGE" >&2
  exit 2
fi
if [ ! -f "$INITRD" ]; then
  echo "initramfs não encontrado: $INITRD" >&2
  echo "Execute ./build-initramfs.sh primeiro." >&2
  exit 2
fi

if ! command -v qemu-system-x86_64 >/dev/null 2>&1; then
  echo "qemu-system-x86_64 não encontrado. Instalando qemu..."
  sudo apt-get update -y
  sudo apt-get install -y qemu-system-x86
fi

CMD=(qemu-system-x86_64 -m "$MEM" -nographic -kernel "$BZIMAGE" -initrd "$INITRD" -append "console=ttyS0 rdinit=/init" -serial stdio)

echo "Comando QEMU: ${CMD[*]}"

if [ "${1:-}" = "--run" ]; then
  echo "Iniciando QEMU... (Ctrl-a x para fechar se usar monitor)"
  exec "${CMD[@]}"
else
  echo "Para executar: $0 --run"
fi
