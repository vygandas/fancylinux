import QtQuick
import QtQuick.Controls

Window {
    id: picker
    title: "Choose a note"
    flags: Qt.Dialog | Qt.FramelessWindowHint
    modality: Qt.WindowModal
    color: "transparent"
    width: Math.min(912, Screen.width)
    height: Math.min(582, Screen.height)
    x: (Screen.width - width) / 2
    y: (Screen.height - height) / 2
    signal accepted(string path)

    readonly property color ink: "#f4f7ff"
    readonly property color muted: "#b9c9de"
    readonly property var places: noteTask.places
    property string selectedPath: noteTask.view.path
    property var folder: ({path: "", parent: "", crumbs: [], entries: []})
    property var history: []
    property int cursor: -1
    property bool details: false
    property bool hiddenFiles: false
    property string error: ""
    readonly property string query: search.text.trim().toLowerCase()
    readonly property var items: folder.entries.filter(it => it.name.toLowerCase().includes(query))
    readonly property var selection: items[files.currentIndex] || null
    readonly property var crumbs: {
        const home = folder.crumbs.findIndex(it => it.path === places[0].path)
        return folder.crumbs.slice(Math.max(home, folder.crumbs.length - 3, 0))
    }

    function open() {
        hiddenFiles = false
        history = []
        cursor = -1
        visit(places[0].path)
        showNormal()
        requestActivate()
    }
    function visit(path, historyIndex = -1) {
        const next = noteTask.listFolder(path, hiddenFiles)
        error = next.error || ""
        if (error) return
        if (historyIndex >= 0) {
            cursor = historyIndex
        } else if (history[cursor] !== path) {
            history = history.slice(0, cursor + 1).concat([path])
            cursor = history.length - 1
        }
        folder = next
        search.clear()
        files.currentIndex = items.findIndex(it => it.path === picker.selectedPath)
        files.positionViewAtBeginning()
        if (files.currentIndex >= 0) files.positionViewAtIndex(files.currentIndex, GridView.Contain)
        files.forceActiveFocus()
    }
    function useSelection() {
        if (!selection) return
        if (selection.folder) {
            visit(selection.path)
        } else {
            accepted(selection.path)
            hide()
        }
    }
    function iconFor(entry) {
        if (!entry.folder) return "icons/notes.svg"
        const place = places.find(it => it.path === entry.path)
        return "places/" + (place ? place.icon : "folder") + ".svg"
    }
    function zoom() {
        if (visibility === Window.Maximized) showNormal()
        else showMaximized()
    }

    Shortcut { sequence: "Escape"; enabled: picker.visible; onActivated: picker.hide() }
    Shortcut { sequence: "Alt+Left"; enabled: picker.visible && picker.cursor > 0
        onActivated: picker.visit(picker.history[picker.cursor - 1], picker.cursor - 1) }
    Shortcut { sequence: "Alt+Right"; enabled: picker.visible && picker.cursor + 1 < picker.history.length
        onActivated: picker.visit(picker.history[picker.cursor + 1], picker.cursor + 1) }
    Shortcut { sequence: "Alt+Up"; enabled: picker.visible; onActivated: picker.visit(picker.folder.parent) }
    Shortcut { sequence: "Ctrl+F"; enabled: picker.visible; onActivated: search.forceActiveFocus() }
    Shortcut {
        sequence: "Ctrl+H"; enabled: picker.visible
        onActivated: {
            picker.hiddenFiles = !picker.hiddenFiles
            picker.visit(picker.folder.path)
        }
    }

    component LabelText: Text {
        textFormat: Text.PlainText
        color: picker.ink
        font.pixelSize: 14
        elide: Text.ElideRight
        verticalAlignment: Text.AlignVCenter
    }

    component Tool: AbstractButton {
        id: tool
        property string symbol
        width: 32; height: 32
        hoverEnabled: true
        opacity: enabled ? 1 : 0.32
        background: Rectangle {
            radius: 10
            color: tool.down ? "#28ffffff" : tool.hovered || tool.visualFocus ? "#16ffffff" : "transparent"
        }
        Canvas {
            anchors.centerIn: parent
            width: 20; height: 20
            onPaint: {
                const ctx = getContext("2d")
                ctx.clearRect(0, 0, width, height)
                ctx.lineCap = "round"
                ctx.lineJoin = "round"
                ctx.strokeStyle = "#d4e2f6"
                ctx.lineWidth = 1.65
                ctx.beginPath()
                if (tool.symbol === "list") {
                    for (let y of [5, 10, 15]) {
                        ctx.moveTo(3, y); ctx.lineTo(3.5, y)
                        ctx.moveTo(7, y); ctx.lineTo(17, y)
                    }
                } else if (tool.symbol === "grid") {
                    for (let x of [3, 11]) for (let y of [3, 11]) ctx.rect(x, y, 5, 5)
                } else {
                    const d = tool.symbol === "back" ? 1 : -1
                    ctx.moveTo(10 + d*2.6, 4)
                    ctx.lineTo(10 - d*3.4, 10)
                    ctx.lineTo(10 + d*2.6, 16)
                }
                ctx.stroke()
            }
        }
    }

    Repeater {
        model: 20
        Rectangle {
            required property int index
            anchors.centerIn: surface
            anchors.verticalCenterOffset: 8
            width: surface.width + index * 2
            height: surface.height + index * 2
            radius: surface.radius + index
            color: "#060e26"
            opacity: (21 - index) * 0.0019
        }
    }
    Frost {
        anchors.fill: surface
        kind: "picker"
        corner: surface.radius
    }
    Rectangle {
        id: surface
        anchors.fill: parent
        anchors.margins: picker.visibility === Window.Maximized ? 0 : 30
        radius: picker.visibility === Window.Maximized ? 0 : 24
        readonly property real side: width >= 735 ? 202 : 162
        gradient: Gradient {
            GradientStop { position: 0; color: "#ad2a374f" }
            GradientStop { position: 1; color: "#b51d2941" }
        }
        // A single pane of glass runs behind the sidebar and toolbar.
        Item {
            x: surface.side
            width: surface.width - x
            height: surface.height
            clip: true
            Rectangle {
                x: -surface.radius
                width: parent.width - x
                height: parent.height
                radius: surface.radius
                gradient: Gradient {
                    GradientStop { position: 0; color: "#d4222d41" }
                    GradientStop { position: 0.38; color: "#e51c2637" }
                    GradientStop { position: 1; color: "#de192232" }
                }
            }
        }
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: "transparent"
            border.color: "#1fffffff"
        }
        MouseArea {
            width: parent.width; height: 68
            onPressed: picker.startSystemMove()
            onDoubleClicked: picker.zoom()
        }

        Row {
            id: lights
            x: 19; y: 18
            readonly property bool reveal: hover.hovered
            HoverHandler { id: hover }
            Repeater {
                model: ["#ff716e", "#ffc65e", "#52dba3"]
                AbstractButton {
                    id: light
                    required property int index
                    required property string modelData
                    width: 25; height: 34
                    Accessible.name: ["Close", "Minimize", "Zoom"][index]
                    onClicked: {
                        if (index === 2) picker.zoom()
                        else {
                            picker.hide()
                            if (index === 1) picker.transientParent.showMinimized()
                        }
                    }
                    background: Item {
                        Rectangle {
                            anchors.centerIn: parent
                            width: 14; height: 14; radius: 7
                            color: light.down ? Qt.darker(light.modelData, 1.3) : light.modelData
                            LabelText {
                                anchors.centerIn: parent
                                visible: lights.reveal || light.visualFocus
                                text: ["×", "−", "+"][light.index]
                                font.pixelSize: 12; font.bold: true; color: "#452333"
                            }
                        }
                    }
                }
            }
        }

        Column {
            x: 14; y: 78; spacing: 4
            LabelText {
                x: 13; height: 27
                text: "Places"; font.pixelSize: 13; font.weight: Font.DemiBold
                color: "#ccd7e9"
            }
            Repeater {
                model: picker.places
                AbstractButton {
                    id: place
                    required property var modelData
                    width: surface.side - 28
                    height: Math.min(42, Math.max(28, (surface.height - 208) / 7))
                    hoverEnabled: true
                    Accessible.name: modelData.name
                    onClicked: picker.visit(modelData.path)
                    background: Rectangle {
                        radius: 12
                        color: place.modelData.path === picker.folder.path ? "#38ccdfff" :
                               place.hovered || place.visualFocus ? "#18ffffff" : "transparent"
                    }
                    Image {
                        x: 12; anchors.verticalCenter: parent.verticalCenter
                        width: 23; height: 23
                        sourceSize: Qt.size(46, 46)
                        source: "places/" + place.modelData.icon + ".svg"
                    }
                    LabelText {
                        x: 45; height: parent.height; width: parent.width - x - 5
                        text: place.modelData.name
                        font.weight: place.modelData.path === picker.folder.path ? Font.DemiBold : Font.Normal
                    }
                }
            }
        }
        Row {
            x: 26; y: parent.height - 48; spacing: 10
            Image { source: "icons/mark.svg"; width: 18; height: 18; opacity: 0.8 }
            LabelText { text: "On this device"; height: 18; font.pixelSize: 13; color: "#d8e6f9" }
        }

        Item {
            id: main
            x: surface.side
            width: parent.width - x; height: parent.height
            Tool {
                x: 18; y: 19; symbol: "back"; Accessible.name: "Back"
                enabled: picker.cursor > 0
                onClicked: picker.visit(picker.history[picker.cursor - 1], picker.cursor - 1)
            }
            Tool {
                x: 50; y: 19; symbol: "next"; Accessible.name: "Forward"
                enabled: picker.cursor + 1 < picker.history.length
                onClicked: picker.visit(picker.history[picker.cursor + 1], picker.cursor + 1)
            }
            LabelText {
                x: 95; y: 17; height: 36
                width: Math.max(0, gridTool.x - x - 12)
                font.pixelSize: 19; font.weight: Font.DemiBold
                text: picker.crumbs.length ? picker.crumbs[picker.crumbs.length - 1].name : ""
            }
            Tool {
                id: gridTool
                x: search.x - 83; y: 19
                symbol: "grid"; Accessible.name: "Grid view"
                opacity: picker.details ? 0.53 : 1
                onClicked: { picker.details = false; files.forceActiveFocus() }
            }
            Tool {
                x: search.x - 49; y: 19
                symbol: "list"; Accessible.name: "List view"
                opacity: picker.details ? 1 : 0.53
                onClicked: { picker.details = true; files.forceActiveFocus() }
            }
            TextField {
                id: search
                width: parent.width > 550 ? 181 : 125
                x: parent.width - width - 25; y: 17; height: 36
                color: picker.ink; placeholderTextColor: picker.muted
                font.pixelSize: 14; leftPadding: 36; rightPadding: 10
                placeholderText: "Search"
                selectByMouse: true
                onTextChanged: {
                    files.currentIndex = text.length && picker.items.length ? 0 : -1
                    files.positionViewAtBeginning()
                }
                onAccepted: picker.useSelection()
                Keys.onDownPressed: files.forceActiveFocus()
                background: Rectangle {
                    radius: 12; color: "#17d6e8ff"
                    border.color: search.activeFocus ? "#87bce0ff" : "transparent"
                    Rectangle {
                        x: 13; y: 11; width: 12; height: 12; radius: 6; color: "transparent"
                        border.color: picker.muted; border.width: 1.6
                        Rectangle { x: 9; y: 11; width: 6; height: 1.6; rotation: 45; color: picker.muted }
                    }
                }
            }
            GridView {
                id: files
                x: 16; y: 79
                width: parent.width - 32; height: Math.max(60, parent.height - 193)
                clip: true
                cellWidth: picker.details ? width : Math.floor(width / Math.max(1, Math.floor(width / 125)))
                cellHeight: picker.details ? 47 : (count > 2 * Math.floor(width / cellWidth) ? 109 : 126)
                model: picker.items
                currentIndex: -1
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: ScrollBar {}
                Keys.onReturnPressed: picker.useSelection()
                Keys.onEnterPressed: picker.useSelection()
                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Backspace) {
                        picker.visit(picker.folder.parent)
                        event.accepted = true
                    }
                }
                delegate: Item {
                    id: item
                    required property int index
                    required property var modelData
                    readonly property bool chosen: files.currentIndex === index
                    width: files.cellWidth; height: files.cellHeight
                    Accessible.role: Accessible.ListItem
                    Accessible.name: modelData.name
                    Accessible.onPressAction: { files.currentIndex = index; picker.useSelection() }
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: picker.details ? 2 : 5
                        radius: picker.details ? 10 : 16
                        color: item.chosen ? "#4298bdff" : hit.containsMouse ? "#13dfedff" : "transparent"
                    }
                    Image {
                        width: picker.details ? 27 : 73; height: width
                        x: picker.details ? 16 : (parent.width - width) / 2
                        y: picker.details ? 10 : (parent.height - 99) / 2
                        sourceSize: Qt.size(146, 146)
                        source: picker.iconFor(item.modelData)
                        scale: hit.pressed ? 0.96 : 1
                        Behavior on scale { NumberAnimation { duration: 100 } }
                    }
                    LabelText {
                        x: picker.details ? 55 : 9
                        y: picker.details ? 0 : (parent.height - 99) / 2 + 74
                        height: picker.details ? parent.height : 24
                        width: parent.width - (picker.details ? 265 : 18)
                        horizontalAlignment: picker.details ? Text.AlignLeft : Text.AlignHCenter
                        elide: Text.ElideMiddle
                        text: item.modelData.name
                    }
                    LabelText {
                        visible: picker.details
                        x: parent.width - 195; height: parent.height
                        text: item.modelData.modified
                        color: picker.muted; font.pixelSize: 13
                    }
                    LabelText {
                        visible: picker.details
                        anchors.right: parent.right; anchors.rightMargin: 18
                        height: parent.height
                        text: item.modelData.size
                        color: picker.muted; font.pixelSize: 13
                    }
                    MouseArea {
                        id: hit
                        anchors.fill: parent
                        hoverEnabled: true
                        onPressed: { files.currentIndex = item.index; files.forceActiveFocus() }
                        onDoubleClicked: picker.useSelection()
                    }
                }
            }
            LabelText {
                anchors.centerIn: files
                visible: !picker.items.length || picker.error
                text: picker.error || (picker.query ? "No matching notes or folders" : "No text or Markdown notes here")
                color: picker.muted
            }
            Row {
                x: 28; y: parent.height - 108
                spacing: 10
                Repeater {
                    model: picker.crumbs
                    AbstractButton {
                        id: crumb
                        required property int index
                        required property var modelData
                        height: 28
                        width: Math.min(crumbText.implicitWidth, (main.width - 90) / 3)
                        hoverEnabled: true
                        Accessible.name: modelData.name
                        onClicked: picker.visit(modelData.path)
                        contentItem: LabelText {
                            id: crumbText
                            color: crumb.hovered || crumb.visualFocus ? picker.ink : picker.muted
                            font.pixelSize: 13
                            text: (crumb.index ? "›   " : "") + crumb.modelData.name
                        }
                    }
                }
            }
            Rectangle { x: 25; y: parent.height - 72; width: parent.width - 50; height: 1; color: "#16e0edff" }
            LabelText {
                x: 28; y: parent.height - 72; height: 72
                text: picker.hiddenFiles ? "Including hidden files" : "Text & Markdown"
                color: picker.muted; font.pixelSize: 13
            }
            Row {
                anchors.right: parent.right; anchors.rightMargin: 25
                y: parent.height - 55; spacing: 12
                Repeater {
                    model: ["Cancel", "Open"]
                    AbstractButton {
                        id: button
                        required property string modelData
                        required property int index
                        width: 98; height: 37
                        enabled: index === 0 || !!picker.selection
                        Accessible.name: modelData
                        hoverEnabled: true
                        onClicked: index ? picker.useSelection() : picker.hide()
                        background: Rectangle {
                            radius: 12
                            color: !button.index ? (button.hovered ? "#2bd8e6ff" : "#17d8e6ff")
                                   : !button.enabled ? "#384964" : button.hovered ? "#d1e6ff" : "#aed2ff"
                            border.color: button.visualFocus ? "white" : "transparent"
                            opacity: button.down ? 0.75 : 1
                        }
                        contentItem: LabelText {
                            text: button.modelData
                            horizontalAlignment: Text.AlignHCenter
                            font.weight: Font.DemiBold
                            color: !button.enabled ? "#b3c4dd" : button.index ? "#142947" : picker.ink
                        }
                    }
                }
            }
        }
    }
}
