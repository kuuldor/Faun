import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import com.faun.app 1.0
import com.faun.native 1.0

ApplicationWindow {
    id: appWindow
    width: 1400
    height: 820
    visible: true
    title: "Faun"

    palette.window: "#0b0f14"
    palette.text: "#e6ebf2"
    font.family: "Noto Sans"

    AppState {
        id: appState
    }

    Component.onCompleted: {
        appState.trySavedAuth()
    }

    Timer {
        interval: 5000
        repeat: true
        running: appState.loginCode.length > 0 && appState.loginStatus.includes("Enter code")
        onTriggered: appState.pollDeviceLogin()
    }

    property var hubData: JSON.parse(appState.hubDataJson)
    property var heroItem: {
        try { var item = JSON.parse(appState.heroItemJson); if (item && item.title) return item } catch (e) {}
        return null
    }
    property var serverList: {
        try { return JSON.parse(appState.serversJson) } catch (e) { return [] }
    }
    property var sections: {
        try { return JSON.parse(appState.sectionsJson) } catch (e) { return [] }
    }

    property bool isAuthenticated: appState.authToken.length > 0
    property bool leftPanelOpen: true
    property var navigationHistory: []
    property int historyDepth: 0

    Component {
        id: posterCardDelegate
        Item {
            width: 120; height: 190
            Rectangle {
                id: posterRect
                anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                height: 170; radius: 16; color: "#1a2331"
                border.color: hoverHandler.hovered ? "#4a6580" : "#2a3545"; border.width: 1
                clip: true
                scale: hoverHandler.hovered ? 1.05 : 1.0

                Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutQuad } }
                Behavior on border.color { ColorAnimation { duration: 200 } }

                Image {
                    anchors.fill: parent
                    source: posterUrl(modelData)
                    fillMode: Image.PreserveAspectCrop
                }

                Rectangle {
                    width: parent.width; height: 48; anchors.bottom: parent.bottom; radius: 16
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "transparent" }
                        GradientStop { position: 1.0; color: "#0a0f16" }
                    }
                }

                Rectangle {
                    id: playOverlay
                    anchors.centerIn: parent
                    width: 48; height: 48; radius: 24; color: "#f1b66a"
                    opacity: hoverHandler.hovered ? 1.0 : 0.0
                    Behavior on opacity { NumberAnimation { duration: 150 } }
                    Text {
                        anchors.centerIn: parent; text: "▶"; color: "#1d1406"; font.pixelSize: 18
                    }
                }

                HoverHandler { id: hoverHandler }

                Text {
                    anchors.left: parent.left; anchors.bottom: parent.bottom
                    anchors.leftMargin: 10; anchors.bottomMargin: 12
                    text: {
                        var ep = appWindow.formatEpisodeInfo(modelData)
                        if (ep) return ep
                        if (modelData.year) return modelData.year.toString()
                        return modelData.media_type || modelData.type || ""
                    }
                    color: "#dbe3ed"; font.pixelSize: 12
                }
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        var key = modelData.rating_key || modelData.ratingKey
                        if (key) appWindow.navigateTo("itemdetail", key)
                    }
                }
            }
            Text {
                anchors.top: posterRect.bottom; anchors.topMargin: 8
                anchors.left: parent.left; anchors.right: parent.right
                text: modelData.title || ""; color: "#b8c4d2"; font.pixelSize: 12
                elide: Text.ElideRight; maximumLineCount: 2; wrapMode: Text.WordWrap
            }
        }
    }

    function updateHistoryDepth() {
        historyDepth = navigationHistory.length
    }

    function currentHistoryEntry() {
        var item = stackView.currentItem
        if (!item) return { view: "home" }
        if (item.objectName === "sectionDetailPage") return { view: "sectiondetail", key: item.sectionKey }
        if (item.objectName === "hubDetailPage") return { view: "hubdetail", key: item.hubIndex }
        if (item.objectName === "itemDetailPage") return { view: "itemdetail" }
        return { view: "home" }
    }

    function goHome() {
        navigationHistory = []
        updateHistoryDepth()
        stackView.replace(null, homePage, {}, StackView.Immediate)
    }

    function goBack() {
        if (navigationHistory.length > 0) {
            var entry = navigationHistory.pop()
            updateHistoryDepth()
            if (entry.view === "sectiondetail") {
                appState.browseSection(entry.key)
                stackView.replace(null, sectionDetailPage, { sectionKey: entry.key }, StackView.Immediate)
            } else if (entry.view === "hubdetail") {
                appState.selectHub(entry.key)
                stackView.replace(null, hubDetailPage, { hubIndex: entry.key }, StackView.Immediate)
            } else {
                stackView.replace(null, homePage, {}, StackView.Immediate)
            }
        } else if (stackView.depth > 1) {
            stackView.pop()
        }
    }

    function navigateTo(view, key) {
        if (view === "settings") {
            appState.fetchServers()
            stackView.push(settingsPage)
        } else if (view === "sectiondetail") {
            navigationHistory.push(currentHistoryEntry())
            updateHistoryDepth()
            appState.browseSection(key)
            stackView.replace(null, sectionDetailPage, { sectionKey: key }, StackView.Immediate)
        } else if (view === "hubdetail") {
            navigationHistory.push(currentHistoryEntry())
            updateHistoryDepth()
            appState.selectHub(key)
            stackView.replace(null, hubDetailPage, { hubIndex: key }, StackView.Immediate)
        } else if (view === "itemdetail") {
            navigationHistory.push(currentHistoryEntry())
            updateHistoryDepth()
            appState.showItemDetail(key)
            stackView.replace(null, itemDetailPage, {}, StackView.Immediate)
        }
    }

    function plexImageUrl(path, width, height) {
        if (!path || !appState.serverUrl || !appState.authToken) return ""
        var base = appState.serverUrl.replace(/\/+$/, "")
        var dims = ""
        if (width > 0 || height > 0) dims = "&width=" + width + "&height=" + height
        else dims = "&width=1920&height=1080"
        return base + "/photo/:/transcode?url=" + encodeURIComponent(path) + dims + "&X-Plex-Token=" + encodeURIComponent(appState.authToken)
    }

    function posterUrl(item) {
        var path = ""
        if (item.grandparent_thumb && item.grandparent_thumb.length > 0) path = item.grandparent_thumb
        else if (item.thumb && item.thumb.length > 0) path = item.thumb
        return plexImageUrl(path, 240, 360)
    }

    function formatDuration(ms) {
        if (!ms) return ""
        var totalSec = Math.floor(ms / 1000)
        var h = Math.floor(totalSec / 3600)
        var m = Math.floor((totalSec % 3600) / 60)
        if (h > 0) return h + "h " + m + "min"
        return m + " min"
    }

    function formatEpisodeInfo(item) {
        if (item && item.season_number && item.episode_number) return "S" + item.season_number + " E" + item.episode_number
        return ""
    }

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#0b0f14" }
            GradientStop { position: 0.45; color: "#0f151f" }
            GradientStop { position: 1.0; color: "#0b0f14" }
        }
    }

    ColumnLayout {
        anchors.fill: parent; spacing: 0

        // ── Top toolbar ──
        Rectangle {
            Layout.fillWidth: true; Layout.preferredHeight: 56
            color: "#0a0f15"
            border.color: "#141b24"; border.width: 1

            RowLayout {
                anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12
                spacing: 10

                Rectangle {
                    width: 36; height: 36; radius: 8; color: "transparent"
                    MouseArea {
                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: leftPanelOpen = !leftPanelOpen
                    }
                    Text {
                        anchors.centerIn: parent; text: "☰"; color: "#b4bfcc"; font.pixelSize: 18
                    }
                }

                Text {
                    text: "Faun"; color: "#f1b66a"; font.pixelSize: 18; font.weight: Font.Bold
                }

                Rectangle {
                    width: 36; height: 36; radius: 8
                    color: (historyDepth > 0 || stackView.depth > 1) ? "#1c2633" : "#0f131a"
                    opacity: (historyDepth > 0 || stackView.depth > 1) ? 1.0 : 0.4
                    MouseArea {
                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (historyDepth > 0 || stackView.depth > 1)
                                appWindow.goBack()
                        }
                    }
                    Text {
                        anchors.centerIn: parent; text: "◂"; color: "#dfe6ef"; font.pixelSize: 16
                    }
                }

                Rectangle {
                    Layout.fillWidth: true; Layout.preferredHeight: 36; radius: 10
                    color: "#0f1621"; border.color: "#243041"; border.width: 1

                    TextInput {
                        id: toolbarSearch
                        anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14
                        color: "#dbe3ed"; font.pixelSize: 14
                        verticalAlignment: TextInput.AlignVCenter
                        Text {
                            anchors.fill: parent; verticalAlignment: Text.AlignVCenter
                            text: "Search..."; color: "#5a6b7f"; font.pixelSize: 14
                            visible: !toolbarSearch.text && !toolbarSearch.activeFocus
                        }
                        onAccepted: appWindow.navigateTo("search")
                    }
                }

                Rectangle {
                    width: 36; height: 36; radius: 8; color: "transparent"
                    MouseArea {
                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: appWindow.navigateTo("settings")
                    }
                    Text {
                        anchors.centerIn: parent; text: "⚙"; color: "#b4bfcc"; font.pixelSize: 16
                    }
                }

                Rectangle {
                    width: 36; height: 36; radius: 8
                    color: appWindow.isAuthenticated ? "#1e2d3d" : "#1c2633"
                    border.color: appWindow.isAuthenticated ? "#3d5a80" : "#2c3949"; border.width: 1
                    MouseArea {
                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (appWindow.isAuthenticated) appWindow.navigateTo("settings")
                            else appState.startDeviceLogin()
                        }
                    }
                    Text {
                        anchors.centerIn: parent; text: appWindow.isAuthenticated ? "✓" : "↗"
                        color: appWindow.isAuthenticated ? "#7eb87e" : "#dfe6ef"; font.pixelSize: 16
                    }
                }
            }
        }

        // ── Body: left panel + right content ──
        RowLayout {
            Layout.fillWidth: true; Layout.fillHeight: true; spacing: 0

            // Left panel
            Rectangle {
                id: leftPanel
                Layout.preferredWidth: leftPanelOpen ? 220 : 0
                Layout.fillHeight: true
                clip: true
                color: "#080b10"
                border.color: "#141b24"; border.width: 1

                Behavior on Layout.preferredWidth { NumberAnimation { duration: 200; easing.type: Easing.InOutQuad } }

                Flickable {
                    anchors.fill: parent
                    contentWidth: width; contentHeight: leftColumn.implicitHeight + 20
                    clip: true

                    ColumnLayout {
                        id: leftColumn
                        anchors.left: parent.left; anchors.right: parent.right
                        anchors.top: parent.top; anchors.topMargin: 14
                        spacing: 6

                        // Home
                        Rectangle {
                            Layout.fillWidth: true; Layout.preferredHeight: 40; radius: 10
                            color: stackView.depth <= 1 ? "#1e2b3d" : "transparent"
                            MouseArea {
                                anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: appWindow.goHome()
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left; anchors.leftMargin: 16
                                text: "Home"; color: stackView.depth <= 1 ? "#f2f5f9" : "#8b9bb5"
                                font.pixelSize: 14; font.weight: Font.Medium
                            }
                        }

                        // Divider
                        Rectangle {
                            Layout.fillWidth: true; Layout.preferredHeight: 1
                            Layout.leftMargin: 12; Layout.rightMargin: 12
                            color: "#141b24"
                        }

                        // Login panel (when not authenticated)
                        ColumnLayout {
                            visible: !appWindow.isAuthenticated
                            Layout.fillWidth: true; spacing: 6
                            Layout.leftMargin: 16; Layout.rightMargin: 16

                            Text {
                                text: appState.loginStatus
                                color: "#9fb0c4"; font.pixelSize: 12; wrapMode: Text.WordWrap
                                Layout.fillWidth: true
                            }

                            Text {
                                visible: appState.loginCode.length > 0
                                text: "Code: " + appState.loginCode
                                color: "#f1b66a"; font.pixelSize: 13; font.weight: Font.DemiBold
                            }

                            Rectangle {
                                visible: appState.loginCode.length > 0
                                Layout.fillWidth: true; Layout.preferredHeight: 32; radius: 8
                                color: "#f1b66a"
                                MouseArea {
                                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: Qt.openUrlExternally("https://plex.tv/link")
                                }
                                Text {
                                    anchors.centerIn: parent
                                    text: "Open plex.tv/link"
                                    color: "#1d1406"; font.pixelSize: 12; font.weight: Font.DemiBold
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true; Layout.preferredHeight: 32; radius: 8
                                color: appState.loginCode.length > 0 ? "#1c2633" : "#f1b66a"
                                border.color: "#2c3949"; border.width: 1
                                MouseArea {
                                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: appState.startDeviceLogin()
                                }
                                Text {
                                    anchors.centerIn: parent
                                    text: appState.loginCode.length > 0 ? "New Code" : "Get Code"
                                    color: appState.loginCode.length > 0 ? "#dfe6ef" : "#1d1406"
                                    font.pixelSize: 12; font.weight: Font.DemiBold
                                }
                            }
                        }

                        // Server info (when authenticated)
                        Text {
                            visible: appWindow.isAuthenticated
                            text: appState.serverName || "Connected"
                            color: "#7eb87e"; font.pixelSize: 12
                            Layout.leftMargin: 16; Layout.fillWidth: true
                            elide: Text.ElideRight
                        }

                        Rectangle {
                            Layout.fillWidth: true; Layout.preferredHeight: 1
                            Layout.leftMargin: 12; Layout.rightMargin: 12
                            color: "#141b24"
                        }

                        // Library sections
                        Repeater {
                            model: appWindow.sections
                            delegate: Rectangle {
                                Layout.fillWidth: true; Layout.preferredHeight: 40; radius: 10
                                color: "transparent"
                                MouseArea {
                                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        appWindow.navigateTo("sectiondetail", modelData.key)
                                    }
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.left: parent.left; anchors.leftMargin: 16
                                    text: modelData.title || ""
                                    color: "#8b9bb5"; font.pixelSize: 13
                                }
                            }
                        }

                        Item { Layout.fillHeight: true }
                    }
                }
            }

            // Right content area
            StackView {
                id: stackView
                Layout.fillWidth: true; Layout.fillHeight: true
                initialItem: homePage

                Component {
                    id: homePage
                    Flickable {
                        id: homeFlick
                        contentWidth: width; contentHeight: homeColumn.implicitHeight + 48
                        clip: true

                        ColumnLayout {
                            id: homeColumn
                            width: homeFlick.width; spacing: 30
                            anchors.top: parent.top; anchors.topMargin: 26

                            Rectangle {
                                id: hero
                                Layout.preferredHeight: 260; Layout.fillWidth: true
                                Layout.leftMargin: 24; Layout.rightMargin: 24
                                radius: 26; color: "#192536"
                                clip: true

                                Image {
                                    anchors.fill: parent
                                    source: {
                                        if (appWindow.heroItem && appWindow.heroItem.art)
                                            return plexImageUrl(appWindow.heroItem.art, 0, 0)
                                        return ""
                                    }
                                    fillMode: Image.PreserveAspectCrop
                                    visible: source != undefined && source != ""
                                    opacity: 0.7
                                }

                                Rectangle {
                                    anchors.fill: parent; radius: 26
                                    gradient: Gradient {
                                        GradientStop { position: 0.0; color: "#1c2c3d" }
                                        GradientStop { position: 0.6; color: "#111a26" }
                                        GradientStop { position: 1.0; color: "#0c1118" }
                                    }
                                    opacity: 0.55
                                }

                                Rectangle {
                                    anchors.left: parent.left; anchors.bottom: parent.bottom; anchors.right: parent.right
                                    height: 100; radius: 26; color: "#0b0f14"; opacity: 0.6
                                }

                                Column {
                                    anchors.left: parent.left; anchors.leftMargin: 24
                                    anchors.bottom: parent.bottom; anchors.bottomMargin: 24
                                    spacing: 8

                                    Text {
                                        text: appWindow.heroItem ? appWindow.heroItem.title : "Welcome to Faun"
                                        color: "#f2f5f9"; font.pixelSize: 28; font.weight: Font.DemiBold
                                    }

                                    Text {
                                        text: {
                                            if (appWindow.heroItem) {
                                                var parts = []
                                                var ep = appWindow.formatEpisodeInfo(appWindow.heroItem)
                                                if (ep) parts.push(ep)
                                                if (appWindow.heroItem.year) parts.push(appWindow.heroItem.year)
                                                var dur = appWindow.formatDuration(appWindow.heroItem.duration_ms)
                                                if (dur) parts.push(dur)
                                                if (parts.length > 0) return parts.join(" • ")
                                                return appWindow.heroItem.media_type || ""
                                            }
                                            return "Sign in to get started"
                                        }
                                        color: "#b4bfcc"; font.pixelSize: 14
                                    }

                                    Row { spacing: 12
                                        Rectangle {
                                            width: 120; height: 38; radius: 10; color: "#f1b66a"
                                            MouseArea {
                                                anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                onClicked: if (appWindow.heroItem) console.log("Play", appWindow.heroItem.rating_key)
                                            }
                                            Text {
                                                anchors.centerIn: parent; color: "#1d1406"; font.pixelSize: 14; font.weight: Font.DemiBold; text: "Play"
                                            }
                                        }
                                        Rectangle {
                                            width: 120; height: 38; radius: 10; color: "#1c2633"
                                            border.color: "#2c3949"; border.width: 1
                                            MouseArea {
                                                anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                onClicked: if (appWindow.heroItem) appWindow.navigateTo("itemdetail", appWindow.heroItem.rating_key)
                                            }
                                            Text {
                                                anchors.centerIn: parent; color: "#dfe6ef"; font.pixelSize: 14; text: "Details"
                                            }
                                        }
                                    }
                                }

                                VideoSurface {
                                    width: 280; height: 158
                                    anchors.right: parent.right; anchors.bottom: parent.bottom
                                    anchors.rightMargin: 24; anchors.bottomMargin: 24
                                }
                            }

                            Repeater {
                                model: appWindow.hubData
                                delegate: ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.leftMargin: 24; Layout.rightMargin: 24
                                    spacing: 14

                                    RowLayout {
                                        Layout.fillWidth: true; spacing: 12
                                        Text {
                                            text: modelData.title; color: "#eef2f7"; font.pixelSize: 20; font.weight: Font.DemiBold
                                        }
                                        Text {
                                            text: modelData.items.length + " items"; color: "#6b7f96"; font.pixelSize: 13
                                        }
                                        Item { Layout.fillWidth: true }
                                        Rectangle {
                                            Layout.preferredHeight: 28; Layout.preferredWidth: 90; radius: 12
                                            color: "#121a24"; border.color: "#273244"; border.width: 1
                                            MouseArea {
                                                anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    appWindow.navigateTo("hubdetail", index)
                                                }
                                            }
                                            Text {
                                                anchors.centerIn: parent; text: "See all"; color: "#9fb0c4"; font.pixelSize: 12
                                            }
                                        }
                                    }

                                    Flickable {
                                        Layout.fillWidth: true; Layout.preferredHeight: 200
                                        contentWidth: listRow.implicitWidth; contentHeight: 200
                                        clip: true; interactive: true

                                        Row {
                                            id: listRow; spacing: 16
                                            Repeater {
                                                model: modelData.items
                                                delegate: posterCardDelegate
                                            }
                                        }
                                    }
                                }
                            }

                            Item { Layout.preferredHeight: 24 }
                        }
                    }
                }

                Component {
                    id: sectionDetailPage
                    Item {
                        objectName: "sectionDetailPage"

                        property string sectionKey: ""
                        property var contents: {
                            try { return JSON.parse(appState.sectionContentsJson) } catch (e) { return [] }
                        }

                        ColumnLayout {
                            width: parent.width; height: parent.height
                            spacing: 16
                            anchors.top: parent.top; anchors.topMargin: 24
                            anchors.left: parent.left; anchors.leftMargin: 24

                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    text: "Library"; color: "#eef2f7"; font.pixelSize: 24; font.weight: Font.DemiBold
                                }
                                Item { Layout.fillWidth: true }
                            }

                            Flickable {
                                Layout.fillWidth: true; Layout.fillHeight: true
                                contentWidth: width; contentHeight: sectionGrid.implicitHeight + 20
                                clip: true

                                GridView {
                                    id: sectionGrid
                                    anchors.fill: parent
                                    model: contents
                                    cellWidth: 160; cellHeight: 260
                                    delegate: Item {
                                        width: 140; height: 250
                                        Rectangle {
                                            id: secCard
                                            anchors.top: parent.top; anchors.horizontalCenter: parent.horizontalCenter
                                            width: 140; height: 210; radius: 16; color: "#1a2331"
                                            border.color: secHover.hovered ? "#4a6580" : "#2a3545"; border.width: 1; clip: true
                                            scale: secHover.hovered ? 1.05 : 1.0

                                            Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutQuad } }
                                            Behavior on border.color { ColorAnimation { duration: 200 } }

                                            Image {
                                                anchors.fill: parent
                                                source: posterUrl(modelData)
                                                fillMode: Image.PreserveAspectCrop
                                            }

                                            Rectangle {
                                                width: parent.width; height: 54; anchors.bottom: parent.bottom; radius: 16
                                                gradient: Gradient {
                                                    GradientStop { position: 0.0; color: "transparent" }
                                                    GradientStop { position: 1.0; color: "#0a0f16" }
                                                }
                                            }

                                            Rectangle {
                                                anchors.centerIn: parent
                                                width: 48; height: 48; radius: 24; color: "#f1b66a"
                                                opacity: secHover.hovered ? 1.0 : 0.0
                                                Behavior on opacity { NumberAnimation { duration: 150 } }
                                                Text { anchors.centerIn: parent; text: "▶"; color: "#1d1406"; font.pixelSize: 18 }
                                            }

                                            HoverHandler { id: secHover }

                                            Text {
                                                anchors.left: parent.left; anchors.bottom: parent.bottom
                                                anchors.leftMargin: 10; anchors.bottomMargin: 12
                                                text: {
                                                    var ep = appWindow.formatEpisodeInfo(modelData)
                                                    if (ep) return ep
                                                    if (modelData.year) return modelData.year.toString()
                                                    return modelData.type || modelData.media_type || ""
                                                }
                                                color: "#dbe3ed"; font.pixelSize: 12
                                            }
                                            MouseArea {
                                                anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                onClicked: appWindow.navigateTo("itemdetail", modelData.ratingKey)
                                            }
                                        }
                                        Column {
                                            anchors.top: secCard.bottom; anchors.topMargin: 8
                                            anchors.left: secCard.left; anchors.right: secCard.right; spacing: 4
                                            Text {
                                                text: modelData.title || ""; color: "#dbe3ed"; font.pixelSize: 13
                                                elide: Text.ElideRight; maximumLineCount: 2; wrapMode: Text.WordWrap
                                                width: parent.width
                                            }
                                            Text {
                                                text: appWindow.formatDuration(modelData.duration || modelData.durationMs)
                                                color: "#6b7f96"; font.pixelSize: 11
                                                visible: (modelData.duration || modelData.durationMs) > 0
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                Component {
                    id: hubDetailPage
                    Item {
                        objectName: "hubDetailPage"

                        property int hubIndex: -1

                        property var hubData: {
                            try { return JSON.parse(appState.currentHubJson) } catch (e) { return null }
                        }

                        ColumnLayout {
                            width: parent.width; height: parent.height
                            spacing: 16
                            anchors.top: parent.top; anchors.topMargin: 24
                            anchors.left: parent.left; anchors.leftMargin: 24

                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    text: hubData ? hubData.title : "Loading..."
                                    color: "#eef2f7"; font.pixelSize: 24; font.weight: Font.DemiBold
                                }
                                Item { Layout.fillWidth: true }
                            }

                            Flickable {
                                Layout.fillWidth: true; Layout.fillHeight: true
                                contentWidth: width; contentHeight: hubGrid.implicitHeight + 20
                                clip: true

                                GridView {
                                    id: hubGrid
                                    anchors.fill: parent
                                    model: hubData ? hubData.items : []
                                    cellWidth: 160; cellHeight: 260
                                    delegate: Item {
                                        width: 140; height: 250
                                        Rectangle {
                                            id: posterCard
                                            anchors.top: parent.top; anchors.horizontalCenter: parent.horizontalCenter
                                            width: 140; height: 210; radius: 16; color: "#1a2331"
                                            border.color: hubHover.hovered ? "#4a6580" : "#2a3545"; border.width: 1; clip: true
                                            scale: hubHover.hovered ? 1.05 : 1.0

                                            Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutQuad } }
                                            Behavior on border.color { ColorAnimation { duration: 200 } }

                                            Image {
                                                anchors.fill: parent
                                                source: posterUrl(modelData)
                                                fillMode: Image.PreserveAspectCrop
                                            }

                                            Rectangle {
                                                width: parent.width; height: 54; anchors.bottom: parent.bottom; radius: 16
                                                gradient: Gradient {
                                                    GradientStop { position: 0.0; color: "transparent" }
                                                    GradientStop { position: 1.0; color: "#0a0f16" }
                                                }
                                            }

                                            Rectangle {
                                                anchors.centerIn: parent
                                                width: 48; height: 48; radius: 24; color: "#f1b66a"
                                                opacity: hubHover.hovered ? 1.0 : 0.0
                                                Behavior on opacity { NumberAnimation { duration: 150 } }
                                                Text { anchors.centerIn: parent; text: "▶"; color: "#1d1406"; font.pixelSize: 18 }
                                            }

                                            HoverHandler { id: hubHover }

                                            Text {
                                                anchors.left: parent.left; anchors.bottom: parent.bottom
                                                anchors.leftMargin: 10; anchors.bottomMargin: 12
                                                text: {
                                                    var ep = appWindow.formatEpisodeInfo(modelData)
                                                    if (ep) return ep
                                                    if (modelData.year) return modelData.year.toString()
                                                    return modelData.media_type || ""
                                                }
                                                color: "#dbe3ed"; font.pixelSize: 12
                                            }
                                            MouseArea {
                                                anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                onClicked: appWindow.navigateTo("itemdetail", modelData.rating_key)
                                            }
                                        }
                                        Column {
                                            anchors.top: posterCard.bottom; anchors.topMargin: 8
                                            anchors.left: posterCard.left; anchors.right: posterCard.right; spacing: 4
                                            Text {
                                                text: modelData.title || ""; color: "#dbe3ed"; font.pixelSize: 13
                                                elide: Text.ElideRight; maximumLineCount: 2; wrapMode: Text.WordWrap
                                                width: parent.width
                                            }
                                            Text {
                                                text: appWindow.formatDuration(modelData.duration_ms)
                                                color: "#6b7f96"; font.pixelSize: 11; visible: modelData.duration_ms > 0
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                Component {
                    id: itemDetailPage
                    Item {
                        objectName: "itemDetailPage"

                        property var detail: {
                            try { return JSON.parse(appState.itemDetailJson) } catch (e) { return null }
                        }
                        property string sourceKey: ""

                        Item {
                            id: backdropLayer
                            width: parent.width; height: parent.height
                            Rectangle { width: parent.width; height: parent.height; color: "#090c10" }
                            Image {
                                width: parent.width; height: parent.height
                                source: {
                                    if (detail && detail.art)
                                        return plexImageUrl(detail.art, 1920, 1080)
                                    return ""
                                }
                                fillMode: Image.PreserveAspectCrop
                                opacity: source != undefined && source != "" ? 0.35 : 0
                            }
                            Rectangle {
                                width: parent.width; height: parent.height
                                gradient: Gradient {
                                    GradientStop { position: 0.0; color: "#000b14" }
                                    GradientStop { position: 0.4; color: "#0a0f18" }
                                    GradientStop { position: 1.0; color: "#070a0e" }
                                }
                                opacity: 0.7
                            }
                        }

                        Flickable {
                            width: parent.width; height: parent.height
                            contentWidth: width; contentHeight: detailColumn.implicitHeight + 40
                            clip: true

                            ColumnLayout {
                                id: detailColumn
                                anchors.left: parent.left; anchors.right: parent.right; anchors.margins: 28
                                anchors.top: parent.top; anchors.topMargin: 24
                                spacing: 24

                                RowLayout {
                                    Layout.fillWidth: true; spacing: 28

                                    Rectangle {
                                        width: 220; height: 330; radius: 16; color: "#1a2331"
                                        border.color: "#2a3545"; border.width: 1; clip: true

                                        Image {
                                            anchors.fill: parent
                                            source: detail ? posterUrl(detail) : ""
                                            fillMode: Image.PreserveAspectCrop
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true; spacing: 10

                                        Text {
                                            text: detail ? detail.title : ""
                                            color: "#f2f5f9"; font.pixelSize: 28; font.weight: Font.DemiBold
                                            Layout.fillWidth: true; wrapMode: Text.WordWrap
                                        }

                                        Text {
                                            visible: detail && detail.tagline && detail.tagline.length > 0
                                            text: detail ? detail.tagline : ""
                                            color: "#7b8fa3"; font.pixelSize: 13; font.italic: true
                                        }

                                        Text {
                                            text: {
                                                if (!detail) return ""
                                                var parts = []
                                                if (detail.year) parts.push(detail.year + "")
                                                var dur = appWindow.formatDuration(detail.duration_ms || detail.duration)
                                                if (dur) parts.push(dur)
                                                if (detail.contentRating) parts.push(detail.contentRating)
                                                if (detail.rating && detail.rating > 0) parts.push("★ " + detail.rating.toFixed(1))
                                                return parts.join("  •  ")
                                            }
                                            color: "#9fb0c4"; font.pixelSize: 14
                                        }

                                        Flow {
                                            Layout.fillWidth: true; spacing: 8
                                            visible: detail && detail.Genre && detail.Genre.length > 0
                                            Repeater {
                                                model: detail ? (detail.Genre || []) : []
                                                delegate: Rectangle {
                                                    width: labelText.implicitWidth + 20; height: 28; radius: 14
                                                    color: "#1a2636"; border.color: "#2a3a50"; border.width: 1
                                                    Text {
                                                        id: labelText
                                                        anchors.centerIn: parent
                                                        text: modelData.tag || ""
                                                        color: "#b4ccde"; font.pixelSize: 12
                                                    }
                                                }
                                            }
                                        }

                                        Text {
                                            visible: detail && detail.Director && detail.Director.length > 0
                                            text: {
                                                if (!detail || !detail.Director) return ""
                                                var names = []
                                                for (var i = 0; i < detail.Director.length; i++)
                                                    names.push(detail.Director[i].tag)
                                                return "Directed by " + names.join(", ")
                                            }
                                            color: "#9fb0c4"; font.pixelSize: 13
                                            Layout.fillWidth: true; wrapMode: Text.WordWrap
                                        }

                                        Text {
                                            visible: detail && detail.studio && detail.studio.length > 0
                                            text: detail ? detail.studio : ""
                                            color: "#6b7f96"; font.pixelSize: 13
                                        }

                                        Row { spacing: 8
                                            Rectangle {
                                                width: 100; height: 36; radius: 8; color: "#f1b66a"
                                                visible: detail != null
                                                MouseArea {
                                                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                    onClicked: console.log("Play", detail ? detail.rating_key || detail.ratingKey : "")
                                                }
                                                Text {
                                                    anchors.centerIn: parent; color: "#1d1406"; font.pixelSize: 14; font.weight: Font.DemiBold
                                                    text: "▶  Play"
                                                }
                                            }
                                            Rectangle {
                                                width: 36; height: 36; radius: 8; color: "#1c2633"
                                                border.color: "#2c3949"; border.width: 1; visible: detail != null
                                                MouseArea {
                                                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                    onClicked: console.log("Watched", detail ? detail.rating_key || detail.ratingKey : "")
                                                }
                                                Text {
                                                    anchors.centerIn: parent; text: "✓"; color: "#dfe6ef"; font.pixelSize: 16
                                                }
                                            }
                                            Rectangle {
                                                width: 36; height: 36; radius: 8; color: "#1c2633"
                                                border.color: "#2c3949"; border.width: 1; visible: detail != null
                                                MouseArea {
                                                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                    onClicked: console.log("More", detail ? detail.rating_key || detail.ratingKey : "")
                                                }
                                                Text {
                                                    anchors.centerIn: parent; text: "⋯"; color: "#dfe6ef"; font.pixelSize: 16
                                                }
                                            }
                                        }

                                        Text {
                                            visible: detail && detail.summary && detail.summary.length > 0
                                            text: detail ? detail.summary : ""
                                            color: "#8b9bb5"; font.pixelSize: 13
                                            Layout.fillWidth: true; wrapMode: Text.WordWrap
                                            maximumLineCount: 6; elide: Text.ElideRight
                                            Layout.topMargin: 4
                                        }
                                    }
                                }

                                // Cast & Crew
                                ColumnLayout {
                                    visible: detail && ((detail.Role && detail.Role.length > 0) || (detail.Director && detail.Director.length > 0))
                                    Layout.fillWidth: true; spacing: 12
                                    Text {
                                        text: "Cast & Crew"; color: "#eef2f7"; font.pixelSize: 18; font.weight: Font.DemiBold
                                    }
                                    Flickable {
                                        Layout.fillWidth: true; Layout.preferredHeight: 160
                                        contentWidth: castRow.implicitWidth; contentHeight: 160
                                        clip: true; interactive: true
                                        Row {
                                            id: castRow; spacing: 14
                                            Repeater {
                                                model: {
                                                    var list = []
                                                    if (detail && detail.Director) {
                                                        for (var i = 0; i < detail.Director.length; i++)
                                                            list.push({ tag: detail.Director[i].tag, role: "Director", thumb: detail.Director[i].thumb || "" })
                                                    }
                                                    if (detail && detail.Role) {
                                                        for (var i = 0; i < Math.min(detail.Role.length, 15); i++)
                                                            list.push({ tag: detail.Role[i].tag, role: detail.Role[i].role || "", thumb: detail.Role[i].thumb || "" })
                                                    }
                                                    return list
                                                }
                                                delegate: Item {
                                                    width: 80; height: 150
                                                    Rectangle {
                                                        anchors.top: parent.top; anchors.horizontalCenter: parent.horizontalCenter
                                                        width: 70; height: 70; radius: 35; color: "#1a2331"
                                                        border.color: "#2a3545"; border.width: 1; clip: true
                                                        Image {
                                                            anchors.fill: parent
                                                            source: modelData.thumb ? plexImageUrl(modelData.thumb, 140, 140) : ""
                                                            fillMode: Image.PreserveAspectCrop
                                                            visible: modelData.thumb && modelData.thumb.length > 0
                                                        }
                                                        Text {
                                                            anchors.centerIn: parent
                                                            text: modelData.tag ? modelData.tag.charAt(0).toUpperCase() : "?"
                                                            color: "#5a6b7f"; font.pixelSize: 24; font.weight: Font.DemiBold
                                                            visible: !modelData.thumb || modelData.thumb.length === 0
                                                        }
                                                    }
                                                    Text {
                                                        anchors.top: parent.top; anchors.topMargin: 78
                                                        anchors.horizontalCenter: parent.horizontalCenter
                                                        text: modelData.tag || ""; color: "#dbe3ed"; font.pixelSize: 11
                                                        elide: Text.ElideRight; maximumLineCount: 2; wrapMode: Text.WordWrap
                                                        width: 76; horizontalAlignment: Text.AlignHCenter
                                                    }
                                                    Text {
                                                        anchors.top: parent.top; anchors.topMargin: 112
                                                        anchors.horizontalCenter: parent.horizontalCenter
                                                        text: modelData.role || ""; color: "#6b7f96"; font.pixelSize: 10
                                                        elide: Text.ElideRight; maximumLineCount: 1
                                                        width: 76; horizontalAlignment: Text.AlignHCenter
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                // Media info
                                ColumnLayout {
                                    visible: detail && detail.Media && detail.Media.length > 0
                                    Layout.fillWidth: true; spacing: 12
                                    Text {
                                        text: "Media Info"; color: "#eef2f7"; font.pixelSize: 18; font.weight: Font.DemiBold
                                    }
                                    Flow {
                                        Layout.fillWidth: true; spacing: 8
                                        Repeater {
                                            model: {
                                                if (!detail || !detail.Media) return []
                                                var tags = []
                                                var m = detail.Media[0]
                                                if (m.videoResolution) tags.push({ tag: m.videoResolution, type: "video" })
                                                if (m.videoCodec) tags.push({ tag: m.videoCodec.toUpperCase(), type: "video" })
                                                if (m.audioCodec) tags.push({ tag: m.audioCodec.toUpperCase(), type: "audio" })
                                                if (m.audioChannels) tags.push({ tag: m.audioChannels + " ch", type: "audio" })
                                                if (m.Part && m.Part.length > 0 && m.Part[0].Stream) {
                                                    var subs = []
                                                    for (var s = 0; s < m.Part[0].Stream.length; s++) {
                                                        var stream = m.Part[0].Stream[s]
                                                        if (stream.streamType === 3 && stream.title)
                                                            subs.push(stream.title)
                                                    }
                                                    if (subs.length > 0) tags.push({ tag: "Sub: " + subs.join(", "), type: "sub" })
                                                }
                                                return tags
                                            }
                                            delegate: Rectangle {
                                                height: 26; radius: 6
                                                width: tagText.implicitWidth + 16
                                                color: modelData.type === "video" ? "#16202e" : (modelData.type === "audio" ? "#1e2218" : "#1e1a22")
                                                border.color: modelData.type === "video" ? "#2a3a50" : (modelData.type === "audio" ? "#3a4020" : "#2a2036")
                                                border.width: 1
                                                Text {
                                                    id: tagText
                                                    anchors.centerIn: parent
                                                    text: modelData.tag; color: "#b4c4d6"; font.pixelSize: 11
                                                }
                                            }
                                        }
                                    }
                                }

                                // More Like This
                                ColumnLayout {
                                    visible: sourceKey.length > 0
                                    Layout.fillWidth: true; spacing: 14
                                    Text {
                                        text: "More Like This"
                                        color: "#eef2f7"; font.pixelSize: 18; font.weight: Font.DemiBold
                                    }
                                    Flickable {
                                        Layout.fillWidth: true; Layout.preferredHeight: 200
                                        contentWidth: relatedRow.implicitWidth; contentHeight: 200
                                        clip: true; interactive: true
                                        Row {
                                            id: relatedRow; spacing: 16
                                            Repeater {
                                                model: {
                                                    if (!sourceKey) return []
                                                    for (var i = 0; i < appWindow.hubData.length; i++) {
                                                        var hub = appWindow.hubData[i]
                                                        if (hub.title && hub.title.toLowerCase().includes(sourceKey.toLowerCase()))
                                                            return hub.items || []
                                                    }
                                                    return []
                                                }
                                                delegate: posterCardDelegate
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                }
            }
        }
    }
