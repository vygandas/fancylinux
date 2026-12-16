"""Local update summary. Kubuntu's own tools handle refresh, authentication and installs."""

import json
import os
import subprocess
import sys
from pathlib import Path
from time import strftime


ROOT = Path(__file__).resolve().parent
if __package__:
    from .inference import accelerator
else:
    sys.path.insert(0, str(ROOT))  # The scan worker runs under python -I.
    from inference import accelerator

GPU_TEST = "/usr/bin/fancy-gpu-test"
TOOLS = {
    "discover": ("/usr/bin/plasma-discover", "--mode", "update"),
    "drivers": ("/usr/bin/kubuntu-driver-manager",),
}


def _read(path):
    try:
        return Path(path).read_text(errors="replace").strip()
    except OSError:
        return ""


def _query(*command):
    try:
        return subprocess.run(command, env={**os.environ, "LC_ALL": "C"}, stdin=subprocess.DEVNULL,
                              capture_output=True, check=True, text=True, timeout=4).stdout.strip()
    except (OSError, UnicodeError, subprocess.SubprocessError):
        return ""


def _network():
    state = _query("/usr/bin/nmcli", "-t", "-f", "STATE", "general")
    if state in ("disconnected", "asleep"):
        return "Offline"
    if state.startswith("connected"):
        return "Network connected" if state == "connected" else "Limited network"
    return "Network status unknown"


def _graphics(pci=Path("/sys/bus/pci/devices")):
    card = accelerator(ROOT / "assistant")
    if card:
        return card.name, f"Vulkan  ·  {card.free/1024**3:.1f} of {card.total/1024**3:.1f} GiB VRAM free"
    info = _query("/usr/bin/nvidia-smi", "--query-gpu=name,driver_version,memory.total",
                  "--format=csv,noheader,nounits")
    if info:
        try:
            model, version, memory = (field.strip() for field in info.splitlines()[0].rsplit(",", 2))
            return model, f"Driver {version}  ·  {int(memory)/1024:.1f} GiB VRAM"
        except ValueError:
            pass
    if any(_read(p / "vendor") == "0x10de" and _read(p / "class").startswith("0x03")
           for p in pci.glob("*")):
        return "NVIDIA graphics detected", "Driver status unavailable. Check Driver Manager."
    return "Graphics drivers", "No NVIDIA graphics card visible to this system."


def _packages(lists=Path("/var/lib/apt/lists")):
    """Compare installed versions with APT's policy candidates, without refreshing online."""
    import apt_pkg

    apt_pkg.init()
    cache = apt_pkg.Cache(None)
    policy = apt_pkg.DepCache(cache)
    total = 0
    fancy = []
    version = ""
    for package in cache.packages:
        installed = package.current_ver
        if installed is None:
            continue
        if package.name == "fancylinux-desktop":
            version = installed.ver_str
        candidate = policy.get_candidate_ver(package)
        if candidate and apt_pkg.version_compare(candidate.ver_str, installed.ver_str) > 0:
            total += 1
            if package.name.startswith("fancylinux-"):
                fancy.append(package.name.removeprefix("fancylinux-"))
    if not any(lists.glob("*_Packages*")):
        return version, "Package lists unavailable", ""
    title = {0: "No newer versions in local lists", 1: "1 package with a newer version"}.get(
        total, f"{total} packages with newer versions")
    detail = "FancyLinux  ·  " + ", ".join(sorted(fancy)) if fancy else ""
    return version, title, detail


def live_session():
    args = _read("/proc/cmdline").split()
    return "boot=casper" in args or any(arg.startswith("layerfs-path=") for arg in args)


def available(name):
    return name in TOOLS and os.access(TOOLS[name][0], os.X_OK)


def launch(name):
    if live_session() or not available(name):
        return False
    try:
        subprocess.Popen(TOOLS[name], start_new_session=True,
                         env={**os.environ, "PATH": "/usr/sbin:/usr/bin:/sbin:/bin"})
        return True
    except OSError:
        return False


