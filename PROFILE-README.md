<!-- This file goes in a repo named aix567, filename README.md -->

# ziggurat

Kernel and exploit work. Currently going from "can break the kernel" to "can write,
test and fix it": modules, eBPF, MM, KASAN/lockdep triage, and mainline patches.

| now | what |
|---|---|
| building | 50-project kernel portfolio: virtme/QEMU harness, drivers, allocator and locking labs, sched_ext, Ubuntu kernel tooling (cranky, ABI, DKMS) |
| shipping | one patch series to a subsystem list before anything else |
| reading | `Documentation/process/`, netdev and mm archives, the OVS bug I already exploit |

## Work

| repo | what it is |
|---|---|
| [Aurora](https://github.com/aix567/Aurora) | CVE-2022-2639 OVS stack OOB write: reproducible QEMU lab, KASAN trace, CI matrix over 5.4-5.17, root-cause doc |
| [sysprobe](https://github.com/aix567/sysprobe) | Linux system collector, C + /proc + /sys, CI and tests |
| [Necropsy](https://github.com/aix567/Necropsy) | crash-dump triage pipeline, ranks candidates, C++ engine + GUI |
| [sitegrab](https://github.com/aix567/sitegrab) | recursive site mirror, C++/C#/Python |
| [leakhunter](https://github.com/aix567/leakhunter) | HTTP recon and IDOR diffing |

## Background

Security tooling and exploit development on Linux and Windows. That work is the
reason I care about `reserve_sfa_size()` and not just about running a PoC: an
exploit is a claim about a kernel invariant, and the interesting part is which
invariant and why it was written wrong.

## Ground rules I hold myself to

Boot-tested in QEMU or it does not count. checkpatch --strict, sparse and a
`Signed-off-by` on every commit. Limitations written down. Attribution when the
idea is not mine.

reach: ziggurat on libera, `aix567` everywhere else.
