// check.sh prepends the installed entrypoint's imports.
ShellRoot {
    property Image preview: Image {
        source: Qt.resolvedUrl("assets/wallpaper.webp")
        sourceSize.width: 64
    }

    Component.onCompleted: Qt.callLater(() => {
        const component = Qt.createComponent("shell.qml", Component.PreferSynchronous);
        if (preview.status !== Image.Ready)
            console.error("WebP decoding failed");
        else if (component.status === Component.Ready)
            console.log("Caelestia imports passed");
        else
            console.error(component.errorString());
        Qt.quit();
    })
}
