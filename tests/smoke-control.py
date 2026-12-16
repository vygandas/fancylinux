"""Use the real Qt window and model with a temporary home. No timers installed."""

import os
import shutil
import sys
import tempfile
import time
from pathlib import Path

os.environ["QT_QPA_PLATFORM"] = "offscreen"
project = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(project / "live"))

import routine
from control import Control, QGuiApplication, QQmlApplicationEngine, QUrl, Summary
from chat import Chat
from PyQt6.QtCore import Qt, QPointF
from PyQt6.QtQuick import QQuickItem, QQuickWindow
from PyQt6.QtTest import QTest


def smoke(tmp):
    os.environ.update(HOME=str(tmp), XDG_CONFIG_HOME=str(tmp / ".config"),
                      XDG_CACHE_HOME=str(tmp / ".cache"))
    (tmp / ".cache/fancylinux/glass").mkdir(parents=True)
    docs = tmp / "Documents"
    docs.mkdir()
    demo = docs / "Studio handoff.md"
    shutil.copyfile(project / "live" / demo.name, demo)
    for qml in (project / "live").glob("*.qml"):
        shutil.copyfile(qml, tmp / qml.name)
    for folder in ("icons", "wallpapers", "places"):
        (tmp / folder).symlink_to(project / "artwork" / folder)
    routine.PAYLOAD = project / ".local/assistant"
    (tmp / "assistant").symlink_to(routine.PAYLOAD)
    for script in (project / "live").glob("*.py"):
        shutil.copyfile(script, tmp / script.name)
    if "HARNESS_SDK" in os.environ:
        (tmp / "sdk").symlink_to(Path(os.environ["HARNESS_SDK"]).resolve())
    app = QGuiApplication([])
    notes = Summary(routine.PAYLOAD, docs)
    panel = Control()
    chat = Chat(tmp, os.environ.get("HARNESS_PYTHON", sys.executable))
    engine = QQmlApplicationEngine()
    engine.rootContext().setContextProperty("chat", chat)
    engine.rootContext().setContextProperty("noteTask", notes)
    engine.rootContext().setContextProperty("control", panel)
    engine.load(QUrl.fromLocalFile(str(tmp / "Harness.qml")))
    window, = engine.rootObjects()
    assert isinstance(window, QQuickWindow)
    QTest.qWait(250)

    def item_named(name):
        def find(parent):
            if parent.objectName() == name:
                return parent
            for child in parent.childItems():
                item = find(child)
                if item:
                    return item
        item = find(window.contentItem())
        assert isinstance(item, QQuickItem) and item.isVisible() and item.isEnabled(), name
        return item

    def click(name):
        item = item_named(name)
        point = item.mapToScene(QPointF(item.width() / 2, item.height() / 2))
        QTest.mouseClick(window, Qt.MouseButton.LeftButton, Qt.KeyboardModifier.NoModifier, point.toPoint())
        QTest.qWait(100)

    def wait_for_reply(expected_problem=""):
        start = time.monotonic()
        while chat.view["busy"] and time.monotonic() - start < 120:
            QTest.qWait(40)
        assert not chat.view["busy"] and not chat.view["error"], chat.view
        result = chat.view["messages"][-1]
        assert result["problem"] == expected_problem, result
        if not expected_problem:
            assert result["reply"].strip(), result
        return result

    def ask_by_return(request):
        before = len(chat.view["messages"])
        click("messageInput")
        item_named("messageInput").setProperty("text", request)
        QTest.keyClick(window, Qt.Key.Key_Return)
        assert len(chat.view["messages"]) == before + 1, chat.view
        result = wait_for_reply()
        assert result["request"] == request and result["trace"] == "Fancy", result
        return result["reply"]

    assert window.property("page") == "chat"
    item_named("messageInput").setProperty("text", "Find a Reddit complaint about example.org")
    click("sendMessage")
    assert chat.view["query"] == '"example.org" issues' and not chat.view["busy"]
    item_named("searchOnce")
    item_named("messageInput").setProperty("text", "Cancel")
    assert not chat.view["query"] and not chat.approve()
    assert not chat.view["busy"] and not chat.view["messages"]
    click("agentsTab")
    click("newAgent")
    item_named("agentName").setProperty("text", "Producer")
    item_named("agentDescription").setProperty("text", "Make production plans.")
    item_named("agentPrompt").setProperty("text", "Give a three-step plan.")
    click("tool_note")
    click("child_notes")
    click("child_editor")
    click("saveAgent")
    saved = Chat(tmp).view["profiles"]
    assert saved[-1]["id"] == "producer" and saved[-1]["children"] == ["notes", "editor"], saved
    assert saved[-1]["tools"] == ["note"] and "producer" in saved[0]["children"]
    click("edit_notes")
    click("saveAgent")
    click("talkTo_notes")
    assert chat.view["target"] == "notes" and window.property("page") == "chat"
    click("backToFancy")
    if "HARNESS_SDK" in os.environ:
        chat.attach(str(demo))
        item_named("messageInput").setProperty("text", "@producer @notes Who owns the captions and when are they due?")
        click("sendMessage")
        result = wait_for_reply()
        assert "Leo" in result["reply"] and "Fancy → Producer → Notes" in result["trace"], result
        print("Verified local agent reply:", result["trace"], result["reply"])
        click("newChat")
        assert chat.view["messages"] == []
        ask_by_return("Hello, my name is Jasper. Say hello to me by name.")
        reply = ask_by_return("What is my name? Reply with just my name.")
        assert "jasper" in reply.casefold(), reply
        print("Verified ordinary chat and follow-up via Return:", reply)
        click("newChat")
        click("quickDisk")
        result = wait_for_reply()
        assert "GiB" in result["reply"], result
        assert chat.send("Hello")
        chat.stop()
        wait_for_reply(expected_problem="Stopped")
    click("modelsTab")
    assert chat.view["models"]["active"] == "bundled"
    click("routineTab")
    assert not panel.view["enabled"]
    click("scheduleTime")
    QTest.keyClick(window, Qt.Key.Key_A, Qt.KeyboardModifier.ControlModifier)
    for char in "25:91":
        QTest.keyClick(window, char)
    QTest.keyClick(window, Qt.Key.Key_Return)
    assert item_named("scheduleTime").property("text") == panel.view["time"] == "08:30"
    QTest.keyClick(window, Qt.Key.Key_A, Qt.KeyboardModifier.ControlModifier)
    for char in "00:00":
        QTest.keyClick(window, char)
    QTest.keyClick(window, Qt.Key.Key_Return)
    click("dailyToggle")
    assert panel.view["time"] == "00:00" and panel.view["enabled"], panel.view
    assert routine.main(["--due"]) == 0
    assert routine.main(["--due"]) == 0
    panel.refresh()
    entry, = panel.view["history"]
    assert Path(entry["output"]).is_file() and not entry["error"], entry
    click("historyTab")
    assert window.property("showingHistory")
    click("routineTab")
    click("dailyToggle")
    assert not Control().view["enabled"]
    demo.unlink()
    assert routine.main(["--now"]) == 1
    panel.refresh()
    assert "Last run failed" in item_named("routineStatus").property("text")
    print("Verified time editing, daily enable, a single offline result, history, pause and failure reporting.")
    window.close()
    chat.shutdown()
    app.processEvents()
    del window, engine


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as work:
        smoke(Path(work))
