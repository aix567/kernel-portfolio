# AURORA WORK ORDER — turn the repo into evidence

Goal: a reviewer opens Aurora and within 60 seconds sees a reproducible lab, a real
root-cause analysis, a KASAN trace, a CI matrix and an honest attribution. Right now
they see a 4-commit binary dump from someone else's writeup.

Target: 2-3 focused days. Do the steps in order; each one is a separate commit.

## Status (updated 2026-12-26)

Done: 1 (flatten), 2 (license + SPDX), 3 (lab: kernel.sh/rootfs.sh/run.sh), 4 (assert
modes, kernel guard pending), 5 (KASAN trace captured + root cause doc), 7 (CI
workflow), 8 (README rewrite).
Open: 6 (layout diagrams), 9 (mount backup inside the PoC), 10 (writeups, EN + ZH),
first CI run on GitHub, pin.
Evidence already produced: `docs/kasan-trace.txt` (KASAN slab-out-of-bounds in
reserve_sfa_size, write of size 64480) and `docs/exploit-run.txt` (uid 1000 -> euid 0).

Lesson that came out of the build and belongs in the writeup: 5.17.15 is stable and
already carries the fix, so the lab reverts it; the config also needed USER_NS and
CHECKPOINT_RESTORE, both absent from defconfig.

## Ground truth you must be able to state out loud

- Bug: integer/unsigned comparison flaw in `reserve_sfa_size()`,
  net/openvswitch/flow_netlink.c. Path: `ovs_flow_cmd_new()` -> `ovs_nla_copy_actions()`
  -> `__ovs_nla_copy_actions()` -> `ovs_ct_copy_action()` -> `__add_action()` ->
  `reserve_sfa_size()`.
- Mechanism: `if ((MAX_ACTIONS_BUFSIZE - next_offset) < req_size)` computes a signed
  int. Once `next_offset` has already passed `MAX_ACTIONS_BUFSIZE` the difference goes
  negative, and the comparison against the unsigned `req_size` promotes it to a huge
  value, so the `<` is false and the function skips `-EMSGSIZE`. It then allocates a
  flat `MAX_ACTIONS_BUFSIZE` buffer and sets `actions_len = next_offset + req_size`,
  which is larger than the allocation. The next `memcpy` in the action loop writes
  past the end.
- Fix, one line, `cefa91b2332d7` (Paolo Valerio, v5.18):
  `if ((next_offset + req_size) > MAX_ACTIONS_BUFSIZE)`.
- Origin: `e64457191a25` (v3.13); the `Fixes:` tag points at `f28cd2af22a0`.
- This is why pipe-primitive works: no KASLR leak, no SMAP/SMEP/KPTI bypass needed.
  Say that, and say it is veritas501's primitive.

## 1. Flatten the layout (10 min)

The exploit sits in `Aurora/` for no reason.

    cd ~/src/Aurora && git mv Aurora/exploit.c Aurora/poc.c Aurora/Makefile . && \
      rmdir Aurora && git commit -m "build: flatten layout, sources at repo root"

## 2. LICENSE before anything else (5 min)

    curl -sL https://www.gnu.org/licenses/gpl-2.0.txt -o LICENSE
    # add to the top of exploit.c and poc.c:
    # // SPDX-License-Identifier: GPL-2.0-only
    git commit -am "licensing: GPL-2.0-only + SPDX identifiers"

## 3. Build a vulnerable kernel, reproducibly (half day)

New `lab/` directory:

- `lab/kernel.sh` — fetch `v5.17` tarball from cdn.kernel.org, verify sha256, extract
  to `~/kernels/aurora-5.17`, apply `lab/config.fragment` (OVS=m, OVS_CT=y, KASAN,
  DEBUG_INFO, DEVTMPFS, VIRTIO, 9P, SERIAL_8250_CONSOLE), `make olddefconfig`.
- `lab/run.sh` — `qemu-system-x86_64 -enable-kvm -m 2G -smp 2 -kernel bzImage
  -append "console=ttyS0 root=/dev/vda1 nokaslr" -hda lab/rootfs.ext4 -nographic
  -virtfs local,path=$PWD,mount_tag=host0,security_model=none`
- `lab/rootfs.sh` — build a Debian rootfs with debootstrap (or a small BusyBox initramfs
  if you want it fast), `openvswitch` module present, serial autologin as a non-root
  user, then run `poc`.
- In-guest driver: `lab/guest.sh` mounts the 9p share, `modprobe openvswitch`,
  `ovs-vsctl`-free setup is fine since the PoC speaks netlink itself, runs
  `./poc`, asserts, dumps dmesg.

