#!/usr/bin/env bash
# Pass the bin directory from the tools or desktop output.
set -euo pipefail
export PATH="$(realpath -e "${1:?path to candidate bin}"):$PATH"
cd "$(dirname "$0")"
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
xml="$(pkg-config --variable=pkgdatadir wayland-protocols)/staging/ext-data-control/ext-data-control-v1.xml"
wayland-scanner client-header "$xml" "$tmp/proto.h"
wayland-scanner private-code "$xml" "$tmp/proto.c"
cc -I"$tmp" send.c "$tmp/proto.c" -o "$tmp/send" -lwayland-client
cc read.c -o "$tmp/read" -lX11
cd "$tmp"
cat > session <<'SESSION'
#!/usr/bin/env bash
set -euo pipefail
[[ $WAYLAND_DISPLAY == test-clip && -n $DISPLAY && -S $PWD/test-clip ]]
wl-clip-persist --clipboard regular &
pid=$!
trap 'kill "$pid"' EXIT
sleep .3
# send exits when persistence takes ownership. Bound the wait for failures.
for type in text/plain 'text/plain;charset=utf-8' UTF8_STRING; do
    timeout 3 ./send "Prófa-$type" "$type"
    timeout 3 ./read "Prófa-$type"
    echo "Xwayland passed for $type"
done
markers=(x-kde-force-image-copy application/x-kde-suggestedfilename)
timeout 3 ./send jpeg-test image/jpeg application/x-qt-image "${markers[@]}" image/png
[[ $(wl-paste -l | grep -E '^(image/|application/x-qt-image)') == image/jpeg ]]
[[ $(wl-paste -nt image/jpeg) == jpeg-test ]]
timeout 3 ./send png-test image/png "${markers[@]}" image/jpeg
[[ $(wl-paste -nt image/png) == png-test ]]
timeout 3 ./send unrelated image/jpeg image/png
[[ $(wl-paste -nt image/png) == unrelated ]]
kill "$pid"
wait "$pid" || :
trap - EXIT

# Match the workstation's history-only mode. Test the inclusive decimal MB cap
# in a separate database so deduplication cannot mask a rejected input.
head -c 32000000 /dev/zero > limit
cliphist -db-path "$PWD/boundary.db" store < limit
cliphist -db-path "$PWD/boundary.db" decode 1 | cmp limit -
printf x >> limit
cliphist -db-path "$PWD/boundary.db" store < limit
[[ $(cliphist -db-path "$PWD/boundary.db" list | wc -l) -eq 1 ]]
echo '32 MB boundary passed'

wl-paste --type image --watch cliphist store &
pid=$!
trap 'kill "$pid"' EXIT
sleep .3
magick -size 2300x1400 xc: +noise Random -depth 8 original.png
[[ $(stat -c %s original.png) -gt 5000000 ]]
wl-copy -t image/png < original.png
wait_for_entry() {
    for _ in {1..100}; do
        if id=$(cliphist list 2>/dev/null | awk -v fmt="$1" 'NR==1 && $0 ~ fmt { print $1 }') && [[ -n $id ]]; then
            return 0
        fi
        sleep .05
    done
    return 1
}
wait_for_entry ' png '
cliphist decode "$id" | cmp original.png -
echo 'Large PNG stored intact'
magick original.png -quality 80 original.jpg
wl-copy -t image/jpeg < original.jpg
wait_for_entry ' jpeg '
cliphist decode "$id" | wl-copy --png-fallback
[[ $(wl-paste -l) == $'image/jpeg\nimage/png' ]]
timeout 8 ./read -- image/png > restored.png
timeout 8 ./read -- image/jpeg | cmp original.jpg -
magick original.jpg -depth 8 rgb:- > expected.rgb
magick restored.png -depth 8 rgb:- | cmp expected.rgb -
wl-copy --png-fallback < original.png
wl-paste -nt image/png | cmp original.png -
echo 'Xwayland JPEG bytes and PNG pixels passed'
# Native Steam path, with both a pin and an ordinary history entry.
kill "$pid"
wait "$pid" || :
trap - EXIT
caelestia-copy-x11 pin "$PWD/original.png"
timeout 8 ./read -- image/png | cmp original.png -
cliphist store < original.jpg
wait_for_entry ' jpeg '
caelestia-copy-x11 history "$id"
timeout 8 ./read -- image/png > native.png
magick native.png -depth 8 rgb:- | cmp expected.rgb -
if caelestia-copy-x11 history 999999999 2>/dev/null; then
    exit 1
fi
timeout 8 ./read -- image/png | cmp native.png -
echo 'Native X11 image restores passed'
touch passed
SESSION
chmod +x session
unset DISPLAY WAYLAND_DISPLAY XAUTHORITY DBUS_SESSION_BUS_ADDRESS
export HOME=$tmp XDG_RUNTIME_DIR=$tmp XDG_CONFIG_HOME=$tmp/config XDG_DATA_HOME=$tmp/share XDG_CACHE_HOME=$tmp/cache
export XDG_CURRENT_DESKTOP=none QT_QPA_PLATFORMTHEME=generic LIBGL_ALWAYS_SOFTWARE=1
timeout 60 dbus-run-session -- kwin_wayland --virtual --xwayland --no-lockscreen \
    --no-global-shortcuts --no-kactivities --socket test-clip --exit-with-session "$tmp/session"
test -f passed
echo 'Clipboard checks passed'
