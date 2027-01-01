#!/usr/bin/env bash
set -euo pipefail
out=$(realpath -e "${1:-result}")
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
clean=(env -i HOME="$tmp" XDG_RUNTIME_DIR="$tmp" PATH="$PATH" LANG=C.UTF-8)
for tool in qdbus6 matugen magick ffmpeg ffprobe tesseract swappy cliphist wl-clip-persist \
            wl-copy wl-paste app2unit brightnessctl ddcutil gpu-screen-recorder; do
    test -x "$out/bin/$tool"
done
"$out/bin/matugen" --version
# Fail if the helper accidentally uses a host Matugen.
printf '#!/bin/sh\nexit 99\n' > "$tmp/matugen"
chmod +x "$tmp/matugen"
"${clean[@]}" PATH="$tmp:$PATH" "$out/bin/caelestia-color" wallpaper -p \
    "$out/etc/xdg/quickshell/caelestia/assets/wallpaper.webp" > "$tmp/palette.json"
jq -e '.colours.background | test("^[a-fA-F0-9]{6}$")' "$tmp/palette.json" >/dev/null
echo "Wallpaper preview passed"

if [[ -d "$out/skwd" ]]; then
    "${clean[@]}" "$out/bin/skwd-wall-v2" --version
    grep -Fx "ExecStart=$out/bin/skwd-walld --wait-for-session" "$out/drop-ins/skwd-walld.conf"
    runtime=$(jq -r .runtime "$out/models/share/skwd-deck/models/drawing/pack.json")
    test -f "$out/models/share/skwd-lens/models/semantic/semantic-pack.json"
    models=$(realpath "$out/models")
    [[ "$runtime" == "$models/"* ]]
    test -f "$runtime"
    loader=$(patchelf --print-interpreter "$out/skwd/bin/skwd-helm")
    [[ "$loader" == /nix/store/* ]]
    for exe in "$out"/skwd/bin/* "$runtime" "$out"/models/share/skwd-deck/models/drawing/*.so; do
        if [[ -f "$out/skwd/libexec/${exe##*/}" ]]; then
            exe="$out/skwd/libexec/${exe##*/}"
        fi
        "${clean[@]}" "$loader" --list "$exe" > "$tmp/libs"
        if grep -E '=> (not found|/usr/|/lib)' "$tmp/libs"; then
            echo "Unexpected dependency in $exe" >&2
            exit 1
        fi
    done
    echo "Skwd library and model checks passed"

    if [[ ${2:-} == --daemon ]]; then
        mkdir -p "$tmp/Pictures/Wallpapers"
        cp "$out/etc/xdg/quickshell/caelestia/assets/wallpaper.webp" "$tmp/Pictures/Wallpapers/"
        clean+=(SKWD_WALL_V2_SOCK="$tmp/wall.sock")
        "${clean[@]}" "$out/bin/skwd-walld" > "$tmp/daemon.log" 2>&1 &
        pid=$!
        trap 'kill "$pid" 2>/dev/null || true; wait "$pid" || true; rm -rf -- "$tmp"' EXIT
        for _ in {1..100}; do
            if [[ -S "$tmp/wall.sock" ]] &&
                "${clean[@]}" timeout 2 "$out/bin/skwd-helm" list --json > "$tmp/list.json" &&
                jq -e '.count == 1' "$tmp/list.json" >/dev/null; then
                echo "Skwd daemon scanned one wallpaper"
                exit 0
            fi
            kill -0 "$pid" 2>/dev/null || break
            sleep 0.1
        done
        cat "$tmp/daemon.log" >&2
        exit 1
    fi
fi
