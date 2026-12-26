import QtQuick
import Qt5Compat.GraphicalEffects
import QtMultimedia
import Quickshell
import org.kde.pipewire
import M3Shapes
import Caelestia
import Caelestia.Blobs
import Caelestia.Components
import Caelestia.Images
import Caelestia.Layouts
import Caelestia.Models
import Caelestia.Config
import Caelestia.Services
import Caelestia.Services.QuickShare

ShellRoot {
    Component.onCompleted: Qt.callLater(() => {
        console.log("Caelestia imports passed");
        Qt.quit();
    })
}
