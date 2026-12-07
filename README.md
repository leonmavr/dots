<div align="center"; style="text-align:center; font-size: 48px; line-height: 1; margin: 20px 0; color: orange;">
  &#x25CF;&nbsp;&nbsp;&nbsp;&#x25CF;&nbsp;&nbsp;&nbsp;&#x25CF;
</div>

### :large_orange_diamond: Introduction 

My personal Linux environment, configuration files, scripts, and small utilities.

I built them over the years around a keyboard-driven workflow for users who mostly 
live on the terminal. Focused on efficiency and tools (no ricing), with visual 
improvements only applicable in i3.

```
Build what you need,
not what they say you need.
A few but good tools guide your way,
let the rest fade away.

Don't chase the perfection,
nor worry about the trend.
Just fix what annoys you,
and make it your friend.

Don't build for appearance,
nor for the show,
build something that fits you,
and quietly grow.

No menus to wander,
no fancy UIs,
z knows where you've been,
it'll take you there fast,
and won't ask why.

And when someone asks,
"Why do it this way?"
You shrug, "Works for me!"
Then go about your day.
¯\_(ツ)_/¯
```

---

### :large_orange_diamond: How to install

Clone the repository:

```bash
git clone https://github.com/leonmavr/dots.git
cd dots
```

#### Bootstrap

The `bootstrap/` directory contains installers for little programs I commonly use.
No `sudo` is required - pre-built versions go to `~/.local/bin` and the
post-installer owns `PATH` plus the fzf/zoxide shell hooks.

The interactive installer lets you choose what to install:

```bash
bash bootstrap/installers/install.sh
bash bootstrap/installers/install.sh --dry-run   # show the plan only
```

###### ⚠ SELECTING ROWS THAT ALREADY EXIST (e.g. a `~/.config/<name>`) WILL OVERWRITE YOUR LOCAL CONFIG! RUN IT RESPONSIBLY. ⚠

Non-interactively (installs everything that is missing):

```bash
bash bootstrap/installers/install.sh --yes
```

Before changing anything, a real install run mirrors the modified files/directories to
`/tmp/dots-backup-<uid>`. If you dislike the result:

```bash
bash bootstrap/installers/install.sh --revert
```

Revert undoes the most recent install run; the backup is replaced on the next
run. Binaries already placed in `~/.local/bin` are left alone.

Or bootstrap a fresh machine with one command (clones into `~/.local/share/dots`):

```bash
curl -fsSL https://raw.githubusercontent.com/leonmavr/dots/master/bootstrap/bootstrap.sh | bash
# unattended:
curl -fsSL https://raw.githubusercontent.com/leonmavr/dots/master/bootstrap/bootstrap.sh | bash -s -- --yes
```

Pinned versions live in `bootstrap/installers/versions.conf`; bump them there.

#### Neovim

The Neovim (`nvim`) configuration lives in `.config/nvim`.

Before starting `nvim`, install its external prerequisites.

**Arch-based systems:**

```bash
sudo pacman -S neovim git ripgrep fd clang python python-pip \
    nodejs npm make zathura latexmk
```

**Debian/Ubuntu-based systems:**

```bash
sudo apt install neovim git ripgrep fd-find clang python3 python3-pip \
    nodejs npm make zathura latexmk
```

The configuration also uses `pyright`, `black`, `flake8`, and `debugpy` for Python development:

```bash
sudo npm install -g pyright
pip install black flake8 debugpy
```

Once the prerequisites are installed, `nvim` will already have its config prepared
from the bootstrap. So just launch it:

```bash
nvim
```

On the first launch, `Packer` is automatically cloned into `nvim`'s data 
directory if not already installed. The configuration then syncs the plugins 
automatically.

If the plugins do not install automatically, run:

```vim
:PackerSync
```

That's it, your Neovim setup should be ready to go!

### :large_orange_diamond: My stack

#### Terminal & Shell

* `bash` : shell
* `fzf` : fuzzy finding
* `ripgrep` : fast searching
* `fd` : fast finding
* `ranger` : file manager with integrated helper scripts
* `jq` : JSON processing
* `dust` : disk usage visualizer
* `shellcheck` : inspect shell script pitfalls
* `calcure` : calendar

#### Editor

* `neovim` : editor
* `clangd` : C/C++ language server
* `pyright` : Python language server
* `nvim-dap` : debugging
* `telescope`/`fzf` : navigation and search
* `vimtex` : LaTeX workflow

#### Desktop

* `dunst` : notification daemon
* `yt-dlp` : video downloader
* [`coolersxiv`](https://github.com/leonmavr/coolersxiv) : image viewer - my own fork of sxiv.

#### Development

* `just` : alias commands/command chains
* `watchexec` : automically run commands on changes

The environment is mainly geared towards C/C++, Python and typesetting notes with
LaTeX.

---

### :large_orange_diamond: Misc

#### Signatures (`signature_insert`)

Transparent PNG signatures are stored encrypted in `.bash/scripts/signatures.tar.gz.gpg` (the decrypted `signatures/` folder is gitignored).

**First-time setup on a new machine** (prompts for your GPG passphrase once, then stays unlocked locally):

```bash
GPG_PRIV_KEY=
gpg --import "$GPG_PRIV_KEY"
signature_insert
```

**Usage** (copies a random signature to clipboard + `/tmp/signature.png`):

```bash
signature_insert                # random signature
signature_insert --width 200    # resize by width (aspect ratio locked)
signature_insert --height 80    # resize by height (aspect ratio locked)
signature_insert 05             # specific signature number
```

If you ever add or remove signatures locally, re-encrypt before pushing:

```bash
signature_insert --encrypt
```

---

### :large_orange_diamond: Demos

---

<div align="center">
  <img src="https://kopimi.com/badges/kopimi_text.gif" alt="Kopimi logo" style="width:300px;"/>
</div>

<div align="center"; style="text-align:center; font-size: 48px; line-height: 1; margin: 20px 0; color: orange;">
  &#x25CF;&nbsp;&nbsp;&nbsp;&#x25CF;&nbsp;&nbsp;&nbsp;&#x25CF;
</div>

