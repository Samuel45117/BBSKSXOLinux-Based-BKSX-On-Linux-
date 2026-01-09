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

# Copiar busybox estático para /bin/busybox e criar symlinks básicos (ls, sh, mount, mknod)
cp "$BUSYBOX" "$WORKDIR/bin/busybox"
chmod +x "$WORKDIR/bin/busybox"
ln -s busybox "$WORKDIR/bin/sh" || true
ln -s busybox "$WORKDIR/bin/ls" || true
ln -s busybox "$WORKDIR/bin/mount" || true
ln -s busybox "$WORKDIR/bin/mknod" || true
ln -s busybox "$WORKDIR/bin/echo" || true
ln -s busybox "$WORKDIR/bin/wget" || true
mkdir -p "$WORKDIR/usr/bin" || true
ln -s /bin/wget "$WORKDIR/usr/bin/wget" || true


# Criar alguns nós de dispositivo básicos caso devtmpfs ainda não esteja disponível (requer sudo)
sudo mknod -m 622 "$WORKDIR/dev/console" c 5 1 || true
sudo mknod -m 666 "$WORKDIR/dev/null" c 1 3 || true
sudo mknod -m 666 "$WORKDIR/dev/zero" c 1 5 || true
sudo mknod -m 666 "$WORKDIR/dev/ttyS0" c 4 64 || true
sudo mknod -m 444 "$WORKDIR/dev/urandom" c 1 9 || true
sudo mknod -m 444 "$WORKDIR/dev/random" c 1 8 || true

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

