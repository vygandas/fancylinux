import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import org.kde.kirigami as Kirigami
import org.kde.ksvg as KSvg
import org.kde.plasma.extras as PlasmaExtras
import plasma.applet.org.kde.plasma.notifications as Notifications

Item {
    id: root
    readonly property real textSize: Math.max(11.25, Kirigami.Theme.defaultFont.pointSize + 1.25)

    Component {
        id: tint
        Rectangle {
            anchors.fill: parent
            radius: 17
            gradient: Gradient {
                GradientStop { position: 0; color: "#2b9cbcff" }
                GradientStop { position: 1; color: "#116888df" }
            }
        }
    }

    Connections {
        target: Notifications.Globals.popupInstantiator
        function onObjectAdded(index, popup) {
            root.style(popup)
        }
    }

    // Only decorate the Plasma 6.6 popup layout. Keep the original delegate,
    // including its accessible text, links, timers, reply field and actions.
    function style(popup) {
        if (!(popup instanceof Notifications.NotificationPopup))
            return
        const swipe = popup.mainItem?.children.find(c => c instanceof Notifications.DraggableDelegate)
        const grid = swipe?.contentItem
        if (!(grid instanceof Notifications.DelegatePopup) || !grid.modelInterface)
            return
        const heading = grid.children.find(c => c instanceof PlasmaExtras.PlasmoidHeading)
        const header = heading?.contentItem
        const title = grid.children.find(c => c instanceof Notifications.Summary)
        const appName = header?.children.find(c => c instanceof Kirigami.Heading)
        const appIcon = header?.children.find(c => c instanceof Kirigami.Icon)
        const buttons = header?.children.find(c => c instanceof Notifications.HeadingButtons)
        const frame = popup.contentItem.children.map(item => item.children.find(
            c => c instanceof KSvg.FrameSvgItem && c.imagePath === "dialogs/background"
        )).find(Boolean)
        if (!frame || !heading?.background || !title || !grid.body || !grid.icon
                || !appName || !appIcon || !buttons)
            return

        frame.imagePath = decodeURIComponent(Qt.resolvedUrl("banner.svg").toString().slice("file://".length))
        tint.createObject(frame)
        const preferred = 21 * Kirigami.Units.gridUnit
        popup.popupWidth = Qt.binding(() => popup.availableWidth > 0
            ? Math.min(preferred, popup.availableWidth) : preferred)

        styleHeader(heading, appName, buttons)
        placeIcon(swipe, grid, appIcon)
        title.font.pointSize = textSize + 0.75
        title.font.weight = Font.Bold
        title.Layout.topMargin = 0
        grid.body.font.pointSize = textSize
        grid.body.topPadding = 2
        // Plasma caps the scroll area in grid units. Allow room for the larger text.
        grid.modelInterface.maximumLineCount = 12
        styleIndicators(grid)
    }

    function styleHeader(heading, appName, buttons) {
        heading.background.visible = false
        heading.topPadding = 7
        heading.leftPadding = 0
        heading.rightPadding = 0
        appName.font.weight = Font.Medium
        appName.opacity = 0.9
        buttons.spacing = 2
        for (const button of buttons.children) {
            if (button instanceof T.ToolButton) {
                button.icon.width = button.icon.height = 16
                button.padding = 5
                button.opacity = Qt.binding(() => button.hovered || button.visualFocus ? 1 : 0.78)
            }
        }
    }

    // Apps often send their logo again as a bitmap. Give ordinary alerts one
    // leading image, preferring the sender's avatar or supplied icon. Keep
    // Plasma's separate preview and drag target for files and jobs.
    function placeIcon(swipe, grid, appIcon) {
        const model = grid.modelInterface
        const hasPreview = () => model.jobDetails || model.urls.length > 0
        appIcon.source = Qt.binding(() => (!hasPreview() && model.icon) || model.applicationIconSource)
        grid.icon.source = Qt.binding(() => hasPreview() && model.icon !== model.applicationIconSource
            ? model.icon : null)
        appIcon.parent = swipe
        appIcon.roundToIconSize = false
        appIcon.width = appIcon.height = 44
        appIcon.anchors.left = swipe.left
        appIcon.anchors.top = swipe.top
        appIcon.anchors.topMargin = Qt.binding(() =>
            Math.min(36, Math.round((swipe.Window.height - appIcon.height) / 2)))
        swipe.leftPadding = Qt.binding(() => appIcon.valid && !swipe.mirrored ? 56 : 0)
        swipe.rightPadding = Qt.binding(() => appIcon.valid && swipe.mirrored ? 56 : 0)
    }

    // Leave the timeout and urgency logic with KDE. Place the countdown
    // below the message and keep the critical marker out of the icon.
    function styleIndicators(grid) {
        const line = grid.children.find(c => c.Layout.row === 1)?.children
            .find(item => item.hasOwnProperty("completionFraction"))
        if (line) {
            const timer = line.parent
            timer.Layout.row = 5
            timer.Layout.leftMargin = timer.Layout.rightMargin = 0
            timer.Layout.topMargin = Qt.binding(() => grid.footer || !grid.hasBodyText ? 6 : 0)
            timer.opacity = 0.5
            line.color = "#92b8ff"
            line.radius = 1
        }
        const critical = grid.children.find(c => c instanceof Rectangle && c.Layout.rowSpan === 3)
        if (critical) {
            critical.Layout.preferredHeight = 0
            critical.Layout.leftMargin = critical.Layout.rightMargin = -6
            critical.radius = 2
        }
    }
}
