# KERNEL PORTFOLIO — 50 PROJECTS

Target: hired as a Linux kernel engineer (Canonical/Ubuntu kernel team, SUSE, Red Hat,
Meta/Google kernel, silicon enablement, embedded vendor, or a driver/HW company).

Ground truth: mainline is 7.4 (20 Dec 2026), 7.3 is the 2026 LTS, your box runs
7.3.11-300.fc45. Fedora ships kernel-devel for it, already at
/usr/src/kernels/7.3.11-300.fc45.x86_64.

What separates a hired kernel engineer from a hobbyist with 50 repos:

1. Everything boots and is exercised in QEMU under CI. A repo whose README says
   "tested" and whose CI actually boots and asserts is worth ten that don't.
2. Code passes the same gates upstream uses: checkpatch --strict, sparse, smatch,
   clang -Werror, KUnit. Reviewers assume your out-of-tree code also survives LKML.
3. Patch hygiene: SPDX, DCO sign-off, GPL-2.0, real commit messages.
4. You can debug: KASAN splat -> fixed, deadlock -> diagnosed, leak -> proven gone.
5. Ubuntu-specific: you know cranky, kteam-tools, ABI bumps, annotations, CVE tracking,
   DKMS across ABI. This is what the Canonical job loop actually looks for.

Rules for every repo (non-negotiable, cheap, and it is what gets you shortlisted):
- LICENSE: GPL-2.0-only, SPDX header in every source file.
- README: one-paragraph problem statement, "Verified on:" table (kernel versions x
  arch), exact repro commands, and a Limitations section. Honest limitations read as
  competence.
- Every commit `git commit -s` (DCO). Conventional prefix + subsystem: `misc: add ...`
- GitHub topics: linux-kernel, kernel-module, ebpf, and the subsystem name.
- Green CI badge. Pin the best 6 to your profile, keep the rest as depth.
- Never fake hardware. If a driver needs a real device, say "validated on QEMU
  virtio / i2c-stub" and list what changed for real silicon.

Time budget: A-E is 12 hard weeks at ~25 h/wk. F-G overlaps the last 4 weeks.
You cannot fake this in a weekend, and nobody expects you to.

====================================================================
TRACK A — HARNESS AND BUILD MACHINERY  (do these first; everything else uses them)
====================================================================

[01] kdev-harness                                            diff 2/5  ~1 wk
  Build: scripted virtme-ng runner: boots a throwaway VM with your kernel or the host
         kernel, copies in the module, runs an assert script, returns nonzero on
         failure, always dumps dmesg + trace on failure.
  Proof: one command runs any test against mainline, 7.3-LTS, and 7.4 with a
         pass/fail matrix.
  Verify: ./run-matrix.sh /path/module  (exit 0 only if all three pass)
  Signal: you can test kernel code reproducibly without dedicated hardware.
  Stretch: TAP output so results are parseable by CI and by `prove`.

[02] kbuild-matrix                                            diff 2/5  ~4 d
  Build: builds a module against N kernel trees (7.3.11 host, 7.3-LTS mainline,
         7.4, ubuntu-7.4.0-x) in separate OUT= dirs, ccache 10G, and diffs the
         resulting .ko ABI surface (Module.symvers + `nm -u`).
  Proof: a report of which kernels still accept the module, and which symbols moved.
  Verify: ./matrix.sh && cat out/report.md
  Signal: distro-kernel drift is a daily reality in the Ubuntu job; you already
          instrument it.
  Stretch: an API-drift alarm that fails CI the hour a symbol disappears upstream.

[03] module-tmpl                                              diff 2/5  ~5 d
  Build: reference out-of-tree module: Kbuild, DKMS config, KUnit test target,
         clean-room code style, CI with build+checkpatch+sparse+smatch+clang -Werror,
         and a boot test.
  Proof: `dkms build` on two kernel versions, KUnit green.
  Verify: ./tools/testing/kunit/kunit.py run --kunitconfig=.
  Signal: you build modules the way a distro team expects them to be built.
  Stretch: sign the module (scripts/sign-file) and document key enrolment.

[04] kpatch-sanity                                            diff 2/5  ~4 d
  Build: pre-commit gate: checkpatch.pl --strict, get_maintainer.pl, sparse,
         smatch, clang-analyzer, commit-msg lint (subsystem prefix, <=72 col body,
         Signed-off-by present, no tabs in message), trailing-whitespace cleanup.
  Proof: hooks block bad patches; clean patches pass silently.
  Verify: .githooks/pre-commit on a deliberately ugly patch -> rejects with reasons.
  Signal: your out-of-tree code looks upstream-ready, so reviewers keep reading.
  Stretch: also run `make W=1 C=1` on a full build and fail on new warnings.

