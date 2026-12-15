import QtQuick
import QtQuick.Controls

Item {
    id: pane
    readonly property var info: noteTask.view
    signal goBack()
    signal pickerClosed()

    function primaryAction() {
        if (info.busy)
            noteTask.stop()
        else if (info.saved)
            noteTask.openFile(true)
        else
            noteTask.start()
    }

    Shortcut {
        sequence: "Escape"
        enabled: pane.visible && !picker.visible
        onActivated: pane.goBack()
    }

    NotePicker {
        id: picker
        transientParent: pane.Window.window
        onAccepted: path => noteTask.select(path)
        onVisibleChanged: if (!visible) pane.pickerClosed()
    }

    component ActionButton: Button {
        id: action
        property bool primary: false
        height: 32
        width: label.implicitWidth + (primary ? 36 : 24)
        hoverEnabled: true
        opacity: enabled ? 1 : 0.55
        background: Rectangle {
            radius: 11
            color: action.primary ? (action.down ? "#88acee" : action.hovered ? "#d3e6ff" : "#b7d4ff")
                                  : (action.down ? "#31d9e8ff" : action.hovered ? "#24d9e8ff" : "#15d9e8ff")
            border.color: action.visualFocus ? "white" : "transparent"
        }
        contentItem: Text {
            id: label
            text: action.text
            color: action.primary ? "#182947" : "#dfebff"
            font.pixelSize: 14
            font.weight: action.primary ? Font.DemiBold : Font.Medium
            verticalAlignment: Text.AlignVCenter
            horizontalAlignment: Text.AlignHCenter
        }
    }

    Text {
        x: 80; y: 50
        text: "Qwen3 0.6B   ·   Offline"
        color: "#c5cfdf"
        font.pixelSize: 12
    }

    Image {
        x: 27; y: 104
        width: 21; height: 21
        source: "icons/notes.svg"
        sourceSize: Qt.size(42, 42)
    }

    Button {
        id: source
        x: 57; y: 98
        width: Math.min(333, caption.implicitWidth + 4)
        height: 32
        hoverEnabled: true
        Accessible.name: "Open original note " + pane.info.file
        onClicked: noteTask.openFile(false)
        background: null
        padding: 0
        contentItem: Text {
            id: caption
            text: pane.info.file + "  ↗"
            textFormat: Text.PlainText
            elide: Text.ElideMiddle
            font.pixelSize: 15
            font.weight: Font.Medium
            font.underline: source.hovered || source.visualFocus
            verticalAlignment: Text.AlignVCenter
            color: "#bfd9ff"
        }
    }

    ActionButton {
        anchors.right: parent.right
        anchors.rightMargin: 24
        y: 98
        text: "Choose note…"
        enabled: !pane.info.busy
        onClicked: picker.open()
    }

    Flickable {
        id: document
        x: 28; y: 140
        width: 500; height: 102
        clip: true
        contentHeight: paragraph.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar {}
        visible: !pane.info.busy
        Text {
            id: paragraph
            width: document.width - 16
            wrapMode: Text.Wrap
            textFormat: Text.PlainText
            text: pane.info.error || pane.info.body
            color: pane.info.error ? "#ffc4af" : pane.info.saved ? "#f7faff" : "#dce5f6"
            font.pixelSize: pane.info.saved ? 16 : 15
            lineHeight: 1.15
            onTextChanged: document.contentY = 0
        }
    }

    Row {
        x: 28; y: 164
        spacing: 14
        visible: pane.info.busy
        BusyIndicator { running: pane.info.busy; width: 36; height: 36 }
        Column {
            spacing: 5
            Text { text: "Summarizing on this device…"; color: "#f6f9ff"; font.pixelSize: 16 }
            Text { text: "The original note stays unchanged."; color: "#c5cfdf"; font.pixelSize: 13 }
        }
    }

    ActionButton {
        anchors.right: parent.right
        anchors.rightMargin: 24
        y: 264
        primary: !pane.info.busy
        text: pane.info.busy ? "Stop" : pane.info.saved ? "Open summary" : "Summarize"
        onClicked: pane.primaryAction()
    }
}
