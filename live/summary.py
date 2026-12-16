"""Qt bridge for one user-initiated offline note task."""

import subprocess
from pathlib import Path

from PyQt6.QtCore import QObject, QProcess, QStandardPaths, QTimer, pyqtProperty, pyqtSignal, pyqtSlot

from inference import command, completion, prompt_for, cpu_fits
from note_browser import browse
from notes import read_note, save_summary


class Summary(QObject):
    changed = pyqtSignal()

    def __init__(self, payload: Path, documents: Path):
        super().__init__()
        self.payload = payload
        self.documents = documents
        self.source = documents / "Studio handoff.md"
        self.available = ((payload / "model.gguf").is_file() and
                          (payload / "runner" / "llama-completion").is_file())
        self.result = None
        self.process = None
        self.body = ""
        self.error = ""
        self.timer = QTimer(self)
        self.timer.setSingleShot(True)
        self.timer.timeout.connect(self._timeout)

    @pyqtProperty("QVariantMap", notify=changed)
    def view(self):
        return {
            "available": self.available,
            "busy": self.process is not None,
            "saved": self.result is not None,
            "file": self.source.name,
            "path": str(self.source),
            "body": self.body,
            "error": self.error,
        }

    @pyqtSlot()
    def preview(self):
        if self.process is not None:
            return
        self.result = None
        self.body = self.error = ""
        if not self.available:
            self.error = "This image has no model. Start the Harness live image to summarize notes."
        else:
            try:
                self.body = read_note(self.source)
                prompt_for(self.body)
            except ValueError as exc:
                self.error = str(exc)
            except OSError:
                self.error = "Could not read the file. Choose a local text or Markdown note."
        self.changed.emit()

    @pyqtProperty("QVariantList", constant=True)
    def places(self):
        folders = QStandardPaths.StandardLocation
        return [
            {"name": name, "icon": icon, "path": QStandardPaths.writableLocation(folder)}
            for name, icon, folder in (
                ("Home", "user-home", folders.HomeLocation),
                ("Desktop", "user-desktop", folders.DesktopLocation),
                ("Documents", "folder-documents", folders.DocumentsLocation),
                ("Downloads", "folder-download", folders.DownloadLocation),
                ("Pictures", "folder-pictures", folders.PicturesLocation),
                ("Music", "folder-music", folders.MusicLocation),
                ("Videos", "folder-videos", folders.MoviesLocation),
            )
        ]

    @pyqtSlot(str, bool, result="QVariantMap")
    def listFolder(self, path, hidden):
        try:
            return browse(Path(path), hidden)
        except (OSError, RuntimeError, ValueError):
            return {"error": "This folder is unavailable."}

    @pyqtSlot(str)
    def select(self, path):
        if self.process is not None:
            return
        self.source = Path(path)
        self.preview()

    @pyqtSlot()
    def start(self):
        if self.process is not None or not self.available:
            return
        # The user may have edited the note in Kate since it was selected.
        self.preview()
        if self.error:
            return
        self._launch(command(self.payload))

    def _launch(self, args):
        self.on_gpu = "--device" in args
        proc = QProcess(self)
        self.process = proc
        proc.setWorkingDirectory(str(Path(args[0]).parent))
        proc.finished.connect(self._finished)
        proc.errorOccurred.connect(self._failed)
        self.timer.start(180_000)
        self.changed.emit()
        proc.start(args[0], args[1:])
        # No shell, file paths from the model, plaintext prompt files or server.
        proc.write(prompt_for(self.body).encode("utf-8"))
        proc.closeWriteChannel()

    def _finished(self, code, status):
        proc = self.sender()
        if proc is not self.process:
            return
        self.timer.stop()
        self.process = None
        proc.deleteLater()
        if code or status != QProcess.ExitStatus.NormalExit:
            if self.on_gpu and cpu_fits(self.payload / "model.gguf"):
                self._launch(command(self.payload, cpu_only=True))
                return
            self.error = "The local model stopped unexpectedly. Try again."
        else:
            try:
                answer = completion(bytes(proc.readAllStandardOutput()))
                self.result = save_summary(self.source, self.body, answer,
                                           self.documents / "Harness" / "Summaries")
                self.body = answer
            except UnicodeError:
                self.error = "The model returned invalid text. Try again."
            except ValueError as exc:
                self.error = str(exc)
            except OSError:
                self.error = "Could not verify the note or save to Documents. Check both locations."
        self.changed.emit()

    def _failed(self, error):
        if self.sender() is self.process and error == QProcess.ProcessError.FailedToStart:
            if self.on_gpu and cpu_fits(self.payload / "model.gguf"):
                self.process.deleteLater()
                self._launch(command(self.payload, cpu_only=True))
                return
            self.error = "Could not start the local model."
            self.stop()

    def _timeout(self):
        self.error = "The model took too long. Try a shorter note."
        self.stop()

    @pyqtSlot()
    def stop(self):
        self.timer.stop()
        proc, self.process = self.process, None
        if proc is not None:
            proc.kill()
            proc.waitForFinished(1000)
            proc.deleteLater()
            self.changed.emit()

    @pyqtSlot(bool)
    def openFile(self, saved):
        path = self.result if saved else self.source
        try:
            if not path or path.is_symlink() or not path.is_file():
                raise OSError
            subprocess.Popen(["/usr/bin/kate", str(path)], start_new_session=True)
        except OSError:
            self.error = "Could not open this file in Kate."
            self.changed.emit()