[05] qemu-lab                                                 diff 3/5  ~1 wk
  Build: scripted QEMU lab: Ubuntu cloud image + cloud-init seed, serial console,
         port forward, snapshot/rollback, panic capture, `--nokaslr`/`--smp` knobs.
  Proof: `lab new ubuntu-24.04 kernel-7.3` boots to a login inside 20 s, is
         snapshotted, and rollback is instant.
  Verify: ./lab.sh new && ./lab.sh ssh 'uname -r' && ./lab.sh rollback
  Signal: you provision reproducible test beds, the exact thing the Canonical
          Kernel Team does at scale.
  Stretch: TCG-only fallback so it runs without /dev/kvm (yours needs checking).

[06] kernel-notes + kdebug                                    diff 1/5  ~3 d
  Build: searchable notebook of ftrace/perf/lockdep/crash recipes plus a `kdebug`
         wrapper that on panic collects dmesg, per-CPU stacks, trace, slabinfo,
         and bundles a tarball.
  Proof: `kdebug collect` after a forced oops yields a complete, symbolized bundle.
  Verify: ./kdebug test-oops (null deref module) -> bundle in ./out.
  Signal: first-responder instincts on a live box.
  Stretch: drgn script for post-mortem struct walking.

====================================================================
TRACK B — CORE MODULE PROGRAMMING  (write kernel C that survives review)
====================================================================

[07] chardev-echo                                             diff 2/5  ~1 wk
  Build: misc device with a real ioctl ABI (_IOR/_IOW, struct sizes fixed), poll,
         O_NONBLOCK, full uaccess validation, per-file private data.
  Proof: userspace test exercising every ioctl incl. malformed args.
  Verify: ./test-user (expects EFAULT/EINVAL on the bad cases, data round-trip on
          the good ones)
  Signal: interface design, not just "compile and load".
  Stretch: compat_ioctl + a 32-bit test binary on x86_64.

[08] proc-seq                                                 diff 2/5  ~5 d
  Build: seq_file /proc and /sys entry exposing per-CPU counters, correct locking
         (percpu + local_lock), stable line format.
  Proof: reader and writer run concurrently under lockdep with zero splats.
  Verify: ./test-race --forks 8 --seconds 60 && dmesg | grep -i lockdep
  Signal: you know seq_file iteration has to survive `ptr` resumption.
  Stretch: deadline compliance when the buffer is smaller than one record.

[09] workqueue-ratelimit                                     diff 3/5  ~6 d
  Build: coalescing workqueue: thousands of events collapse into bounded work,
         CPU hotplug safe, ratelimit on log spam, cancel_work_sync on teardown.
  Proof: 100k events -> exact expected work count, clean unload under load.
  Verify: ./test-burst 100000 && ./test-teardown-race
  Signal: you handle concurrency you cannot see in a hello-world.
  Stretch: WQ_MEM_RECLAIM justification and a documented failure-mode table.

[10] timer-hrtimer                                            diff 3/5  ~5 d
  Build: hrtimer + timerfd, drift measurement against CLOCK_MONOTONIC, callback
         budget under load.
  Proof: measured drift table at 1ms/10ms/1s intervals with/without load.
  Verify: ./measure --interval 1ms --count 5000
  Signal: you measure, you don't claim.
  Stretch: reuse after mod_timer semantics change, and a softirq-context variant.

[11] sysfs-abi                                                diff 2/5  ~4 d
  Build: driver with a documented sysfs ABI: Documentation/ABI/testing/sysfs-*
         in-tree format, show/store with correct locking and error paths.
  Proof: ABI doc + a test asserting each attribute's contract and error codes.
  Verify: ./abi-check --doc Documentation/ABI/testing/sysfs-class-foo
  Signal: you understand stable interfaces are a promise, not a convenience.
  Stretch: binary attributes for a large blob.

[12] dma-coherent-demo                                        diff 4/5  ~1.5 wk
  Build: virtio/e1000-backed DMA path: dma_alloc_coherent, dma_map_sg streaming,
         sync_for_cpu/device discipline, SG table walk, map error unwinding.
  Proof: loopback throughput + a fault-injection run with dma-debug enabled.
  Verify: vng --run ./dma-test (boots with dma_debug=on)
  Signal: DMA is the #1 thing interviewers probe on driver candidates.
  Stretch: swiotlb forced path and a documented map-leak detector.

