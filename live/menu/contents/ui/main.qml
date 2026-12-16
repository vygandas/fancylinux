import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.plasma5support as Plasma5Support
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root
    preferredRepresentation: fullRepresentation

    // Only the fixed entries below can be invoked. No text input is evaluated.
    Plasma5Support.DataSource {
        id: apps
        engine: "executable"
        connectedSources: []
        onNewData: function(source, data) { disconnectSource(source) }
    }

    fullRepresentation: Row {
        id: buttons
        Layout.minimumWidth: implicitWidth
        Layout.preferredWidth: implicitWidth
        Layout.maximumWidth: implicitWidth
        Repeater {
            model: [
                { label: "FancyLinux", app: "org.fancylinux.Launcher" },
                { label: "Harness", app: "org.fancylinux.Harness" },
                { label: "Files", app: "org.kde.dolphin" },
                { label: "Wallpaper", app: "org.fancylinux.Wallpapers" },
                { label: "Settings", app: "systemsettings" }
            ]
            delegate: Rectangle {
                required property int index
                required property var modelData
                height: buttons.height - 4
                y: 2
                radius: 6
                width: title.implicitWidth + (index === 0 ? 14 : 22)
                color: pointer.pressed ? "#40ffffff" : pointer.containsMouse ? "#22ffffff" : "transparent"
                Accessible.role: Accessible.Button
                Accessible.name: modelData.label
                function launch() {
                    apps.connectSource("gio launch /usr/share/applications/" + modelData.app + ".desktop")
                }
                Accessible.onPressAction: launch()
                Text {
                    id: title
                    anchors.centerIn: parent
                    text: parent.modelData.label
                    font.pixelSize: 14
                    font.weight: parent.index === 0 ? Font.Bold : Font.Medium
                    color: Kirigami.Theme.textColor
                }
                MouseArea {
                    id: pointer
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: parent.launch()
                }
            }
        }
    }
}
