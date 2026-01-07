#!/usr/bin/env bash
set -euo pipefail

# Cria um initramfs que roda /bb-shell.py com /usr/bin/python3
# Uso: sudo ./build-initramfs.sh (recomenda-se rodar com sudo para preservar permissões)

OUT=initramfs.cpio.gz
WORKDIR=initramfs
PYBIN=$(command -v python3 || true)
BUSYBOX=$(command -v busybox || true)

if [ -z "$PYBIN" ]; then
  echo "python3 não encontrado. Instale python3 no host antes de executar." >&2
  exit 1
fi

if [ -z "$BUSYBOX" ]; then
  echo "busybox não encontrado. Instalando busybox-static..."
  sudo apt-get update -y
  sudo apt-get install -y busybox-static
  BUSYBOX=$(command -v busybox)
fi

rm -rf "$WORKDIR"
mkdir -p "$WORKDIR"/{bin,sbin,usr/bin,lib,lib64,proc,sys,dev,tmp}
chmod 755 "$WORKDIR"

# Copiar busybox estático para /bin/busybox e criar symlinks básicos (ls, sh)
cp "$BUSYBOX" "$WORKDIR/bin/busybox"
chmod +x "$WORKDIR/bin/busybox"
ln -s busybox "$WORKDIR/bin/sh" || true
ln -s busybox "$WORKDIR/bin/ls" || true

# Copiar python e bibliotecas dependentes (usando ldd)
PYDEST="$WORKDIR/usr/bin/python3"
mkdir -p "$(dirname "$PYDEST")"
cp "$PYBIN" "$PYDEST"
chmod +x "$PYDEST"

# Copiar dependências listadas por ldd
echo "Copiando bibliotecas necessárias para Python..."
ldd "$PYBIN" | awk '/=>/ {print $(NF-1)}; /ld-linux/ {print $1}' | while read -r lib; do
  if [ -z "$lib" ] || [ "$lib" = "not" ]; then
    continue
  fi
  # Preserve path under workdir (cp --parents) so /lib/x86_64... is copied correctly
  sudo cp --parents -L "$lib" "$WORKDIR/" || true
done

# Copiar arquivo do shell
cp shell.py "$WORKDIR/bb-shell.py"
chmod +x "$WORKDIR/bb-shell.py"

# Criar /init que monta pseudo-fs e executa python shell
cat > "$WORKDIR/init" <<'INIT'
#!/bin/sh
set -e
# Mount required filesystems
mount -t proc proc /proc || true
mount -t sysfs sys /sys || true
mount -t devtmpfs devtmpfs /dev || true
mount -t tmpfs tmpfs /tmp || true

echo "Init: starting /bb-shell.py"
# Export PATH to include /bin and /usr/bin
export PATH=/bin:/usr/bin
exec /usr/bin/python3 /bb-shell.py
INIT

chmod +x "$WORKDIR/init"

# Ensure devices provided by kernel (devtmpfs) will populate /dev after mount

# Criar arquivo cpio
pushd "$WORKDIR" >/dev/null
find . | cpio -H newc -o | gzip -9 > "../$OUT"
popd >/dev/null

echo "Initramfs criado: $OUT"
ls -lh "$OUT"

exit 0
