#!/usr/bin/env bash
# Probe a built output without connecting to the user's desktop.
set -euo pipefail
out=$(realpath -e "${1:-result}")
script=$(realpath "$0")
here=$(dirname "$script")
qml="$out/lib/qt-6/qml"
config="$out/etc/xdg/quickshell/caelestia"
test -s "$config/shell.qml"
test -s "$qml/M3Shapes/qmldir"
test -s "$qml/Caelestia/Services/QuickShare/qmldir"

tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
unset LD_LIBRARY_PATH LD_PRELOAD
export HOME="$tmp" XDG_RUNTIME_DIR="$tmp"
QML2_IMPORT_PATH="$qml" bash "$config/scripts/check-qml-libraries.sh"
ldd "$qml/Caelestia/lib/libcaelestia-quickshare.so" > "$tmp/libs"
grep -E 'libprotobuf\.so.* => /nix/store/' "$tmp/libs"
grep -E 'libQt6Core\.so.* => /nix/store/' "$tmp/libs"

launcher="$out/bin/caelestia-nix"
"$launcher" --version
environment=(env -i HOME="$tmp" XDG_RUNTIME_DIR="$tmp" PATH="$PATH" LANG=C.UTF-8)
if [[ ${2:-} == --wayland ]]; then
    "${environment[@]}" weston --backend=headless --socket=test-0 \
        --no-config --idle-time=0 > "$tmp/weston.log" 2>&1 &
    pid=$!
    trap 'kill "$pid" 2>/dev/null || true; wait "$pid" || true; rm -rf -- "$tmp"' EXIT
    for _ in {1..100}; do
        [[ -S "$tmp/test-0" ]] && break
        sleep 0.05
    done
    [[ -S "$tmp/test-0" ]] || { cat "$tmp/weston.log"; exit 1; }
    environment+=(WAYLAND_DISPLAY=test-0 QT_QPA_PLATFORM=wayland QT_QUICK_BACKEND=software)
    mkdir "$tmp/config"
    cp -R "$config/." "$tmp/config/"
    chmod -R u+w "$tmp/config"
    # Quickshell discovers local modules by scanning the entrypoint imports.
    grep '^import ' "$config/shell.qml" > "$tmp/config/probe.qml"
    cat "$here/compile.qml" >> "$tmp/config/probe.qml"
    probe="$tmp/config/probe.qml"
else
    environment+=(QT_QPA_PLATFORM=offscreen)
    if [[ -f "$out/fonts.conf" ]]; then
        environment+=(CHECK_DESKTOP_FONTS=1)
    fi
    probe="$tmp/shell.qml"
    cp "$here/smoke.qml" "$probe"
fi
"${environment[@]}" timeout 20 "$launcher" -p "$probe" 2>&1 | tee "$tmp/imports"
grep -qF 'Caelestia imports passed' "$tmp/imports"
