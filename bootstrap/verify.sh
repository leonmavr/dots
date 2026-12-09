#!/usr/bin/env bash

# This script is meant to be used by Docker/Github actions on a clean machine.
# Verify that a bootstrapped environment matches this repository.
#
# Run this after the installers and the post-install step have completed.
# It checks the installed tools, Neovim and its plugins, the Bash prompt and
# the files/lines written by post_install.sh.
#
# Usage: bootstrap/verify.sh [--strict-bin-dir]
#
#   --strict-bin-dir  Require every installer binary to be in ~/.local/bin
#                     (a system copy does not count) and fail when ~/.local/bin
#                     contains an executable that no installer provides. CI
#                     uses this on a fresh machine. Without it, unrelated user
#                     binaries and system-provided tools are only summarized.

set -uo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "$SCRIPT_DIR/.." && pwd)"

BIN_DIR="${BIN_DIR:-$HOME/.local/bin}"
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}"
NVIM_DATA="${XDG_DATA_HOME:-$HOME/.local/share}/nvim"

STRICT_BIN_DIR=0

case "${1:-}" in
    '')
        ;;
    --strict-bin-dir)
        STRICT_BIN_DIR=1
        ;;
    *)
        printf 'Usage: %s [--strict-bin-dir]\n' "${0##*/}" >&2
        exit 2
        ;;
esac

NVIM_VERSION="$(sed -n 's/^NVIM_VERSION=//p' "$REPO_ROOT/bootstrap/installers/versions.conf")"

FAILURES=0
WORK_DIR="$(mktemp -d)"

# shellcheck disable=SC2329 # Invoked through the EXIT trap.
cleanup() {
    rm -rf "$WORK_DIR"
}
trap cleanup EXIT

section() {
    printf '\n==> %s\n' "$1"
}

pass() {
    printf '  ok    %s\n' "$1"
}

warn() {
    printf '  warn  %s\n' "$1"
}

skip() {
    printf '  skip  %s\n' "$1"
}

info() {
    printf '  info  %s\n' "$1"
}

fail() {
    printf '  FAIL  %s\n' "$1" >&2
    FAILURES=$((FAILURES + 1))
}

has_command() {
    command -v "$1" >/dev/null 2>&1 || [[ -x "$BIN_DIR/$1" ]]
}

# Print the executable names an installer creates in ~/.local/bin.
# Keep this in sync with extract_bins() in installers/install.sh.
installer_bins() {
    local script=$1
    local base=${script##*/}
    base=${base%.sh}

    local bins
    # shellcheck disable=SC2016 # $BIN_DIR / $HOME are matched literally.
    bins="$(
        {
            grep -oE '\$\{?BIN_DIR\}?/[A-Za-z0-9._+-]+' "$script" || true
            grep -oE '\$HOME/\.local/bin/[A-Za-z0-9._+-]+' "$script" || true
        } |
            sed -E 's#^\$\{?BIN_DIR\}?/##; s#^\$HOME/\.local/bin/##' |
            sort -u
    )"

    # fonts.sh only installs fonts, so it has no executable of its own.
    if [[ -z $bins && $base != fonts ]]; then
        bins=$base
    fi

    printf '%s\n' "$bins"
}

check_tools() {
    local script script_name bin source_path
    local -a bins=()

    declare -gA EXPECTED_BINS=()

    section "Installer binaries"

    for script in "$REPO_ROOT"/bootstrap/installers/*.sh; do
        script_name=${script##*/}
        case $script_name in
            install.sh | lib.sh)
                continue
                ;;
        esac

        mapfile -t bins < <(installer_bins "$script")

        for bin in "${bins[@]}"; do
            [[ -n $bin ]] || continue

            EXPECTED_BINS[$bin]=1

            if [[ -x "$BIN_DIR/$bin" ]]; then
                pass "$bin (from $script_name)"
            elif source_path="$(command -v "$bin" 2>/dev/null)"; then
                if ((STRICT_BIN_DIR)); then
                    fail "$bin was not installed into $BIN_DIR (system copy at $source_path)"
                else
                    skip "$bin (system copy at $source_path; installer skipped)"
                fi
            else
                fail "$bin is missing (installer: $script_name)"
            fi
        done
    done
}

