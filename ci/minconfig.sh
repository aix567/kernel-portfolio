#!/usr/bin/env bash
# minconfig.sh <kernel-tree> — build a lean, bootable virtme-ng guest config.
# Usage: ./ci/minconfig.sh ~/kernels/mainline-7.4
set -euo pipefail
TREE="${1:?kernel tree}"
cd "$TREE"
make -s defconfig
./scripts/config -e KVM_GUEST -e VIRTIO -e VIRTIO_PCI -e VIRTIO_NET -e VIRTIO_BLK \
  -e VIRTIO_CONSOLE -e NET_9P -e NET_9P_VIRTIO -e 9P_FS -e DEVTMPFS -e DEVTMPFS_MOUNT \
  -e SERIAL_8250 -e SERIAL_8250_CONSOLE -e TTY -e UNIX -e INET \
  -e DEBUG_INFO -e DEBUG_INFO_DWARF5 -e DEBUG_KERNEL -e KALLSYMS -e KALLSYMS_ALL \
  -e PANIC_ON_OOPS -e MAGIC_SYSRQ -e MODULES -e MODULE_UNLOAD \
  -d DEBUG_INFO_REDUCED -d DEBUG_INFO_BTF
make -s olddefconfig
echo "wrote $TREE/.config"
