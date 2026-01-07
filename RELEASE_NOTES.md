# Release notes (build local)

Versão: linux-6.8 (build local)
Data: $(date -u +"%Y-%m-%d %H:%M:%SZ")

Arquivos incluídos no release:
- artifacts/*.deb
- artifacts/SHA256SUMS
- kernel-build.log
- bindeb-pkg.log

Avisos:
- O pacote `linux-libc-dev` pode ter sido *downgraded* durante a instalação; verifique compatibilidades com seu sistema.

Instruções de instalação (seguras):
1. Verifique checksums:
   sha256sum -c artifacts/SHA256SUMS
2. Instale com ./install-kernel.sh
3. Atualize bootloader e reinicie quando estiver pronto.

Testes em VM:
- Use `./test-kernel-qemu.sh` para rodar um comando QEMU de teste (forneça initramfs ou disco para boot completo).

Assinatura:
- Para assinar: `./sign-artifacts.sh releases/<release>.tar.gz`
- Para verificar: `./verify-signature.sh releases/<release>.tar.gz releases/<release>.tar.gz.asc`