check_bin_dir_contents() {
    local path name
    local -a extra=()

    section "Contents of $BIN_DIR"

    if [[ ! -d $BIN_DIR ]]; then
        fail "$BIN_DIR does not exist"
        return
    fi

    shopt -s nullglob dotglob

    for path in "$BIN_DIR"/*; do
        [[ -f $path || -L $path ]] || continue

        # Non-executable files are not tools. A non-executable expected
        # binary is already reported by check_tools.
        [[ -x $path ]] || continue

        name=${path##*/}

        [[ -n ${EXPECTED_BINS[$name]:-} ]] && continue

        if ((STRICT_BIN_DIR)); then
            fail "$name is not provided by any installer"
        else
            extra+=("$name")
        fi
    done

    if ((${#extra[@]} > 0)); then
        info "ignored ${#extra[@]} executable(s) not owned by the installers (use --strict-bin-dir to enforce)"
    fi

    shopt -u nullglob dotglob
}

check_neovim() {
    local nvim version target
    local core_plugins=(
        packer.nvim
        plenary.nvim
        telescope.nvim
        nvim-cmp
        nvim-lspconfig
        nvim-treesitter
        nerdtree
        vim-fugitive
        LuaSnip
        nvim-dap
    )
    local opt_plugins=(vim-pydocstring vimtex)
    local start_dir="$NVIM_DATA/site/pack/packer/start"
    local opt_dir="$NVIM_DATA/site/pack/packer/opt"
    local plugin count output

    section "Neovim"

    if [[ -x "$BIN_DIR/nvim" ]]; then
        nvim="$BIN_DIR/nvim"
    elif nvim="$(command -v nvim 2>/dev/null)"; then
        :
    else
        fail "nvim is not installed"
        return
    fi

    version="$("$nvim" --version | head -n 1)"

    if [[ $version == *"v$NVIM_VERSION"* ]]; then
        pass "nvim $NVIM_VERSION ($version)"
    else
        fail "nvim version does not match v$NVIM_VERSION: $version"
    fi

    if [[ -L "$BIN_DIR/nvim" ]]; then
        target="$(readlink -f "$BIN_DIR/nvim")"
        if [[ $target == "$HOME/.local/nvim/bin/nvim" ]]; then
            pass "$BIN_DIR/nvim -> $HOME/.local/nvim/bin/nvim"
        else
            fail "$BIN_DIR/nvim points to $target"
        fi
    fi

    section "Neovim plugins"

    for plugin in "${core_plugins[@]}"; do
        if [[ -d "$start_dir/$plugin" ]]; then
            pass "$plugin"
        else
            fail "$plugin is not installed ($start_dir/$plugin)"
        fi
    done

    for plugin in "${opt_plugins[@]}"; do
        if [[ -d "$opt_dir/$plugin" ]]; then
            pass "$plugin (optional)"
        else
            fail "$plugin is not installed ($opt_dir/$plugin)"
        fi
    done

    count="$(find "$start_dir" -mindepth 1 -maxdepth 1 -type d 2>/dev/null | wc -l)"
    if ((count >= 25)); then
        pass "$count plugins in $start_dir"
    else
        fail "only $count plugins in $start_dir (expected at least 25)"
    fi

    if output="$(timeout 120 "$nvim" --headless '+qa!' 2>&1)"; then
        if [[ $output == *E5113* || $output == *"Error in "*"init.lua"* ]]; then
            fail "nvim reports an error during startup: $output"
        else
            pass "nvim starts without errors"
        fi
    else
        fail "nvim --headless failed: $output"
    fi
}

check_prompt() {
    local repo="$WORK_DIR/dots-prompt-repo"
    local branch='dots-ci-branch'
    local expected_user plain raw

    section "Bash prompt"

    if ! git init -q -b "$branch" "$repo"; then
        fail "could not create a temporary git repository"
        return
    fi

    git -C "$repo" \
        -c user.name='Dots CI' \
        -c user.email='dots-ci@example.invalid' \
        -c commit.gpgsign=false \
        commit -q --allow-empty -m 'initial commit' ||
        {
            fail "could not create an initial commit"
            return
        }

    expected_user="$(id -un)"

    raw="$(cd "$repo" && bash -i -c 'printf "%s" "${PS1@P}"' 2>/dev/null)"
    plain="$(printf '%s' "$raw" | sed -E $'s/\x1B\\[[0-9;:]*[mK]//g')"

    if [[ $plain == *"$expected_user"* ]]; then
        pass "prompt shows the user ($expected_user)"
    else
        fail "prompt does not show the user ($expected_user): $plain"
    fi

    if [[ $plain == *"$repo"* ]]; then
        pass "prompt shows the path ($repo)"
    else
        fail "prompt does not show the path ($repo): $plain"
    fi

    if [[ $plain == *"$branch@${repo##*/}"* ]]; then
        pass "prompt shows the git branch ($branch@${repo##*/})"
    else
        fail "prompt does not show the git branch ($branch@${repo##*/}): $plain"
    fi

    raw="$(cd "$WORK_DIR" && bash -i -c 'printf "%s" "${PS1@P}"' 2>/dev/null)"
    plain="$(printf '%s' "$raw" | sed -E $'s/\x1B\\[[0-9;:]*[mK]//g')"

    if [[ $plain == *none* ]]; then
        pass "prompt shows no branch outside a repository"
    else
        fail "prompt does not show the 'none' branch placeholder outside a repository: $plain"
    fi
}

check_post_install() {
    local file count line pager
    local scripts_dir="$HOME/.bash/scripts"
    # shellcheck disable=SC2016 # These are literal lines written to ~/.bashrc.
    local managed_lines=(
        'export PATH="$HOME/.local/bin:$PATH"'
        'export PATH="$HOME/.bash/scripts:$PATH"'
        '[ -f ~/.bash/.fzf.bash ] && source ~/.bash/.fzf.bash'
        '[ -f ~/.bash/bash_aliases ] && source ~/.bash/bash_aliases'
        '[ -f ~/.bash/bash_prompt ] && source ~/.bash/bash_prompt'
        '[ -f ~/.bash/bash_history_cfg ] && source ~/.bash/bash_history_cfg'
        '[ -f ~/.bash/bash_shopt ] && source ~/.bash/bash_shopt'
        '[ -f ~/.git-completion.bash ] && source ~/.git-completion.bash'
        'export INPUTRC="$HOME/.bash/inputrc"'
        'bind -f "$INPUTRC"'
    )
    local required_files=(
        "$HOME/.bash/.fzf.bash"
        "$HOME/.bash/inputrc"
        "$HOME/.bash/bash_aliases"
        "$HOME/.bash/bash_prompt"
        "$HOME/.bash/bash_history_cfg"
        "$HOME/.bash/bash_shopt"
        "$HOME/.gitconfig"
        "$HOME/.git-completion.bash"
        "$HOME/.gdbinit"
    )

    section "Post-install files"

    for file in "${required_files[@]}"; do
        if [[ -f $file ]]; then
            pass "$file"
        else
            fail "$file is missing"
        fi
    done

    if [[ -d $scripts_dir ]] &&
        [[ -n "$(find "$scripts_dir" -mindepth 1 -maxdepth 1 -type f -print -quit 2>/dev/null)" ]]; then
        pass "$scripts_dir contains Bash scripts"
    else
        fail "$scripts_dir is missing or empty"
    fi

    section "$HOME/.bashrc integration"

    if [[ ! -f "$HOME/.bashrc" ]]; then
        fail "$HOME/.bashrc is missing"
    else
        for line in "${managed_lines[@]}"; do
            count="$(grep -Fxc -- "$line" "$HOME/.bashrc" 2>/dev/null || true)"
            if [[ $count == 1 ]]; then
                pass "$line"
            else
                fail "expected exactly one instance of '$line' in ~/.bashrc, found ${count:-0}"
            fi
        done

        if has_command fzf; then
            # shellcheck disable=SC2016 # Literal line.
            line='eval "$(command fzf --bash)"'
            count="$(grep -Fxc -- "$line" "$HOME/.bashrc" 2>/dev/null || true)"
            if [[ $count == 1 ]]; then
                pass "$line"
            else
                fail "expected exactly one instance of '$line' in ~/.bashrc, found ${count:-0}"
            fi
        fi

        if has_command zoxide; then
            # shellcheck disable=SC2016 # Literal line.
            line='eval "$(zoxide init bash)"'
            count="$(grep -Fxc -- "$line" "$HOME/.bashrc" 2>/dev/null || true)"
            if [[ $count == 1 ]]; then
                pass "$line"
            else
                fail "expected exactly one instance of '$line' in ~/.bashrc, found ${count:-0}"
            fi
        fi
    fi

    section "Git configuration"

    if [[ -x "$BIN_DIR/delta" ]]; then
        pager="$(git config --global core.pager 2>/dev/null || true)"
        if [[ $pager == delta ]]; then
            pass "core.pager = delta"
        else
            fail "core.pager is '${pager:-unset}', expected delta"
        fi
    else
        warn "delta is not installed; skipping core.pager check"
    fi

    section "Configuration directories"

    shopt -s nullglob

    local source_dir name dest
    for source_dir in "$REPO_ROOT"/.config/*/; do
        name=${source_dir%/}
        name=${name##*/}
        dest="$CONFIG_DIR/$name"

        if [[ -d $dest ]] &&
            [[ -n "$(find "$dest" -mindepth 1 -maxdepth 1 -print -quit 2>/dev/null)" ]]; then
            pass ".config/$name"
        else
            fail ".config/$name is missing or empty in $CONFIG_DIR"
        fi
    done

    shopt -u nullglob
}

check_tools
check_bin_dir_contents
check_neovim
check_prompt
check_post_install

printf '\n'
if ((FAILURES == 0)); then
    printf 'All checks passed.\n'
    exit 0
fi

printf '%s check(s) failed.\n' "$FAILURES" >&2
exit 1
