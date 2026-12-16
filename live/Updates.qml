import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Window {
    id: win
    title: "Software Update"
    width: 704; height: 465
    minimumWidth: 530; minimumHeight: 340
    visible: true
    color: "#222d43"
    readonly property var info: updates.view
    readonly property color ink: "#f5f8ff"
    readonly property color subtle: "#b8c5dc"
    readonly property color ice: "#b4d7ff"
    readonly property color mint: "#9ce5c8"
    readonly property color warning: "#ffd1a2"

    component Caption: Text {
        textFormat: Text.PlainText
        font.pixelSize: 14
        color: win.ink
        wrapMode: Text.Wrap
    }
    component Action: AbstractButton {
        id: button
        property bool primary: false
        Accessible.name: text
        implicitHeight: 38
        implicitWidth: label.implicitWidth + 32
        hoverEnabled: true
        opacity: enabled ? 1 : 0.55
        background: Rectangle {
            radius: 12
            color: button.primary ? (button.hovered ? "#d2e8ff" : win.ice)
                                  : (button.hovered ? "#29deebff" : "#16dfebff")
            border.color: button.visualFocus ? win.mint : "transparent"
            opacity: button.down ? 0.8 : 1
        }
        contentItem: Caption {
            id: label
            text: button.text
            font.weight: Font.DemiBold
            font.pixelSize: 13
            color: button.primary ? "#192942" : win.ice
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
    }
    component Panel: Rectangle {
        Layout.fillWidth: true
        implicitHeight: children[0].implicitHeight + 38
        color: "#13c1daff"
        radius: 18
    }

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: "#323b4d" }
            GradientStop { position: 0.45; color: "#232e44" }
            GradientStop { position: 1; color: "#1d273a" }
        }
    }
    ScrollView {
        anchors.fill: parent
        contentWidth: availableWidth
        contentHeight: stack.implicitHeight + 46
        clip: true
        ColumnLayout {
            id: stack
            x: 27; y: 23
            width: parent.width - 54
            spacing: 16
            RowLayout {
                Layout.fillWidth: true
                Layout.bottomMargin: 3
                spacing: 16
                Rectangle {
                    implicitWidth: 54; implicitHeight: 54
                    radius: 15
                    gradient: Gradient {
                        GradientStop { position: 0; color: "#5cbcff" }
                        GradientStop { position: 0.54; color: "#506df6" }
                        GradientStop { position: 1; color: "#ae6ef7" }
                    }
                    Image { anchors.centerIn: parent; width: 34; height: 34; source: "icons/mark.svg" }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    Caption {
                        Layout.fillWidth: true
                        text: "FancyLinux" + (win.info.version ? " " + win.info.version : "")
                        font.pixelSize: 23; font.weight: Font.DemiBold
                    }
                    Caption {
                        Layout.fillWidth: true
                        text: win.info.kernel ? "Linux " + win.info.kernel + "   ·   " + win.info.network : "Checking this device…"
                        font.pixelSize: 13; color: win.subtle
                    }
                }
                Action {
                    objectName: "rescan"
                    text: win.info.busy && !win.info.testing ? "Checking…" : "Rescan"
                    enabled: !win.info.busy
                    onClicked: updates.refresh()
                }
            }
            Panel {
                ColumnLayout {
                    anchors.fill: parent; anchors.margins: 19
                    spacing: 7
                    Caption {
                        Layout.fillWidth: true
                        text: win.info.title || "Checking local packages…"
                        font.pixelSize: 18; font.weight: Font.DemiBold
                    }
                    Caption {
                        Layout.fillWidth: true
                        text: win.info.detail || ""; visible: !!text
                        color: win.info.live ? win.subtle : win.mint
                    }
                    Caption {
                        Layout.fillWidth: true
                        visible: !win.info.live
                        color: win.subtle
                        text: !win.info.checked ? "Reading the APT lists on this computer."
                            : !win.info.discover ? "Discover is unavailable. Use APT to review system updates."
                            : win.info.network === "Offline" ? "Local results only. Connect to the internet to refresh sources in Discover."
                            : "Discover refreshes online sources and lets you choose which updates to install."
                    }
                    RowLayout {
                        visible: !win.info.live && !!win.info.checked
                        Layout.topMargin: 8
                        Layout.fillWidth: true
                        Caption {
                            Layout.fillWidth: true
                            color: win.subtle; font.pixelSize: 13
                            text: "Local APT scan  ·  " + (win.info.checked || "")
                        }
                        Action {
                            objectName: "discover"
                            text: "Review in Discover"
                            visible: !!win.info.discover
                            primary: true
                            onClicked: updates.review("discover")
                        }
                    }
                }
            }
            Panel {
                ColumnLayout {
                    anchors.fill: parent; anchors.margins: 19
                    spacing: 8
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 14
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Caption {
                                Layout.fillWidth: true
                                text: win.info.gpu || "Graphics drivers"
                                font.pixelSize: 16; font.weight: Font.DemiBold
                            }
                            Caption {
                                Layout.fillWidth: true
                                text: win.info.driver || "Checking the graphics adapter…"
                                color: win.subtle
                            }
                            Caption {
                                Layout.fillWidth: true
                                visible: !win.info.live && !!win.info.checked && !win.info.drivers
                                text: "Kubuntu Driver Manager is unavailable."
                                color: win.warning
                            }
                        }
                        Action {
                            objectName: "testGpu"
                            visible: !!win.info.canTest
                            enabled: !win.info.busy
                            text: win.info.testing ? "Testing…" : "Test GPU"
                            onClicked: updates.testGpu()
                        }
                        Action {
                            objectName: "drivers"
                            visible: !win.info.live && !!win.info.drivers
                            enabled: !win.info.busy
                            text: "Driver Manager"
                            onClicked: updates.review("drivers")
                        }
                    }
                    Caption {
                        Layout.fillWidth: true
                        visible: !!win.info.testResult
                        text: win.info.testResult || ""
                        color: win.info.verified ? win.mint : win.warning
                        font.pixelSize: 13
                    }
                }
            }
            Caption {
                Layout.fillWidth: true
                text: win.info.error || (win.info.reboot ? "Restart required to finish installing updates."
                    : win.info.live ? "Changes to this live session are temporary."
                    : win.info.canTest ? "Test GPU runs a short offline check with the bundled model."
                    : "Rescan after installing updates to refresh the local results.")
                font.pixelSize: 13
                horizontalAlignment: Text.AlignHCenter
                color: win.info.error || win.info.reboot ? win.warning : win.subtle
            }
        }
    }
}
