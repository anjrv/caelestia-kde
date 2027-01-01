#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
for patch in widget-coverage widget-suspension shared-media-position; do
    git -C "$tmp" apply --include='*/Coverage.js' --include='*/WidgetSuspension.qml' \
        --include='*/PositionClock.qml' "$PWD/nix/patches/$patch.patch"
done
cp nix/tests/tst_widgets.qml "$tmp/"
QT_QPA_PLATFORM=offscreen "${QMLTESTRUNNER:-/usr/lib/qt6/bin/qmltestrunner}" -input "$tmp/tst_widgets.qml"
