#!/usr/bin/env bash
set -euo pipefail

# Script auxiliar para testar o bzImage gerado com QEMU.
# Ele não fabrica um rootfs; fornece um comando de exemplo e pode rodar se você passar --run.
# Requisitos: qemu-system-x86_64

RUN=false
if [ "${1:-}" = "--run" ]; then
  RUN=true
fi

BZIMAGE="linux-6.8/arch/x86/boot/bzImage"

if [ ! -f "$BZIMAGE" ]; then
  echo "bzImage não encontrado em: $BZIMAGE" >&2
  exit 2
fi

CMD=(qemu-system-x86_64 -m 1024 -nographic -kernel "$BZIMAGE" -append "console=ttyS0" -serial stdio)

cat <<EOF
Comando sugerido para testar o kernel com QEMU (sem rootfs):
  ${CMD[*]}

Observação: sem initramfs/rootfs o kernel pode travar na falta do init. Para um teste completo, forneça um initramfs com -initrd <arquivo> ou use uma imagem de disco (-hda).
Exemplos:
  - Criar initramfs mínimo e usar: -initrd initramfs.cpio.gz
  - Usar disco existente: -hda my-root.img -append "root=/dev/sda console=ttyS0"

Se quiser apenas executar o comando acima, rode:
  ./test-kernel-qemu.sh --run
EOF

if $RUN; then
  if ! command -v qemu-system-x86_64 >/dev/null 2>&1; then
    echo "qemu-system-x86_64 não encontrado; instale QEMU." >&2
    exit 1
  fi
  echo "Executando QEMU... (Ctrl-a x para sair do QEMU se usar -serial stdio)"
  exec "${CMD[@]}"
fi