# Copiar libs de compressão (zlib/bz2/lzma) que podem ser carregadas por módulos
for candidate in /lib/*/libz.so.* /lib64/*/libz.so.* /usr/lib/*/libz.so.* /usr/lib64/*/libz.so.* /lib/*/libbz2.so.* /usr/lib/*/libbz2.so.* /usr/lib/*/liblzma.so.*; do
  if [ -e "$candidate" ]; then
    REAL=$(readlink -f "$candidate" || true)
    if [ -n "$REAL" ]; then
      echo "Incluindo biblioteca: $REAL"
      sudo cp --parents -L "$REAL" "$WORKDIR/" || true
    fi
  fi
done

# Garantir que libz esteja também em /lib/x86_64-linux-gnu (alguns binários procuram aqui)
if [ -e "/usr/lib/x86_64-linux-gnu/libz.so.1.3" ]; then
  sudo mkdir -p "$WORKDIR/lib/x86_64-linux-gnu"
  sudo cp -L /usr/lib/x86_64-linux-gnu/libz.so.1.3 "$WORKDIR/lib/x86_64-linux-gnu/" || true
  (cd "$WORKDIR/lib/x86_64-linux-gnu" && sudo ln -sf libz.so.1.3 libz.so.1) || true
fi

# Incluir OpenSSL (libssl / libcrypto) para habilitar _ssl e HTTPS
for lib in /usr/lib/x86_64-linux-gnu/libssl.so.* /usr/lib/x86_64-linux-gnu/libcrypto.so.*; do
  if [ -e "$lib" ]; then
    REAL=$(readlink -f "$lib" || true)
    if [ -n "$REAL" ]; then
      echo "Incluindo OpenSSL: $REAL"
      sudo mkdir -p "$WORKDIR/usr/lib/x86_64-linux-gnu"
      sudo cp -L "$REAL" "$WORKDIR/usr/lib/x86_64-linux-gnu/" || true
    fi
  fi
done

# Também garantir symlinks compatíveis em /lib
sudo mkdir -p "$WORKDIR/lib/x86_64-linux-gnu"
if [ -e "/usr/lib/x86_64-linux-gnu/libssl.so.3" ]; then
  sudo cp -L /usr/lib/x86_64-linux-gnu/libssl.so.3 "$WORKDIR/lib/x86_64-linux-gnu/" || true
  (cd "$WORKDIR/lib/x86_64-linux-gnu" && sudo ln -sf libssl.so.3 libssl.so) || true
fi
if [ -e "/usr/lib/x86_64-linux-gnu/libcrypto.so.3" ]; then
  sudo cp -L /usr/lib/x86_64-linux-gnu/libcrypto.so.3 "$WORKDIR/lib/x86_64-linux-gnu/" || true
  (cd "$WORKDIR/lib/x86_64-linux-gnu" && sudo ln -sf libcrypto.so.3 libcrypto.so) || true
fi

# Copiar arquivo do shell
cp shell.py "$WORKDIR/bb-shell.py"
chmod +x "$WORKDIR/bb-shell.py"

# Compilar e incluir exemplos ELF (.bef) para testes se houver gcc
EXAMPLES=(
  "example/hello.c:hello.bef"
  "example/calc.c:calc.bef"
  "example/sum.c:sum.bef"
  "example/echoargs.c:echoargs.bef"
)
if command -v gcc >/dev/null 2>&1; then
  for pair in "${EXAMPLES[@]}"; do
    SRC=${pair%%:*}
    OUTNAME=${pair##*:}
    if [ -f "$SRC" ]; then
      echo "Compilando $SRC..."
      TMP_OUT=/tmp/$OUTNAME
      # tentar link estático como preferência, cair para dinâmico se falhar
      gcc -static -O2 -s -o "$TMP_OUT" "$SRC" 2>/tmp/gcc-output.log || gcc -O2 -s -o "$TMP_OUT" "$SRC" 2>>/tmp/gcc-output.log || true
      if [ -f "$TMP_OUT" ]; then
        sudo mkdir -p "$WORKDIR/bin"
        sudo cp "$TMP_OUT" "$WORKDIR/bin/$OUTNAME" || true
        sudo chmod +x "$WORKDIR/bin/$OUTNAME" || true
        echo "Incluido $OUTNAME"
        # se não for static, copiar dependências
        if ! file "$TMP_OUT" | grep -q 'statically linked'; then
          echo "Incluindo dependências para $OUTNAME"
          ldd "$TMP_OUT" | awk '/=>/ {print $(NF-1)}; /ld-linux/ {print $1}' | while read -r lib; do
            if [ -n "$lib" ] && [ -e "$lib" ]; then
              sudo cp --parents -L "$lib" "$WORKDIR/" || true
            fi
          done
        fi
      else
        echo "Falha ao compilar $SRC; ver /tmp/gcc-output.log" || true
      fi
    fi
  done
fi

# Opcional: embutir gcc inteiro no initramfs (INCLUDE_GCC=1) — reduzido, pode aumentar o tamanho
if [ "${INCLUDE_GCC:-0}" = "1" ] && command -v gcc >/dev/null 2>&1; then
  echo "Incluindo gcc no initramfs (opcional, aumenta bastante o tamanho)..."
  sudo cp --parents "$(command -v gcc)" "$WORKDIR/" || true
  ldd "$(command -v gcc)" | awk '/=>/ {print $(NF-1)}; /ld-linux/ {print $1}' | while read -r lib; do
    if [ -n "$lib" ] && [ -e "$lib" ]; then
      sudo cp --parents -L "$lib" "$WORKDIR/" || true
    fi
  done
  if [ -d "/usr/lib/gcc" ]; then
    sudo mkdir -p "$WORKDIR/usr/lib"
    sudo cp -a /usr/lib/gcc "$WORKDIR/usr/lib/" || true
    # Copiar dependências para binários dentro de /usr/lib/gcc (ex: cc1)
    find /usr/lib/gcc -type f -executable 2>/dev/null | while read -r exe; do
      ldd "$exe" 2>/dev/null | awk '/=>/ {print $(NF-1)}; /ld-linux/ {print $1}' | while read -r lib; do
        if [ -n "$lib" ] && [ -e "$lib" ]; then
          sudo cp --parents -L "$lib" "$WORKDIR/" || true
        fi
      done
    done
  fi
  # gcc também costuma precisar de includes/headers ao compilar dentro do initramfs;
  # não copiamos headers por padrão porque isso aumenta ainda mais o tamanho.
fi

# Optionally create a Python diagnostics script for boot-time debugging
# Set INCLUDE_PYTHON_DIAG=1 when running build-initramfs.sh to include it.
if [ "${INCLUDE_PYTHON_DIAG:-0}" = "1" ]; then
  cat > "$WORKDIR/usr/bin/python-diagnostics.sh" <<'PYDIAG'
#!/bin/sh
set -e
LOG=/tmp/python-diagnostic.log
rm -f "$LOG"
exec 1>>"$LOG" 2>&1

echo "=== Python diagnostics ==="
date
echo "Environment:"; env | sort

echo "Filesystem layout checks:"
for cand in /home/*/.python/current /usr/local/python/3.12.1 /usr/local /opt/python* /; do
  echo "-- checking: $cand"
  if [ -d "$cand/lib/python3.12/encodings" ]; then
    echo "FOUND encodings at: $cand/lib/python3.12/encodings"
    ls -la "$cand/lib/python3.12" || true
    break
  else
    echo "no encodings in $cand"
  fi