[13] iommu-passthrough-lab                                   diff 3/5  ~5 d
  Build: tool that enumerates IOMMU groups/devices, checks vfio bindability, and
         prints a bind plan; docs on ACS and group granularity.
  Proof: report on a QEMU host with intel-iommu enabled, including a group that
         cannot be split and why.
  Verify: ./iommu-report --json
  Signal: you know how a device gets handed to userspace safely.
  Stretch: scripted vfio bind + reset flow.

[14] platform-driver                                          diff 3/5  ~1 wk
  Build: platform_driver with ACPI + DT match tables, devm_* only, correct
         probe/remove ordering, sysfs + PM ops.
  Proof: probe/remove cycling under fault injection and a bind/unbind loop.
  Verify: for i in $(seq 50); do echo $i > .../bind; echo $i > .../unbind; done
  Signal: lifecycle correctness, the thing that breaks in the field.
  Stretch: runtime PM with autosuspend and an idle-power measurement.

[15] regmap-gpio                                              diff 3/5  ~6 d
  Build: i2c-stub-backed regmap device + gpio consumer, regmap_config with
         correct volatile/writeable maps, gpiod API, error unwinding.
  Proof: works entirely without hardware via i2c-stub and gpio-mockup.
  Verify: modprobe i2c-stub chip_addr=0x50 && ./regmap-test
  Signal: you can develop driver code on a laptop with no board.
  Stretch: regmap-irq with a fake interrupt line.

[16] irq-threaded                                            diff 4/5  ~6 d
  Build: threaded IRQ handler with IRQF_ONESHOT, shared-IRQ discipline, top half
         in 5 us budget, bottom half workqueue with rate limiting.
  Proof: latency histogram of top halves + proof of no lost events.
  Verify: ./irq-latency --samples 10000
  Signal: you know why the top half must not sleep or stall.
  Stretch: NAPI-style poll conversion for a virtio path.

====================================================================
TRACK C — MM, FS, SUBSYSTEM DEPTH
====================================================================

[17] slab-cache-lab                                           diff 3/5  ~6 d
  Build: custom kmem_cache + shrinker, /proc/slabinfo accounting, SLUB debug flags
         (slub_debug=FZPU), alignment and redzone demonstration.
  Proof: before/after slabinfo, shrinker called under pressure, poisoning catches a
         deliberate overrun.
  Verify: ./slabtest --overflow
  Signal: allocator internals plus a working shrinker, rarer than it should be.
  Stretch: per-memcg accounting of the cache.

[18] page-allocator-stats                                     diff 2/5  ~4 d
  Build: buddy fragmentation dashboard from /proc/buddyinfo + /proc/pagetypeinfo,
         compaction/THP trigger, fragmentation index over time.
  Proof: fragmentation chart before/after a compaction run.
  Verify: ./frag-watch --seconds 60
  Signal: you can instrument a system instead of guessing.
  Stretch: correlate with `perf stat` stall counters.

[19] vmalloc-vs-kmalloc                                       diff 2/5  ~4 d
  Build: benchmark + report on contiguity, TLB cost, and OOM behaviour of both
         allocators at 4K..1G, including vmap and huge-vmalloc paths.
  Proof: latency table and a documented crossover point.
  Verify: ./bench --sizes 4k,64k,1m,16m,256m
  Signal: you choose allocators by data.
  Stretch: NUMA-aware placement comparison.

[20] numa-topology                                            diff 3/5  ~5 d
  Build: parser for ACPI SRAT/sysfs NUMA topology, mbind/set_mempolicy experiment
         harness, per-node fault counters.
  Proof: measured locality effect on a 2-node QEMU guest.
  Verify: qemu -numa node,nodeid=0 -numa node,nodeid=1 ... && ./numa-run
  Signal: you understand locality, the base of all performance work.
  Stretch: autonuma on/off comparison with the same workload.

[21] cgroup-memcg-lab                                         diff 4/5  ~1 wk
  Build: memcg experiment rig: memory.high reclaim behaviour, memory.stat deltas,
         oom group kill, per-cgroup slab accounting.
  Proof: reclaim trace showing throttling at memory.high without OOM.
  Verify: ./memcg-run --limit 256M --alloc 1G
  Signal: you know the modern reclaim interface, not just the OOM killer.
  Stretch: PSI pressure accounting under the same load.

