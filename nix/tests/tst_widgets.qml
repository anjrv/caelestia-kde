import QtQuick
import QtTest
import "shell/modules/background/desktopicons"
import "shell/modules/background/desktopicons/Coverage.js" as Coverage
import "shell/components/misc"

TestCase {
    name: "Widgets"

    function test_tiles() {
        const left = { x: 1440, y: 0, width: 1920, height: 2160 };
        const right = { x: 3360, y: 0, width: 1920, height: 2160 };
        const spans = wins => Coverage.covered(wins, 3200, 40, 300, 200);
        verify(spans([left, right]));
        verify(!spans([left, left]));
        verify(!Coverage.covered([left, right], 0, 40, 300, 200));
        verify(Coverage.covered([left], 1450, 40, 300, 200));
        right.x++;
        verify(!spans([left, right]));
        right.x -= 2;
        verify(spans([right, left]));
        left.height = 239;
        verify(!spans([left, right]));
    }

    function test_candidates() {
        const w = { class: "app", width: 10, height: 10, workspace: { id: 2 } };
        const windows = [w, Object.assign({}, w, { minimized: true }),
            Object.assign({}, w, { skipTaskbar: true }),
            Object.assign({}, w, { workspace: { id: 1 } }),
            Object.assign({}, w, { workspace: { id: -1, uuid: "" } })];
        compare(Coverage.candidates(windows, 2), [windows[0], windows[4]]);
    }

    WidgetSuspension { id: delay; covered: false }

    function test_suspension() {
        delay.covered = true;
        wait(80);
        verify(!delay.suspended);
        delay.covered = false;
        wait(330);
        verify(!delay.suspended);
        for (let i = 0; i < 2; ++i) {
            delay.covered = true;
            tryCompare(delay, "suspended", true, 800);
            delay.covered = false;
            verify(!delay.suspended);
        }
    }

    PositionClock { id: clock }
    QtObject {
        id: player
        property bool isPlaying: true
        property int ticks: 0
        signal positionChanged()
        onPositionChanged: ticks++
    }

    function test_media() {
        clock.watches = [{player, interval: 1000}, {player, interval: 500}];
        compare(clock.interval, 500);
        tryCompare(player, "ticks", 1, 300);
        player.isPlaying = false;
        verify(!clock.running);
        clock.watches = [];
        player.isPlaying = true;
        verify(!clock.running);
    }
}
