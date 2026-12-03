#!/usr/bin/env bash
# Installs the Home Assistant dashboard tab into a caelestia-shell 2.5.0 config.
#
#   ./install.sh                 # auto-detect the shell directory
#   ./install.sh /path/to/caelestia   # explicit shell directory (the one containing shell.qml)
#   ./install.sh --uninstall [dir]
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
uninstall=0
if [[ "${1:-}" == "--uninstall" ]]; then
    uninstall=1
    shift
fi

find_shell_dir() {
    local candidates=(
        "${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/caelestia"
        "/etc/xdg/quickshell/caelestia"
    )
    for d in "${candidates[@]}"; do
        if [[ -f "$d/shell.qml" && -f "$d/modules/dashboard/Content.qml" ]]; then
            echo "$d"
            return 0
        fi
    done
    return 1
}

shell_dir="${1:-}"
if [[ -z "$shell_dir" ]]; then
    shell_dir="$(find_shell_dir)" || {
        echo "Could not find a caelestia-shell install. Pass its directory (the one containing shell.qml)." >&2
        exit 1
    }
fi
content="$shell_dir/modules/dashboard/Content.qml"
target="$shell_dir/modules/dashboard/homeassistant"
patch_file="$here/patches/content-qml.patch"

[[ -f "$content" ]] || { echo "Not a caelestia-shell directory: $shell_dir" >&2; exit 1; }

sudo_cmd=()
if [[ ! -w "$shell_dir/modules/dashboard" ]]; then
    echo "Note: $shell_dir is not writable, using sudo."
    echo "      System installs are overwritten when the package updates; consider a local"
    echo "      install in ~/.config/quickshell/caelestia (see the caelestia-shell README)."
    sudo_cmd=(sudo)
fi

if (( uninstall )); then
    if patch --dry-run -R -p1 -d "$shell_dir" -s -f < "$patch_file" >/dev/null 2>&1; then
        "${sudo_cmd[@]}" patch -R -p1 -d "$shell_dir" -s < "$patch_file"
        echo "Removed tab from Content.qml"
    fi
    "${sudo_cmd[@]}" rm -rf "$target"
    echo "Removed $target"
    echo "Restart the shell: caelestia shell -d   (or: qs -c caelestia -n -d)"
    exit 0
fi


"${sudo_cmd[@]}" mkdir -p "$target"
"${sudo_cmd[@]}" cp "$here"/homeassistant/*.qml "$target/"
echo "Copied module to $target"

if grep -q "qs.modules.dashboard.homeassistant" "$content"; then
    echo "Content.qml already patched"
elif patch --dry-run -p1 -d "$shell_dir" -s -f < "$patch_file" >/dev/null 2>&1; then
    "${sudo_cmd[@]}" cp "$content" "$content.orig-homeassistant"
    "${sudo_cmd[@]}" patch -p1 -d "$shell_dir" -s < "$patch_file"
    echo "Patched Content.qml (backup: Content.qml.orig-homeassistant)"
else
    echo "Content.qml does not match caelestia-shell 2.5.0, so the patch did not apply." >&2
    echo "Add the tab by hand, see README.md (\"Manual installation\")." >&2
    exit 1
fi

cfg_dir="${XDG_CONFIG_HOME:-$HOME/.config}/caelestia"
if [[ ! -f "$cfg_dir/homeassistant.json" ]]; then
    mkdir -p "$cfg_dir"
    cp "$here/homeassistant.example.json" "$cfg_dir/homeassistant.json"
    echo "Wrote example config to $cfg_dir/homeassistant.json (edit url/token and entities)"
fi

echo "Done. Restart the shell: caelestia shell -d   (or: qs -c caelestia -n -d)"
