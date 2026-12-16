import QtQuick
import QtQuick.Controls

Item {
    id: pane
    readonly property var info: chat.view
    readonly property var current: info.current
    readonly property var childrenAllowed: info.profiles.filter(p => (current.children || []).includes(p.id))
    readonly property color ink: "#f1f5ff"
    readonly property color sub: "#b8c5de"
    readonly property color ice: "#b2d8ff"
    readonly property color mint: "#8ce1ca"
    readonly property color warning: "#ffbfab"
    readonly property int header: height < 480 ? 68 : 82
    readonly property bool canAttach: (current.tools || []).includes("note")
    readonly property bool empty: !info.messages.length
    property bool menuOpen: false
    property string selected: info.target
    onSelectedChanged: if (composer) composer.clear()
    onVisibleChanged: if (!visible) { menuOpen = false; if (chat) chat.dismiss() }
    Component.onCompleted: focusPrompt()
    function focusPrompt() {
        menuOpen = false
        if (visible) composer.forceActiveFocus()
    }
    function submit() {
        if (!info.busy && chat.send(composer.text)) {
            composer.clear()
            focusPrompt()
        }
    }
    function address(id) {
        composer.text = "@" + id + " " + composer.text.replace(/^@[^ ]+\s*/, "")
        composer.cursorPosition = composer.length
        focusPrompt()
    }

    NotePicker {
        id: picker
        transientParent: pane.Window.window
        selectedPath: ""
        onAccepted: path => { chat.attach(path); pane.focusPrompt() }
    }
    component LabelText: Text {
        textFormat: Text.PlainText
        color: pane.ink
        font.pixelSize: 14
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }
    component Action: AbstractButton {
        id: button
        property bool accent: false
        property bool quiet: false
        Accessible.name: text
        implicitWidth: label.implicitWidth + 26
        implicitHeight: 36
        hoverEnabled: true
        opacity: enabled ? 1 : 0.48
        background: Rectangle {
            radius: 12
            color: button.accent ? "#b4d7ff" : button.hovered ? "#28ddecff" : button.quiet ? "transparent" : "#16cedeef"
            border.color: button.visualFocus ? pane.ice : "transparent"
            opacity: button.down ? 0.74 : 1
        }
        contentItem: LabelText {
            id: label
            text: button.text
            color: button.accent ? "#132b45" : button.quiet ? pane.sub : pane.ice
            horizontalAlignment: Text.AlignHCenter
            font.weight: Font.DemiBold
            font.pixelSize: 13
            leftPadding: 8; rightPadding: 8
        }
    }

    Row {
        height: pane.header
        spacing: 10
        LabelText {
            height: parent.height
            width: Math.min(implicitWidth, pane.width - newChat.width - 144)
            font.pixelSize: 23; font.weight: Font.DemiBold
            text: pane.current.name || "Chat"
        }
        LabelText {
            height: parent.height
            text: pane.info.target === "fancy" ? "Main chat" : "Specialist"
            color: pane.sub; font.pixelSize: 13
        }
    }
    Action {
        id: newChat
        objectName: "newChat"
        anchors.right: parent.right
        y: (pane.header - height) / 2
        text: "＋  New chat"
        enabled: !pane.info.busy
        onClicked: { chat.clear(); composer.clear(); pane.focusPrompt() }
    }
    Rectangle { width: parent.width; height: 1; y: pane.header; color: "#19e0edff" }

    Item {
        id: space
        y: pane.header + 12
        width: parent.width
        height: footer.y - y - 10
        Column {
            width: parent.width
            anchors.verticalCenter: parent.verticalCenter
            visible: pane.empty
            spacing: 13
            LabelText {
                text: pane.info.target === "fancy" ? "What can I help with?" : "Ask " + (pane.current.name || "")
                width: parent.width; horizontalAlignment: Text.AlignHCenter
                font.pixelSize: 26; font.weight: Font.DemiBold
            }
            LabelText {
                width: parent.width - 30; anchors.horizontalCenter: parent.horizontalCenter
                text: pane.info.target === "fancy" ? "Chat privately on this device or hand a task to a specialist."
                                                   : pane.current.description || ""
                wrapMode: Text.Wrap
                maximumLineCount: 2; horizontalAlignment: Text.AlignHCenter
                color: pane.sub
            }
            Item { height: 2; width: 1 }
            Row {
                spacing: 10; anchors.horizontalCenter: parent.horizontalCenter
                Action {
                    visible: pane.canAttach
                    objectName: "askNote"
                    text: "Ask about a note"
                    enabled: !pane.info.busy
                    onClicked: picker.open()
                }
                Action {
                    objectName: "quickDisk"
                    visible: (pane.current.tools || []).includes("disk")
                    text: "Check disk space"
                    enabled: !pane.info.busy
                    onClicked: { composer.text = "How much disk space is free?"; pane.submit() }
                }
                Action {
                    visible: pane.childrenAllowed.length > 0 && pane.width > 530
                    text: "Delegate…"
                    enabled: !pane.info.busy
                    onClicked: pane.menuOpen = true
                }
            }
        }
        Flickable {
            id: scroll
            anchors.fill: parent
            visible: !pane.empty
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            contentHeight: thread.height + 8
            onContentHeightChanged: Qt.callLater(function() { scroll.contentY = Math.max(0, scroll.contentHeight - scroll.height) })
            ScrollBar.vertical: ScrollBar {}
            Column {
                id: thread
                width: scroll.width - 10
                spacing: 25
                Repeater {
                    model: pane.info.messages
                    delegate: Column {
                        id: turn
                        required property var modelData
                        required property int index
                        width: thread.width
                        spacing: 12
                        Rectangle {
                            anchors.right: parent.right
                            width: Math.min(parent.width * 0.89, Math.max(question.implicitWidth, sourceLabel.implicitWidth) + 32)
                            height: question.height + (sourceLabel.visible ? sourceLabel.height + 6 : 0) + 22
                            radius: 17; color: "#324462"
                            LabelText {
                                id: sourceLabel
                                x: 16; y: 10
                                width: parent.width - 32
                                visible: !!text; text: turn.modelData.source
                                color: pane.ice; font.pixelSize: 12
                            }
                            LabelText {
                                id: question
                                x: 16; y: sourceLabel.visible ? sourceLabel.height + 16 : 11
                                width: parent.width - 32
                                text: turn.modelData.request
                                wrapMode: Text.Wrap; elide: Text.ElideNone
                                font.pixelSize: 15
                            }
                        }
                        LabelText {
                            width: parent.width
                            text: turn.modelData.problem || turn.modelData.trace || pane.info.status
                            color: turn.modelData.problem ? pane.warning : pane.mint
                            font.pixelSize: 13; font.weight: Font.DemiBold
                        }
                        TextEdit {
                            width: parent.width - 6
                            text: turn.modelData.reply || (turn.modelData.problem ? "" : chat.stream)
                            readOnly: true; selectByMouse: true
                            textFormat: TextEdit.PlainText
                            wrapMode: TextEdit.Wrap
                            font.pixelSize: 15
                            color: pane.ink; selectionColor: "#507bb6"
                        }
                        Image {
                            source: turn.modelData.frame || ""
                            visible: !!turn.modelData.frame
                            width: parent.width - 6
                            height: visible && sourceSize.width ? Math.min(196, width * sourceSize.height / sourceSize.width) : 0
                            fillMode: Image.PreserveAspectFit
                            cache: false
                            Accessible.name: "Latest screen capture"
                        }
                        Action {
                            text: "Open thread in Firefox  ↗"
                            visible: !!turn.modelData.post
                            enabled: !pane.info.busy
                            onClicked: chat.openPost(turn.index)
                        }
                    }
                }
            }
        }
    }

    Column {
        id: footer
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 17
        width: parent.width; spacing: 8
        Rectangle {
            width: parent.width; height: 85; radius: 16
            visible: !!pane.info.query
            color: "#283f52"; border.color: "#388de1cf"
            LabelText {
                x: 16; y: 10; width: parent.width - 32
                text: "Public search    ·    site:reddit.com " + pane.info.query
                font.weight: Font.DemiBold; color: pane.mint
            }
            LabelText {
                x: 16; y: 34; height: 42; width: parent.width - buttons.width - 38
                text: "Google, then Brave or DuckDuckGo if needed. One thread opens in a private browser."
                font.pixelSize: 12; color: pane.sub; wrapMode: Text.Wrap
            }
            Row {
                id: buttons
                y: 36; anchors.right: parent.right; anchors.rightMargin: 12; spacing: 6
                Action { text: "Cancel"; quiet: true; onClicked: chat.dismiss() }
                Action {
                    objectName: "searchOnce"
                    text: "Search once"; accent: true
                    onClicked: if (chat.approve()) { composer.clear(); pane.focusPrompt() }
                }
            }
        }
        LabelText {
            width: parent.width; color: pane.warning
            text: pane.info.error; visible: !!text; wrapMode: Text.Wrap
            maximumLineCount: 2; font.pixelSize: 13
        }
        Rectangle {
            width: parent.width
            height: 108; radius: 19
            color: "#29364b"; border.color: composer.activeFocus ? "#557fc5ff" : "#19e0edff"
            TextField {
                id: composer
                objectName: "messageInput"
                x: 12; y: 8; width: parent.width - 24; height: 43
                Accessible.name: "Message"
                background: null
                color: pane.ink; font.pixelSize: 16
                placeholderText: "Ask " + (pane.current.name || "Fancy") + " anything…"
                placeholderTextColor: "#a9b8cf"
                selectByMouse: true
                onTextChanged: if (pane.info.query) chat.dismiss()
                onAccepted: pane.submit()
                Keys.onEscapePressed: {
                    if (pane.info.query) chat.dismiss()
                    else if (pane.menuOpen) pane.menuOpen = false
                    else if (pane.info.busy) chat.stop()
                }
            }
            Row {
                x: 12; y: 59; spacing: 6
                Action {
                    objectName: "attachNote"
                    visible: pane.canAttach
                    enabled: !pane.info.busy
                    width: Math.min(implicitWidth, pane.width - (pane.info.target === "fancy" ? 255 : 355))
                    text: pane.info.attachment ? "×   " + pane.info.attachment : "＋  Attach note"
                    onClicked: {
                        if (pane.info.attachment) chat.attach("")
                        else picker.open()
                    }
                }
                Action {
                    objectName: "delegate"
                    visible: pane.childrenAllowed.length > 0
                    enabled: !pane.info.busy
                    text: "@  Delegate"
                    quiet: !pane.menuOpen
                    onClicked: pane.menuOpen = !pane.menuOpen
                }
                Action {
                    objectName: "backToFancy"
                    visible: pane.info.target !== "fancy"
                    enabled: !pane.info.busy
                    text: "Main chat"; quiet: true
                    onClicked: chat.talkTo("fancy")
                }
                Action {
                    objectName: "searchReddit"
                    visible: pane.info.target === "fancy" && (pane.current.tools || []).includes("reddit") && pane.width > 485
                    enabled: !pane.info.busy && !pane.info.attachment
                    text: "Reddit"; quiet: true
                    onClicked: { composer.text = "/reddit "; pane.focusPrompt() }
                }
            }
            Action {
                objectName: "sendMessage"
                y: 59; anchors.right: parent.right; anchors.rightMargin: 12
                width: 79; accent: true
                enabled: pane.info.busy || (!!composer.text.trim() && !!pane.current.name)
                text: pane.info.busy ? "Stop" : "Send  ↑"
                onClicked: pane.info.busy ? chat.stop() : pane.submit()
            }
        }
        LabelText {
            width: parent.width; font.pixelSize: 12; color: pane.sub
            horizontalAlignment: Text.AlignHCenter
            text: pane.info.controlling ? "One desktop action   ·   Authorize the selected screen in Plasma"
                 : pane.info.browsing ? "Private browser in use   ·   Stop cancels the search"
                 : pane.info.attachment ? "Shared for this turn with agents allowed to read notes."
                 : "Local chat   ·   Web searches ask first   ·   Messages clear when you quit"
        }
    }

    MouseArea { anchors.fill: parent; visible: pane.menuOpen; onClicked: pane.menuOpen = false }
    Rectangle {
        visible: pane.menuOpen
        x: 7; y: footer.y - height + 12
        width: Math.min(parent.width - 14, 420)
        height: Math.min(footer.y - pane.header + 8, options.contentHeight + 20)
        color: "#34435c"; border.color: "#37dcf2ff"; radius: 17
        ListView {
            id: options
            anchors.fill: parent; anchors.margins: 10
            clip: true
            model: pane.childrenAllowed
            ScrollBar.vertical: ScrollBar {}
            delegate: AbstractButton {
                id: option
                required property var modelData
                width: options.width; height: 63
                hoverEnabled: true
                Accessible.name: "Delegate to " + modelData.name
                background: Rectangle { color: option.hovered || option.visualFocus ? "#25ddebff" : "transparent"; radius: 11 }
                contentItem: Column {
                    topPadding: 7; leftPadding: 10; spacing: 4
                    LabelText { text: option.modelData.name + "   @" + option.modelData.id; width: parent.width - 24; font.weight: Font.DemiBold }
                    LabelText { text: option.modelData.description; width: parent.width - 24; color: pane.sub; font.pixelSize: 13 }
                }
                onClicked: pane.address(modelData.id)
            }
        }
    }
}
