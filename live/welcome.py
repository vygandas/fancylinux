"""Local actions and application search for the FancyLinux launcher."""

import configparser
import os
import shutil
import subprocess
import sys
from pathlib import Path

os.environ["QT_QUICK_CONTROLS_STYLE"] = "Basic"
os.environ["QT_QUICK_BACKEND"] = "software"

from PyQt6.QtCore import QObject, QStandardPaths, QTimer, QUrl, pyqtSignal, pyqtSlot
from PyQt6.QtDBus import QDBusConnection, QDBusMessage
from PyQt6.QtGui import QGuiApplication, QIcon, QWindow
from PyQt6.QtQml import QQmlApplicationEngine
from glass import backdrop, request_window_blur
from summary import Summary

ROOT = Path(__file__).resolve().parent
SCENES = ("Sunset", "Alpine", "Midnight")
SERVICE = "org.fancylinux.Launcher"


def current_scene():
    config = Path(os.environ.get("XDG_CONFIG_HOME", Path.home() / ".config"))
    try:
        contents = (config / "plasma-org.kde.plasma.desktop-appletsrc").read_text()
        for line in contents.splitlines():
            if line.startswith("Image="):
                image = line.removeprefix("Image=").removeprefix("file://")
                for name in SCENES:
                    scene = ROOT / "wallpapers" / (name + ".jpg")
                    if image == str(scene):
                        return scene
                return None
    except OSError:
        pass
    return ROOT / "wallpapers" / "Sunset.jpg"


def refresh_glass(path):
    try:
        backdrop(path, QGuiApplication.primaryScreen().size())
    except (ImportError, OSError, ValueError) as error:
        print(f"Wallpaper blur unavailable: {error}", file=sys.stderr)


class Launcher(QObject):
    presentRequested = pyqtSignal(bool)

    def __init__(self, has_model):
        super().__init__()
        self.items = [
            ("Open my Downloads", "files", "downloads", "folder files"),
            ("Change my wallpaper", "photos", "wallpaper", "background desktop " + " ".join(SCENES)),
            ("Check my disk space", "terminal", "disk", "storage usage free capacity"),
        ]
        if has_model:
            self.items.insert(0, ("Chat with Fancy", "harness", "chat",
                                  "offline assistant ask harness agents models"))
        self.shortcuts = self.items.copy()
        if has_model:
            self.items.append(("Summarize a note", "notes", "summary",
                               "summarize this note summary summarise offline markdown"))
        self.commands = {}
        self.index_apps()

    def index_apps(self):
        # Restrict launches to the system's app menu. Never interpret a search
        # term as a command or parse the Exec field ourselves.
        icons = {"dolphin": "files", "konsole": "terminal", "kitty": "terminal", "kate": "notes",
                 "firefox": "browser", "systemsettings": "settings"}
        aliases = {"dolphin": "files", "konsole": "terminal", "kitty": "terminal", "kate": "editor notes",
                   "firefox": "browser", "systemsettings": "settings"}
        for directory in ("/usr/share/applications", "/var/lib/snapd/desktop/applications"):
            for path in sorted(Path(directory).glob("*.desktop")):
                if "fancylinux" in path.stem.lower():
                    continue
                parser = configparser.ConfigParser(interpolation=None, strict=False)
                try:
                    parser.read(path, encoding="utf-8")
                    entry = parser["Desktop Entry"]
                    if (entry.get("Type") != "Application" or not entry.get("Exec")
                            or entry.getboolean("Hidden", False) or entry.getboolean("NoDisplay", False)):
                        continue
                    name = entry["Name"]
                except (configparser.Error, KeyError, ValueError):
                    continue
                app = path.stem.split(".")[-1].split("_")[-1].lower()
                key = str(path)
                self.commands[key] = ["gio", "launch", key]
                keywords = " ".join((app, entry.get("GenericName", ""), aliases.get(app, "")))
                self.items.append((name, icons.get(app, "settings"), key, keywords))

    @pyqtSlot(str, result="QVariantList")
    def search(self, query):
        query = query.strip().casefold()
        if query:
            matches = [it for it in self.items if query in (it[0] + " " + it[3]).casefold()]
            matches.sort(key=lambda it: (not it[0].casefold().startswith(query), len(it[0])))
        else:
            matches = self.shortcuts
        return [dict(label=name, icon=icon, key=key) for name, icon, key, _ in matches]

    @pyqtSlot(str, result=str)
    def launch(self, key):
        if key == "chat":
            command = [sys.executable, str(ROOT / "control.py"), "--chat"]
        elif key == "downloads":
            folder = QStandardPaths.writableLocation(QStandardPaths.StandardLocation.DownloadLocation)
            if not folder or not Path(folder).is_dir():
                return "Downloads folder not found"
            command = ["dolphin", folder]
        elif key in self.commands:
            command = self.commands[key]
        else:
            return "App not found"
        try:
            subprocess.Popen(command, start_new_session=True)
        except OSError:
            return "Could not open this app"
        return ""

    @pyqtSlot(result=str)
    def sceneName(self):
        scene = current_scene()
        return scene.stem if scene else ""

    @pyqtSlot(str, result=str)
    def wallpaper(self, name):
        if name not in SCENES:
            return "Unknown wallpaper"
        path = ROOT / "wallpapers" / (name + ".jpg")
        try:
            subprocess.run(["plasma-apply-wallpaperimage", str(path)], timeout=4, check=True)
        except (OSError, subprocess.SubprocessError):
            return "Could not set wallpaper"
        refresh_glass(path)
        return ""

    @pyqtSlot(result="QVariantMap")
    def usage(self):
        total, used, free = shutil.disk_usage(Path.home())
        return dict(total=f"{total / 2**30:.1f} GiB", free=f"{free / 2**30:.1f} GiB",
                    fraction=used / max(1, total))


