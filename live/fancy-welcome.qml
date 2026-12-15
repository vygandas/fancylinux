import QtQuick
import QtQuick.Controls

ApplicationWindow {
    id: win
    title: "FancyLinux"
    flags: Qt.Window | Qt.FramelessWindowHint
    color: "transparent"
    width: 616
    height: 364
    x: Math.round((Screen.width - width) / 2)
    y: Math.round((Screen.height - height) / 2)
    visible: true

    readonly property color ink: "#f6f9ff"
    readonly property color muted: "#c5cfdf"
    readonly property color rule: "#19dbeaff"
    readonly property color highlight: "#31b4ceff"
    readonly property var scenes: ["Sunset", "Alpine", "Midnight"]
    property string page: "search"
    property string status: ""
    property var volume: ({})
    property int appliedScene: scenes.indexOf(launcher.sceneName())
    property int sceneIndex: Math.max(0, appliedScene)

    function present(picker) {
        back()
        if (picker)
            page = "wallpaper"
        showNormal()
        raise()
        requestActivate()
    }

    Connections {
        target: launcher
        function onPresentRequested(picker) { win.present(picker) }
    }

    function back() {
        if (page === "summary")
            noteTask.stop()
        page = "search"
        status = ""
        search.clear()
        search.forceActiveFocus()
    }

    function choose(index) {
        status = ""
        if (page === "summary") {
            notes.primaryAction()
        } else if (page === "disk") {
            back()
        } else if (page === "wallpaper") {
            sceneIndex = index
            const name = scenes[index]
            const error = launcher.wallpaper(name)
            if (!error)
                appliedScene = index
            status = error || name + " applied"
        } else if (results.count > 0) {
            const key = results.model[Math.max(index, 0)].key
            if (key === "summary") {
                noteTask.preview()
                page = "summary"
            } else if (key === "wallpaper") {
                page = "wallpaper"
            } else if (key === "disk") {
                volume = launcher.usage()
                page = "disk"
            } else {
                status = launcher.launch(key)
                if (!status)
                    Qt.quit()
            }
        }
    }

    // Concentric translucent layers work with the Qt Quick software renderer.
    Repeater {
        model: 20
        Rectangle {
            required property int index
            anchors.centerIn: surface
            anchors.verticalCenterOffset: 9
            width: surface.width + index * 2
            height: surface.height + index * 2
            radius: surface.radius + index
            color: "#080f24"
            opacity: (21 - index) * 0.0016
        }
    }

    Frost {
        anchors.fill: surface
        kind: "launcher"
        corner: surface.radius
        opacity: 0.9
    }

    Rectangle {
        id: surface
        anchors.centerIn: parent
        width: 556
        height: 304
        radius: 26
        gradient: Gradient {
            GradientStop { position: 0.00; color: "#be343f54" }
            GradientStop { position: 0.04; color: "#bd2e394c" }
            GradientStop { position: 0.27; color: "#c0273245" }
            GradientStop { position: 0.28; color: "#c31c2639" }
            GradientStop { position: 0.84; color: "#c51a2335" }
            GradientStop { position: 0.85; color: "#c3222c40" }
            GradientStop { position: 1.00; color: "#bf283247" }
        }

        // Paint two soft reflections and a continuous rim once, without a shader.
        Canvas {
            anchors.fill: parent
            onPaint: {
                const ctx = getContext("2d")
                const w = width, h = height
                ctx.clearRect(0, 0, w, h)
                ctx.save()
                ctx.beginPath()
                const r = 25.25, c = 26, halfPi = Math.PI / 2
                ctx.arc(w - c, c, r, -halfPi, 0)
                ctx.arc(w - c, h - c, r, 0, halfPi)
                ctx.arc(c, h - c, r, halfPi, Math.PI)
                ctx.arc(c, c, r, Math.PI, 3 * halfPi)
                ctx.closePath()
                const rim = ctx.createLinearGradient(0, 0, w, h)
                rim.addColorStop(0, "rgba(241,249,255,0.30)")
                rim.addColorStop(0.33, "rgba(200,218,250,0.12)")
                rim.addColorStop(0.68, "rgba(227,235,255,0.07)")
                rim.addColorStop(1, "rgba(250,230,245,0.18)")
                ctx.strokeStyle = rim
                ctx.lineWidth = 1
                ctx.stroke()
                ctx.clip()
                const frost = ctx.createRadialGradient(65, -46, 0, 65, -46, 202)
                frost.addColorStop(0, "rgba(166,208,255,0.11)")
                frost.addColorStop(1, "rgba(166,208,255,0)")
                ctx.fillStyle = frost
                ctx.fillRect(0, 0, w, h)
                const glow = ctx.createRadialGradient(w, h, 0, w, h, 185)
                glow.addColorStop(0, "rgba(230,178,225,0.065)")
                glow.addColorStop(1, "rgba(230,178,225,0)")
                ctx.fillStyle = glow
                ctx.fillRect(0, 0, w, h)
                ctx.restore()
            }
        }

        Image {
            x: 25; y: 22
            width: 38; height: 38
            source: "icons/ask.svg"
            sourceSize: Qt.size(76, 76)
        }

        TextField {
            id: search
            x: 80; y: 18
            width: 398; height: 46
            background: null
            padding: 0
            color: win.ink
            placeholderTextColor: "#d3dbea"
            placeholderText: "Search apps and actions…"
            font.pixelSize: 22
            focus: true
            readOnly: win.page !== "search"
            opacity: readOnly ? 0 : 1
            selectByMouse: true
            onTextChanged: {
                results.currentIndex = text.trim() && results.count > 0 ? 0 : -1
                results.positionViewAtBeginning()
                win.status = ""
            }

            Keys.priority: Keys.BeforeItem
            Keys.onPressed: function(event) {
                const key = event.key
                const prev = key === Qt.Key_Up || key === Qt.Key_Left
                const next = key === Qt.Key_Down || key === Qt.Key_Right
                if (key === Qt.Key_Escape) {
                    if (win.page === "search")
                        Qt.quit()
                    else
                        win.back()
                } else if (key === Qt.Key_Return || key === Qt.Key_Enter) {
                    win.choose(win.page === "wallpaper" ? win.sceneIndex : results.currentIndex)
                } else if (win.page === "wallpaper" && (prev || next)) {
                    win.sceneIndex = (win.sceneIndex + (prev ? 2 : 1)) % 3
                } else if (win.page === "search" && results.count &&
                           (key === Qt.Key_Down || key === Qt.Key_Up)) {
                    const old = results.currentIndex
                    results.currentIndex = prev ? (old <= 0 ? results.count - 1 : old - 1)
                                                : (old + 1) % results.count
                } else {
                    return
                }
                event.accepted = true
            }
        }

        Text {
            anchors.left: search.left
            anchors.verticalCenter: search.verticalCenter
            anchors.verticalCenterOffset: win.page === "summary" ? -8 : 0
            visible: win.page !== "search"
            text: win.page === "summary" ? (notes.info.saved ? "Note summary" : "Summarize a note")
                  : win.page === "disk" ? "Disk space" : "Choose wallpaper"
            color: win.ink
            font.pixelSize: 20
            font.weight: Font.Medium
        }

        Button {
            id: submit
            x: 497; y: 24
            width: 34; height: 34
            padding: 0
            focusPolicy: Qt.NoFocus
            hoverEnabled: true
            readonly property bool canOpen: search.text.trim().length > 0 && results.count > 0
            Accessible.name: win.page !== "search" ? "Back" : canOpen ? "Open selected result" : "Close"
            onClicked: {
                if (win.page !== "search")
                    win.back()
                else if (canOpen)
                    win.choose(results.currentIndex)
                else
                    Qt.quit()
            }
            background: Rectangle {
                radius: 17
                color: submit.down ? "#465b83" : submit.canOpen ? "#5477be"
                                   : submit.hovered ? "#44dce8ff" : "#1edce8ff"
                border.color: "#1be9f1ff"
                Behavior on color { ColorAnimation { duration: 100 } }
            }
            contentItem: Text {
                text: win.page !== "search" ? "←" : submit.canOpen ? "↵" : "×"
                font.pixelSize: 20
                color: win.ink
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
        }

        Rectangle { x: 1; y: 82; height: 1; width: 554; color: win.rule }

        ListView {
            id: results
            visible: win.page === "search"
            x: 13; y: 89
            width: 530; height: 160
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: launcher.search(search.text)
            currentIndex: -1
            keyNavigationEnabled: false
            delegate: Button {
                id: itemButton
                required property int index
                required property var modelData
                width: results.width
                height: !search.text && noteTask.view.available ? 40 : 53
                hoverEnabled: true
                focusPolicy: Qt.NoFocus
                Accessible.name: modelData.label
                onClicked: win.choose(index)
                background: Rectangle {
                    radius: 13
                    color: itemButton.hovered || itemButton.ListView.isCurrentItem
                           ? win.highlight : "transparent"
                    border.color: itemButton.hovered || itemButton.ListView.isCurrentItem
                                  ? "#25d7ebff" : "transparent"
                    Behavior on color { ColorAnimation { duration: 100 } }
                }
                Image {
                    x: 17
                    anchors.verticalCenter: parent.verticalCenter
                    width: itemButton.height < 50 ? 23 : 26
                    height: width
                    source: "icons/" + itemButton.modelData.icon + ".svg"
                    sourceSize: Qt.size(52, 52)
                }
                Text {
                    x: 61; width: 421
                    anchors.verticalCenter: parent.verticalCenter
                    text: itemButton.modelData.label
                    textFormat: Text.PlainText
                    font.pixelSize: 16
                    color: win.ink
                    elide: Text.ElideRight
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.right: parent.right
                    anchors.rightMargin: 23
                    text: "›"
                    font.pixelSize: 22
                    color: win.muted
                }
            }
        }

        Text {
            anchors.centerIn: results
            visible: results.visible && !results.count
            text: "No matching apps or actions"
            font.pixelSize: 15
            color: win.muted
        }

        Row {
            x: 23; y: 98
            spacing: 12
            visible: win.page === "wallpaper"
            Repeater {
                model: win.scenes
                Button {
                    id: swatch
                    required property int index
                    required property string modelData
                    width: 162; height: 142
                    focusPolicy: Qt.NoFocus
                    hoverEnabled: true
                    Accessible.name: modelData
                    onClicked: win.choose(index)
                    background: Rectangle {
                        radius: 13
                        color: win.appliedScene === swatch.index ? "#22c8ddff" :
                               swatch.hovered || win.sceneIndex === swatch.index ? "#18ffffff" : "transparent"
                        border.color: win.sceneIndex === swatch.index && win.sceneIndex !== win.appliedScene
                                      ? "#7eb4d8ff" : "transparent"
                    }
                    Image {
                        x: 8; y: 8
                        width: 146; height: 91
                        sourceSize: Qt.size(292, 182)
                        source: "wallpapers/" + swatch.modelData + ".jpg"
                        fillMode: Image.PreserveAspectCrop
                        clip: true
                    }
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 110
                        spacing: 6
                        Text {
                            text: swatch.modelData
                            font.pixelSize: 14
                            color: win.ink
                        }
                        Text {
                            visible: swatch.index === win.appliedScene
                            text: "✓"
                            font.pixelSize: 14
                            font.bold: true
                            color: "#a9e3d2"
                        }
                    }
                }
            }
        }

        Column {
            x: 32; y: 121
            spacing: 14
            visible: win.page === "disk"
            Text {
                text: win.page === "disk" ? win.volume.free + " free of " + win.volume.total : ""
                font.pixelSize: 21
                color: win.ink
            }
            Rectangle {
                width: 492; height: 9
                radius: 5
                color: win.rule
                Rectangle {
                    width: parent.width * (win.volume.fraction || 0)
                    height: 9
                    radius: 5
                    color: "#a1c1ff"
                }
            }
            Text {
                text: "Filesystem containing your home folder"
                font.pixelSize: 14
                color: win.muted
            }
        }

        NotePane {
            id: notes
            anchors.fill: parent
            visible: win.page === "summary"
            onGoBack: win.back()
            onPickerClosed: search.forceActiveFocus()
        }

        Rectangle { x: 1; y: 256; height: 1; width: 554; color: win.rule }

        Canvas {
            x: 27; y: 272
            width: 16; height: 16
            onPaint: {
                const ctx = getContext("2d")
                ctx.lineWidth = 1.4
                ctx.strokeStyle = "#a9e3d2"
                ctx.beginPath()
                ctx.moveTo(5, 7)
                ctx.lineTo(5, 5)
                ctx.arc(8, 5, 3, Math.PI, 2 * Math.PI)
                ctx.lineTo(11, 7)
                ctx.rect(3, 7, 10, 8)
                ctx.moveTo(8, 10)
                ctx.lineTo(8, 12)
                ctx.stroke()
            }
        }
        Text {
            x: 51; y: 256; height: 48
            verticalAlignment: Text.AlignVCenter
            color: "#a9e3d2"
            text: win.page === "summary" && notes.info.saved ? "Saved in Documents/Harness/Summaries"
                  : "On this device"
            font.pixelSize: 13
        }
        Text {
            anchors.right: parent.right
            anchors.rightMargin: 28
            y: 256; height: 48
            verticalAlignment: Text.AlignVCenter
            color: win.muted
            visible: win.page !== "summary"
            textFormat: Text.PlainText
            text: win.status || (noteTask.view.available ? "Qwen3 0.6B  ·  Offline" : "No AI model loaded")
            font.pixelSize: 13
        }
    }
}
