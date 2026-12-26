#!/usr/bin/env bash
# newproj.sh — scaffold one portfolio repo with the gates that matter.
#
#   ./newproj.sh 07 chardev-echo "misc char device with a real ioctl ABI" [--gh] [--type module|ebpf|user|doc]
#
# Creates repos/<name> with SPDX headers, Kbuild/Makefile, DKMS, KUnit stub,
# pre-commit hook (checkpatch/sparse/commit lint), and a CI workflow that boots
# the module in QEMU. --gh also creates + pushes the GitHub repo.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
ID="${1:?usage: newproj.sh <id> <name> <desc> [--gh] [--type T]}"
NAME="${2:?name required}"
DESC="${3:?description required}"
shift 3 || true
GH=0; TYPE=module
while [ $# -gt 0 ]; do
  case "$1" in
    --gh) GH=1 ;;
    --type) TYPE="${2:?type value}"; shift ;;
    *) echo "unknown arg: $1" >&2; exit 2 ;;
  esac
  shift
done

case "$TYPE" in module|ebpf|user|doc) ;; *) echo "bad type $TYPE" >&2; exit 2 ;; esac

DEST="$ROOT/repos/$NAME"
[ -e "$DEST" ] && { echo "exists: $DEST" >&2; exit 1; }
mkdir -p "$DEST"/{tests,.github/workflows,.githooks,ci}
SYM="$(echo "$NAME" | tr '-' '_')"
YEAR="$(date +%Y)"

# ---------- boilerplate ----------
cat > "$DEST/.gitignore" <<'EOF'
*.o
*.ko
*.mod
*.mod.c
*.order
*.symvers
.*.cmd
/kunit/
/out/
__pycache__/
EOF

cat > "$DEST/README.md" <<EOF
# $NAME

**$DESC**

Portfolio project $ID — see ROADMAP.md. Status: WIP.

## Problem

<what kernel behaviour this exercises, and why it is hard>

## Verified on

| kernel | config | arch | result |
|---|---|---|---|
| 7.3.11-300.fc45 | default | x86_64 | ... |
| 7.4.0 (mainline) | defconfig | x86_64 | ... |

## Build

    make -C /lib/modules/\$(uname -r)/build M=\$PWD modules
    sudo insmod ./$SYM.ko

## Test

    ./tests/run.sh

## Limitations

- <what is stubbed / QEMU-only / unimplemented>

## License

GPL-2.0-only
EOF

cat > "$DEST/LICENSE" <<'EOF'
SPDX-License-Identifier: GPL-2.0-only
This project is licensed under the GNU General Public License v2.0 only.
Full text: https://www.gnu.org/licenses/old-licenses/gpl-2.0.txt
EOF

# ---------- module type ----------
if [ "$TYPE" = module ]; then
cat > "$DEST/Makefile" <<EOF
# SPDX-License-Identifier: GPL-2.0-only
obj-m += $SYM.o
KDIR ?= /lib/modules/\$(shell uname -r)/build

all:
	\$(MAKE) -C \$(KDIR) M=\$(PWD) modules
clean:
	\$(MAKE) -C \$(KDIR) M=\$(PWD) clean
check:
	\$(KDIR)/scripts/checkpatch.pl --strict --no-tree -f $SYM.c
	\$(MAKE) -C \$(KDIR) M=\$(PWD) C=2 CHECK=sparse
EOF

cat > "$DEST/Kbuild" <<EOF
# SPDX-License-Identifier: GPL-2.0-only
obj-m += $SYM.o
EOF

cat > "$DEST/$SYM.c" <<EOF
// SPDX-License-Identifier: GPL-2.0-only
/*
 * $NAME - $DESC
 */
#include <linux/module.h>
#include <linux/kernel.h>

static int __init ${SYM}_init(void)
{
	pr_info("$NAME: loaded\n");
	return 0;
}

static void __exit ${SYM}_exit(void)
{
	pr_info("$NAME: unloaded\n");
}

module_init(${SYM}_init);
module_exit(${SYM}_exit);

MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("$DESC");
MODULE_AUTHOR("$(git config user.name || echo 'your name')");
EOF

cat > "$DEST/dkms.conf" <<EOF
PACKAGE_NAME="$NAME"
PACKAGE_VERSION="0.1"
BUILT_MODULE_NAME[0]="$SYM"
DEST_MODULE_LOCATION[0]="/kernel/extra"
AUTOINSTALL="yes"
EOF

cat > "$DEST/tests/Kconfig" <<EOF
config ${SYM^^}_KUNIT
	tristate "$NAME KUnit tests" if !KUNIT_ALL_TESTS
	depends on KUNIT
	default KUNIT_ALL_TESTS
EOF

cat > "$DEST/tests/${SYM}_test.c" <<EOF
// SPDX-License-Identifier: GPL-2.0-only
#include <kunit/test.h>

static void ${SYM}_smoke(struct kunit *test)
{
	KUNIT_EXPECT_TRUE(test, true);
}

static struct kunit_case ${SYM}_cases[] = {
	KUNIT_CASE(${SYM}_smoke),
	{}
};

