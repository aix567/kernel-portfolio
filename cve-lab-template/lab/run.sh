#!/usr/bin/env bash
# lab/run.sh — boot the vulnerable kernel with the initramfs and grade the run.
#   MODE=poc     (default) expect a KASAN slab-out-of-bounds report
#   MODE=exploit           expect a root shell (uid=0 marker)
#   TIMEOUT=300            boot+run budget in seconds
#   KERNEL=/path/bzImage    override the kernel (plain build for MODE=exploit:
#                          KASAN redzones make the msg_msg feng shui unreliable)
set -euo pipefail
HERE=$(cd "$(dirname "$0")/.." && pwd)
. "$HERE/lab/env.conf" 2>/dev/null || true
LOG=${LOG:-$HERE/lab/last-run.log}
MODE=${MODE:-poc}
TIMEOUT=${TIMEOUT:-300}
TREE=${TREE:-$HOME/kernels/linux-${VER:-5.17.15}}
# default: in-tree image, else the saved KASAN image (an O= build runs mrproper
# and wipes the in-tree one)
if [ -z "${KERNEL:-}" ]; then
	if [ "$MODE" = "exploit" ]; then
		for c in "$HOME/kernels/bzImage-plain" "$HOME/kernels/build-plain/arch/x86/boot/bzImage"; do
			[ -f "$c" ] && { KERNEL=$c; break; }
		done
	else
		for c in "$TREE/arch/x86/boot/bzImage" "$HOME/kernels/bzImage-kasan"; do
			[ -f "$c" ] && { KERNEL=$c; break; }
		done
	fi
fi

[ -n "${KERNEL:-}" ] && [ -f "$KERNEL" ] || { echo "no kernel image: run lab/kernel.sh" >&2; exit 1; }
echo "kernel: $KERNEL"
[ -f "$HERE/lab/initramfs.cpio.gz" ] || { echo "no initramfs: run lab/rootfs.sh" >&2; exit 1; }

# KVM only when it actually opens: the probe parks on -S, so a 124 from timeout is
# success and only a real error falls back to TCG.
if [ -z "${ACCEL:-}" ]; then
	rc=0
	if [ -r /dev/kvm ] && [ -w /dev/kvm ]; then
		timeout 3 qemu-system-x86_64 -accel kvm -machine pc -nodefaults -display none -S >/dev/null 2>&1 || rc=$?
	fi
	if [ "$rc" = 0 ] || [ "$rc" = 124 ]; then ACCEL="-enable-kvm -cpu host"; else ACCEL="-accel tcg -cpu max"; fi
fi
echo "accel: $ACCEL"
rm -f "$LOG"

set +e
timeout "$TIMEOUT" qemu-system-x86_64 $ACCEL -m ${MEM:-2G} -smp ${SMP:-2} -nographic \
	-kernel "$KERNEL" \
	-initrd "$HERE/lab/initramfs.cpio.gz" \
	-append "console=ttyS0 panic=-1 oops=panic nokaslr loglevel=7 labmode=$MODE" \
	-no-reboot >"$LOG" 2>&1
set -e

echo "--- $MODE run, log: $LOG"
if [ "$MODE" = "exploit" ]; then
	grep -qE 'uid=0|^Uid:[[:space:]]+[0-9]+[[:space:]]+0' "$LOG" && { echo "PASS: root shell reached"; exit 0; }
	grep -q 'MARK_DONE' "$LOG" && echo "note: shell ran but not as root"
	echo "FAIL: no uid=0"; grep -E '^(-|\+|\*|!)' "$LOG" | tail -15; exit 1
else
	if grep -q 'KASAN: slab-out-of-bounds' "$LOG"; then
		echo "PASS: KASAN slab-out-of-bounds in reserve_sfa_size"
		grep -n 'reserve_sfa_size\|Write of size' "$LOG" | head -5
		exit 0
	fi
	grep -q 'LAB_DONE' "$LOG" || { echo "FAIL: guest did not finish"; tail -20 "$LOG"; exit 1; }
	echo "FAIL: no KASAN report"; tail -20 "$LOG"; exit 1
fi
