import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.taskmanager as TaskManager

PlasmoidItem {
    id: root
    preferredRepresentation: fullRepresentation

    // This widget occupies its own panel. Leave the top bar's theme alone.
    Binding {
        target: Plasmoid.containment
        property: "backgroundHints"
        value: PlasmaCore.Types.NoBackground
        when: Plasmoid.containment !== null
    }

    TaskManager.TasksModel {
        id: tasks
        sortMode: TaskManager.TasksModel.SortManual
        separateLaunchers: true
        hideActivatedLaunchers: true
        launchInPlace: true
        groupMode: TaskManager.TasksModel.GroupApplications
        groupInline: false
        groupingWindowTasksThreshold: -1
        launcherList: [
            "applications:org.kde.dolphin.desktop",
            "applications:org.fancylinux.Wallpapers.desktop",
            "applications:org.kde.kate.desktop",
            "applications:org.fancylinux.Launcher.desktop",
            "applications:org.kde.konsole.desktop",
            "applications:org.fancylinux.Browser.desktop",
            "applications:systemsettings.desktop"
        ]
    }

    fullRepresentation: Item {
        id: dock
        readonly property int pitch: Math.min(66, Math.floor(
            (Math.max(320, Screen.width) - 80) / Math.max(1, tasks.count)))
        implicitWidth: tiles.implicitWidth + 40
        Layout.minimumWidth: implicitWidth
        Layout.preferredWidth: implicitWidth
        Layout.maximumWidth: implicitWidth

        // The soft shadow uses translucent rounded rectangles, including on
        // the live VM's software renderer where blur shaders are unavailable.
        Repeater {
            model: 8
            Rectangle {
                required property int index
                anchors.centerIn: glass
                anchors.verticalCenterOffset: 3
                width: glass.width + index * 2
                height: glass.height + index * 2
                radius: glass.radius + index
                color: "#07142f"
                opacity: (9 - index) * 0.005
            }
        }
        Frost {
            anchors.fill: glass
            kind: "dock"
            corner: glass.radius
            opacity: 0.93
        }
        Rectangle {
            id: glass
            anchors.centerIn: parent
            width: tiles.implicitWidth + 18
            height: 74
            radius: 26
            gradient: Gradient {
                GradientStop { position: 0; color: "#60edf4ff" }
                GradientStop { position: 0.09; color: "#58e0ecfc" }
                GradientStop { position: 0.39; color: "#4bd5e0f6" }
                GradientStop { position: 0.74; color: "#43bfcee6" }
                GradientStop { position: 0.93; color: "#53d0def5" }
                GradientStop { position: 1; color: "#56ebf5ff" }
            }
            border.width: 1
            border.color: "#30f2f9ff"
            antialiasing: true
        }
        Row {
            id: tiles
            anchors.centerIn: glass
            height: glass.height

            Repeater {
                model: tasks
                delegate: PlasmaCore.ToolTipArea {
                    id: tile
                    required property int index
                    required property var model
                    readonly property bool settings: String(model.LauncherUrlWithoutIcon).includes("systemsettings.desktop")
                    readonly property bool running: model.IsWindow || model.IsGroupParent
                    readonly property bool windowActive: !!model.IsActive
                    mainText: model.AppName || model.display || ""
                    width: dock.pitch + (settings ? 13 : 0)
                    height: tiles.height

                    function activate() {
                        const task = tasks.makeModelIndex(index)
                        if (model.IsGroupParent && model.ChildCount > 1) {
                            const current = tasks.activeTask
                            const next = windowActive ? (current.row + 1) % model.ChildCount : 0
                            tasks.requestActivate(tasks.makeModelIndex(index, next))
                        } else if (windowActive && model.IsMinimizable) {
                            tasks.requestToggleMinimized(task)
                        } else {
                            tasks.requestActivate(task)
                        }
                    }

                    Rectangle {
                        visible: tile.settings
                        x: 6
                        anchors.verticalCenter: parent.verticalCenter
                        width: 1
                        height: 42
                        gradient: Gradient {
                            GradientStop { position: 0; color: "#00ffffff" }
                            GradientStop { position: 0.18; color: "#8df5faff" }
                            GradientStop { position: 0.82; color: "#8df5faff" }
                            GradientStop { position: 1; color: "#00ffffff" }
                        }
                    }

                    Controls.AbstractButton {
                        id: button
                        anchors.right: parent.right
                        width: dock.pitch
                        height: tile.height
                        hoverEnabled: true
                        Accessible.name: tile.mainText
                        onClicked: tile.activate()
                        background: Item {
                            Rectangle {
                                anchors.fill: parent
                                anchors.leftMargin: 2
                                anchors.rightMargin: 2
                                anchors.topMargin: 5
                                anchors.bottomMargin: 5
                                radius: 18
                                color: button.pressed ? "#31152546" : "#30ffffff"
                                border.color: button.visualFocus ? "white" : "#42f6faff"
                                opacity: button.hovered || button.visualFocus || button.pressed ? 1 : 0
                                Behavior on opacity {
                                    NumberAnimation { duration: Kirigami.Units.shortDuration }
                                }
                            }
                        }
                        contentItem: Item {}
                        TapHandler {
                            acceptedButtons: Qt.RightButton
                            onTapped: options.popup()
                        }
                        Controls.Menu {
                            id: options
                            Controls.MenuItem {
                                text: tile.running ? "New window" : "Open"
                                enabled: !tile.running || tile.model.CanLaunchNewInstance
                                onTriggered: tasks.requestNewInstance(tasks.makeModelIndex(tile.index))
                            }
                            Controls.MenuItem {
                                text: tile.model.IsMinimized ? "Restore" : "Minimize"
                                enabled: tile.running && tile.model.IsMinimizable
                                onTriggered: tasks.requestToggleMinimized(tasks.makeModelIndex(tile.index))
                            }
                            Controls.MenuItem {
                                text: tile.model.IsGroupParent ? "Close all windows" : "Close"
                                enabled: tile.running && tile.model.IsClosable
                                onTriggered: tasks.requestClose(tasks.makeModelIndex(tile.index))
                            }
                        }

                        Item {
                            id: art
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: Math.min(54, dock.pitch - 6)
                            height: width
                            property real lift: button.pressed ? -0.22 : button.hovered ? 1 : 0
                            y: (button.height - height) / 2 - 2 - lift * 6
                            scale: 1 + lift * 0.115
                            Behavior on lift {
                                NumberAnimation {
                                    duration: Kirigami.Units.longDuration
                                    easing.type: Easing.OutBack
                                    easing.overshoot: 0.85
                                }
                            }
                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: -1 - art.lift
                                width: parent.width * 0.78
                                height: parent.height * 0.23
                                radius: height / 2
                                color: "#46111d44"
                            }
                            Kirigami.Icon {
                                anchors.fill: parent
                                source: tile.model.decoration
                                smooth: true
                            }
                        }

                        Rectangle {
                            visible: tile.running
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: button.height - 10
                            height: 5
                            width: tile.model.IsGroupParent ? 10 : 5
                            radius: 3
                            color: tile.windowActive ? "white" : "#c2edf4ff"
                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: -2
                                radius: 5
                                color: tile.windowActive ? "#49a9d8ff" : "transparent"
                            }
                        }
                    }
                }
            }
        }
    }
}