Commit each script separately. Verify `lab/run.sh` reaches a shell before you move on.

## 4. Make the PoC assert (half day)

`poc.c` currently prints a pretty log and relies on a human. Add:

- `--assert` mode: exit 0 only if `geteuid() == 0` after the corrupt write, and the
  `attacked` marker holds the expected value.
- On failure print the last 40 dmesg lines.
- A `--no-color` flag for CI logs.
- A kernel guard: read `/proc/version`, refuse with a clear message outside
  `>=3.13 <5.18`, because a false PASS on a patched kernel is worse than no run.

## 5. Capture the KASAN trace into docs/ (half day)

Boot a KASAN kernel, run the PoC, save the exact splat to `docs/kasan-trace.txt`.
Expected shape: `BUG: KASAN: slab-out-of-bounds in reserve_sfa_size` with
`Write of size ...` and the call trace through `__add_action`. Commit it verbatim,
then annotate it line by line in `docs/root-cause.md`.

`docs/root-cause.md` must contain: the vulnerable hunk, the fixed hunk, the
signed/unsigned mechanics, the call path, why `MAX_ACTIONS_BUFSIZE` (0x1000 in 5.17,
check your tree) bounds the allocation, why the copy loop still runs, and the two
commit hashes. Ten to fifteen paragraphs. No hand-waving.

## 6. Memory-layout diagrams (half day)

`docs/layout.md` + SVG in `docs/`: the three-way overlap you are building —
`struct msg_msg` spray, the pipe `skb_shared_info`/`pipe_buffer` slab, and the
`sw_flow_actions` overflow target. Label offsets, sizes and which allocation owns
which page. This is the section an interviewer reads and asks about; currently it is
a link to someone else's blog.

## 7. CI matrix (half day, after 3-5)

`.github/workflows/lab.yml`, `ubuntu-24.04` runner with `/dev/kvm`:

- matrix: 5.4, 5.10, 5.13, 5.17 — all vulnerable, all cheap enough with `ccache`
  (`actions/cache` on `~/.ccache`, `CCACHE_DIR`), `make -j$(nproc) bzImage`.
- job: build kernel -> boot -> run `poc --assert --no-color` -> upload `dmesg` +
  splat as artifacts on failure.
- `timeout-minutes: 45`, `concurrency` to cancel superseded runs.
- Badge in the README, matrix table in the README.

If Actions minutes are a problem, ship the workflow anyway plus a `make lab` target
that does the same locally, and say so.

## 8. Rewrite the README (1 h)

Order: what it is, one-line result (`root shell from unprivileged user on 4 kernel
versions, asserted in CI`), status table (kernel | result | log link), quickstart
(3 commands), how it works (5 bullets, link to docs/), attribution
(**veritas501's pipe-primitive**, the earlier public PoC, Paolo Valerio's fix),
limitations (must be restored: /usr/bin/mount is overwritten — better: back it up in
the PoC itself, that is a real bug), license.

State plainly: "ported and adapted", not "author of".

## 9. Back up what you overwrite (30 min)

The PoC clobbers `/usr/bin/mount` and tells the human to restore manually. Fix:
`rename("/usr/bin/mount", "/usr/bin/mount.bak")` before the overwrite, restore on
failure, print the state. Also detect an existing `.bak` and refuse to double-run.

## 10. Writeups (1 day)

`docs/writeup-en.md`, then the Chinese one you promised in October. Same structure as
the root-cause doc, plus the exploitation narrative. Post the English one and link it
from the README; post to r/netsec and to a kernel-adjacent forum, and to the OVS
mailing list as a note, not a patch.

## 11. Finish

    git commit -am "docs: lab, root cause, CI matrix"
    gh repo edit aix567/Aurora --description "CVE-2022-2639 Open vSwitch stack OOB write: reproducible QEMU lab, KASAN trace, CI on 4 kernels" \
      --add-topic linux-kernel --add-topic openvswitch --add-topic cve --add-topic qemu --add-topic kasan
    gh repo rename ovs-cve-2022-2639-lab
    # pin it, first slot

## Done = all of these true

- `lab/run.sh` boots and reaches `poc --assert` with exit 0 on 5.17.
- CI green on 4 kernels, artifacts on failure.
- docs/ has trace + root cause + layout, all committed text created by you.
- README states the 4-version matrix, the restore behaviour and the attribution.
- You can draw the overflow on a whiteboard from memory.
