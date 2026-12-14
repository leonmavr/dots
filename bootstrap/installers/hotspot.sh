#!/bin/bash

### Purpose
# Locally (at ~/.local/bin) install Hotspot

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
source "$SCRIPT_DIR/lib.sh"

VERSION="$(pinned HOTSPOT_VERSION)"

case "$(detect_arch)" in
    amd64)
        ASSET_ARCH="x86_64"
        ;;
    *)
        echo "Hotspot AppImage does not support this architecture: $(uname -m)" >&2
        exit 1
        ;;
esac

echo "Installing Hotspot v${VERSION}..."

mkdir -p "$BIN_DIR"
make_tmp_dir

appimage="$TMP_DIR/hotspot.AppImage"
asset_url="https://github.com/KDAB/hotspot/releases/download/v${VERSION}/hotspot-v${VERSION}-${ASSET_ARCH}.AppImage"

echo "Downloading: $asset_url"
fetch "$asset_url" "$appimage"

chmod +x "$appimage"

install_bin "$appimage" hotspot

echo
echo "Hotspot installed:"
"$BIN_DIR/hotspot" --version

echo
echo "Open perf data with:"
echo "  hotspot perf.data"
echo
