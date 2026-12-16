import QtQuick
import QtQuick.Controls

Window {
    id: win
    title: "Harness"
    flags: Qt.Window | Qt.FramelessWindowHint
    color: "transparent"
    width: Math.min(996, Screen.width)
    height: Math.min(650, Screen.height)
    x: (Screen.width - width) / 2
    y: (Screen.height - height) / 2
    visible: true

    readonly property var info: control.view
    readonly property int latest: info.history.findIndex(entry => entry.output && !entry.error)
    readonly property color ink: "#f5f8ff"
    readonly property color muted: "#b6c4da"
    readonly property color blue: "#b4d7ff"
    readonly property color mint: "#9ce5c8"
    readonly property color warning: "#ffbfab"
    property string page: "chat"
    readonly property bool showingHistory: page === "history"
    onPageChanged: if (page === "chat") conversation.focusPrompt()

    function basename(path) { return path.slice(path.lastIndexOf("/") + 1) }
    function zoom() {
        if (visibility === Window.Maximized) showNormal()
        else showMaximized()
    }

    Connections {
        target: control
        function onPresentRequested(openChat) {
            if (openChat) win.page = "chat"
            if (win.visibility === Window.Minimized || !win.visible) win.showNormal()
            win.raise()
            win.requestActivate()
        }
    }
    Connections {
        target: chat
        function onShowChat() {
            win.page = "chat"
            conversation.focusPrompt()
        }
    }
    NotePicker {
        id: picker
        transientParent: win
        selectedPath: win.info.source
        onAccepted: path => control.configure(path, win.info.time, win.info.enabled)
    }

    component Caption: Text {
        textFormat: Text.PlainText
        color: win.ink
        font.pixelSize: 14
        elide: Text.ElideRight
        verticalAlignment: Text.AlignVCenter
    }

    // Thin line icons remain crisp on the VM's software renderer.
    component Glyph: Canvas {
        required property string glyph
        property color tint: win.blue
        width: 24; height: 24
        onGlyphChanged: requestPaint()
        onTintChanged: requestPaint()
        onPaint: {
            const c = getContext("2d")
            c.clearRect(0, 0, 24, 24)
            c.lineWidth = 1.7
            c.lineCap = "round"
            c.lineJoin = "round"
            c.strokeStyle = tint
            c.beginPath()
            if (glyph === "chat") {
                c.moveTo(5, 16); c.quadraticCurveTo(-1, 4, 12, 3)
                c.bezierCurveTo(25, 3, 24, 21, 10, 19)
                c.lineTo(4, 21); c.closePath()
            } else if (glyph === "agents") {
                c.arc(10, 8, 3.6, 0, Math.PI * 2)
                c.moveTo(3, 20); c.bezierCurveTo(3, 11, 17, 11, 17, 20)
                c.moveTo(16, 5); c.bezierCurveTo(20, 6, 20, 10, 16, 11)
                c.moveTo(18, 14); c.quadraticCurveTo(22, 16, 21, 20)
            } else if (glyph === "models") {
                c.rect(5, 5, 14, 14); c.rect(9, 9, 6, 6)
                for (let k of [9, 15]) {
                    c.moveTo(k, 2); c.lineTo(k, 5); c.moveTo(k, 19); c.lineTo(k, 22)
                    c.moveTo(2, k); c.lineTo(5, k); c.moveTo(19, k); c.lineTo(22, k)
                }
            } else if (glyph === "routine") {
                for (let y of [6, 12, 18]) {
                    c.moveTo(4, y); c.lineTo(5, y)
                    c.moveTo(10, y); c.lineTo(20, y)
                }
            } else if (glyph === "play") {
                c.moveTo(7, 5); c.lineTo(19, 12); c.lineTo(7, 19); c.closePath()
                c.fillStyle = tint; c.fill()
                return
            } else {
                if (glyph === "history") {
                    c.arc(12, 12, 8.5, Math.PI * 0.87, Math.PI * 3.09)
                    c.moveTo(3.2, 5.2); c.lineTo(3.2, 10.1); c.lineTo(8.1, 10.1)
                } else {
                    c.arc(12, 12, 9, 0, 2 * Math.PI)
                }
                if (glyph === "check") {
                    c.moveTo(8, 12); c.lineTo(11, 15); c.lineTo(16.5, 9)
                } else if (glyph === "error") {
                    c.moveTo(12, 8); c.lineTo(12, 12.5)
                    c.moveTo(12, 16); c.lineTo(12, 16.2)
                } else {
                    c.moveTo(12, 7.5); c.lineTo(12, 12); c.lineTo(15.5, 14)
                }
            }
            c.stroke()
        }
    }

    component ActionButton: AbstractButton {
        id: action
        property bool primary: false
        width: primary ? 132 : 128
        height: 39
        hoverEnabled: true
        opacity: enabled || primary ? 1 : 0.48
        Accessible.name: text
        background: Rectangle {
            radius: 13
            color: action.primary ? (action.enabled ? (action.hovered ? "#d2e8ff" : "#b5d6ff") : "#354966")
                                  : (action.hovered ? "#29deebff" : "#16dfebff")
            border.color: action.visualFocus ? win.blue : "transparent"
            opacity: action.down ? 0.78 : 1
        }
        contentItem: Item {
            Row {
                anchors.centerIn: parent
                spacing: 5
                Glyph {
                    visible: action.primary && action.enabled
                    glyph: "play"; tint: "#193150"
                }
                Caption {
                    height: 24
                    text: action.text
                    font.weight: Font.DemiBold
                    color: action.primary && action.enabled ? "#193150" : win.blue
                }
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
        anchors.margins: win.visibility === Window.Maximized ? 0 : 30
        radius: win.visibility === Window.Maximized ? 0 : 24
        readonly property real side: width >= 735 ? 210 : 170
        gradient: Gradient {
            GradientStop { position: 0; color: "#ad2a374f" }
            GradientStop { position: 1; color: "#b51d2941" }
        }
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
            width: parent.width; height: 80
            onPressed: win.startSystemMove()
            onDoubleClicked: win.zoom()
        }
        Row {
            x: 19; y: 18
            HoverHandler { id: lightsHover }
            Repeater {
                model: ["#ff716e", "#ffc65e", "#52dba3"]
                AbstractButton {
                    id: light
                    required property int index
                    required property string modelData
                    width: 25; height: 34
                    Accessible.name: ["Close", "Minimize", "Zoom"][index]
                    onClicked: {
                        if (index === 0) win.close()
                        else if (index === 1) win.showMinimized()
                        else win.zoom()
                    }
                    Rectangle {
                        anchors.centerIn: parent
                        width: 14; height: 14; radius: 7
                        color: light.down ? Qt.darker(light.modelData, 1.3) : light.modelData
                        Caption {
                            anchors.centerIn: parent
                            visible: lightsHover.hovered || light.visualFocus
                            text: ["×", "−", "+"][light.index]
                            font.pixelSize: 12; font.bold: true; color: "#452333"
                        }
                    }
                }
            }
        }

        Row {
            x: 25; y: 82; spacing: 11
            Image { source: "icons/harness.svg"; width: 35; height: 35; sourceSize: Qt.size(70, 70) }
            Caption { height: 35; text: "Harness"; font.pixelSize: 20; font.weight: Font.DemiBold }
        }
        Column {
            x: 14; y: 139; spacing: 4
            Repeater {
                model: ["Chat", "Agents", "Models", "Routine", "History"]
                AbstractButton {
                    id: tab
                    required property int index
                    required property string modelData
                    readonly property string key: modelData.toLowerCase()
                    readonly property bool chosen: win.page === key
                    objectName: key + "Tab"
                    width: surface.side - 28; height: Math.min(45, (surface.height - 245) / 5)
                    hoverEnabled: true
                    Accessible.name: modelData
                    onClicked: win.page = key
                    background: Rectangle {
                        radius: 13
                        color: tab.chosen ? "#37ccdfff" : tab.hovered ? "#18ffffff" : "transparent"
                        border.color: tab.visualFocus ? win.blue : "transparent"
                    }
                    Glyph {
                        x: 11; anchors.verticalCenter: parent.verticalCenter
                        glyph: tab.key
                        tint: tab.chosen ? win.ink : "#cfdef5"
                    }
                    Caption {
                        x: 45; height: parent.height; text: tab.modelData
                        font.weight: tab.chosen ? Font.DemiBold : Font.Normal
                    }
                    Caption {
                        visible: tab.key === "history"
                        anchors.right: parent.right; anchors.rightMargin: 15
                        height: parent.height; text: win.info.history.length
                        color: "#ccdaee"; font.pixelSize: 13
                    }
                }
            }
        }
        Column {
            x: 26; y: parent.height - 77; spacing: 6
            Caption {
                width: surface.side - 35
                text: win.page === "routine" || win.showingHistory ? "Qwen3 0.6B" : chat.view.models.name
                font.weight: Font.DemiBold
            }
            Row {
                spacing: 8
                Rectangle { width: 7; height: 7; y: 6; radius: 4; color: win.mint }
                Caption { text: chat.view.browsing ? "Browser active" : (chat.view.models.engine || "CPU") + "  ·  Local"; font.pixelSize: 13; color: "#d4e0f3" }
            }
        }

        Item {
            id: workspace
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.horizontalCenterOffset: surface.side / 2
            width: Math.min(790, surface.width - surface.side - 68)
            height: parent.height
        }
        ChatPane { id: conversation; anchors.fill: workspace; visible: win.page === "chat" }
        AgentsPane { anchors.fill: workspace; visible: win.page === "agents" }
        ModelsPane { anchors.fill: workspace; visible: win.page === "models" }
        Item {
            id: main
            anchors.fill: workspace
            visible: win.page === "routine" || win.showingHistory
            readonly property int headerHeight: 94
            readonly property real line: Math.min(126, (height - headerHeight - 79) / 3)

            Caption {
                y: 27; height: 42
                text: win.showingHistory ? "History" : "Daily summary"
                font.pixelSize: 25; font.weight: Font.DemiBold
            }
            ActionButton {
                objectName: "runNow"
                anchors.right: parent.right; y: 29
                visible: !win.showingHistory
                enabled: !win.info.busy && !!win.info.source
                text: win.info.busy ? "Running…" : "Run now"
                primary: true
                onClicked: control.runNow()
            }
            Rectangle { y: main.headerHeight; width: parent.width; height: 1; color: "#19e0edff" }

            component Setting: Item {
                id: setting
                property string headline
                property string detail
                property color detailColor: win.muted
                property real trailingWidth: 145
                width: main.width; height: main.line
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    x: 57; width: setting.width - x - setting.trailingWidth; spacing: 6
                    Caption {
                        width: parent.width; text: setting.headline
                        font.pixelSize: 16; font.weight: Font.DemiBold
                    }
                    Caption {
                        width: parent.width; text: setting.detail
                        color: setting.detailColor; font.pixelSize: 13
                        elide: Text.ElideMiddle
                    }
                }
                Rectangle { y: parent.height; width: parent.width; height: 1; color: "#15e0edff" }
            }

            Column {
                y: main.headerHeight; width: parent.width
                visible: !win.showingHistory
                Setting {
                    headline: win.info.source ? win.basename(win.info.source) : "Source note"
                    detail: win.info.source || "Choose a text or Markdown note"
                    Image {
                        x: 2; anchors.verticalCenter: parent.verticalCenter
                        source: "icons/notes.svg"; width: 36; height: 36
                        sourceSize: Qt.size(72, 72)
                    }
                    ActionButton {
                        objectName: "chooseNote"
                        anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                        text: "Choose note…"
                        enabled: !win.info.busy
                        onClicked: picker.open()
                    }
                }
                Setting {
                    headline: "Daily schedule"
                    detail: win.info.enabled ? "Active  ·  Local time" : "Paused"
                    detailColor: win.info.enabled ? win.mint : win.muted
                    trailingWidth: 182
                    Glyph { x: 8; anchors.verticalCenter: parent.verticalCenter; glyph: "clock" }
                    TextField {
                        id: timeField
                        objectName: "scheduleTime"
                        Accessible.name: "Daily run time, 24-hour"
                        anchors.right: toggle.left; anchors.rightMargin: 18
                        anchors.verticalCenter: parent.verticalCenter
                        width: 93; height: 40
                        font.pixelSize: 17; font.weight: Font.Medium
                        color: win.ink
                        horizontalAlignment: Text.AlignHCenter
                        placeholderText: "HH:MM"
                        placeholderTextColor: win.muted
                        maximumLength: 5
                        selectByMouse: true
                        enabled: !win.info.busy
                        readonly property string stored: win.info.time
                        readonly property bool valid: /^([01]\d|2[0-3]):[0-5]\d$/.test(text)
                        Component.onCompleted: text = stored
                        onStoredChanged: text = stored
                        onEditingFinished: {
                            if (valid && text !== stored)
                                control.configure(win.info.source, text, win.info.enabled)
                            // Never leave an unsaved schedule visible after editing.
                            text = stored
                        }
                        Keys.onEscapePressed: { text = stored; focus = false }
                        background: Rectangle {
                            radius: 12; color: "#17d6e8ff"
                            border.color: !timeField.valid ? win.warning : timeField.activeFocus ? win.blue : "transparent"
                        }
                    }
                    AbstractButton {
                        id: toggle
                        objectName: "dailyToggle"
                        anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                        width: 49; height: 40
                        enabled: !win.info.busy && (win.info.enabled || (!!win.info.source && timeField.valid))
                        Accessible.name: win.info.enabled ? "Pause daily runs" : "Enable daily runs"
                        onClicked: control.configure(win.info.source, win.info.time, !win.info.enabled)
                        background: Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            implicitHeight: 28
                            height: 28; radius: 14
                            color: win.info.enabled ? "#62ceac" : "#54627b"
                            border.color: toggle.visualFocus ? win.blue : "transparent"
                            opacity: toggle.enabled ? 1 : 0.55
                            Rectangle {
                                x: win.info.enabled ? 24 : 3; y: 3
                                width: 22; height: 22; radius: 11
                                color: "#f4f8ff"
                                Behavior on x { NumberAnimation { duration: 120; easing.type: Easing.OutQuad } }
                            }
                        }
                    }
                }
                Setting {
                    headline: "Latest summary"
                    detail: win.latest < 0 ? "No saved summaries yet"
                            : win.basename(win.info.history[win.latest].source) + "  ·  " + win.info.history[win.latest].when
                    Glyph {
                        x: 8; anchors.verticalCenter: parent.verticalCenter
                        glyph: win.latest < 0 ? "history" : "check"
                        tint: win.latest < 0 ? win.muted : win.mint
                    }
                    ActionButton {
                        objectName: "latestResult"
                        visible: win.latest >= 0
                        anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                        text: "Open summary"
                        onClicked: control.openResult(win.latest)
                    }
                }
            }

            ListView {
                id: runs
                objectName: "historyList"
                visible: win.showingHistory
                y: main.headerHeight + 6; width: main.width; height: main.height - y - 79
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: ScrollBar {}
                model: win.info.history
                delegate: Item {
                    id: run
                    required property int index
                    required property var modelData
                    readonly property bool success: !!modelData.output && !modelData.error
                    width: runs.width - 12; height: 86
                    Glyph {
                        x: 7; y: 31
                        glyph: run.success ? "check" : "error"
                        tint: run.success ? win.mint : win.warning
                    }
                    Column {
                        x: 50; y: 18; width: parent.width - x - (run.success ? 111 : 4); spacing: 5
                        Caption {
                            width: parent.width; font.weight: Font.DemiBold; font.pixelSize: 15
                            text: win.basename(run.modelData.source)
                        }
                        Caption {
                            width: parent.width; font.pixelSize: 13
                            text: run.modelData.when + (run.modelData.trigger ? "  ·  " + run.modelData.trigger : "")
                                  + (run.modelData.error ? "  ·  " + run.modelData.error : "")
                            color: run.success ? win.muted : win.warning
                            wrapMode: Text.Wrap; maximumLineCount: 2
                        }
                    }
                    ActionButton {
                        visible: run.success
                        anchors.right: parent.right; y: 24
                        width: 90; height: 36; text: "Open"
                        onClicked: control.openResult(run.index)
                    }
                    Rectangle { y: parent.height - 1; width: parent.width; height: 1; color: "#15e0edff" }
                }
                Caption {
                    visible: !runs.count
                    anchors.centerIn: parent
                    text: "Run the routine to see its history here."
                    color: win.muted
                }
            }

            Caption {
                objectName: "routineStatus"
                anchors.bottom: parent.bottom
                height: 79; width: parent.width
                wrapMode: Text.Wrap; maximumLineCount: 3; font.pixelSize: 13
                readonly property bool invalid: !win.showingHistory && !timeField.valid
                readonly property string failure: !win.showingHistory && !win.info.busy && win.info.history.length
                                                  ? win.info.history[0].error : ""
                text: invalid ? "Enter a time from 00:00 to 23:59."
                      : win.info.error || (win.info.busy ? "Summarizing on this device…"
                      : failure ? "Last run failed. " + failure + " See History."
                      : "Summaries are saved in Documents/Harness/Summaries.")
                color: invalid || win.info.error || failure ? win.warning : win.info.busy ? win.blue : win.muted
            }
        }
    }
}
