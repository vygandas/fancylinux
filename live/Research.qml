import QtQuick
import QtQuick.Window
import QtQuick.Controls
import QtWebEngine

Window {
    id: win
    title: "Harness  ·  Reddit research"
    width: 940; height: 592
    minimumWidth: 570; minimumHeight: 350
    visible: true
    color: "#222d44"
    function navigate(address, label) {
        step.text = label
        view.url = address
    }
    onClosing: browser.cancel()
    Text {
        id: step
        x: 20; y: 13
        color: "#9ce5d1"; font.pixelSize: 15; font.weight: Font.DemiBold
        textFormat: Text.PlainText
    }
    Text {
        x: 20; y: 38; width: parent.width - 132
        color: "#c5d5ef"; font.pixelSize: 13; elide: Text.ElideRight
        text: view.url; textFormat: Text.PlainText
    }
    Button {
        x: parent.width - 94; y: 15; width: 76; height: 38
        text: "Stop"
        onClicked: browser.cancel()
        background: Rectangle { radius: 11; color: "#40506a" }
        contentItem: Text { text: parent.text; color: "white"; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
    }
    WebEngineProfile {
        id: privateProfile
        offTheRecord: true
        onDownloadRequested: download => download.cancel()
    }
    WebEngineView {
        id: view
        profile: privateProfile
        anchors.fill: parent; anchors.topMargin: 69
        settings.javascriptCanOpenWindows: false
        settings.javascriptCanAccessClipboard: false
        settings.localContentCanAccessFileUrls: false
        settings.localStorageEnabled: false
        settings.screenCaptureEnabled: false
        settings.autoLoadImages: false
        audioMuted: true
        focus: false
        enabled: false
        onNavigationRequested: request => {
            if (!request.isMainFrame || !browser.allowed(request.url.toString()))
                request.reject()
        }
        onLoadingChanged: event => {
            if (event.status === WebEngineView.LoadFailedStatus)
                browser.failed(event.url.toString(), event.errorCode)
            if (event.status === WebEngineView.LoadSucceededStatus)
                settle.restart()
        }
    }
    Timer {
        id: settle
        interval: 2000
        onTriggered: {
            const address = view.url.toString()
            view.runJavaScript(browser.reader, 1, data => browser.loaded(address, data || ""))
        }
    }
}
