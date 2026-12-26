# kernel-portfolio

Working plan to get hired as a Linux kernel engineer, with Ubuntu/Canonical as the
primary target. 50 projects, tiered, each with a verification command and a CI gate.

- ROADMAP.md — 50 projects plus track H (10 more 2026 CVE labs), week plan,
  anti-patterns, interview hooks
- cve-lab-template/ — copy-me harness so each CVE lab is a day, not a week
- SETUP.md — one-time toolchain, kernel trees, harness, Ubuntu images
- newproj.sh — scaffolds one repo with SPDX, DKMS, KUnit stub, checkpatch pre-commit
  hook and a QEMU boot job
- ci/minconfig.sh — lean bootable guest config for virtme-ng
- repos/ — one git repo per project (ignored by this top-level repo)

## First three commands

    cd ~/kernel-portfolio
    ./newproj.sh 01 kdev-harness "reproducible QEMU test matrix runner" --gh --type user
    ./newproj.sh 03 module-tmpl   "reference out-of-tree module template"  --gh

## Pinned repos (rewrite this table as you go; max 6)

| # | repo | one-line result |
|---|---|---|
| 03 | module-tmpl | build+test template used by all other repos, DKMS across 3 kernels |
| 12 | dma-coherent-demo | DMA mapping correctness suite, dma-debug clean |
| 17 | slab-cache-lab | shrinker + SLUB poisoning catches a deliberate overrun |
| 28 | sched-ext-mini | p99 wakeup down X% vs EEVDF on the same workload |
| 37 | kasan-lab | 5 splats -> root cause -> patch -> KUnit guard |
| 50 | patch-series | N patches on lore, M with Reviewed-by |

## Status

Nothing done yet. Track it in a table here, honestly, one row per week.

## Audit and flagship

- AUDIT.md — severity-ordered profile audit with commands (B1-B10)
- AURORA-SPEC.md — work order for the flagship repo, do this before week 1
- PROFILE-README.md — profile README draft, ship it as repo `aix567`