done

echo "--- ls / (top-level) ---"
ls -la /

echo "--- /usr/bin/python3 -V and -v output ---"
/usr/bin/python3 -V || true
/usr/bin/python3 -v -c "" || true

echo "--- try importing encodings explicitly ---"
/usr/bin/python3 -c "import encodings; print('encodings OK', getattr(encodings,'__file__',None))" || true

echo "=== end diagnostics ==="
PYDIAG

  chmod +x "$WORKDIR/usr/bin/python-diagnostics.sh"
fi

# Copiar diretório padrão do Python (sys.prefix) para incluir stdlib (site, encodings)
PY_PREFIX=$("$PYBIN" -c 'import sys; print(sys.prefix)')
echo "Detectado PY_PREFIX=$PY_PREFIX"
if [ -d "$PY_PREFIX" ]; then
  # Resolver links simbólicos para copiar o conteúdo real (evita links absolutos
  # apontando para caminhos não incluídos no initramfs)
  REAL_PREFIX=$(readlink -f "$PY_PREFIX" || true)
  if [ -n "$REAL_PREFIX" ] && [ -d "$REAL_PREFIX" ]; then
    echo "Copiando Python stdlib real de $REAL_PREFIX para /usr/local/python/3.12.1..."
    sudo mkdir -p "$WORKDIR/usr/local/python/3.12.1/lib"
    # Copiar apenas o que é necessário (lib/python3.12 e lib-dynload etc.)
    sudo cp -a "$REAL_PREFIX/lib/python3.12" "$WORKDIR/usr/local/python/3.12.1/lib/" || true
    # Copiar também bin/include se existirem (não estritamente necessário, mas útil)
    if [ -d "$REAL_PREFIX/bin" ]; then
      sudo cp -a "$REAL_PREFIX/bin" "$WORKDIR/usr/local/python/3.12.1/" || true
    fi
    if [ -d "$REAL_PREFIX/include" ]; then
      sudo cp -a "$REAL_PREFIX/include" "$WORKDIR/usr/local/python/3.12.1/" || true
    fi
    echo "Conteúdo copiado para $WORKDIR/usr/local/python/3.12.1"
  else
    echo "Falha ao resolver $PY_PREFIX; copiando com --parents como fallback..."
    sudo cp -a --parents "$PY_PREFIX" "$WORKDIR/" || true
  fi

  # Garantir compatibilidade com o prefix embutido no binário Python
  # (ex.: /usr/local/python/3.12.1). Criar o diretório /usr/local/python/3.12.1
  # (ou um symlink interno que aponte para ele) para que sys.prefix exista
  # dentro do initramfs.
  sudo mkdir -p "$WORKDIR/usr/local/python/3.12.1"
  echo "Garantida presença de /usr/local/python/3.12.1 no initramfs"
else
  echo "Aviso: PY_PREFIX $PY_PREFIX não encontrado; Python stdlib pode estar faltando" >&2
fi

# Criar /init que monta pseudo-fs e executa python shell (com fallback para BusyBox sh)
cat > "$WORKDIR/init" <<'INIT'
#!/bin/sh
set -e

