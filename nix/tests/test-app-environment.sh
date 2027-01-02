#!/usr/bin/env bash
# Run against a packaged shell in an isolated Quickshell config.
set -euo pipefail
out=$(realpath -e "${1:-result}")
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
mkdir "$tmp/utils"
cp "$out/etc/xdg/quickshell/caelestia/utils/Launch.qml" "$tmp/utils/"
cat > "$tmp/shell.qml" <<'QML'
import QtQuick
import Quickshell
import Caelestia.Config
import qs.utils

ShellRoot {
    Component.onCompleted: Qt.callLater(() => {
        const apps = GlobalConfig.general.apps;
        function check(actual, expected) {
            if (JSON.stringify([...actual]) !== JSON.stringify(expected))
                throw new Error("Expected " + expected + ", got " + actual);
        }
        check(Launch.terminalApp, ["sh", "-c", "two words"]);
        check(Launch.browserApp, ["sh", "--browser"]);
        check(Launch.editorApp, ["sh", "--visual"]);
        apps.terminal = ["sh", "--explicit"];
        apps.browser = ["xdg-open"];
        apps.editor = ["kate"];
        check(Launch.terminalApp, ["sh", "--explicit"]);
        check(Launch.browserApp, ["xdg-open"]);
        check(Launch.editorApp, ["kate"]);
        apps.terminal = [];
        check(Launch.terminalApp, ["sh", "-c", "two words"]);
        check(apps.resolveApp([], ["MISSING"], "konsole"), ["konsole"]);
        check(apps.resolveApp([" "], ["MISSING", "EDITOR"], "kate"), ["sh", "--editor"]);
        console.log("App preferences passed");
        Qt.quit();
    })
}
QML
env -i HOME="$tmp" XDG_RUNTIME_DIR="$tmp" PATH="$PATH" QT_QPA_PLATFORM=offscreen \
    TERMINAL='sh -c "two words"' BROWSER='missing-browser:sh --browser %s' \
    VISUAL='sh --visual' EDITOR='sh --editor' \
    timeout 15 "$out/bin/caelestia-nix" -p "$tmp/shell.qml" 2>&1 | tee "$tmp/log"
grep -qF 'App preferences passed' "$tmp/log"
