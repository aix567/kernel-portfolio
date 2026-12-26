# cve-lab-template — one lab per day, not per week

Aurora proved the shape. This directory is that shape stripped to the parts you
swap, so a new CVE lab starts from a green harness instead of an empty repo.

Copy, never clone-and-rename in place:

    cp -r ~/kernel-portfolio/cve-lab-template ~/src/lab-<cve>
    cd ~/src/lab-<cve> && git init -b main

## The eight things you write

1. `lab/env.conf` — kernel version, the fix commit to revert, extra config.
2. `poc.c` — the trigger. Assert mode, exit 0 only on the corrupted state.
3. `docs/kasan-trace.txt` — captured, verbatim.
4. `docs/root-cause.md` — vulnerable hunk, mechanism, call path, fixed hunk.
5. `docs/<cve>-run.txt` — the graded run: uid 1000 -> euid 0.
6. `README.md` — result table, 3-command quickstart, attribution, limitations.
7. `.github/workflows/lab.yml` — already wired to the two jobs.
8. `docs/writeup.md` — the narrative, then post it and link it.

Everything else here (kernel.sh, rootfs.sh, run.sh, dropuid.c, minconfig) is carried
over unchanged.

## Choosing a target

Good lab CVEs are reachable without hardware, from a user namespace or an
unprivileged socket, and have a one- or two-line fix. The CVE record lists the fixed
releases: pick a base about five patch-levels below one of them and the bug is
already there. Only revert a fix when you want a base at or above it.

From the 2026 crop, in order: ipv6 fraggap accounting, reuseport cBPF lifetime,
eventpoll UAF, nftables catchall, sockmap/sk_socket, ebtables ARP rewrite,
ip6t_rpfilter, ESP shared-frag decrypt, bonding broadcast, io_uring waitid.

Bad targets: anything needing a real NIC, a filesystem image, or a fix that is a
500-line rewrite where the revert will not apply.

## Order of work, and why

    lab/kernel.sh          # build the vulnerable kernel, KASAN on (must FAIL stock)
    lab/run.sh MODE=poc    # get the splat first — no splat, no lab
    docs/kasan-trace.txt   # capture it verbatim
    docs/root-cause.md     # then explain it; writing this finds your own gaps
    poc assert mode        # make the crash a pass/fail
    lab/plain.sh           # no-KASAN kernel
    MODE=exploit           # weaponise, graded on uid 1000 -> euid 0
    README, writeup, push

Do not write the writeup before the splat: the splat decides what the lab is about.

## Grading, before you call it done

- `MODE=poc` PASS on the reverted kernel and FAIL on stock — a lab that passes on a
  patched kernel proves nothing.
- `MODE=exploit` PASS, or a documented reason it stays KASAN-only.
- Attribution present (upstream author, fix commit, kernelCTF if used).
- CI green on both jobs.

## Config traps

`CONFIG_USER_NS` for anything that unshares, `CONFIG_CHECKPOINT_RESTORE` for
`MSG_COPY` reads, plus the subsystem's own options. Kernel 6.x/7.x trees also build
with gcc 16 only after the C23 guards in `lab/kernel.sh` — keep them.
