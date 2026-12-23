"""Verify the shared desktop package and, on Plasma, its real popup layout."""

import importlib.util
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[1]
APPLET = "org.fancylinux.notifications"
PLUGIN = Path("/usr/lib/x86_64-linux-gnu/qt6/plugins/plasma/applets/org.kde.plasma.notifications.so")


class NotificationTest(unittest.TestCase):
    def test_default_tray_package(self):
        with tempfile.TemporaryDirectory() as work:
            subprocess.run(["bash", ROOT / "scripts/stage-desktop.sh"], cwd=work, check=True)
            applet = Path(work) / "layer/usr/share/plasma/plasmoids" / APPLET
            metadata = json.loads((applet / "metadata.json").read_text())
            self.assertEqual(metadata["KPlugin"]["Id"], APPLET)
            self.assertIs(metadata["KPlugin"]["EnabledByDefault"], True)
            self.assertEqual(metadata["X-Plasma-NotificationArea"], "true")
            for name in ("main.qml", "Banners.qml", "banner.svg"):
                asset = applet / "contents/ui" / name
                self.assertEqual(asset.stat().st_mode & 0o777, 0o644)
                self.assertEqual(asset.read_bytes(), (ROOT / "live/notifications/contents/ui" / name).read_bytes())

    @unittest.skipUnless(PLUGIN.is_file() and importlib.util.find_spec("PyQt6"), "requires KDE Plasma and PyQt6")
    def test_native_popup(self):
        # Never talk to the user's notification service or change the running shell.
        with tempfile.TemporaryDirectory() as home:
            result = subprocess.run(
                [sys.executable, "-B", "-c", "from test_notifications import check_popup; check_popup()"],
                cwd=Path(__file__).parent, timeout=15, capture_output=True, text=True,
                env={"HOME": home, "XDG_RUNTIME_DIR": home, "QT_QPA_PLATFORM": "offscreen",
                     "QT_QUICK_BACKEND": "software", "QT_SCALE_FACTOR": "1.7",
                     "DBUS_SESSION_BUS_ADDRESS": "unix:path=/nonexistent",
                     "DBUS_SYSTEM_BUS_ADDRESS": "unix:path=/nonexistent"})
            self.assertEqual(result.returncode, 0, result.stderr)


def check_popup():
    from PyQt6.QtCore import QPluginLoader, QUrl
    from PyQt6.QtQml import QQmlComponent, QQmlEngine
    from PyQt6.QtTest import QTest
    from PyQt6.QtWidgets import QApplication

    app = QApplication([])
    plugin = QPluginLoader(str(PLUGIN))
    assert plugin.load(), plugin.errorString()
    engine = QQmlEngine()
    component = QQmlComponent(engine)
    component.setData(b"""
        import QtQuick
        import plasma.applet.org.kde.plasma.notifications as N
        N.NotificationPopup {
            id: popup
            popupWidth: 300
            modelInterface {
                applicationName: "Files"
                applicationIconSource: "folder"
                icon: "folder-download"
                summary: "Download complete"
                body: "The files are ready in Downloads."
            }
            Banners { id: banners }
            Component.onCompleted: banners.style(popup)
            readonly property var swipe: mainItem.children.find(c => c instanceof N.DraggableDelegate)
            readonly property var grid: swipe.contentItem
            readonly property bool singleIcon: swipe.leftPadding > 0 && !grid.icon.visible
            readonly property bool readable: leftPadding >= 12 && rightPadding >= 12
                && grid.body.font.pixelSize >= 15 && grid.modelInterface.maximumLineCount >= 10
        }
    """, QUrl.fromLocalFile(str(ROOT / "live/notifications/contents/ui/Test.qml")))
    popup = component.create()
    assert popup, component.errorString()
    popup.show()
    QTest.qWait(100)
    assert popup.property("singleIcon"), "Duplicate icon or missing leading icon"
    assert popup.property("readable"), "Banner margins or message size regressed"
    popup.close()
    app.processEvents()


if __name__ == "__main__":
    unittest.main()