[22] per-cpu-counters                                         diff 3/5  ~4 d
  Build: this_cpu_* hot-path counters with correct local_lock on RT, batch flush,
         and a correctness test that would catch a lost update.
  Proof: exact totals under 12 concurrent CPUs with CONFIG_DEBUG_PREEMPT.
  Verify: ./percpu-verify --cpus 12 --iters 20000000
  Signal: you write fast code that is also right.
  Stretch: u64_stats_sync teardown-free reader variant.

[23] rcuref-counting                                          diff 3/5  ~5 d
  Build: kref/refcount_t lifecycle demo with a real use-after-free, fix, and
         debugobjects + CONFIG_REFCOUNT_FULL evidence.
  Proof: splat before, silence after, plus a KUnit regression test.
  Verify: ./refdemo --bug && ./refdemo --fixed
  Signal: memory-lifecycle discipline, the source of most CVEs.
  Stretch: RCU-protected lookup with kfree_rcu and an SRCU variant.

[24] idr-xarray                                               diff 3/5  ~5 d
  Build: XArray object store with RCU lockless lookup, IDR allocation, shrink on
         remove, and a stress test that runs lookup against concurrent removal.
  Proof: zero stale pointers under KASAN with 8 threads.
  Verify: ./xa-stress --threads 8 --seconds 60
  Signal: you can use the modern index API and its RCU rules correctly.
  Stretch: mark-based iteration for tagged objects.

[25] mini-fs                                                  diff 5/5  ~2 wk
  Build: in-memory filesystem: super_operations, inode/dentry/file ops, lookup,
         iterate, read/write, mmap, proper locking and umount with busy files.
  Proof: passes a subset of xfstests generic tests and survives fsstress.
  Verify: ./fsstress.sh 60 && xfstests generic/001 generic/002
  Signal: VFS competence — an actual filesystem, even a toy one, is a headline item.
  Stretch: export_operations so it can be NFS-exported.

[26] ioctl-abi-stability                                      diff 3/5  ~5 d
  Build: versioned ioctl surface: size-tagged structs, forward/backward compat,
         compat_ioctl for 32-bit callers, deprecation path documented.
  Proof: 32-bit and 64-bit test binaries both pass against the same module.
  Verify: gcc -m32 test32.c && ./test32 && ./test64
  Signal: ABI thinking, what distro kernel teams live and die by.
  Stretch: automate a struct-layout diff between releases.

====================================================================
TRACK D — SCHED, BPF, TRACING, PERF
====================================================================

[27] sched-trace-vis                                         diff 3/5  ~1 wk
  Build: sched_switch/sched_wakeup parser producing run-queue latency and wakeup
         latency flame graphs, plus a preemption-stall report.
  Proof: graph of a deliberately contended workload, with the offending cgroup named.
  Verify: ./svis --duration 30 --out graph.svg
  Signal: you can find a latency bug from traces alone.
  Stretch: a `--top N` table for CI regression gating.

[28] sched-ext-mini                                          diff 5/5  ~2 wk
  Build: sched_ext BPF scheduler: slice-based vtime policy, CPU affinity respect,
         migration disable handling, scx_bpf_* usage, load-feedback tuning for a
         gaming (low p99 wakeup) profile.
  Proof: p99 wakeup latency vs EEVDF baseline, before/after, same workload.
  Verify: scx_loader switch + ./latency-bench --profile gaming
  Signal: the hottest area in scheduling right now; very few applicants have one.
  Stretch: a battery-aware / hybrid-core variant.

[29] bpf-tc-filter                                            diff 4/5  ~1 wk
  Build: XDP + TC classifier: flow blocking with a pinning map, per-CPU counters,
         TC egress shaping hook, libbpf skeleton loader with graceful detach.
  Proof: throughput and drop counters for blocked vs allowed flows.
  Verify: ./tcblock --block 10.0.0.5 --stats
  Signal: modern packet-path work, the way it is actually done now.
  Stretch: AF_XDP zero-copy for one flow.

[30] bpf-map-bench                                            diff 3/5  ~5 d
  Build: map benchmark suite: hash vs array vs lru_hash vs ringbuf vs per-CPU,
         lookup/update/delete/contention numbers, memory overhead per entry.
  Proof: results table with a documented recommendation per access pattern.
  Verify: ./bench-maps --iters 5000000 --cpus 12
  Signal: you know BPF data-path costs before designing around them.
  Stretch: spin_lock contention measurement in a hash map.