def scan():
    live = live_session()
    try:
        version, title, detail = _packages()
    except (ImportError, OSError, SystemError, RuntimeError):
        version, title, detail = "", "Could not read the APT package lists", ""
    if live:
        title, detail = "Live session", "Boot the installed system to update packages and drivers."
    gpu, driver = _graphics()
    return dict(version=version, title=title, detail=detail, live=live, network=_network(),
                gpu=gpu, driver=driver, reboot=Path("/run/reboot-required").exists(),
                kernel=os.uname().release, checked=strftime("%H:%M"),
                discover=available("discover"), drivers=available("drivers"),
                canTest=os.access(GPU_TEST, os.X_OK))


def main():
    from PyQt6.QtCore import QObject, QProcess, QTimer, QUrl, pyqtProperty, pyqtSignal, pyqtSlot
    from PyQt6.QtGui import QGuiApplication, QIcon
    from PyQt6.QtQml import QQmlApplicationEngine

    class Updates(QObject):
        changed = pyqtSignal()

        def __init__(self):
            super().__init__()
            self.info = {}
            self.error = ""
            self.testing = False
            self.worker = QProcess(self)
            self.worker.finished.connect(self.finished)
            self.worker.errorOccurred.connect(self.failed)
            self.timeout = QTimer(self)
            self.timeout.setSingleShot(True)
            self.timeout.timeout.connect(self.worker.kill)

        @pyqtProperty("QVariantMap", notify=changed)
        def view(self):
            return dict(self.info, error=self.error, testing=self.testing,
                        busy=self.worker.state() != QProcess.ProcessState.NotRunning)

        @pyqtSlot()
        def refresh(self):
            if not self.view["busy"]:
                self.error = ""
                self.testing = False
                self.worker.setProcessChannelMode(QProcess.ProcessChannelMode.SeparateChannels)
                self.worker.start(sys.executable, ["-I", "-B", str(ROOT / "updates.py"), "--scan"])
                self.timeout.start(30000)
                self.changed.emit()

        @pyqtSlot()
        def testGpu(self):
            if not self.view["busy"] and self.info.get("canTest"):
                self.error = ""
                self.testing = True
                self.info.pop("testResult", None)
                self.worker.setProcessChannelMode(QProcess.ProcessChannelMode.MergedChannels)
                self.worker.start(GPU_TEST, [])
                self.timeout.start(120000)
                self.changed.emit()

        @pyqtSlot(str)
        def review(self, tool):
            self.error = "" if launch(tool) else "Could not open this tool. Check the installed packages."
            self.changed.emit()

        def failed(self, failure):
            self.timeout.stop()
            self.error = "GPU test failed to run." if self.testing else "Unable to check local packages. Try again."
            if failure == QProcess.ProcessError.FailedToStart:
                self.testing = False
            self.changed.emit()

        def finished(self, code, _status):
            self.timeout.stop()
            output = bytes(self.worker.readAllStandardOutput())
            if self.testing:
                self.testing = False
                lines = output.decode("utf-8", "replace").splitlines()
                detail = lines[-1][:200] if lines else ""
                self.info["testResult"] = detail or ("GPU offload verified." if not code else "GPU offload unverified.")
                self.info["verified"] = code == 0
                self.changed.emit()
                return
            try:
                data = json.loads(output)
                if code or not isinstance(data, dict):
                    raise ValueError
                self.info = data
            except ValueError:
                self.failed(None)
                return
            self.changed.emit()

    app = QGuiApplication(sys.argv)
    app.setApplicationName("FancyLinux Updates")
    app.setDesktopFileName("org.fancylinux.Updates")
    app.setWindowIcon(QIcon(str(ROOT / "icons/settings.svg")))
    updates = Updates()
    engine = QQmlApplicationEngine()
    engine.rootContext().setContextProperty("updates", updates)
    engine.load(QUrl.fromLocalFile(str(ROOT / "Updates.qml")))
    if not engine.rootObjects():
        return 1
    updates.refresh()
    result = app.exec()
    if updates.view["busy"]:
        updates.worker.kill()
        updates.worker.waitForFinished(1500)
    del engine
    return result


if __name__ == "__main__":
    if sys.argv[1:] == ["--scan"]:
        print(json.dumps(scan()))
    else:
        sys.exit(main())
