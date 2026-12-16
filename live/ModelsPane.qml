import QtQuick
import QtQuick.Controls

Item {
    id: pane
    readonly property var info: chat.view.models || ({})
    readonly property color ink: "#f5f8ff"
    readonly property color muted: "#b6c4da"
    readonly property color blue: "#b4d7ff"
    readonly property color mint: "#9ce5c8"
    readonly property bool compact: height < 490
    readonly property string problem: chat.view.error || info.notice || ""
    readonly property string selected: info.selected || "auto"
    readonly property int rowHeight: compact ? 61 : 70
    readonly property bool busy: chat.view.busy
    property bool probing: false
    onBusyChanged: if (!busy) probing = false

    component Caption: Text {
        textFormat: Text.PlainText
        verticalAlignment: Text.AlignVCenter
        color: pane.ink
        elide: Text.ElideRight
        font.pixelSize: 14
    }

    component ButtonPill: AbstractButton {
        id: action
        implicitWidth: 102
        implicitHeight: 36
        hoverEnabled: true
        enabled: !chat.view.busy
        Accessible.name: text
        opacity: enabled ? 1 : 0.6
        background: Rectangle {
            color: action.down ? "#42d5e7ff" : action.hovered ? "#2dd5e7ff" : "#16d5e7ff"
            border.color: action.visualFocus ? pane.blue : "transparent"
            radius: 12
        }
        contentItem: Caption {
            color: pane.blue
            text: action.text
            horizontalAlignment: Text.AlignHCenter
            font.weight: Font.DemiBold
            font.pixelSize: 13
        }
    }

    Item {
        id: header
        width: parent.width
        height: pane.compact ? 76 : 90
        Caption {
            anchors.verticalCenter: parent.verticalCenter
            text: "Models"
            font.pixelSize: 25
            font.weight: Font.DemiBold
        }
        ButtonPill {
            objectName: "refreshModels"
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: "Rescan"
            onClicked: chat.refreshModels()
        }
    }

    Rectangle {
        id: device
        y: header.height
        width: parent.width
        height: pane.compact ? 104 : 118
        radius: 17
        color: "#12bed7ff"
        Column {
            anchors.verticalCenter: parent.verticalCenter
            x: 19
            width: parent.width - 38
            spacing: pane.compact ? 4 : 7
            Row {
                spacing: 10
                Rectangle { y: 7; width: 7; height: 7; radius: 4; color: pane.info.active ? pane.mint : pane.muted }
                Caption {
                    text: (pane.info.device || "This computer") + "  ·  " +
                          (pane.info.engine ? pane.info.engine + " inference" : "No active model")
                    font.pixelSize: 15
                    font.weight: Font.DemiBold
                }
            }
            Caption {
                width: parent.width
                text: pane.info.cpu || "Detecting processor…"
                color: pane.muted
                font.pixelSize: 13
                elide: Text.ElideMiddle
            }
            Caption {
                width: parent.width
                text: "RAM  ·  " + (pane.info.memory || "Checking…")
                color: pane.muted
                font.pixelSize: 13
            }
            Caption {
                width: parent.width
                text: pane.info.gpu || "Checking graphics…"
                color: pane.info.accelerated ? pane.blue : pane.muted
                font.pixelSize: 13
                elide: Text.ElideMiddle
            }
        }
    }

    component Choice: Item {
        id: choice
        required property string key
        required property string label
        required property string detail
        property bool available: true
        property bool verified: true
        readonly property bool chosen: key === pane.selected && verified
        readonly property bool active: key === pane.info.active
        height: pane.rowHeight
        Column {
            x: 3
            width: parent.width - 132
            spacing: 4
            anchors.verticalCenter: parent.verticalCenter
            Caption {
                width: parent.width
                text: choice.label
                elide: Text.ElideMiddle
                font.weight: Font.DemiBold
                color: choice.available ? pane.ink : pane.muted
                font.pixelSize: 15
            }
            Caption {
                width: parent.width
                text: (choice.active ? "Active  ·  " : "") + choice.detail
                font.pixelSize: 13
                color: choice.active ? pane.mint : pane.muted
            }
        }
        ButtonPill {
            visible: !choice.chosen && choice.available
            objectName: "useModel-" + choice.key
            anchors.verticalCenter: parent.verticalCenter
            anchors.right: parent.right
            text: choice.active ? "Pin" : choice.verified ? "Use" : "Test & use"
            Accessible.name: text + " " + choice.label
            onClicked: {
                pane.probing = !choice.verified
                chat.selectModel(choice.key)
            }
        }
        Caption {
            anchors.verticalCenter: parent.verticalCenter
            anchors.right: parent.right
            anchors.rightMargin: 8
            visible: choice.chosen
            text: "✓  Selected"
            font.weight: Font.DemiBold
            font.pixelSize: 13
            color: pane.mint
        }
        Rectangle {
            width: parent.width
            height: 1
            anchors.bottom: parent.bottom
            color: "#18e0edff"
        }
    }

    Choice {
        id: autoMode
        objectName: "automaticModel"
        y: device.y + device.height + (pane.compact ? 4 : 9)
        width: parent.width - 12
        key: "auto"
        label: "Automatic"
        detail: pane.info.accelerated ? "Largest tested model with ≥80% in VRAM"
                                      : "Largest tested model with room for other apps"
    }

    ListView {
        objectName: "modelsList"
        y: autoMode.y + autoMode.height
        width: parent.width
        height: Math.max(0, footer.y - y)
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar {}
        model: pane.info.models || []
        delegate: Choice {
            required property var modelData
            width: ListView.view.width - 12
            key: modelData.id
            label: modelData.name
            detail: modelData.detail
            available: modelData.available
            verified: modelData.verified
        }
    }

    Caption {
        id: footer
        anchors.bottom: parent.bottom
        height: pane.compact ? 67 : 80
        width: parent.width
        wrapMode: Text.Wrap
        maximumLineCount: 3
        color: pane.problem ? "#ffbfab" : pane.muted
        font.pixelSize: 13
        text: (pane.busy && pane.probing) ? "Testing offline with a sample prompt…"
              : pane.problem || "Add trusted Qwen3 .gguf files in ~/Documents/Harness/Models and rescan. "
                + (pane.info.accelerated ? "GPU use is estimated. Hybrid shares work with the CPU."
                                         : "Test a file before Auto can use it.")
    }
}