[31] kprobe-tracer                                           diff 3/5  ~5 d
  Build: libbpf/bpftrace tool tracing a real network function
         (tcp_retransmit_skb / nf_hook_slow), latency histogram, stack aggregation,
         BTF-based arg reading so it survives kernel bumps.
  Proof: retransmit reason breakdown under induced loss (tc netem).
  Verify: tc qdisc add dev lo root netem loss 5% && ./rt-trace
  Signal: production debugging craft, and BTF-correct CO-RE.
  Stretch: portable skeleton that runs on 7.3 and 7.4 unmodified.

[32] btf-crawler                                              diff 3/5  ~6 d
  Build: BTF/pahole struct layout dumper and cross-version diff: padding, cache-line
         straddles, size changes, member moves.
  Proof: report over two kernel versions flagging layout churn in sched/net structs.
  Verify: ./btfdiff vmlinux-7.3.11 vmlinux-7.4
  Signal: you touch the ABI problem distros actually have.
  Stretch: per-struct cache-line-straddle score for hot structures.

[33] ftrace-latency                                           diff 3/5  ~5 d
  Build: function_graph + irqsoff/preemptoff measurement of one syscall path,
         top-N self-time extraction, before/after comparison harness.
  Proof: identified hotspot plus a fix with a measured improvement.
  Verify: ./lat --syscall openat --top 10
  Signal: you optimize with evidence.
  Stretch: latency gating in CI on the p99 of that path.

[34] perf-counters                                            diff 3/5  ~5 d
  Build: perf_event_open program: PMU sampling, IPC/cache-miss/branch-miss counters,
         group leader, per-thread and system-wide modes, deltas vs baseline.
  Proof: report proving a micro-optimization moved IPC, not just wall time.
  Verify: ./pmu --workload ./bench --events cycles,instructions,cache-misses
  Signal: hardware-counter literacy.
  Stretch: PEBS precise sampling and a false-sharing detector.

[35] usdt-app-trace                                           diff 4/5  ~6 d
  Build: uprobes + USDT probes in a C and a Rust app, semaphore handling, latency
         histograms from userspace events, CO-RE-free stable arg access.
  Proof: per-request latency distribution from probe data only.
  Verify: ./usdt --binary ./app --probe request:start
  Signal: full-stack tracing, kernel to app.
  Stretch: correlate with kernel stack ids in one report.

[36] ringbuf-consumer                                         diff 3/5  ~4 d
  Build: libbpf ringbuf consumer with bounded buffering, loss counters, backpressure
         signal to the producer, and clean shutdown on SIGINT.
  Proof: zero-lost run at 1M events/s and a documented loss curve beyond it.
  Verify: ./ringbench --rate 1000000 --seconds 30
  Signal: you build event pipelines that don't silently drop data.
  Stretch: perf ring buffer fallback for kernels without ringbuf.

====================================================================
TRACK E — DEBUGGING, ROBUSTNESS, FUZZING
====================================================================

[37] kasan-lab                                                diff 3/5  ~1 wk
  Build: five distinct KASAN reproductions (OOB read, OOB write, UAF, double free,
         stack overflow), each with the splat, root cause, fix diff, KUnit guard.
  Proof: README per case: splat -> analysis -> patch -> green test.
  Verify: ./run-case.sh 3 (reproduces then verifies the fix)
  Signal: the debugging narrative interviewers actually grade on.
  Stretch: KFENCE for the same bugs at near-zero overhead.

[38] kmemleak-lab                                             diff 4/5  ~1 wk
  Build: deliberate leaks (missing free, lost pointer, error-path leak), kmemleak
         workflow, page_owner attribution, fixes.
  Proof: kmemleak report before, empty after, plus a checkpatch-clean fix series.
  Verify: echo scan > /sys/kernel/debug/kmemleak && cat /sys/kernel/debug/kmemleak
  Signal: leak discipline and tool fluency.
  Stretch: leak regression test in CI with a threshold.

[39] lockdep-lab                                              diff 4/5  ~1 wk
  Build: three real lock bugs: ABBA deadlock, irq-unsafe lock, sleep-in-atomic, each
         with the lockdep splat, the class graph explanation, and a fix.
  Proof: splat/graph/fix triple per case; matrix rerun on PREEMPT_RT.
  Verify: ./run-case.sh abba --rt
  Signal: locking theory you can act on.
  Stretch: lockdep-free proof of correctness via annotations.

