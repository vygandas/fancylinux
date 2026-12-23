import QtQuick
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid

PlasmoidItem {
    Plasmoid.status: PlasmaCore.Types.HiddenStatus

    // The tray loads KDE's notification module at startup. Keep its private
    // import optional so an incompatible Plasma still shows normal popups.
    Loader {
        active: Plasmoid.containment?.corona?.isStartupCompleted ?? false
        source: "Banners.qml"
    }
}
