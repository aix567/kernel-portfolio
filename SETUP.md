# SETUP — run this once, top to bottom

Your box: Fedora 45, 12 cores, /dev/kvm present, 7.8 GB RAM with ~600 MB free
right now (close browsers before full kernel builds). kernel-devel for 7.3.11 is
already installed, and a module already built + committed here under
repos/chardev-echo as proof the template works.

## 1. Toolchain (one command, needs your password)

    sudo dnf install -y git gh b4 virtme-ng qemu-system-x86 clang llvm lld \
      sparse smatch coccinelle bpftrace bpftool dwarves perf ccache flex bison \
      bc openssl-devel elfutils-libelf-devel ncurses-devel zstd \
      git-filter-repo dwarves python3-pip

    sudo dnf install -y kernel-devel-$(uname -r)   # already there; idempotent

    # drgn / pahole extras used by track E
    pip install --user --break-system-packages drgn || true

Fedora ships every one of these (checked: virtme-ng 1.42, b4 0.14.3, sparse 0.6.5,
coccinelle 1.3.3, bpftrace 0.26.1, clang 23.1.8, gh 2.104.0).

## 2. Git and GitHub identity

    git config --global user.name  "Your Real Name"
    git config --global user.email "you@example.com"
    git config --global commit.gpgsign false
    git config --global format.signoff true

    gh auth login          # GitHub.com -> HTTPS -> browser

Then fix the placeholder identity already written into the sample repo:

    cd ~/kernel-portfolio/repos/chardev-echo
    git config user.name "Your Real Name"
    git config user.email "you@example.com"
    git commit --amend --reset-author --no-edit -s

## 3. Cache and build limits (7.8 GB RAM)

    ccache -M 10G
    export MAKEFLAGS="-j8"
    echo 'export MAKEFLAGS="-j8"' >> ~/.bashrc

Never run a full `make -j12` kernel build here; `virtme-ng --build` with -j8 and a
tiny `--config` is the sane path.

## 4. Kernel trees

    mkdir -p ~/kernels && cd ~/kernels
    git clone --depth 50 --branch v7.4 https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git mainline-7.4
    git clone --depth 50 --branch v7.3 https://git.kernel.org/pub/scm/linux/kernel/git/stable/linux.git lts-7.3
    git clone --depth 1 https://git.kernel.org/pub/scm/linux/kernel/git/next/linux-next.git next   # ~1.5 GB, optional

For patch work (project 50) use a full clone of the subsystem you target instead of
depth-limited mainline, or `b4 shazam` the maintainer tree.

## 5. Prove the harness on the sample module

    cd ~/kernel-portfolio/repos/chardev-echo
    make clean && make
    vng --run ./tests/guest.sh          # boots a VM, insmods, prints PASS
    vng --run ./tests/guest.sh --memory 2G --cpus 2

    # against mainline instead of the host kernel
    ~/kernel-portfolio/ci/minconfig.sh ~/kernels/mainline-7.4
    vng --build ~/kernels/mainline-7.4
    vng --run ./tests/guest.sh

## 6. Scaffold project 01 and start

    cd ~/kernel-portfolio
    ./newproj.sh 01 kdev-harness "reproducible QEMU test matrix runner" --gh --type user
    ./newproj.sh 03 module-tmpl   "reference out-of-tree module template"  --gh
    ./newproj.sh 45 ubuntu-kernel-tracker "Ubuntu kernel/ABI/CVE dashboard" --gh --type user

`--gh` creates the public repo and pushes. Run `./newproj.sh` with no args for usage.

## 7. Ubuntu test images (project 05, 46, 48)

    cd ~/kernel-portfolio/images
    for r in 24.04 26.04; do
      curl -LO "https://cloud-images.ubuntu.com/releases/$r/release/ubuntu-$r-server-cloudimg-amd64.img"
    done
    qemu-img resize ubuntu-24.04-server-cloudimg-amd64.img +20G

## 8. Canonical kernel tooling (project 46)

    git clone https://git.launchpad.net/~ubuntu-kernel/ubuntu/+source/linux/+git/$(echo noble)
    git clone https://kernel.ubuntu.com/git/kernel-team/kteam-tools.git ~/kteam-tools
    sudo apt install -y ubuntu-dev-tools   # if you keep an Ubuntu box; on Fedora use a 24.04 VM

`cranky` lives in kteam-tools/cranky and wants to run on Ubuntu — use the qemu-lab
guest from project 05 for it, not the Fedora host.

## 9. CI secrets

In each GitHub repo: Settings -> Secrets -> add none; CI only needs a runner with
qemu (ubuntu-24.04 images have /dev/kvm via the runner group `large`). If Actions
is slow, the boot test is skipped by ci/boot-test.sh when qemu is absent.

## 10. Weekly hygiene

    cd ~/kernel-portfolio
    git add -A && git commit -m "roadmap: week N progress" && git push

Rebuild the pinned table in the portfolio README monthly; drop anything with a red
CI badge until it is green again.
