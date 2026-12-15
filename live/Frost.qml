import QtQuick
import QtCore
import Qt.labs.folderlistmodel

// Use the central slice of the blurred wallpaper as tasks join the dock.
// The file watcher also updates both surfaces when a new scene is applied.
Item {
    id: frost
    required property string kind
    required property real corner

    FolderListModel {
        id: layers
        folder: StandardPaths.writableLocation(StandardPaths.GenericCacheLocation).toString() + "/fancylinux/glass"
        nameFilters: [frost.kind + "-*.png"]
        showDirs: false
    }

    Repeater {
        model: layers
        delegate: Canvas {
            id: crop
            required property url fileUrl
            anchors.fill: parent
            // FolderListModel may reuse this delegate when the new scene
            // replaces the old one in the same row. Canvas caches by URL.
            property url requested
            function reload() {
                if (!fileUrl.toString() || fileUrl.toString() === requested.toString())
                    return
                requested = fileUrl
                // Cached scenes do not emit imageLoaded a second time.
                if (isImageLoaded(requested))
                    requestPaint()
                else
                    loadImage(requested)
            }
            Component.onCompleted: reload()
            onFileUrlChanged: Qt.callLater(reload)
            onImageLoaded: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onPaint: {
                if (!isImageLoaded(fileUrl) || width < 2)
                    return
                const ctx = getContext("2d")
                const r = frost.corner
                const imageWidth = frost.kind === "dock" ? Screen.width : width
                ctx.clearRect(0, 0, width, height)
                ctx.save()
                ctx.beginPath()
                ctx.arc(width - r, r, r, -Math.PI / 2, 0)
                ctx.arc(width - r, height - r, r, 0, Math.PI / 2)
                ctx.arc(r, height - r, r, Math.PI / 2, Math.PI)
                ctx.arc(r, r, r, Math.PI, 1.5 * Math.PI)
                ctx.closePath()
                ctx.clip()
                ctx.drawImage(fileUrl, (width - imageWidth) / 2, 0, imageWidth, height)
                ctx.restore()
            }
        }
    }
}
