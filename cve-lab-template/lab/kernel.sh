#!/usr/bin/env bash
# lab/kernel.sh — fetch, verify, configure, revert the fix and build the target.
# Reads lab/env.conf. Idempotent: skips work already done.
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
. "$HERE/env.conf"
[ -n "${VER:-}" ] || { echo "set VER in lab/env.conf" >&2; exit 1; }
# FIX_COMMIT is optional: only needed when the base already contains the fix

BASE=${BASE:-$HOME/kernels}
TREE=$BASE/linux-$VER
SERIES="v$(echo "$VER" | cut -d. -f1).x"
mkdir -p "$BASE"

if [ ! -d "$TREE" ]; then
	F=linux-$VER.tar.xz
	curl -sSLO --output-dir "$BASE" "https://cdn.kernel.org/pub/linux/kernel/$SERIES/$F"
	curl -sSL "https://cdn.kernel.org/pub/linux/kernel/$SERIES/sha256sums.asc" -o "$BASE/sums-$VER.txt"
	grep " $F\$" "$BASE/sums-$VER.txt" | head -1 > "$BASE/want-$VER.txt"
	(cd "$BASE" && sha256sum -c "want-$VER.txt")
	tar -xJf "$BASE/$F" -C "$BASE"
fi

cd "$TREE"

# 2022-era trees on a 2026 toolchain: gcc defaults to C23 (bool/false become
# keywords) and openssl 4 dropped ENGINE_*. Harmless on newer trees.
if ! grep -q __STDC_VERSION__ include/linux/types.h; then
	perl -0pi -e 's|enum \{\n\tfalse\t= 0,\n\ttrue\t= 1\n\};|#if __STDC_VERSION__ < 202311L\nenum {\n\tfalse\t= 0,\n\ttrue\t= 1\n};\n#endif|' include/linux/stddef.h
	perl -0pi -e 's|typedef _Bool\t\t\tbool;|#if __STDC_VERSION__ < 202311L\ntypedef _Bool\t\t\tbool;\n#endif|' include/linux/types.h
	sed -i 's|^export REALMODE_CFLAGS|REALMODE_CFLAGS += -std=gnu11\nexport REALMODE_CFLAGS|' arch/x86/Makefile
	sed -i 's|^HOSTCFLAGS_extract-cert.o = |HOSTCFLAGS_extract-cert.o = -DOPENSSL_ENGINE_STUBS |' certs/Makefile
fi

if [ -n "${FIX_COMMIT:-}" ]; then
	STAMP=$TREE/.lab-reverted-$FIX_COMMIT
	[ -f "$STAMP" ] || { TREE=$TREE VER=$VER "$HERE/revert.sh" "$FIX_COMMIT"; touch "$STAMP"; }
else
	echo "no FIX_COMMIT: relying on VER=$VER being below the fixed release"
fi

if [ ! -f .config ]; then
	make -s defconfig
	# shellcheck disable=SC2086
	./scripts/config -e DEVTMPFS -e DEVTMPFS_MOUNT -e BLK_DEV_INITRD -e RD_GZIP \
		-e TMPFS -e PROC_FS -e SYSFS -e SERIAL_8250 -e SERIAL_8250_CONSOLE \
		-e MAGIC_SYSRQ -e PANIC_ON_OOPS -e KALLSYMS -e KALLSYMS_ALL \
		-e NET -e INET -e UNIX -e DEBUG_INFO -d DEBUG_INFO_BTF -d WERROR \
		$(for c in $EXTRA_CONFIG; do printf -- '-e %s ' "$c"; done)
	make -s olddefconfig
	# KASAN is added by this script, not by EXTRA_CONFIG, so plain builds can drop it
	./scripts/config -e KASAN -e KASAN_GENERIC -d KASAN_INLINE
	make -s olddefconfig
fi

if [ ! -f arch/x86/boot/bzImage ]; then
	make -j"${JOBS:-$(nproc)}" bzImage
fi

echo "kernel ready: $TREE/arch/x86/boot/bzImage"
echo "check it is actually vulnerable: MODE=poc lab/run.sh must PASS, stock must FAIL"
