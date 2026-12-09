#!/bin/bash

### Purpose
# Locally (at ~/.local/bin) install dust

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
source "$SCRIPT_DIR/lib.sh"

echo "Installing dust..."

mkdir -p "$BIN_DIR"
make_tmp_dir

installer="$TMP_DIR/dust-install.sh"

fetch \
    "https://raw.githubusercontent.com/bootandy/dust/refs/heads/master/install.sh" \
    "$installer"

# The upstream installer uses /usr/local/bin when it is writable (for
# example when running as root). Pin it to BIN_DIR for a consistent result.
DUST_INSTALL="$BIN_DIR" sh "$installer"

echo
echo "dust installed:"
"$BIN_DIR/dust" --version

echo
echo "PATH is managed by post_install.sh."
