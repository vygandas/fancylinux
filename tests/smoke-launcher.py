"""Exercise the actual QML launcher and CPU model without a display or network."""

import os
import shutil
import sys
import tempfile
import time
from pathlib import Path

os.environ["QT_QPA_PLATFORM"] = "offscreen"
project = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(project / "live"))

from welcome import Launcher, Summary, QGuiApplication, QQmlApplicationEngine, QUrl
from PyQt6.QtCore import Qt, QPoint
from PyQt6.QtTest import QTest


def smoke(tmp):
    os.environ["HOME"] = str(tmp)
    os.environ["XDG_CACHE_HOME"] = str(tmp / "cache")
    (tmp / "cache/fancylinux/glass").mkdir(parents=True)
    app = QGuiApplication([])
    docs = tmp / "Documents"
    docs.mkdir()
    demo = docs / "Studio handoff.md"
    shutil.copyfile(project / "live" / demo.name, demo)
    original = demo.read_bytes()
    summary = Summary(project / ".local/assistant", docs)
    assert summary.available, "Run bash scripts/prepare-assistant.sh first"
    engine = QQmlApplicationEngine()
    actions = Launcher(True)
    assert [it["key"] for it in actions.search("")] == ["chat", "downloads", "wallpaper", "disk"]
    assert actions.search("summary")[0]["key"] == "summary"
    engine.rootContext().setContextProperty("launcher", actions)
    engine.rootContext().setContextProperty("noteTask", summary)
    # Mirror the ISO's asset layout without modifying the source tree.
    for qml in (project / "live").glob("*.qml"):
        shutil.copyfile(qml, tmp / qml.name)
    for folder in ("icons", "wallpapers", "places"):
        (tmp / folder).symlink_to(project / "artwork" / folder)
    engine.load(QUrl.fromLocalFile(str(tmp / "fancy-welcome.qml")))
    window, = engine.rootObjects()

    def key(k):
        QTest.keyClick(window, k)
        QTest.qWait(80)

    QTest.qWait(300)
    for ch in "summarize":
        QTest.keyClick(window, ch)
    key(Qt.Key.Key_Return)
    assert window.property("page") == "summary" and summary.body == original.decode()
    QTest.mouseClick(window, Qt.MouseButton.LeftButton, Qt.KeyboardModifier.NoModifier, QPoint(505, 145))
    QTest.qWait(250)
    picker, = [w for w in app.topLevelWindows() if w.title() == "Choose a note"]
    assert picker.isVisible()
    QTest.keyClick(picker, Qt.Key.Key_F, Qt.KeyboardModifier.ControlModifier)
    for letter in "doc":
        QTest.keyClick(picker, letter)
    QTest.keyClick(picker, Qt.Key.Key_Return)
    QTest.qWait(150)
    assert picker.property("folder")["path"] == str(docs), picker.property("folder")["path"]
    QTest.keyClick(picker, Qt.Key.Key_Return)
    QTest.qWait(100)
    assert not picker.isVisible() and summary.source == demo
    window.requestActivate()
    QTest.qWait(80)
    key(Qt.Key.Key_Return)
    assert summary.view["busy"]
    key(Qt.Key.Key_Escape)
    assert window.property("page") == "search" and not summary.view["busy"]
    assert not (docs / "Harness").exists()
    for ch in "summarize":
        QTest.keyClick(window, ch)
    key(Qt.Key.Key_Return)
    start = time.monotonic()
    key(Qt.Key.Key_Return)
    while summary.view["busy"] and time.monotonic() - start < 120:
        QTest.qWait(80)
    assert summary.result, summary.error or "Timed out"
    assert summary.body in summary.result.read_text()
    assert "Mira" in summary.body and "Leo" in summary.body, summary.body
    assert demo.read_bytes() == original
    key(Qt.Key.Key_Escape)
    assert window.property("page") == "search"
    assert actions.search("Dolphin") or not Path("/usr/bin/dolphin").exists()
    assert Launcher(False).search("")[0]["key"] == "downloads"
    print(summary.body)
    print("Verified cancellation, retry, saved output, unchanged source and return to app search.")
    window.close()
    app.processEvents()
    del picker, window, engine


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as work:
        smoke(Path(work))
