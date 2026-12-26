#!/usr/bin/env bash
# lab/rootfs.sh — build the initramfs: busybox, the exploit, and an init that
# runs it as uid 1000 and reports a verdict on the serial console.
set -euo pipefail
HERE=$(cd "$(dirname "$0")/.." && pwd)
ROOT=${ROOT:-$HERE/lab/root}
BB=$HERE/lab/busybox

if [ ! -x "$BB" ]; then
	echo "fetching static busybox"
	curl -sSLo "$BB" https://busybox.net/downloads/binaries/1.35.0-x86_64-linux-musl/busybox
	chmod +x "$BB"
	file "$BB" | grep -q 'statically linked' || { echo "busybox not static" >&2; exit 1; }
fi

# build whichever sources exist; a lab may only have poc.c
for t in poc exploit; do
	[ -f "$HERE/$t.c" ] && make -C "$HERE" "$t" >/dev/null
done

rm -rf "$ROOT"
mkdir -p "$ROOT"/{bin,sbin,proc,sys,dev,tmp,usr/bin,test,etc}
cp "$BB" "$ROOT/bin/busybox"
for a in sh mount umount mdev dmesg poweroff sleep cat grep echo su id ls tr sed cut;
do ln -sf /bin/busybox "$ROOT/bin/$a"; done
cp "$BB" "$ROOT/usr/bin/mount"          # gets clobbered with a setuid shell
chmod 4755 "$ROOT/usr/bin/mount"        # the suid bit is inherited by the overwrite
gcc -static -O2 -s "$HERE/lab/dropuid.c" -o "$ROOT/bin/dropuid"
cp "$HERE"/poc "$ROOT/test/"
[ -f "$HERE/exploit" ] && cp "$HERE/exploit" "$ROOT/test/"
echo 'root:x:0:0:root:/root:/bin/sh' > "$ROOT/etc/passwd"
echo 'ziggy:x:1000:1000:ziggy:/home/ziggy:/bin/sh' >> "$ROOT/etc/passwd"
printf 'root:*:19000:0:99999:7:::\nziggy:*:19000:0:99999:7:::\n' > "$ROOT/etc/shadow"
echo 'root:x:0:' > "$ROOT/etc/group"
echo 'ziggy:x:1000:' >> "$ROOT/etc/group"

cat > "$ROOT/init" <<'INIT'
#!/bin/busybox sh
export PATH=/bin:/sbin:/usr/bin
mount -t devtmpfs dev /dev 2>/dev/null
mount -t proc proc /proc 2>/dev/null
mount -t sysfs sys /sys 2>/dev/null
chown 0:0 /usr/bin/mount; chmod 4755 /usr/bin/mount   # cpio as non-root keeps uid 1000
echo 7 > /proc/sys/kernel/printk
MODE=$(tr ' ' '\n' < /proc/cmdline | grep -o 'labmode=.*' | cut -d= -f2)
MODE=${MODE:-poc}
echo "=== kernel $(cat /proc/version)"
if [ "$MODE" = "exploit" ]; then
	echo "=== running exploit as uid 1000"
	printf 'id\ncat /proc/self/status\necho MARK_DONE\n' | /bin/dropuid /test/exploit
	ls -l /usr/bin/mount
	echo "=== exploit exit $?"
else
	echo "=== running poc as root"
	/test/poc --no-color 2>&1 || true
	echo "=== poc exit $?"
fi
sleep 1
echo "=== LAB_DONE"
poweroff -f
INIT
chmod +x "$ROOT/init"

cd "$ROOT"
find . | cpio -o -H newc --owner=root:root 2>/dev/null | gzip -9 > "$HERE/lab/initramfs.cpio.gz"
echo "initramfs: $HERE/lab/initramfs.cpio.gz ($(du -h "$HERE/lab/initramfs.cpio.gz" | cut -f1))"
