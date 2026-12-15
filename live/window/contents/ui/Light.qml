import QtQuick
import org.kde.kwin.decoration

// The rounded control sits inside a larger hit target.
DecorationButton {
    id: control
    required property color hue
    required property bool showGlyph
    width: 27
    height: 36

    Rectangle {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: 1
        width: 18
        height: 18
        radius: 9
        color: "#3b101526"
    }

    Rectangle {
        anchors.centerIn: parent
        id: lens
        width: 16
        height: 16
        radius: 8
        border.color: "#54ffffff"
        property color tint: !control.enabled ? "#596580" : control.pressed ? Qt.darker(control.hue, 1.25)
              : decoration.client.active || control.showGlyph ? control.hue : "#8894a8"
        Behavior on tint { ColorAnimation { duration: 100 } }
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.lighter(lens.tint, 1.16) }
            GradientStop { position: 0.45; color: lens.tint }
            GradientStop { position: 1; color: Qt.darker(lens.tint, 1.05) }
        }
        Item {
            anchors.centerIn: parent
            width: 8
            height: 8
            opacity: control.enabled && control.showGlyph ? 1 : 0
            rotation: control.buttonType === DecorationOptions.DecorationButtonClose ? 45 : 0
            Behavior on opacity { NumberAnimation { duration: 90 } }
            Rectangle {
                anchors.centerIn: parent
                width: 8
                height: 1.6
                radius: 0.8
                color: "#67222c"
            }
            Rectangle {
                visible: control.buttonType !== DecorationOptions.DecorationButtonMinimize
                anchors.centerIn: parent
                width: 1.6
                height: 8
                radius: 0.8
                color: "#263248"
            }
        }
    }
}
