#!/usr/bin/env bash
# lab/revert.sh — fetch a fix commit and reverse it, so the bug is present again.
#   ./lab/revert.sh <sha>
# Fails loudly when the hunk does not apply, rather than leaving a patched kernel
# that silently passes.
set -euo pipefail
SHA=${1:?usage: revert.sh <sha>}
TREE=${TREE:-$HOME/kernels/linux-${VER:-5.17}}
P=/tmp/revert-$SHA.patch

for url in "https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git/patch/?id=$SHA" \
           "https://git.kernel.org/pub/scm/linux/kernel/git/stable/linux.git/patch/?id=$SHA"; do
	curl -sfL "$url" -o "$P" && break
done
[ -s "$P" ] || { echo "could not fetch $SHA" >&2; exit 1; }
grep -q '^diff --git' "$P" || { echo "not a patch: $P" >&2; exit 1; }

cd "$TREE"
if grep -q "^Revert \"$(sed -n 's/^Subject: \[PATCH\] //p' "$P" | head -1)" net/*/*.c 2>/dev/null; then :; fi

patch -R -p1 --dry-run < "$P" >/dev/null || {
	echo "revert of $SHA does not apply to $TREE (wrong version?)" >&2
	exit 1; }
patch -R -p1 < "$P" >/dev/null
echo "reverted $SHA in $TREE"
