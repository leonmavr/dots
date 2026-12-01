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

### Other tools

Some tools have no binary publicly availabe. You will need to install them
system-wide with your package manager:

* [`rr`](https://github.com/rr-debugger/rr) - replay/reverse when debugging
* [`bear`](https://github.com/rizsotto/bear) - list translation units, help
  files find includes w/o absolute path
