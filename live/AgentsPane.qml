import QtQuick
import QtQuick.Controls

Item {
    id: pane
    readonly property var profiles: chat.view.profiles || []
    readonly property bool busy: !!chat.view.busy
    readonly property color ink: "#f5f8ff"
    readonly property color dim: "#b6c4da"
    readonly property color ice: "#b4d7ff"
    readonly property color mint: "#9ce5c8"
    readonly property color warning: "#ffbfab"
    readonly property var toolNames: ({note: "Attached note", clock: "Local time", disk: "Free disk space", reddit: "Reddit search", desktop: "Desktop"})
    readonly property int header: height < 480 ? 68 : 82
    readonly property bool rootAgent: editingId === "fancy"
    readonly property bool editing: editingId !== ""
    readonly property bool creating: editingId === "+"
    property string editingId: ""
    property string error: ""
    property var toolIds: []
    property var childIds: []
    property bool offer: false
    property bool removing: false

    function edit(agent) {
        editingId = agent ? agent.id : "+"
        nameField.text = agent ? agent.name : ""
        purpose.text = agent ? agent.description : ""
        prompt.text = agent ? agent.prompt : ""
        nameField.cursorPosition = purpose.cursorPosition = prompt.cursorPosition = 0
        toolIds = agent ? Array.from(agent.tools) : []
        childIds = agent ? Array.from(agent.children) : []
        offer = creating || profiles[0].children.includes(editingId)
        removing = false
        error = ""
        form.contentY = 0
        if (creating) nameField.forceActiveFocus()
    }

    function toggle(ids, value) {
        return ids.includes(value) ? ids.filter(id => id !== value) : ids.concat([value])
    }

    function access(agent) {
        const label = agent.id === "fancy" ? "Orchestrator" : "@" + agent.id
        if (agent.children.length) {
            const names = profiles.filter(item => agent.children.includes(item.id)).map(item => item.name)
            return label + "   →   " + names.join(", ")
        }
        return label + "   ·   " + (agent.tools.map(id => toolNames[id]).join(", ") || "No tools")
    }

    function uniqueId(name) {
        const base = name.toLowerCase().replace(/[^a-z0-9]+/g, "-")
                    .replace(/^[^a-z]+/, "").replace(/-+$/, "").slice(0, 28) || "agent"
        let id = base, n = 1
        while (profiles.some(agent => agent.id === id)) id = base + "-" + (++n)
        return id
    }

    function commit(remove) {
        if (busy) return
        // Make a draft so a failed save never changes the active permissions.
        let next = JSON.parse(JSON.stringify(profiles))
        const index = creating ? next.length : next.findIndex(agent => agent.id === editingId)
        if (remove) {
            next = next.filter(agent => agent.id !== editingId)
            for (const agent of next)
                agent.children = agent.children.filter(id => id !== editingId)
        } else {
            const id = creating ? uniqueId(nameField.text) : editingId
            const updated = { id: id, name: nameField.text.trim(), description: purpose.text.trim(),
                              prompt: prompt.text.trim(), tools: toolIds, children: childIds }
            next[index] = updated
            if (!rootAgent && next[0].children.includes(id) !== offer)
                next[0].children = toggle(next[0].children, id)
        }
        error = chat.saveProfiles(next)
        if (!error) {
            editingId = ""
            if (!remove) list.positionViewAtIndex(index, ListView.Contain)
        }
    }

    component LabelText: Text {
        textFormat: Text.PlainText
        font.pixelSize: 14
        color: pane.ink
        elide: Text.ElideRight
        verticalAlignment: Text.AlignVCenter
    }
    component Action: AbstractButton {
        id: action
        property bool primary: false
        property bool destructive: false
        property bool selected: false
        property bool option: false
        hoverEnabled: true
        implicitWidth: Math.ceil(caption.implicitWidth) + (option ? 45 : 26)
        implicitHeight: option ? 34 : 37
        opacity: enabled ? 1 : 0.43
        Accessible.name: text
        Accessible.checkable: option
        Accessible.checked: selected
        background: Rectangle {
            radius: 11
            color: action.primary ? "#b5d6ff" : action.selected ? "#305dacfa"
                   : action.destructive ? "#15ffac97" : "#16dfebff"
            border.color: action.visualFocus ? pane.ice : "transparent"
            opacity: action.down ? 0.72 : 1
            Rectangle { anchors.fill: parent; radius: parent.radius; color: action.hovered ? "#14ffffff" : "transparent" }
        }
        contentItem: Item {
            LabelText {
                visible: action.option
                x: 10; width: 15; height: parent.height
                text: action.selected ? "✓" : "○"
                color: action.selected ? pane.ice : pane.dim
                horizontalAlignment: Text.AlignHCenter
            }
            LabelText {
                id: caption
                anchors.fill: parent
                anchors.leftMargin: action.option ? 29 : 6
                anchors.rightMargin: action.option ? 10 : 6
                text: action.text
                font.weight: Font.DemiBold
                font.pixelSize: 13
                horizontalAlignment: Text.AlignHCenter
                color: action.primary ? "#193150" : action.destructive ? pane.warning
                       : action.selected || !action.option ? pane.ice : pane.dim
            }
        }
    }
    component Field: TextField {
        height: 36
        color: pane.ink
        font.pixelSize: 14
        leftPadding: 11; rightPadding: 11
        placeholderTextColor: pane.dim
        selectByMouse: true
        background: Rectangle {
            radius: 10; color: "#17d6e8ff"
            border.color: parent.activeFocus ? pane.ice : "transparent"
        }
    }
    component Legend: LabelText {
        font.pixelSize: 13
        font.weight: Font.DemiBold
        height: 22
    }

    Item {
        width: parent.width; height: pane.header
        LabelText {
            width: parent.width - toolbar.width - 12; height: parent.height
            text: !pane.editing ? "Agents" : pane.creating ? "New agent"
                  : pane.rootAgent ? "Edit orchestrator" : "Edit agent"
            font.pixelSize: 24; font.weight: Font.DemiBold
        }
        Row {
            id: toolbar
            anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
            spacing: 9
            Action {
                objectName: "newAgent"
                visible: !pane.editing; primary: true
                enabled: !pane.busy && pane.profiles.length > 0 && pane.profiles.length < 12
                text: "+  New agent"
                onClicked: pane.edit(null)
            }
            Action {
                objectName: "cancelAgent"
                visible: pane.editing; text: "Cancel"
                onClicked: { pane.editingId = ""; pane.error = "" }
            }
            Action {
                objectName: "saveAgent"
                visible: pane.editing; primary: true; text: "Save"
                enabled: !pane.busy && !pane.removing
                onClicked: pane.commit(false)
            }
        }
        Rectangle { y: parent.height - 1; width: parent.width; height: 1; color: "#19e0edff" }
    }
    LabelText {
        id: status
        y: pane.header; width: parent.width; height: text ? 43 : 0
        wrapMode: Text.Wrap
        maximumLineCount: 2
        font.pixelSize: 13
        color: pane.error || !pane.profiles.length ? pane.warning : pane.dim
        text: pane.error || (!pane.profiles.length ? "Could not load agents.json. Check the saved configuration."
              : pane.busy ? "Wait for the current response to finish before changing agents."
              : !pane.editing && pane.profiles.length >= 12 ? "All 12 agent slots are in use." : "")
    }
    ListView {
        id: list
        visible: !pane.editing
        anchors.top: status.bottom; anchors.bottom: parent.bottom; width: parent.width
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar {}
        model: pane.profiles
        delegate: Item {
            required property var modelData
            readonly property bool leader: modelData.id === "fancy"
            width: list.width - (list.contentHeight > list.height ? 13 : 0)
            height: Math.min(115, Math.max(100, list.height / 4))
            Rectangle {
                x: 1; anchors.verticalCenter: parent.verticalCenter
                width: 42; height: 42; radius: 14
                gradient: Gradient {
                    GradientStop { position: 0; color: leader ? "#396982" : "#485982" }
                    GradientStop { position: 1; color: leader ? "#21455f" : "#333d63" }
                }
                LabelText {
                    anchors.centerIn: parent
                    text: Array.from(modelData.name)[0].toUpperCase()
                    font.pixelSize: 19; font.weight: Font.DemiBold
                    color: leader ? pane.mint : pane.ice
                }
            }
            Column {
                x: 57; width: parent.width - x - actions.width - 15
                anchors.verticalCenter: parent.verticalCenter; spacing: 4
                LabelText { text: modelData.name; width: parent.width; font.pixelSize: 16; font.weight: Font.DemiBold }
                LabelText { text: modelData.description; width: parent.width; color: pane.dim; font.pixelSize: 13; wrapMode: Text.Wrap; maximumLineCount: 2 }
                LabelText {
                    width: parent.width; color: leader ? pane.mint : pane.ice; font.pixelSize: 12
                    text: pane.access(modelData)
                }
            }
            Row {
                id: actions
                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; spacing: 8
                Action {
                    objectName: "edit_" + modelData.id
                    text: "Edit"; enabled: !pane.busy
                    onClicked: pane.edit(modelData)
                }
                Action {
                    objectName: "talkTo_" + modelData.id
                    text: "Chat"; enabled: !pane.busy
                    onClicked: chat.talkTo(modelData.id)
                }
            }
            Rectangle { y: parent.height - 1; width: parent.width; height: 1; color: "#16e0edff" }
        }
    }
    Flickable {
        id: form
        visible: pane.editing
        anchors.top: status.bottom; anchors.bottom: parent.bottom; width: parent.width
        clip: true; contentHeight: fields.implicitHeight + 24
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar {}
        Column {
            id: fields
            y: 10
            width: form.width - 13
            spacing: pane.height < 480 ? 8 : 13
            Row {
                width: parent.width; spacing: 12
                Column {
                    width: Math.round(parent.width * 0.31); spacing: 4
                    Legend { text: "Name" }
                    Field { id: nameField; objectName: "agentName"; width: parent.width; maximumLength: 32; Accessible.name: "Agent name"; placeholderText: "Producer" }
                }
                Column {
                    width: parent.width - x; spacing: 4
                    Legend { text: "When to use this agent" }
                    Field { id: purpose; objectName: "agentDescription"; width: parent.width; maximumLength: 160; Accessible.name: "When to use this agent"; placeholderText: "Plan a recording session" }
                }
            }
            Column {
                width: parent.width; spacing: 4
                Item {
                    width: parent.width; height: 22
                    Legend { text: "System prompt" }
                    LabelText {
                        anchors.right: parent.right; height: parent.height
                        color: prompt.length > 1000 ? pane.warning : pane.dim
                        font.pixelSize: 12; text: prompt.length + " / 1000"
                    }
                }
                Rectangle {
                    width: parent.width; height: pane.height < 480 ? 78 : 96
                    radius: 10; color: "#17d6e8ff"
                    border.color: prompt.activeFocus ? pane.ice : "transparent"
                    Flickable {
                        anchors.fill: parent; anchors.margins: 5
                        clip: true; boundsBehavior: Flickable.StopAtBounds
                        ScrollBar.vertical: ScrollBar {}
                        TextArea.flickable: TextArea {
                            id: prompt
                            objectName: "agentPrompt"
                            Accessible.name: "System prompt"
                            textFormat: TextEdit.PlainText
                            wrapMode: TextEdit.Wrap
                            selectByMouse: true
                            font.pixelSize: 14; color: pane.ink
                            padding: 5; rightPadding: 14
                            placeholderTextColor: pane.dim
                            placeholderText: "Describe how the agent should work and what to return."
                            background: null
                        }
                    }
                }
            }
            Column {
                width: parent.width; spacing: 4
                Item {
                    width: parent.width; height: 22
                    Legend { text: "Tools" }
                    LabelText {
                        anchors.right: parent.right; height: parent.height
                        color: pane.dim; font.pixelSize: 12
                        text: "Each agent in a chain must allow the tool."
                    }
                }
                Flow {
                    width: parent.width; spacing: 7
                    Repeater {
                        model: ["note", "clock", "disk", "reddit", "desktop"]
                        Action {
                            required property string modelData
                            objectName: "tool_" + modelData
                            option: true
                            text: pane.toolNames[modelData]
                            selected: pane.toolIds.includes(modelData)
                            onClicked: pane.toolIds = pane.toggle(pane.toolIds, modelData)
                        }
                    }
                }
            }
            Column {
                width: parent.width; spacing: 4
                visible: available.count > 0
                Legend { text: "Can delegate to" }
                Flow {
                    width: parent.width; spacing: 7
                    Repeater {
                        id: available
                        model: pane.profiles.filter(agent => agent.id !== "fancy" && agent.id !== pane.editingId)
                        Action {
                            required property var modelData
                            objectName: "child_" + modelData.id
                            option: true; text: modelData.name
                            width: Math.min(implicitWidth, fields.width)
                            selected: pane.childIds.includes(modelData.id)
                            onClicked: pane.childIds = pane.toggle(pane.childIds, modelData.id)
                        }
                    }
                }
            }
            Item {
                width: parent.width; height: 37
                visible: !pane.rootAgent
                Action {
                    objectName: "allowFancy"
                    option: true
                    text: "Let the OS agent delegate here"
                    selected: pane.offer
                    visible: !pane.removing
                    onClicked: pane.offer = !pane.offer
                }
                Action {
                    objectName: "removeAgent"
                    visible: !pane.creating && !pane.removing
                    anchors.right: parent.right
                    text: "Remove…"; destructive: true; enabled: !pane.busy
                    onClicked: pane.removing = true
                }
                Row {
                    visible: pane.removing
                    spacing: 12
                    Action {
                        objectName: "confirmRemove"
                        destructive: true; text: "Remove agent"; enabled: !pane.busy
                        onClicked: pane.commit(true)
                    }
                    Action { text: "Keep agent"; onClicked: pane.removing = false }
                }
            }
        }
    }
}
