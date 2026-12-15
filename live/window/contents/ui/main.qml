import QtQuick
import org.kde.kwin.decoration

Decoration {
    id: frame
    readonly property bool flat: decoration.client.maximized
    readonly property bool focused: decoration.client.active
    readonly property int inset: flat ? 0 : 20
    readonly property int corner: flat ? 0 : 19
    readonly property int barHeight: flat ? 44 : 52

    Component.onCompleted: {
        borders.left = 2
        borders.right = 2
        borders.top = 52
        borders.bottom = 14
        maximizedBorders.setAllBorders(0)
        maximizedBorders.top = 44
        extendedBorders.setAllBorders(6)
        padding.left = 20
        padding.right = 20
        padding.top = 20
        padding.bottom = 20
        decoration.installTitleItem(titleBar)
    }

    // KWin extracts the padding into the window shadow. Drawing just the
    // outlines keeps the middle transparent and works with software rendering.
    Repeater {
        model: frame.flat ? 0 : 16
        Rectangle {
            required property int index
            anchors.fill: body
            anchors.margins: -index - 1
            radius: frame.corner + index + 1
            color: "transparent"
            border.color: "#091329"
            border.width: 1.5
            opacity: (frame.focused ? 0.26 : 0.14) * Math.pow((16 - index) / 16, 2)
        }
    }
    Rectangle {
        id: body
        anchors.fill: parent
        anchors.margins: frame.inset
        // Fade the translucent top edge into the solid toolbar color at
        // the client boundary, independent of the window's current height.
        readonly property real header: Math.min(1, frame.barHeight / Math.max(1, height))
        gradient: Gradient {
            GradientStop { position: 0; color: frame.focused ? "#ed4a5569" : "#ef424d60" }
            GradientStop { position: 0.1 * body.header; color: frame.focused ? "#ea404b5f" : "#ef3c4658" }
            GradientStop { position: 0.68 * body.header; color: "#f7363f52" }
            GradientStop { position: body.header; color: "#323b4d" }
            GradientStop { position: 1; color: "#343e51" }
        }
        radius: frame.corner
        border.width: frame.flat ? 0 : 1
        border.color: frame.focused ? "#48d5e1fa" : "#2ab6c1d9"

        Item {
            id: titleBar
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: frame.barHeight

            // A narrow reflection tracks the pointer without taking over
            // the title bar's drag, double-click or window-menu gestures.
            HoverHandler { id: pointer }
            Rectangle {
                anchors.top: parent.top
                anchors.topMargin: 1
                width: Math.min(260, Math.max(0, parent.width - 44))
                height: 2
                x: Math.max(22, Math.min(parent.width - width - 22,
                    (pointer.hovered ? pointer.point.position.x : parent.width * 0.31) - width / 2))
                opacity: pointer.hovered ? 0.66 : 0.26
                Behavior on x { NumberAnimation { duration: 130; easing.type: Easing.OutQuad } }
                Behavior on opacity { NumberAnimation { duration: 180 } }
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: "#00ffffff" }
                    GradientStop { position: 0.47; color: "#c5e1f3ff" }
                    GradientStop { position: 1; color: "#00ffffff" }
                }
            }

            Row {
                id: controls
                anchors.verticalCenter: parent.verticalCenter
                x: frame.flat ? 13 : 17
                readonly property bool reveal: close.hovered || minimize.hovered || maximize.hovered
                Light {
                    id: close
                    buttonType: DecorationOptions.DecorationButtonClose
                    hue: "#ff716e"
                    showGlyph: controls.reveal
                }
                Light {
                    id: minimize
                    buttonType: DecorationOptions.DecorationButtonMinimize
                    hue: "#ffc65e"
                    showGlyph: controls.reveal
                }
                Light {
                    id: maximize
                    buttonType: DecorationOptions.DecorationButtonMaximizeRestore
                    hue: "#52dba3"
                    showGlyph: controls.reveal
                }
            }

            Text {
                anchors.centerIn: parent
                width: Math.max(0, parent.width - 224)
                text: decoration.client.caption
                textFormat: Text.PlainText
                elide: Text.ElideMiddle
                color: frame.focused ? "#f8faff" : "#c2ccde"
                font.pixelSize: 15
                font.weight: Font.DemiBold
                horizontalAlignment: Text.AlignHCenter
                renderType: Text.NativeRendering
            }

            DecorationButton {
                id: menu
                buttonType: DecorationOptions.DecorationButtonMenu
                anchors.right: parent.right
                anchors.rightMargin: 19
                anchors.verticalCenter: parent.verticalCenter
                width: 34
                height: 26
                visible: parent.width >= 150
                Rectangle {
                    anchors.fill: parent
                    radius: 13
                    color: menu.hovered ? "#40e2e8ff" : "#12edf5ff"
                    border.color: menu.hovered ? "#83e7f2ff" : "#2ce7f2ff"
                }
                Row {
                    anchors.centerIn: parent
                    spacing: 3
                    Repeater {
                        model: 3
                        Rectangle { width: 3; height: 3; radius: 1.5; color: "#e5ecff" }
                    }
                }
            }
        }
    }
}
