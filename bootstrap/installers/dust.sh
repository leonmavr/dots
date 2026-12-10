#!/bin/bash

### Purpose
# Locally (at ~/.local/bin) install dust

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
source "$SCRIPT_DIR/lib.sh"

VERSION="$(pinned DUST_VERSION)"

case "$(detect_arch)" in
    amd64)
        TARGET="x86_64-unknown-linux-musl"
        ;;
    arm64)
        TARGET="aarch64-unknown-linux-musl"
        ;;
    *)
        echo "Unsupported architecture: $(uname -m)" >&2
        exit 1
        ;;
esac

ARCHIVE="dust-v${VERSION}-${TARGET}.tar.gz"
URL="https://github.com/bootandy/dust/releases/download/v${VERSION}/${ARCHIVE}"

echo "Installing dust v${VERSION}..."

mkdir -p "$BIN_DIR"
make_tmp_dir

fetch "$URL" "$TMP_DIR/$ARCHIVE"
tar -xzf "$TMP_DIR/$ARCHIVE" -C "$TMP_DIR"

install_bin "$TMP_DIR/dust-v${VERSION}-${TARGET}/dust" dust

echo
echo "dust installed:"
"$BIN_DIR/dust" --version

echo
echo "PATH is managed by post_install.sh."