class Activation(QObject):
    """Share one window between the dock, panel and keyboard shortcut."""

    @pyqtSlot(bool)
    def present(self, picker):
        self.parent().presentRequested.emit(picker)


def main():
    app = QGuiApplication(sys.argv)
    app.setApplicationName("FancyLinux")
    app.setDesktopFileName(SERVICE)
    app.setWindowIcon(QIcon(str(ROOT / "icons" / "ask.svg")))
    picker = "--wallpaper" in sys.argv
    bus = QDBusConnection.sessionBus()
    if bus.isConnected() and not bus.registerService(SERVICE):
        request = QDBusMessage.createMethodCall(SERVICE, "/Launcher", "", "present")
        request.setArguments([picker])
        if bus.call(request, timeout=1500).type() == QDBusMessage.MessageType.ReplyMessage:
            return 0
    documents = QStandardPaths.writableLocation(QStandardPaths.StandardLocation.DocumentsLocation)
    summary = Summary(ROOT / "assistant", Path(documents))
    app.aboutToQuit.connect(summary.stop)
    actions = Launcher(summary.available)
    activation = Activation(actions)
    bus.registerObject("/Launcher", activation, QDBusConnection.RegisterOption.ExportAllSlots)
    engine = QQmlApplicationEngine()
    engine.rootContext().setContextProperty("launcher", actions)
    engine.rootContext().setContextProperty("noteTask", summary)
    engine.load(QUrl.fromLocalFile(str(ROOT / "fancy-welcome.qml")))
    if not engine.rootObjects():
        return 1
    window = engine.rootObjects()[0]
    if picker:
        window.setProperty("page", "wallpaper")
    if isinstance(window, QWindow):
        request_window_blur(window)
    QTimer.singleShot(0, lambda: refresh_glass(current_scene()))
    app.primaryScreen().geometryChanged.connect(lambda _: refresh_glass(current_scene()))
    return app.exec()


if __name__ == "__main__":
    sys.exit(main())
