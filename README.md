# Shell mínimo e script para baixar Linux Kernel 🔧

Este repositório contém:

- `kernel-download.sh` — script para baixar uma versão do Linux kernel (tarball)
- `shell.py` — um shell mínimo em Python com comandos `ls` e `help` (rodando sobre Linux)

Como usar

1. Baixar o kernel (opcional):

   ```bash
   ./kernel-download.sh 6.8
   ```

2. Executar o shell:

   ```bash
   python3 shell.py
   ```

Comandos suportados (início):
- `ls [path]` — lista o diretório
- `help` — mostra a ajuda
- `exit` / `quit` — sai do shell

Próximos passos planejados: adicionar testes, um `Makefile` e permitir extensões de comandos. Contribuições são bem-vindas! :rocket:

Compilar o kernel (opcional):

- Baixe a versão desejada do kernel com `./kernel-download.sh <versão>` ou use a versão já baixada `linux-6.8.tar.xz`.
- Siga os passos em `BUILD-KERNEL.md` para extrair, configurar e compilar; a compilação gera `kernel-build.log` na raiz do workspace.

Pacotes gerados

- Os pacotes `.deb` gerados pela construção foram movidos para a pasta `artifacts/`.
- Verifique `artifacts/SHA256SUMS` para checar integridade.
- Use `./install-kernel.sh` para instalar os pacotes no host; o script pede confirmação e não reinicia automaticamente.

Observação: o repositório **não** instala o kernel automaticamente no sistema host; execute a instalação (`sudo make modules_install && sudo make install`) apenas quando tiver certeza.

Releases e testes

- Use `./make-release.sh` para gerar um tarball em `releases/` contendo `artifacts/`, logs e `BUILD-KERNEL.md`.
- Assine o release com `./sign-artifacts.sh <releases/<file>.tar.gz>` (requere GnuPG). Verifique com `./verify-signature.sh`.
- Para testes rápidos em QEMU, veja `./test-kernel-qemu.sh` e os novos scripts `build-initramfs.sh` / `run-qemu-initramfs.sh` (é necessário QEMU e possivelmente um initramfs ou disco com rootfs). Use `./build-initramfs.sh` para criar `initramfs.cpio.gz` — ele inclui `python3` e `shell.py` como `/bb-shell.py` e executa-o como init. Em seguida rode `./run-qemu-initramfs.sh --run` para iniciar o kernel com o initramfs e abrir o shell na serial (console=ttyS0).
- As notas de release estão em `RELEASE_NOTES.md`.
