# Purpose

### Instructions

This directory contains scripts or tools to port the dotfiles in a new machine.

```bash
bash installers/install.sh                 # interactive picker
bash installers/install.sh --dry-run       # preview the plan
bash installers/install.sh --yes           # unattended install of missing items
bash installers/install.sh --revert        # undo the last install run
```

Each real install run first mirrors `~/.config` and the shell/Git/GDB files
managed by `post_install.sh` to `/tmp/dots-backup-<uid>`, so a bad run can be
undone with `--revert`. The backup is replaced on the next run and lives in
`/tmp`, so it may not survive a reboot; binaries in `~/.local/bin` are not
reverted.

Or, from a fresh machine, let `bootstrap.sh` clone the repository first:

```bash
curl -fsSL https://raw.githubusercontent.com/leonmavr/dots/master/bootstrap/bootstrap.sh | bash
```

Pinned tool versions live in `installers/versions.conf`; shared helpers
(`detect_arch`, `fetch`, `install_bin`, version lookup) live in
`installers/lib.sh`.

Installers only place binaries in `~/.local/bin`. Shell startup lines
(`PATH`, fzf/zoxide hooks) are owned solely by `post_install.sh`, so the
individual installers never touch `~/.bashrc`.

### Verifying an installation

`verify.sh` checks the result of a bootstrap: every installer binary is in
`~/.local/bin`, Neovim and its plugins are present, the Bash prompt shows the
user, path and git branch, and the post-install files and `~/.bashrc` lines
exist.

```bash
bash bootstrap/verify.sh                    # normal check
bash bootstrap/verify.sh --strict-bin-dir   # fresh-machine check
```

Without `--strict-bin-dir`, unrelated executables already in `~/.local/bin`
(such as `claude`, `bazel`, `uv`, ...) are summarized, not listed, and a tool
that the system already provides is reported as skipped. This makes the script
usable on a daily machine.

`--strict-bin-dir` is meant for a fresh machine: every installer binary must
exist in `~/.local/bin` (a system copy does not count), and any executable no
installer provides is an error.

The same checks run in CI (`.github/workflows/bootstrap.yml`) on a fresh
GitHub-hosted Ubuntu 24.04 VM, not in Docker. Each run creates a fresh `HOME`
and a minimal `PATH` that hides tools preinstalled on the runner (jq,
shellcheck, ninja, ...), so `install.sh --yes` installs everything exactly as
it would on a bare machine. The workflow then runs the install a second time
to catch duplicated `~/.bashrc` lines, installs the Neovim plugins headlessly
(packer does this on the first `nvim` launch), and runs
`verify.sh --strict-bin-dir`. A monthly run catches pinned downloads that
disappear.

### Runtime libraries

The installers only copy binaries. A few installed programs need host
libraries that a desktop normally has but a minimal or server system may not:

* `dunst` needs the GTK, X11 and Wayland libraries.
* The `hotspot` AppImage needs FUSE plus the OpenGL loader libraries
  (`libOpenGL`, `libGLX`, `libEGL`). AppImages do not bundle these because
  they come from the host's graphics stack.

Ubuntu/Debian:

```bash
sudo apt-get install -y \
    libcairo2 libglib2.0-0 libpango-1.0-0 libpangocairo-1.0-0 \
    libgdk-pixbuf-2.0-0 libwayland-client0 libwayland-cursor0 \
    libx11-6 libxext6 libxinerama1 libxrandr2 libxss1 \
    fuse3 libfuse2t64 libegl1 libglx0 libopengl0
```

On Ubuntu 22.04 and older, use `libfuse2` instead of `libfuse2t64`.

Arch:

```bash
sudo pacman -S --needed \
    cairo glib2 pango gdk-pixbuf2 wayland \
    libx11 libxext libxinerama libxrandr libxss \
    fuse2 fuse3 libglvnd
```

`libglvnd` is Arch's equivalent of the `libegl1`/`libglx0`/`libopengl0`
split on Ubuntu. The CI workflow installs the Ubuntu set before running the
installers.

### Other tools

Some tools have no binary publicly availabe. You will need to install them
system-wide with your package manager:

* [`rr`](https://github.com/rr-debugger/rr) - replay/reverse when debugging
* [`bear`](https://github.com/rizsotto/bear) - list translation units, help
  files find includes w/o absolute path
