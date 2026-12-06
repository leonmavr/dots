#!/bin/bash

### Purpose
# Locally (at ~/.local/bin) install Ninja

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
source "$SCRIPT_DIR/lib.sh"

VERSION="$(pinned NINJA_VERSION)"

case "$(detect_arch)" in
    amd64)
        ASSET="ninja-linux.zip"
        ;;
    arm64)
        ASSET="ninja-linux-aarch64.zip"
        ;;
    *)
        echo "Unsupported architecture: $(uname -m)" >&2
        exit 1
        ;;
esac

echo "Installing Ninja v${VERSION}..."

mkdir -p "$BIN_DIR"
make_tmp_dir

archive="$TMP_DIR/ninja.zip"

fetch \
    "https://github.com/ninja-build/ninja/releases/download/v${VERSION}/${ASSET}" \
    "$archive"

python3 -m zipfile -e "$archive" "$TMP_DIR"

install_bin "$TMP_DIR/ninja" ninja

echo
echo "Ninja installed:"
"$BIN_DIR/ninja" --version
