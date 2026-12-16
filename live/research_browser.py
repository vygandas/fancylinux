"""A fresh off-the-record browser for one approved public search."""

import json
import os
import sys
from pathlib import Path
from urllib.parse import parse_qs, urlsplit

from PyQt6.QtCore import QObject, QTimer, QUrl, Qt, pyqtProperty, pyqtSlot
from PyQt6.QtGui import QGuiApplication
from PyQt6.QtQml import QQmlApplicationEngine

ROOT = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT))
from research import PROVIDERS, candidate, permalink, search_url

# Read visible result cards and the post body, never comments, hidden state or cookies.
READER = r"""(() => {
    const visible = node => node && node.getClientRects().length && node.innerText.trim()
    const rows = []
    const google = location.hostname === "www.google.com"
    for (const link of document.querySelectorAll('a[href]')) {
        if (!visible(link) || !/reddit\.com(?:\/|%2F)r(?:\/|%2F)/i.test(link.href)) continue
        const heading = link.querySelector("h3")
        if (google && !heading) continue
        const card = google ? (link.closest(".tF2Cxc, .MjjYud, .g, [data-hveid]") || link.parentElement)
                            : link.closest('.snippet, .result, [data-type="web"]')
        if (!card) continue
        const title = heading || card.querySelector('.title, h2, h3, .result__a')
        const text = google ? (link.closest(".MjjYud, .g, .tF2Cxc") || card)
            .querySelector('.VwiC3b, [data-sncf], .IsZvec, [data-snf="nke7rc"]') :
            card.querySelector('.snippet-content, .result__snippet, .content, .description')
        rows.push({url:link.href.slice(0,1300), title:(visible(title) || visible(link)).slice(0,250),
                   preview:(visible(text) || '').slice(0,700)})
        if (rows.length >= 20) break
    }
    const post = [...document.querySelectorAll('shreddit-post [slot="text-body"], shreddit-post [id$="-post-rtjson-content"], article [data-testid="post-content"], [data-post-click-location="text-body"]')].find(visible)
    const body = (visible(post) || '').slice(0,4000)
    const blocked = !body && !rows.length && /prove your humanity|verify you are human|unusual traffic|security check|blocked by network security|are you a robot|complete (the|this)( following)? challenge|verify you're human|bots use duckduckgo|captcha|select all squares/i.test(document.body.innerText.slice(0,1800))
    return JSON.stringify({rows, body, blocked})
})()"""


def send(**data):
    print(json.dumps(data), flush=True)


class Browser(QObject):
    def __init__(self, query):
        super().__init__()
        self.query = query
        self.providers = iter(PROVIDERS)
        self.item = None
        self.provider = self.address = ""
        self.done = False
        self.blocked = False
        self.timer = QTimer(self)
        self.timer.setSingleShot(True)
        self.timer.timeout.connect(self.unavailable)

    @pyqtProperty(str, constant=True)
    def reader(self):
        return READER

    def go(self, address, label):
        send(status=label)
        self.address = address
        self.timer.start(25000)
        self.window.navigate(address, label)

    def search(self):
        self.provider = next(self.providers, "")
        if self.provider:
            self.go(search_url(self.provider, self.query), f"Searching {self.provider} for public Reddit posts")
        else:
            self.finish(error="The search provider needs verification. No thread was verified."
                        if self.blocked else "No matching public Reddit posts were readable. Check the connection or try a narrower topic.")

    @pyqtSlot(str, result=bool)
    def allowed(self, address):
        if self.done or not self.address:
            return False
        if self.item:
            return permalink(address) == self.address
        actual, expected = urlsplit(address), urlsplit(self.address)
        return (actual.scheme == "https" and actual.netloc == expected.netloc
                and actual.path == expected.path
                and parse_qs(actual.query).get("q") == parse_qs(expected.query)["q"])

    @pyqtSlot(str, str)
    def loaded(self, address, data):
        if not self.allowed(address):
            return
        try:
            page = json.loads(data)
            self.blocked |= page["blocked"]
            if self.item:
                self.finish(item=self.item, body="" if page["blocked"] else page["body"],
                            provider=self.provider, blocked=page["blocked"])
                return
            self.item = None if page["blocked"] else candidate(self.query, page["rows"])
        except (ValueError, KeyError, TypeError):
            self.unavailable()
            return
        if self.item:
            self.go(self.item["url"], "Opening the Reddit thread")
        else:
            self.search()

    @pyqtSlot(str, int)
    def failed(self, url, code):
        if not self.allowed(url):
            return
        if code in (-106, -105) and not self.item:
            self.finish(error="The browser is offline. Connect this guest to the internet to search Reddit.")
        elif code in (403, 429):
            self.blocked = True
            QTimer.singleShot(0, self.unavailable)
        else:
            QTimer.singleShot(0, self.unavailable)

    def unavailable(self):
        if self.done:
            return
        if self.item:
            self.finish(item=self.item, body="", provider=self.provider)
        else:
            self.search()

    @pyqtSlot()
    def cancel(self):
        self.finish(error="Browser search stopped.")

    def finish(self, **data):
        if not self.done:
            self.done = True
            self.timer.stop()
            send(**data)
            QTimer.singleShot(0, QGuiApplication.quit)


if __name__ == "__main__":
    os.environ["QT_QUICK_BACKEND"] = "software"
    os.environ["QTWEBENGINE_CHROMIUM_FLAGS"] = "--disable-gpu"
    QGuiApplication.setAttribute(Qt.ApplicationAttribute.AA_ShareOpenGLContexts)
    app = QGuiApplication([sys.argv[0]])
    browser = Browser(json.loads(sys.stdin.readline()))
    engine = QQmlApplicationEngine()
    engine.rootContext().setContextProperty("browser", browser)
    engine.load(QUrl.fromLocalFile(str(ROOT / "Research.qml")))
    browser.window, = engine.rootObjects()
    QTimer.singleShot(0, browser.search)
    app.exec()
    del browser.window, engine
