"""Native, single-instance Harness chat and routine control center."""

import os
import subprocess
import sys
from pathlib import Path

os.environ["QT_QUICK_CONTROLS_STYLE"] = "Basic"
os.environ["QT_QUICK_BACKEND"] = "software"

from PyQt6.QtCore import QObject, QTimer, QUrl, pyqtProperty, pyqtSignal, pyqtSlot
from PyQt6.QtDBus import QDBusConnection, QDBusMessage
from PyQt6.QtGui import QGuiApplication, QIcon
from PyQt6.QtQml import QQmlApplicationEngine

import routine
from chat import Chat
from summary import Summary
from welcome import current_scene, refresh_glass

ROOT = Path(__file__).resolve().parent
SERVICE = "org.fancylinux.Harness"


class Control(QObject):
    changed = pyqtSignal()
    presentRequested = pyqtSignal(bool)

    def __init__(self):
        super().__init__()
        self.worker = None
        self.error = ""
        self._view = {}
        self.refresh()
        # A scheduled run may start or finish while the window is open.
        self.timer = QTimer(self)
        self.timer.timeout.connect(self.refresh)
        self.timer.start(1000)

    @pyqtProperty("QVariantMap", notify=changed)
    def view(self):
        return self._view

    def refresh(self):
        if self.worker and self.worker.poll() is not None:
            if self.worker.returncode:
                self.error = ("A run is already in progress." if self.worker.returncode == 3
                              else "Could not finish the run. Check History for details.")
            self.worker = None
        try:
            state = routine.snapshot()
        except (OSError, ValueError):
            state = dict(source="", time="08:30", history=[], enabled=False, busy=False)
            self.error = "Unable to read the saved routine."
        state["busy"] = state["busy"] or self.worker is not None
        state["error"] = self.error
        if state != self._view:
            self._view = state
            self.changed.emit()

    @pyqtSlot(str, str, bool)
    def configure(self, source, time, enabled):
        self.error = ""
        try:
            routine.configure(Path(source), time, enabled)
        except BlockingIOError:
            self.error = "Wait for the current run to finish."
        except ValueError as exc:
            self.error = str(exc)
        except OSError:
            self.error = "Check that the note is readable and the settings folder is writable."
        self.refresh()

    @pyqtSlot()
    def runNow(self):
        if self._view["busy"]:
            return
        self.error = ""
        try:
            self.worker = subprocess.Popen(
                [sys.executable, str(ROOT / "routine.py"), "--now"],
                start_new_session=True, stdin=subprocess.DEVNULL,
                stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        except OSError:
            self.error = "Could not start the local task."
        self.refresh()

    @pyqtSlot(int)
    def openResult(self, index):
        if not 0 <= index < len(self._view["history"]):
            return
        path = Path(self._view["history"][index]["output"])
        self.error = ""
        try:
            directory = Path.home() / "Documents/Harness/Summaries"
            if (path.parent != directory or path.suffix != ".md" or
                    path.is_symlink() or not path.is_file()):
                raise OSError
            subprocess.Popen(["/usr/bin/kate", str(path)], start_new_session=True)
        except OSError:
            self.error = "Could not open the saved summary in Kate."
        self.refresh()


class Activation(QObject):
    @pyqtSlot(bool)
    def present(self, open_chat):
        self.parent().presentRequested.emit(open_chat)


def main():
    app = QGuiApplication(sys.argv)
    app.setApplicationName("Harness")
    app.setDesktopFileName(SERVICE)
    app.setWindowIcon(QIcon(str(ROOT / "icons/harness.svg")))
    bus = QDBusConnection.sessionBus()
    if bus.isConnected() and not bus.registerService(SERVICE):
        request = QDBusMessage.createMethodCall(SERVICE, "/Harness", "", "present")
        request.setArguments(["--chat" in sys.argv])
        if bus.call(request, timeout=1500).type() == QDBusMessage.MessageType.ReplyMessage:
            return 0
    panel = Control()
    activation = Activation(panel)
    bus.registerObject("/Harness", activation, QDBusConnection.RegisterOption.ExportAllSlots)
    notes = Summary(ROOT / "assistant", Path.home() / "Documents")
    chat = Chat(ROOT)
    app.aboutToQuit.connect(chat.shutdown)
    engine = QQmlApplicationEngine()
    engine.rootContext().setContextProperty("chat", chat)
    engine.rootContext().setContextProperty("noteTask", notes)
    engine.rootContext().setContextProperty("control", panel)
    engine.load(QUrl.fromLocalFile(str(ROOT / "Harness.qml")))
    if not engine.rootObjects():
        return 1
    QTimer.singleShot(0, lambda: refresh_glass(current_scene()))
    return app.exec()


if __name__ == "__main__":
    sys.exit(main())
