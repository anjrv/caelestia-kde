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
        if (Quickshell.env("CHECK_DESKTOP_FONTS") === "1") {
            const families = Qt.fontFamilies();
            for (const name of ["Material Symbols Rounded", "Rubik", "JetBrainsMono Nerd Font", "Noto Color Emoji"]) {
                if (!families.includes(name)) {
                    console.error("Missing desktop font: " + name);
                    Qt.quit();
                    return;
                }
            }
            console.log("Caelestia fonts passed");
        }
        console.log("Caelestia imports passed");
        Qt.quit();
    })
}
