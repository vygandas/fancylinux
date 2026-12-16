"""Render the native updater and verify its handoffs without opening external apps."""

import os
import shutil
import sys
import tempfile
from pathlib import Path

os.environ["QT_QPA_PLATFORM"] = "offscreen"

from PyQt6.QtCore import QObject, QPointF, QUrl, Qt, pyqtProperty, pyqtSignal, pyqtSlot
from PyQt6.QtGui import QGuiApplication
from PyQt6.QtQml import QQmlApplicationEngine
from PyQt6.QtQuick import QQuickItem
from PyQt6.QtTest import QTest

project = Path(__file__).resolve().parents[1]


class Fixture(QObject):
    changed = pyqtSignal()
    state = dict(version="0.1.0", title="4 packages with newer versions", detail="FancyLinux  ·  desktop, harness",
                 network="Network connected", gpu="NVIDIA GeForce RTX 4080", driver="Driver 575.0  ·  16.0 GiB VRAM",
                 live=False, kernel="7.0.0-10-generic", checked="15:40", discover=True, drivers=True,
                 canTest=True, testing=False, busy=False, error="", reboot=False)
    calls = []

    @pyqtProperty("QVariantMap", notify=changed)
    def view(self):
        return self.state

    @pyqtSlot(str)
    def review(self, tool):
        self.calls.append(tool)

    @pyqtSlot()
    def refresh(self):
        self.calls.append("refresh")

    @pyqtSlot()
    def testGpu(self):
        self.calls.append("gpu")
        self.state.update(testResult="GPU offload verified.", verified=True)
        self.changed.emit()


def smoke(tmp):
    shutil.copyfile(project / "live/Updates.qml", tmp / "Updates.qml")
    (tmp / "icons").symlink_to(project / "artwork/icons")
    app = QGuiApplication([])
    updates = Fixture()
    engine = QQmlApplicationEngine()
    engine.rootContext().setContextProperty("updates", updates)
    engine.load(QUrl.fromLocalFile(str(tmp / "Updates.qml")))
    window, = engine.rootObjects()
    QTest.qWait(120)
    for name in ("rescan", "discover", "drivers", "testGpu"):
        action = window.findChild(QQuickItem, name)
        assert action and action.property("visible"), name
        point = action.mapToScene(QPointF(action.width() / 2, action.height() / 2))
        QTest.mouseClick(window, Qt.MouseButton.LeftButton, Qt.KeyboardModifier.NoModifier, point.toPoint())
        QTest.qWait(60)
    assert updates.calls == ["refresh", "discover", "drivers", "gpu"], updates.calls
    if len(sys.argv) > 1:
        assert window.grabWindow().save(sys.argv[1])
    updates.state.update(live=True, network="Offline")
    updates.changed.emit()
    QTest.qWait(40)
    assert not window.findChild(QObject, "discover").property("visible")
    assert not window.findChild(QObject, "drivers").property("visible")
    window.close()
    app.processEvents()
    del window, engine
    print("Verified local scan, Discover, Driver Manager, GPU test and live session controls.")


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as work:
        smoke(Path(work))