# PATH básico
export PATH=/bin:/usr/bin

# Garantir /dev e montar pseudo-fs
mkdir -p /dev /proc /sys /tmp
chmod 755 /dev

# Preferir busybox mount se disponível
if [ -x /bin/mount ]; then
  /bin/mount -t devtmpfs devtmpfs /dev || true
  /bin/mount -t proc proc /proc || true
  /bin/mount -t sysfs sys /sys || true
  /bin/mount -t tmpfs tmpfs /tmp || true
else
  mount -t devtmpfs devtmpfs /dev || true
  mount -t proc proc /proc || true
  mount -t sysfs sys /sys || true
  mount -t tmpfs tmpfs /tmp || true
fi

# Criar nós de dispositivo se necessário (fallback)
if [ ! -e /dev/urandom ]; then
  if [ -x /bin/busybox ]; then
    /bin/busybox mknod -m 622 /dev/console c 5 1 || true
    /bin/busybox mknod -m 666 /dev/null c 1 3 || true
    /bin/busybox mknod -m 666 /dev/zero c 1 5 || true
    /bin/busybox mknod -m 666 /dev/ttyS0 c 4 64 || true
    /bin/busybox mknod -m 444 /dev/urandom c 1 9 || true
    /bin/busybox mknod -m 444 /dev/random c 1 8 || true
  else
    mknod -m 622 /dev/console c 5 1 || true
    mknod -m 666 /dev/null c 1 3 || true
    mknod -m 666 /dev/zero c 1 5 || true
    mknod -m 666 /dev/ttyS0 c 4 64 || true
    mknod -m 444 /dev/urandom c 1 9 || true
    mknod -m 444 /dev/random c 1 8 || true
  fi
fi

# Tentar configurar rede automaticamente (DHCP) para permitir downloads
# Utiliza BusyBox (udhcpc/ifconfig/ip) quando disponível; escreve um
# /etc/resolv.conf com um nameserver padrão se DHCP não fornecer resolução.
echo "Tentando configurar rede (DHCP)..."
if [ -x /bin/busybox ]; then
  # subir interface
  if /bin/busybox ip link show eth0 >/dev/null 2>&1; then
    /bin/busybox ip link set eth0 up || /bin/busybox ifconfig eth0 up || true
  else
    /bin/busybox ifconfig eth0 up >/dev/null 2>&1 || true
  fi

  # tentar DHCP com udhcpc (timeout 4 tentativas)
  if /bin/busybox udhcpc --help >/dev/null 2>&1; then
    /bin/busybox udhcpc -i eth0 -t 4 -q || true
  fi
fi

# garantir /etc e um resolv.conf mínimo se não houver resolução
mkdir -p /etc || true
if [ ! -s /etc/resolv.conf ]; then
  echo "nameserver 8.8.8.8" >/etc/resolv.conf || true
fi

# Mostrar resolv.conf e diagnósticos de rede para facilitar depuração
echo "--- /etc/resolv.conf ---"
cat /etc/resolv.conf || true
echo "------------------------"

echo "--- ping 8.8.8.8 (conectividade IP) ---"
if /bin/busybox ping -c 2 -W 1 8.8.8.8 >/tmp/ping8.out 2>&1; then
  cat /tmp/ping8.out || true
else
  cat /tmp/ping8.out || true
fi

echo "--- ping python.org (DNS) ---"
if /bin/busybox ping -c 2 -W 2 python.org >/tmp/pingname.out 2>&1; then
  cat /tmp/pingname.out || true
else
  cat /tmp/pingname.out || true
fi

echo "--- ip addr show eth0 ---"
/bin/busybox ip addr show eth0 2>/dev/null || /bin/busybox ifconfig eth0 2>/dev/null || true

echo "--- ip route ---"
/bin/busybox ip route 2>/dev/null || /bin/busybox route 2>/dev/null || true


