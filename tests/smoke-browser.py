"""Exercise the actual FancyLinux browser with synthetic offline pages."""

import os
import sys
from pathlib import Path
from unittest.mock import patch
from urllib.parse import quote

os.environ["QT_QPA_PLATFORM"] = "offscreen"
os.environ["QT_QUICK_BACKEND"] = "software"
os.environ["QTWEBENGINE_CHROMIUM_FLAGS"] = "--disable-gpu"

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "live"))
import research_browser as research
from PyQt6.QtCore import QTimer, QUrl, Qt, pyqtSlot
from PyQt6.QtGui import QGuiApplication
from PyQt6.QtQml import QQmlApplicationEngine

LINK = "https://www.reddit.com/r/demo/comments/test123/demo/"
SEARCH = f'<div class="MjjYud"><a href="{LINK}"><h3>Example problems</h3></a>' \
         '<p class="VwiC3b">Preview of the problem</p></div>'
POST = '<shreddit-post><div slot="text-body">The schedule failed on Friday.</div></shreddit-post>'
CHALLENGE = "<h1>Unfortunately, bots use DuckDuckGo too.</h1>"
PAGES = ["data:text/html," + quote("<html><body>" + page + "</body></html>")
         for page in (SEARCH, POST, CHALLENGE)]


class Fixture(research.Browser):
    @research.pyqtProperty(str, constant=True)
    def reader(self):
        return research.READER.replace('location.hostname === "www.google.com"', 'true')

    @pyqtSlot(str, result=bool)
    def allowed(self, address):
        return address.startswith("data:")

    def go(self, address, label):
        self.address = address
        assert super().allowed(address)
        assert not super().allowed("file:///etc/hosts")
        assert not super().allowed("https://www.reddit.com/submit")
        assert not super().allowed("https://example.com/")
        if self.item:
            assert address == LINK
        self.window.navigate(PAGES[2 if self.test_block else int(bool(self.item))], label)


QGuiApplication.setAttribute(Qt.ApplicationAttribute.AA_ShareOpenGLContexts)
app = QGuiApplication([sys.argv[0]])
browser = Fixture("example issues")
browser.test_block = False
engine = QQmlApplicationEngine()
engine.rootContext().setContextProperty("browser", browser)
engine.load(QUrl.fromLocalFile(str(research.ROOT / "Research.qml")))
browser.window, = engine.rootObjects()
with patch.object(research, "send") as output:
    QTimer.singleShot(0, browser.search)
    QTimer.singleShot(12000, browser.cancel)
    app.exec()
    result = output.call_args.kwargs
    assert result.get("body") == "The schedule failed on Friday.", result
    assert result["item"]["url"] == LINK
    assert result["item"]["preview"] == "Preview of the problem"
    print("Verified search card, navigation guard, permalink and rendered post body.")
    browser.test_block = True
    browser.item = None
    browser.done = False
    browser.providers = iter(["DuckDuckGo"])
    QTimer.singleShot(0, browser.search)
    app.exec()
    result = output.call_args.kwargs
    assert "verification" in result["error"], result
    print("Verified challenge status instead of empty results.")
del browser.window, engine
