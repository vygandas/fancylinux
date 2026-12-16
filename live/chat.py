"""Qt bridge for private, in-memory conversations and cancellable local workers."""

import json
import os
import signal
import sys
from pathlib import Path

from PyQt6.QtCore import (QObject, QProcess, QProcessEnvironment, QTimer,
                          pyqtProperty, pyqtSignal, pyqtSlot)

import local_models
import profiles
from research import permalink
from notes import read_note
from research_query import reddit_query
import desktop


class Chat(QObject):
    changed = pyqtSignal()
    streamChanged = pyqtSignal()
    showChat = pyqtSignal()

    def __init__(self, root, python=sys.executable):
        super().__init__()
        self.root = Path(root)
        self.python = python
        self.worker = None
        self.threads = {}
        self.active = "fancy"
        self.attachment = None
        self.error = self.partial = self.status = ""
        self.pending = self.pending_request = ""
        self.browsing = False
        self.controlling = False
        try:
            self.profiles = profiles.load_profiles()
        except (ValueError, OSError):
            self.profiles = []
            self.error = "Unable to load agents.json. Check your agent configuration."
        self.models = local_models.inventory(self.root / "assistant")
        self.timeout = QTimer(self)
        self.timeout.setSingleShot(True)
        self.timeout.timeout.connect(lambda: self._abort("Request timed out. Try a shorter prompt."))

    @pyqtProperty("QVariantMap", notify=changed)
    def view(self):
        agent = next((p for p in self.profiles if p["id"] == self.active), None)
        return dict(profiles=self.profiles, target=self.active, current=agent or {},
                    messages=self.threads.get(self.active, []), models=self.models,
                    busy=self.worker is not None, status=self.status, query=self.pending,
                    browsing=self.browsing, controlling=self.controlling,
                    attachment=self.attachment.name if self.attachment else "",
                    error=self.error)

    @pyqtProperty(str, notify=streamChanged)
    def stream(self):
        return self.partial

    @pyqtSlot()
    def dismiss(self):
        if self.pending:
            self.pending = self.pending_request = ""
            self.changed.emit()

    @pyqtSlot(int)
    def openPost(self, index):
        thread = self.threads.get(self.active, [])
        if self.worker or not 0 <= index < len(thread):
            return
        link = thread[index].get("post")
        if link and permalink(link) == link:
            ok, _ = QProcess.startDetached("/usr/bin/firefox", ["--private-window", link])
            if not ok:
                self.error = "Unable to open Firefox."
                self.changed.emit()

    @pyqtSlot(result=bool)
    def approve(self):
        if not self.pending or self.worker:
            return False
        request, approved = self.pending_request, self.pending
        self.dismiss()
        return self._send(request, approved)

    @pyqtSlot("QVariantList", result=str)
    def saveProfiles(self, items):
        if self.worker:
            return "Wait for the current task to finish."
        if not self.profiles:
            return "Check agents.json before saving."
        try:
            profiles.save_profiles(items)
        except ValueError as exc:
            return str(exc)
        except OSError:
            return "Could not save your agents."
        # A re-created agent must never inherit its predecessor's conversations.
        self.threads = {p["id"]: self.threads[p["id"]] for p in items
                        if p in self.profiles and p["id"] in self.threads}
        self.profiles = items
        self.dismiss()
        if not any(p["id"] == self.active for p in items):
            self.active = "fancy"
        self.attachment = None
        self.error = ""
        self.changed.emit()
        return ""

    @pyqtSlot(str)
    def talkTo(self, key):
        if self.worker or not any(p["id"] == key for p in self.profiles):
            return
        self.active = key
        self.dismiss()
        self.error = ""
        self.attachment = None
        self.changed.emit()
        self.showChat.emit()

    @pyqtSlot()
    def clear(self):
        if not self.worker:
            self.threads.pop(self.active, None)
            self.dismiss()
            self.attachment = None
            self.error = ""
            self.changed.emit()

    @pyqtSlot(str)
    def attach(self, path):
        if not self.worker:
            self.error = ""
            self.attachment = Path(path) if path else None
            self.dismiss()
            self.changed.emit()

    @pyqtSlot(str, result=bool)
    def send(self, message):
        self.dismiss()
        return self._send(message)

    def _send(self, message, approved=""):
        if self.worker or not message.strip() or not self.profiles:
            return False
        try:
            request = message.strip()
            if len(request.encode()) > 2000:
                raise ValueError("Keep this message under 2,000 UTF-8 bytes.")
            task = request
            profile = self.view["current"]
            allowed = set(profile["tools"])
            while task.startswith("@") and " " in task:
                child, task = task[1:].split(" ", 1)
                if child not in profile["children"]:
                    raise ValueError(f"{profile['name']} cannot delegate to @{child}. Check Agents.")
                profile = next(p for p in self.profiles if p["id"] == child)
                allowed.intersection_update(profile["tools"])
                task = task.lstrip()
            query = reddit_query(task)
            operation = desktop.command(task)
            if operation and (self.attachment or "desktop" not in allowed):
                raise ValueError("Remove attachments and enable Desktop for each agent on the path.")
            if approved and query != approved:
                raise ValueError("The search changed. Review it again.")
            if query:
                if self.attachment:
                    raise ValueError("Remove the note before starting a public search.")
                if "reddit" not in allowed:
                    raise ValueError("Enable Reddit search for each agent on this path first.")
                if not approved:
                    self.pending, self.pending_request, self.error = query, request, ""
                    self.changed.emit()
                    return False
            elif task.casefold().startswith("/reddit"):
                raise ValueError("Use /reddit followed by a short public topic.")
            if self.attachment and "note" not in self.view["current"]["tools"]:
                raise ValueError("This agent cannot read notes.")
            note = read_note(self.attachment) if self.attachment else ""
            if len(note.encode()) > 1600:
                raise ValueError("Attach a note of up to 1,600 UTF-8 bytes.")
        except (OSError, ValueError) as exc:
            self.error = str(exc) if isinstance(exc, ValueError) else "Cannot read the attached note."
            self.changed.emit()
            return False
        messages = self.threads.setdefault(self.active, [])
        history = [[m["request"], m["reply"]] for m in messages if m["reply"] and not m.get("screen")][-8:]
        messages.append(dict(request=request, reply="", source=self.view["attachment"],
                             screen=bool(operation), trace="", problem=""))
        del messages[:-30]
        self.attachment = None
        self._start(dict(action="chat", request=request, profiles=self.profiles, history=history,
                         target=self.active, note=note, approved=approved, desktop=bool(operation)))
        return True

    @pyqtSlot(str)
    def selectModel(self, key):
        if not self.worker:
            self._start(dict(action="models", id=key))

    @pyqtSlot()
    def refreshModels(self):
        if not self.worker:
            self._start(dict(action="models"))

    def _start(self, data):
        self.error = self.partial = ""
        self.streamChanged.emit()
        self.browsing = bool(data.get("approved"))
        self.controlling = bool(data.get("desktop"))
        self.asking = data["action"] == "chat"
        self.status = "Starting local agents…" if self.asking else "Checking models…"
        self.received = False
        worker = self.worker = QProcess(self)
        env = QProcessEnvironment()
        for key in ("HOME", "PATH", "LANG", "LC_ALL", "TZ", "XDG_CONFIG_HOME", "FANCY_CPU_ONLY"):
            if key in os.environ:
                env.insert(key, os.environ[key])
        if self.browsing or self.controlling:
            for key in ("WAYLAND_DISPLAY", "DISPLAY", "XAUTHORITY", "XDG_RUNTIME_DIR", "XDG_SESSION_TYPE"):
                if key in os.environ:
                    env.insert(key, os.environ[key])
        if self.controlling and "DBUS_SESSION_BUS_ADDRESS" in os.environ:
            env.insert("DBUS_SESSION_BUS_ADDRESS", os.environ["DBUS_SESSION_BUS_ADDRESS"])
        env.insert("LANGSMITH_TRACING", "false")
        env.insert("LANGCHAIN_TRACING_V2", "false")
        worker.setProcessEnvironment(env)
        worker.setStandardErrorFile(QProcess.nullDevice())
        worker.readyReadStandardOutput.connect(self._receive)
        worker.errorOccurred.connect(self._error)
        worker.finished.connect(self._finish)
        self.timeout.start(240000)
        worker.start(self.python, ["-I", "-B", "-S", str(self.root / "agent_runtime.py")])
        worker.write(json.dumps(data).encode())
        worker.closeWriteChannel()
        self.changed.emit()

    def _receive(self):
        update = False
        while self.worker and self.worker.canReadLine():
            try:
                event = json.loads(bytes(self.worker.readLine()))
            except ValueError:
                continue
            if "partial" in event:
                self.partial = event["partial"]
                self.streamChanged.emit()
                continue
            update = True
            if "frame" in event and self.controlling:
                # Only keep the most recent screen in memory. Screen pixels
                # are never part of subsequent text prompts or searches.
                for thread in self.threads.values():
                    for turn in thread:
                        turn.pop("frame", None)
                self.threads[self.active][-1]["frame"] = "data:image/png;base64," + event["frame"]
            elif "result" in event:
                result = event["result"]
                roster = {p["id"]: p["name"] for p in self.profiles}
                route = " → ".join(roster[key] for key in result["chain"])
                trace = " · ".join([route, *result["tools"]])
                if self.browsing and "Reddit research" in result["tools"]:
                    self.threads[self.active][-1]["post"] = permalink(result["text"].splitlines()[-1])
                self.threads[self.active][-1].update(reply=result["text"], trace=trace)
                self.received = True
            elif "models" in event:
                self.models = event["models"]
                self.received = True
            elif "error" in event:
                self.error = event["error"]
            elif "status" in event:
                self.status = event["status"]
        if update:
            self.changed.emit()

    def _error(self, error):
        if error == QProcess.ProcessError.FailedToStart:
            self._finish()

    def _finish(self):
        if not self.worker:
            return
        self._receive()
        self.timeout.stop()
        self.worker.deleteLater()
        self.worker = None
        self.status = self.partial = ""
        self.browsing = False
        self.controlling = False
        self.streamChanged.emit()
        if not self.received:
            self.error = self.error or "The offline worker stopped. Check the installed model and SDK."
            if self.asking:
                self.threads[self.active][-1]["problem"] = self.error
                self.error = ""
        self.changed.emit()

    def _abort(self, message):
        if self.worker:
            self.error = message
            pid = int(self.worker.processId())
            try:
                if pid > 1 and os.getpgid(pid) == pid:
                    os.killpg(pid, signal.SIGTERM if self.controlling else signal.SIGKILL)
                else:
                    self.worker.kill()
            except ProcessLookupError:
                pass

    @pyqtSlot()
    def stop(self):
        self._abort("Stopped")

    def shutdown(self):
        if self.worker:
            self.stop()
            if self.worker:
                self.worker.waitForFinished(2000)