# Se houver uma cópia da stdlib Python, exportar PYTHONHOME e PYTHONPATH
# Detectar automaticamente um prefix que contém a stdlib; procurar pela
# presença de 'lib/python3.12/encodings' em locais comuns. Isso evita que
# o script init gerado dependa do caminho de build do sistema e falhe ao
# localizar 'encodings' em runtime.
if [ -z "$PY_PREFIX" ]; then
  for cand in /home/*/.python/current /usr/local/python/3.12.1 /usr/local /opt/python* /; do
    if [ -d "$cand/lib/python3.12/encodings" ]; then
      PY_PREFIX="$cand"
      break
    fi
  done
fi

if [ -n "$PY_PREFIX" ] && [ -d "$PY_PREFIX/lib/python3.12/encodings" ]; then
  export PYTHONHOME="$PY_PREFIX"
  export PYTHONPATH="$PY_PREFIX/lib/python3.12:$PY_PREFIX/lib/python3.12/lib-dynload"
  echo "Usando stdlib Python em: $PY_PREFIX"
else
  echo "Aviso: não foi detectada stdlib Python com 'encodings' — Python pode falhar" >&2
fi

# Gerar diagnóstico detalhado antes de tentar executar o Python
if [ -x /usr/bin/python-diagnostics.sh ]; then
  echo "Gerando diagnóstico Python..."
  /usr/bin/python-diagnostics.sh >/tmp/python-diagnostic.log 2>&1 || true
  echo "Diagnóstico escrito em /tmp/python-diagnostic.log"
  echo "----- Início do diagnóstico (cat) -----"
  cat /tmp/python-diagnostic.log || true
  echo "----- Fim do diagnóstico -----"
fi

# Tentar configurar rede via DHCP (eth0) usando BusyBox udhcpc, se disponível
echo "Tentando configurar rede (DHCP em eth0)..."
# subir interface (fallback, caso ifconfig/ip esteja disponível no BusyBox)
/bin/busybox ifconfig eth0 up 2>/dev/null || true
# tentar obter IP via udhcpc (pode falhar sem suporte)
/bin/busybox udhcpc -i eth0 -n -q >/tmp/udhcpc.log 2>&1 || true
echo "--- udhcpc output ---"
cat /tmp/udhcpc.log || true
# mostrar configuração de rede e resolv
/bin/busybox ifconfig || true
echo "--- /etc/resolv.conf ---"
cat /etc/resolv.conf || true

# Testes adicionais de conectividade para diagnóstico
echo "--- Teste de conectividade ---"
/bin/busybox ping -c 1 -W 2 8.8.8.8 >/tmp/ping_ip.log 2>&1 || true
/bin/busybox ping -c 1 -W 2 python.org >/tmp/ping_host.log 2>&1 || true
cat /tmp/ping_ip.log || true
cat /tmp/ping_host.log || true
# rota
if /bin/busybox route >/dev/null 2>&1; then
  /bin/busybox route -n || true
elif /bin/busybox ip >/dev/null 2>&1; then
  /bin/busybox ip route || true
fi

# Mostrar conteúdo de /bin para confirmar exemplos incluídos
echo "--- /bin contents (from initramfs) ---"
ls -la /bin || true
# também mostrar arquivo e ldd para arquivos .bef para diagnóstico
if command -v file >/dev/null 2>&1; then
  for f in /bin/*.bef; do
    # pular se o glob não encontrou nada
    [ -e "$f" ] || continue
    echo "file: $f"; file "$f" || true
    echo "ldd: $f"; ldd "$f" 2>&1 || true
  done
fi


# Tentar executar o shell Python como PID 1, com timeout e fallback
if [ -x /usr/bin/python3 ]; then
  echo "Init: tentando iniciar Python shell..."
  /usr/bin/python3 /bb-shell.py || true
  echo "Python shell terminou ou falhou; caindo para BusyBox sh"
fi

# Fallback: executar BusyBox shell como init (mantém o sistema vivo)
if [ -x /bin/sh ]; then
  echo "Iniciando BusyBox shell (PID 1).";
  exec /bin/sh
else
  echo "Nenhum shell disponível; entrando em loop logger.";
  while true; do sleep 60; done
fi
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