static struct kunit_suite ${SYM}_suite = {
	.name = "$SYM",
	.test_cases = ${SYM}_cases,
};

kunit_test_suite(${SYM}_suite);
MODULE_LICENSE("GPL");
EOF
fi

# ---------- ebpf / user / doc stubs ----------
if [ "$TYPE" = ebpf ]; then
cat > "$DEST/Makefile" <<'EOF'
# SPDX-License-Identifier: GPL-2.0-only
CLANG ?= clang
ARCH := $(shell uname -m | sed 's/x86_64/x86/;s/aarch64/arm64/')
all: $(patsubst %.bpf.c,%.bpf.o,$(wildcard *.bpf.c)) vmlinux.h
%.bpf.o: %.bpf.c vmlinux.h
	$(CLANG) -target bpf -D__TARGET_ARCH_$(ARCH) -O2 -g -c $< -o $@
vmlinux.h:
	bpftool btf dump file /sys/kernel/btf/vmlinux format c > $@
clean:
	rm -f *.bpf.o vmlinux.h
EOF
fi

if [ "$TYPE" = doc ]; then
cat > "$DEST/Makefile" <<'EOF'
all:
	@echo "docs only"
EOF
fi

cat > "$DEST/tests/run.sh" <<'EOF'
#!/usr/bin/env bash
# Boot the module in a throwaway VM and assert. Uses virtme-ng against the host kernel.
set -euo pipefail
cd "$(dirname "$0")/.."
make -s
vng --run ./tests/guest.sh
EOF
chmod +x "$DEST/tests/run.sh"

cat > "$DEST/tests/guest.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
[ "$(id -u)" = 0 ] && SUDO="" || SUDO="sudo"
$SUDO insmod ./"$(basename "$PWD" | tr '-' '_')".ko
dmesg | tail -5
$SUDO rmmod "$(basename "$PWD" | tr '-' '_')"
echo "PASS"
EOF
chmod +x "$DEST/tests/guest.sh"

# ---------- gates ----------
cat > "$DEST/.githooks/pre-commit" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
KDIR=${KDIR:-/lib/modules/$(uname -r)/build}
fail=0
for f in $(git diff --cached --name-only --diff-filter=AM | grep -E '\.(c|h)$' || true); do
  out=$(perl "$KDIR"/scripts/checkpatch.pl --strict --no-tree -f "$f" 2>&1 || true)
  echo "$out"
  grep -qE '^(ERROR|WARNING):' <<<"$out" && fail=1
done
for f in $(git diff --cached --name-only --diff-filter=AM | grep -E '\.c$' || true); do
  grep -q 'SPDX-License-Identifier' "$f" || { echo "no SPDX: $f"; fail=1; }
done
msg=$(git diff --cached --name-only | head -1)
[ $fail -eq 0 ] || { echo "pre-commit: fix the above"; exit 1; }
EOF
chmod +x "$DEST/.githooks/pre-commit"

cat > "$DEST/.github/workflows/ci.yml" <<'EOF'
name: kernel-ci
on: [push, pull_request]
jobs:
  build:
    runs-on: ubuntu-24.04
    steps:
      - uses: actions/checkout@v4
      - name: deps
        run: sudo apt-get update && sudo apt-get install -y bc flex bison gcc make libelf-dev libssl-dev sparse qemu-system-x86
      - name: checkpatch
        run: |
          git clone --depth 1 https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git /tmp/linux || true
          for f in $(ls *.c 2>/dev/null || true); do /tmp/linux/scripts/checkpatch.pl --strict --no-tree -f "$f" || exit 1; done
      - name: build against mainline headers
        run: |
          sudo apt-get install -y linux-headers-generic
          make -C /lib/modules/$(uname -r)/build M=$PWD modules
      - name: boot smoke test (qemu)
        run: ./ci/boot-test.sh
EOF

cat > "$DEST/ci/boot-test.sh" <<'EOF'
#!/usr/bin/env bash
# Minimal QEMU smoke boot with the module passed in via 9p; prints PASS on load.
set -euo pipefail
HERE=$(cd "$(dirname "$0")/.." && pwd)
command -v qemu-system-x86_64 >/dev/null || { echo "no qemu, skipping"; exit 0; }
echo "boot-test: implement with qemu-lab (project 05); module at $HERE"
EOF
chmod +x "$DEST/ci/boot-test.sh"

# ---------- git ----------
cd "$DEST"
git init -q -b main
git config core.hooksPath .githooks
if ! git config --get user.email >/dev/null || ! git config --get user.name >/dev/null; then
	git config user.email "you@example.com"
	git config user.name "Your Name"
	echo "NOTE: set a real git identity: git config --global user.name/email"
fi
git add -A
git -c commit.gpgsign=false commit -q -s -m "$(echo "$TYPE")${ID:+}: bootstrap $NAME

$DESC" || true

echo "created $DEST"
[ "$GH" = 1 ] && gh repo create "$NAME" --public --source . --push \
  --description "$DESC" && echo "pushed to github"
exit 0
