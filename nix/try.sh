#!/usr/bin/env bash
# Build from this checkout. Never install units or change the login session.
set -euo pipefail
script=$(realpath "$0")
cd "$(dirname "$script")/.."
variant=${1:-minimal}
action=${2:-check}
case "$variant:$action" in
    minimal:check|default:check|radeon:check|minimal:run|default:run|radeon:run) ;;
    *) echo "Usage: $0 [minimal|default|radeon] [check|run]" >&2; exit 2 ;;
esac
for tool in weston jq patchelf python3 ldd; do
    command -v "$tool" >/dev/null || {
        echo "Missing $tool. Run direnv allow or enter nix develop." >&2
        exit 1
    }
done
link="result-$variant"
nix build --no-update-lock-file --out-link "$link" ".#$variant"
out=$(realpath -e "$link")
./nix/check-desktop.sh "$out" --daemon
./nix/check.sh "$out"
./nix/check.sh "$out" --wayland
if [[ $action == run ]]; then
    : "${WAYLAND_DISPLAY:?Run inside Plasma Wayland}"
    if systemctl --user is-active --quiet caelestia-shell.service; then
        echo "The managed shell is already running." >&2
        exit 1
    fi
    exec "$out/bin/caelestia-nix" -n
fi
