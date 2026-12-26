# PROFILE AUDIT — github.com/aix567

Audited 26 Dec 2026: 8 public repos (screenshot shows 12, so 4 private — publish
anything kernel-shaped), 104 contributions, 1 follower, 0 following, account
created 9 Oct 2026 (11 weeks old). Bio: "cracked engineer".

## Verdict

You are not being read as a kernel engineer. You are being read as a Windows/security
tooling dev with one kernel repo. Three of eight public repos are .NET/Win32 binaries,
and the only kernel item is a CVE exploit port. Fixing that is the whole job; the
exploit background is an asset, not a detour, but it has to point at kernel work.

Score by what a Canonical/SUSE reviewer opens: kernel C 1/8, licenses 3/8, CI 1/8,
tests 1/8, descriptions 5/8, committed build artifacts 4/8.

## Blockers, in the order they cost you most

### B1. Pins point at the wrong thing (Critical)
Pinned: Aurora, Void, sitegrab, blackhole. Only Aurora is kernel. Void is a Windows
UAC bypass, blackhole is OSINT, sitegrab is a scraper with 18 stars.
Do: pins = Aurora, sysprobe, Necropsy + the first three kernel repos you ship.
There is no API for pins — web UI only: profile -> Customize your pins.
Unpin today, and fill the slots as projects 01/03/07 land.

### B0. Grant the `user` scope first (blocks B2 and B3)
`gh`'s default token has no `user` scope, so `PATCH user` and `PUT user/following/*`
return **404** (GitHub answers 404, not 403, for a missing scope — do not chase the
URL).

    gh auth refresh -h github.com -s user

Device flow: copy the one-time code, open the page, approve, come back.

### B2. Bio is not searchable (High)
"Cracked engineer" is fine but matches no query. Recruiters and sourcers grep for
kernel terms. 160 char limit, use them:

    gh api -X PATCH user -f bio="Linux kernel + exploit dev | CVE-2022-2639 OVS LPE | kernel modules, eBPF, KASAN triage | writing upstream patches"

Then location/timezone, and a website if you have one.

### B3. Zero followers, zero following (High)
An 11-week-old account following nobody looks like it arrived from nowhere.
Follow every maintainer and dev whose subsystem you touch. 25 is enough to start:

    for u in gregkh torvalds kees-cook kees linusw davem kuba; do gh api -X PUT "user/following/$u" >/dev/null; done

Real targets by track: netdev (kuba, davem), mm (akpm3), BPF (ast, danielborkmann),
sched_ext (htejun), security (kees), staging (gregkh), Ubuntu kernel team members.
Comment on their patches on lore; follows come back.

### B4. No profile README (High)
The first screen of your profile is a 2x2 pin grid and "1 follower". Ship
PROFILE-README.md from this directory as repo `aix567` with the same filename.
Draft provided; edit the facts, don't ship my words verbatim.

### B5. Build artifacts committed (Medium)
Necropsy carries bin/, obj/, .exe, .pdb (1.9 MB). leakhunter carries a whole CMake
build tree (CMakeCache, .tlog, .obj). sysprobe carries a compiled `sysprobe` binary
and a duplicated `sysprobe-v3.1/` directory.

    cd ~/src/leakhunter && git rm -r --cached leakhunter/cpp/build && \
      printf 'build/\n*.exe\n*.obj\n' >> .gitignore && git commit -m "chore: drop committed build tree"
    cd ~/src/Necropsy && git rm -r --cached necropsy/gui/bin necropsy/gui/obj && \
      printf 'bin/\nobj/\n*.exe\n*.pdb\n' >> .gitignore && git commit -m "chore: drop committed binaries"
    cd ~/src/sysprobe && git rm -r --cached sysprobe sysprobe-v3.1 && git commit -m "chore: drop stale v3.1 copy and binary"

### B6. Missing licenses and descriptions (Medium)
Aurora, Void, blackhole and Apple-Valid-Checker have no license. No license = no
reuse = reviewers skip. GPL-2.0-only for anything kernel-adjacent.

    curl -sL https://www.gnu.org/licenses/gpl-2.0.txt -o LICENSE
    gh repo edit aix567/Aurora --description "CVE-2022-2639 Open vSwitch LPE: reproducible QEMU lab, root-cause analysis, KASAN trace" \
      --add-topic linux-kernel --add-topic openvswitch --add-topic cve --add-topic qemu

Do the same description work on blackhole and Void; both are currently blank:

    gh repo edit aix567/blackhole --description "OSINT/footprinting console tool for Linux (single-file Python)"
    gh repo edit aix567/Void --description "Windows 10/11 fodhelper UAC bypass, no prompt, no reboot"

### B7. Aurora is a 4-commit dump of someone else's exploit (High, but fixable)
1212-line single file, 12-line Makefile, 9-line README, no CI, no root cause, no
KASAN trace, no kernel build script, "Chinese writeup: coming soon" since October.
It is a port of the public pipe-primitive exploit and the README does not say so
cleanly. Work order: AURORA-SPEC.md. This is the single highest-value repo you own —
turn it into the thing a kernel team reads and believes.

### B8. Repo names don't search (Low)
"Aurora", "Void", "blackhole" are mood, not keywords. Kernel repos should be plain:
`ovs-cve-2022-2639-lab`, `virtme-ci`, `slab-lab`. Rename Aurora after the spec lands;
GitHub redirects old URLs, pins survive.

### B9. Apple-Valid-Checker is a binary with no source (Low)
Nothing to inspect, no license, 7 MB. Archive it, do not delete:

    gh repo archive aix567/Apple-Valid-Checker

### B10. No issues open anywhere (Low)
An empty issue tracker reads as finished/stale. Open 5 issues in Aurora as the
backlog from AURORA-SPEC.md and close them as you land the work. Public trail.

## What to keep and how to use it

- Aurora — flagship, upgrade per spec, becomes pin #1.
- sysprobe — has CI, tests, MIT, packaging. It is a /proc+/sys collector; point it at
  kernel internals and it becomes project 18/21 material instead of a desktop toy.
- Necropsy — minidump triage, 1 star. Port it to kernel vmcores (project 41); the
  triage pipeline you already wrote is most of the design.
- leakhunter — HTTP/IDOR fuzzer. Becomes project 31 (BPF/trace) or stays as the
  netsec limb; not a pin.
- sitegrab — 18 stars, your only star magnet. Keep it, don't pin it to a kernel job.
- blackhole, Void — personality layer, keep public, unpin, one-line descriptions.

## Resequenced sprint (supersedes ROADMAP weeks 1-3)

Wk 0 (today, ~3 h): B1-B6, B9, then push the profile README.
Wk 0-1: AURORA-SPEC.md steps 1-6 (this also forces project 05 qemu-lab and 01 harness
        to exist, because the CI needs them).
Wk 1: project 03 module-tmpl, then 07 chardev-echo — first two kernel pins.
Wk 2-3: 08, 09, 11, 12, 14, 16 from ROADMAP; repin as they land.
Wk 4+: back to ROADMAP order, but keep 37/38/41 early — they match the triage
        background you already have and they read as continuity, not a pivot.

## Honest framing for interviews

Say "I ported the pipe-primitive variant of CVE-2022-2639 and built the reproducible
lab around it", not "I wrote an exploit". Then talk about reserve_sfa_size() and the
integer overflow, because that is the part they will ask about and the part most
exploit collectors cannot answer.