[40] hung-task-harness                                        diff 3/5  ~5 d
  Build: watchdog lab: soft lockup, hung task, RCU stall (rcu stall in a module),
         sysrq collection, watchdog_thresh tuning, and a triage runbook.
  Proof: each stall type reproduced with the exact kernel report captured.
  Verify: ./stall.sh --type softlockup
  Signal: you don't panic when production hangs.
  Stretch: NMI-backtrace capture semantics and their limits.

[41] kernel-crashdump                                         diff 4/5  ~1 wk
  Build: kdump/kexec setup on Ubuntu guest, vmcore capture, drgn script that walks
         a crashed task's stack and symbols it, and a crash triage doc.
  Proof: symbolized backtrace of a forced panic from a vmcore.
  Verify: ./crash.sh panic && ./crash.sh analyze /var/crash/*.vmcore
  Signal: post-mortem capability, rarer than it should be.
  Stretch: crash-utility `crash` command file and a struct walk.

[42] syzkaller-runner                                         diff 4/5  ~1.5 wk
  Build: syzkaller on a QEMU instance targeting your own module via a custom
         pseudo-syscall/description, 24 h campaign, crash dedup, triage notes.
  Proof: at least one real finding with a minimized reproducer.
  Verify: ./fuzz.sh --hours 24 --target module
  Signal: you fuzz your own interfaces instead of hoping.
  Stretch: upstream the module description to syzkaller.

[43] kunit-suite                                              diff 3/5  ~1 wk
  Build: KUnit tests for the track-B drivers: parameter validation, error paths,
         mock-free fakes, UML and QEMU runs, coverage via gcov.
  Proof: `kunit.py run` green with a coverage figure, no hardware.
  Verify: ./tools/testing/kunit/kunit.py run --kunitconfig=drivers/misc/foo
  Signal: in-tree testing style, exactly what maintainers ask for.
  Stretch: port a test to `make kunit` in-tree and submit it.

[44] mutation-fuzz                                            diff 4/5  ~1 wk
  Build: syscall/ioctl mutation fuzzer in-kernel or via KUnit + kcov feedback,
         corpus minimization, crash triage.
  Proof: coverage curve plus every found bug with a minimized input.
  Verify: ./mutate.sh --hours 12 --cov kcov
  Signal: you close the loop from fuzzing to fixes.
  Stretch: feed findings into track E patches.

====================================================================
TRACK F — UBUNTU / DISTRO RELEASE ENGINEERING  (the hiring differentiator)
====================================================================

[45] ubuntu-kernel-tracker                                    diff 3/5  ~1 wk
  Build: dashboard over Ubuntu kernel versions, ABI numbers, and CVE status
         (ubuntu.com/security/cves, Launchpad bugs), daily CI, JSON + HTML, change
         alerts when a kernel or ABI moves.
  Proof: live dashboard with 30 days of history.
  Verify: ./tracker --refresh && ./tracker --report
  Signal: you understand the object the Ubuntu kernel team actually manages.
  Stretch: per-CVE patch-presence check against distro source.

[46] cranky-lab                                               diff 5/5  ~2 wk
  Build: use kernel-team/kteam-tools `cranky`: rebase, `cranky fdr`, `cranky build`,
         annotations handling, ABI bump, produce a mainline-based signed-off kernel
         package, and document each step in a runbook.
  Proof: a built .deb from your rebase, plus the runbook and the gotchas you hit.
  Verify: cranky rebase --new-version ... && cranky build
  Signal: hands-on with Canonical's real tooling. Almost no applicant has this.
  Stretch: full ADT/testflinger-style smoke boot afterwards.

[47] mainline-build-fetch                                     diff 3/5  ~6 d
  Build: monitor MainlineBuilds PPA + kernel.org: is a given CVE commit present in
         distro vs mainline? Diff-of-commits report with a lag metric.
  Proof: timeline showing patch lag for 5 CVEs across releases.
  Verify: ./lag --cve CVE-2026-XXXXX --since 2026-01-01
  Signal: you can talk about patch latency with numbers.
  Stretch: backport-check automation (does it apply to -next?).

[48] dkms-ubuntu-matrix                                      diff 4/5  ~1 wk
  Build: DKMS module (from 03) built against every supported Ubuntu kernel ABI in
         QEMU, auto-failing on API drift, with an install/uninstall cycle test.
  Proof: matrix across 4 ABIs, green, with drift alarms when one breaks.
  Verify: ./matrix.sh --ubuntu-abis supported
  Signal: exactly the DKMS pain Ubuntu users file bugs about.
  Stretch: submit a patch fixing a real DKMS break in an existing package.

[49] ubuntu-config-audit                                      diff 3/5  ~6 d
  Build: diff Ubuntu kernel annotations/config against upstream defconfig; flag
         security- and perf-relevant deltas (lockdown, IMA, module signing, KASLR,
         hardened usercopy, SMT, zswap), with rationale per line.
  Proof: report of N deltas with a kept/dropped argument for each.
  Verify: ./audit --config debian.ubuntu/config/annotations
  Signal: config literacy and hardening knowledge.
  Stretch: hardening test against the debs with a KSPP checklist score.

====================================================================
TRACK G — UPSTREAM CRAFT
====================================================================

[50] patch-series (pick one subsystem, ship a real series)      diff 5/5  ~3 wk
  Build: a 3-6 patch series that is genuinely useful: staging cleanup with real
         refactors, a checkpatch/v1 fix, a missing KUnit test, a syzbot-reported
         bug fix, or a Documentation/ update with code. b4 prep, checkpatch clean,
         get_maintainer recipients, cover letter, v1 -> v2 with review addressed.
  Proof: thread on lore.kernel.org with replies; ideally Reviewed-by/Acked-by.
  Verify: b4 prep -c && b4 send --dry-run
  Signal: the single strongest item on this list. One accepted patch beats all 49.
  Stretch: patches 2 and 3 on unrelated subsystems; then a maintainer path.

[META] linux-journey                                          diff 1/5  continuous
  Build: public log: patches sent, review latency, subsystems touched, what broke,
         what you learned. Add a stats table (sent / merged / open).
  Proof: honest numbers. Reviewers click this first.
  Signal: sustained engagement, not a burst.

====================================================================
WEEK PLAN
====================================================================
Wk 0   profile fixes (AUDIT.md B1-B10) + AURORA-SPEC.md steps 1-6
       Aurora is the flagship: the lab, KASAN trace and root cause come first,
       because they also force projects 01 and 05 to exist.
Wk 1    01, 03, 06 + install tooling, first virtme boot, AURORA-SPEC 7-11
Wk 2    02, 04, 05, 07        (harness complete, first driver)
Wk 3    08, 09, 10, 11        (concurrency + interface)
Wk 4    12, 16                (DMA + IRQ, hardest of B)
Wk 5    14, 15, 22, 24        (lifecycle, RCU)
Wk 6    17, 18, 19, 20        (MM block)
Wk 7    23, 26, 21            (refcounts, ABI, memcg)
Wk 8    27, 29, 30, 33        (trace + BPF start)
Wk 9    31, 32, 34, 36        (BPF depth)
Wk 10   37, 38, 39            (bug labs)
Wk 11   40, 41, 43, 44        (crash + fuzz)
Wk 12   45, 47, 49            (Ubuntu surface)
Wk 13-14 28, 46               (sched_ext, cranky)
Wk 15-18 50 + 25, 42          (upstream series, FS, syzkaller)
Wk 19+   H1..H10, one per week (CVE labs from cve-lab-template/, best first)

Post-plan: keep 50 alive with v2 series, and rewrite the README of your 6 best repos
so the first screen is: problem, result number, one command to reproduce.


====================================================================
TRACK H — MORE CVE LABS, 2026 CROP  (each one is an Aurora; template provided)
====================================================================
Aurora is the pattern: revert the fix, trigger from userspace, capture the splat,
explain the invariant, weaponise or document why not, CI both ways. The harness is
now `cve-lab-template/` — copy it, fill `lab/env.conf`, and each lab is a day or
two instead of a week. Pick targets in that order, one at a time.

All ten below are 2026 or late-2025, all reachable without hardware, all have a
one- or two-line fix to revert, and all have a public record (CVE list + fix sha).

Choose the base **below** the fixed release (usually `fixed - 5`) and the bug is
present with no revert at all — the CVE record's `unaffected` list names the fixed
versions. Revert only when you deliberately want a newer base.

[H1] ipv6-fraggap-lab            CVE-2026-53362   ipv6   diff 4/5
  Bug: alloclen/pagedlen ignore fraggap in __ip6_append_data(), OOB write on the
  paged path. Trigger: UDP socket, MSG_MORE, large fraglen, IPv6.
  Base v6.12.90 (fixed 6.12.95), fix 14200d435af9. Primitive: undercounted pipe page.

[H2] reuseport-cbpf-lab          CVE-2026-52910   bpf/net diff 4/5
  Bug: reuseport cBPF prog freed without an RCU grace period, UAF while another
  thread sends. Trigger: SO_ATTACH_REUSEPORT_CBPF + replace while sending.
  Base v6.12.90 (fixed 6.12.94), fix 08264d5bba0b. Primitive: bpf_func control from a freed prog.

[H3] eventpoll-uaf-lab           CVE-2026-46242   fs/epoll diff 4/5
  Bug: ep_remove() clears file->f_ep then keeps using file; racing __fput()
  takes the fastpath. Trigger: threads + epoll_ctl(ADD/DEL) racing close().
  Base v6.12.90 (fixed 6.12.95), fix a10fbbe74e1c. Primitive: struct file / eventpoll UAF.

[H4] nft-catchall-lab            CVE-2026-23111   netfilter diff 3/5
  Bug: inverted genmask check in nft_map_catchall_activate() on the abort path.
  Trigger: nft in a netns, map with catchall + failing transaction.
  Base v6.12.65 (fixed 6.12.70), fix 8c760ba4e36c. Primitive: wrong element activation, then OOB/UAF.

[H5] sockmap-skunix-lab          CVE-2026-43016   bpf/sockmap diff 4/5
  Bug: sk->sk_socket UAF in sk_psock_ready() after unix_state_lock is dropped.
  Trigger: AF_UNIX stream + sockmap. Base v6.12.75 (fixed 6.12.81), fix ac9f092e9994.

[H6] ebtables-arp-lab            CVE-2026-53266   netfilter/bridge diff 3/5
  Bug: ebt_snat ARP rewrite behind skb_ensure_writable(skb, 0) writes the
  Ethernet source into a shared frag. Trigger: bridge + ebtables SNAT in netns.
  Base v6.12.90 (fixed 6.12.94), fix bf84ad7c7a9e. Primitive: in-place write into a spliced page.

[H7] ip6-rpfilter-lab            CVE-2026-98379   netfilter/ipv6 diff 3/5
  Bug: NULL rt6i_idev after MTU drop on a nexthop route; unprivileged rtnetlink
  builds the state. Base v6.12.105 (fixed 6.12.112), fix f4de78756b0f.

[H8] esp-sharedfrag-lab          CVE-2026-43284   xfrm ("Dirty Frag") diff 4/5
  Bug: in-place ESP decrypt on SKBFL_SHARED_FRAG pages; needs the rxrpc hop to
  become an LPE. Base v6.12.80 (fixed 6.12.87), fix a6cb440f274a. Two-part lab.

[H9] bond-broadcast-uaf-lab      CVE-2026-31419   net/bonding diff 4/5
  Bug: bond_xmit_broadcast() reuses skb for a "last slave" that moves under RCU
  during enslave/release. Base v6.12.90 (fixed 6.12.95), fix 060d83bb6147.

[H10] io-uring-waitid-lab        CVE-2025-40047   io_uring diff 3/5
  Bug: wait queue entry not pruned on the cancellation race, UAF in
  io_waitid_wait(). Base v6.12.45 (fixed 6.12.53), affected since 6.7, fix 696ba6032081.

Rules for this track: one lab per branch, `MODE=poc` must FAIL on stock and PASS on
the reverted kernel, and no lab ships without a root-cause doc. Reusing a
kernelCTF exploit is fine — say so, and add the lab, assert and trace it does not
have. Two labs done properly beat ten half-built.

====================================================================
ANTI-PATTERNS
====================================================================
- 50 hello-world variations. Depth beats count; every repo must do something hard.
- No CI. A repo whose test you cannot run is a claim, not evidence.
- Tutorial copy-paste with no commit history. Write your own commit log.
- Claiming hardware you never touched. Say QEMU/i2c-stub and list the deltas.
- Big-bang single-commit repos. 10-20 reviewed-sized commits each.
- Burying failures. A repo documenting what broke earns more trust than a green one.

====================================================================
INTERVIEW HOOKS (have these ready)
====================================================================
- Walk me through your DMA mapping lifetimes (12).
- Why is that shrinker safe against reclaim recursion (17)?
- Your ioctl compat path: what did you get wrong first (26)?
- Show a splat you caused and how you triaged it (37/39).
- Which upstream patch got Reviewed-by and why (50).
