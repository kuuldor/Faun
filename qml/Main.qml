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
        appState.startDeviceLogin()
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

    property bool isAuthenticated: appState.authToken.length > 0

    function plexImageUrl(path, width, height) {
        if (!path || !appState.serverUrl || !appState.authToken) return ""
        var base = appState.serverUrl.replace(/\/+$/, "")
        var dims = ""
        if (width > 0 || height > 0) dims = "&width=" + width + "&height=" + height
        return base + "/photo/:/transcode?url=" + encodeURIComponent(path) + dims + "&X-Plex-Token=" + encodeURIComponent(appState.authToken)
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

    function navigateTo(view) {
        if (view === "home") {
            if (stackView.depth > 1) stackView.pop(null)
        } else if (view === "library") {
            stackView.push(libraryPage)
        } else if (view === "search") {
            stackView.push(searchPage)
        } else if (view === "settings") {
            appState.fetchServers()
            stackView.push(settingsPage)
        } else if (view === "hubdetail") {
            stackView.push(hubDetailPage)
        }
    }

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#0b0f14" }
            GradientStop { position: 0.45; color: "#0f151f" }
            GradientStop { position: 1.0; color: "#0b0f14" }
        }
    }

    Rectangle {
        id: halo
        width: 900; height: 900; radius: 450
        anchors.top: parent.top; anchors.right: parent.right
        anchors.topMargin: -320; anchors.rightMargin: -260
        color: "#121a27"; opacity: 0.7
    }
    Rectangle {
        id: glow
        width: 520; height: 520; radius: 260
        anchors.left: parent.left; anchors.top: parent.top
        anchors.leftMargin: -200; anchors.topMargin: 80
        color: "#0d1f2a"; opacity: 0.6
    }

    RowLayout {
        anchors.fill: parent; spacing: 0

        Rectangle {
            id: railNav
            Layout.preferredWidth: 110; Layout.fillHeight: true
            color: "#0a0f15"
            border.color: "#141b24"; border.width: 1

            ColumnLayout {
                anchors.fill: parent; anchors.margins: 18; spacing: 18

                Rectangle {
                    Layout.fillWidth: true; Layout.preferredHeight: 44; radius: 12
                    color: "#1b2533"
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left; anchors.leftMargin: 14
                        text: "Faun"; color: "#f1b66a"; font.pixelSize: 18; font.weight: Font.Bold
                    }
                }

                ColumnLayout { spacing: 10
                    Repeater {
                        model: [
                            { label: "Home", view: "home" },
                            { label: "Library", view: "library" },
                            { label: "Search", view: "search" },
                            { label: "Settings", view: "settings" }
                        ]
                        delegate: Rectangle {
                            Layout.fillWidth: true; Layout.preferredHeight: 40; radius: 12
                            color: {
                                var current = stackView.currentItem ? stackView.currentItem.objectName : ""
                                if (modelData.view === "home" && (!current || current === "")) return "#1e2b3d"
                                if (current === modelData.view + "Page") return "#1e2b3d"
                                return "#10161f"
                            }
                            MouseArea {
                                anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: appWindow.navigateTo(modelData.view)
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left; anchors.leftMargin: 14
                                color: {
                                    var current = stackView.currentItem ? stackView.currentItem.objectName : ""
                                    var active = (modelData.view === "home" && (!current || current === "")) ||
                                                 (current === modelData.view + "Page")
                                    return active ? "#f2f5f9" : "#8b9bb5"
                                }
                                font.pixelSize: 13; font.weight: Font.Medium
                                text: modelData.label
                            }
                        }
                    }
                }

                Item { Layout.fillHeight: true }
            }
        }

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
                            Layout.preferredHeight: 280; Layout.fillWidth: true
                            Layout.leftMargin: 32; Layout.rightMargin: 32
                            radius: 26; color: "#192536"

                            Rectangle {
                                anchors.fill: parent; radius: 26
                                gradient: Gradient {
                                    GradientStop { position: 0.0; color: "#1c2c3d" }
                                    GradientStop { position: 0.6; color: "#111a26" }
                                    GradientStop { position: 1.0; color: "#0c1118" }
                                }
                            }

                            Rectangle {
                                anchors.left: parent.left; anchors.bottom: parent.bottom; anchors.right: parent.right
                                height: 120; radius: 26; color: "#0b0f14"; opacity: 0.6
                            }

                            Column {
                                anchors.left: parent.left; anchors.leftMargin: 28
                                anchors.bottom: parent.bottom; anchors.bottomMargin: 28
                                spacing: 10

                                Text {
                                    text: appWindow.heroItem ? appWindow.heroItem.title : "Welcome to Faun"
                                    color: "#f2f5f9"; font.pixelSize: 30; font.weight: Font.DemiBold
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
                                        width: 120; height: 40; radius: 12; color: "#f1b66a"
                                        MouseArea {
                                            anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                            onClicked: if (appWindow.heroItem) console.log("Play", appWindow.heroItem.rating_key)
                                        }
                                        Text {
                                            anchors.centerIn: parent; color: "#1d1406"; font.pixelSize: 14; font.weight: Font.DemiBold
                                            text: "Play"
                                        }
                                    }
                                    Rectangle {
                                        width: 120; height: 40; radius: 12; color: "#1c2633"
                                        border.color: "#2c3949"; border.width: 1
                                        MouseArea {
                                            anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                            onClicked: if (appWindow.heroItem) console.log("Details", appWindow.heroItem.rating_key)
                                        }
                                        Text {
                                            anchors.centerIn: parent; color: "#dfe6ef"; font.pixelSize: 14
                                            text: "Details"
                                        }
                                    }
                                }
                            }

                            VideoSurface {
                                id: previewSurface
                                width: 300; height: 170
                                anchors.right: parent.right; anchors.bottom: parent.bottom
                                anchors.rightMargin: 28; anchors.bottomMargin: 24
                            }

                            Rectangle {
                                width: 260; radius: 18
                                color: "#0f1621"; border.color: "#243041"; border.width: 1
                                anchors.top: parent.top; anchors.right: parent.right
                                anchors.topMargin: 22; anchors.rightMargin: 24

                                states: [
                                    State {
                                        name: "loggedOut"
                                        when: !appWindow.isAuthenticated
                                        PropertyChanges { target: authPanel; height: 170; opacity: 1.0 }
                                    },
                                    State {
                                        name: "loggedIn"
                                        when: appWindow.isAuthenticated
                                        PropertyChanges { target: authPanel; height: 70; opacity: 1.0 }
                                    }
                                ]

                                Column {
                                    id: authPanel
                                    anchors.left: parent.left; anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.leftMargin: 14; anchors.rightMargin: 14; anchors.topMargin: 14
                                    spacing: 10
                                    clip: true

                                    Text {
                                        text: "Plex Login"
                                        color: "#e6edf6"; font.pixelSize: 14; font.weight: Font.DemiBold
                                    }

                                    Text {
                                        text: appState.loginStatus
                                        color: "#9fb0c4"; font.pixelSize: 12; wrapMode: Text.Wrap
                                    }

                                    Text {
                                        visible: !appWindow.isAuthenticated
                                        text: appState.loginCode.length > 0 ? "Code: " + appState.loginCode : ""
                                        color: "#f1b66a"; font.pixelSize: 13; font.weight: Font.DemiBold
                                    }

                                    Text {
                                        visible: appWindow.isAuthenticated
                                        text: "Connected — " + appState.serverUrl.substring(0, 40)
                                        color: "#7eb87e"; font.pixelSize: 11; elide: Text.ElideMiddle
                                    }

                                    Row {
                                        spacing: 10; visible: !appWindow.isAuthenticated
                                        Rectangle {
                                            width: 96; height: 32; radius: 10; color: "#1c2633"
                                            border.color: "#2c3949"; border.width: 1
                                            MouseArea {
                                                anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                onClicked: appState.startDeviceLogin()
                                            }
                                            Text {
                                                anchors.centerIn: parent; text: "Get Code"; color: "#dfe6ef"; font.pixelSize: 12
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        Repeater {
                            model: appWindow.hubData
                            delegate: ColumnLayout {
                                Layout.fillWidth: true
                                Layout.leftMargin: 32; Layout.rightMargin: 32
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
                                                appState.selectHub(index)
                                                appWindow.navigateTo("hubdetail")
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
                                            delegate: Item {
                                                width: 120; height: 190
                                                Rectangle {
                                                    id: card
                                                    anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                                                    height: 170; radius: 16; color: "#1a2331"
                                                    border.color: "#2a3545"; border.width: 1
                                                    clip: true

                                                    Image {
                                                        anchors.fill: parent
                                                        source: appWindow.plexImageUrl(modelData.thumb, 240, 360)
                                                        fillMode: Image.PreserveAspectCrop
                                                        visible: modelData.thumb && modelData.thumb.length > 0
                                                    }

                                                    Rectangle {
                                                        width: parent.width; height: 36
                                                        anchors.bottom: parent.bottom; radius: 16
                                                        color: "#0f141b"; opacity: 0.65
                                                    }
                                                    Text {
                                                        anchors.left: parent.left; anchors.bottom: parent.bottom
                                                        anchors.leftMargin: 10; anchors.bottomMargin: 10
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
                                                        onClicked: console.log("Item", modelData.title, modelData.rating_key)
                                                    }
                                                }
                                                Text {
                                                    anchors.top: card.bottom; anchors.topMargin: 8
                                                    anchors.left: parent.left; anchors.right: parent.right
                                                    text: modelData.title || ""; color: "#b8c4d2"; font.pixelSize: 12
                                                    elide: Text.ElideRight; maximumLineCount: 2; wrapMode: Text.WordWrap
                                                }
                                            }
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
                id: libraryPage
                Rectangle {
                    objectName: "libraryPage"
                    anchors.fill: parent; color: "transparent"

                    Flickable {
                        anchors.fill: parent
                        contentWidth: width; contentHeight: libraryColumn.implicitHeight + 40
                        clip: true

                        ColumnLayout {
                            id: libraryColumn
                            anchors.left: parent.left; anchors.right: parent.right; anchors.margins: 32
                            anchors.top: parent.top; anchors.topMargin: 26
                            spacing: 24

                            RowLayout {
                                Layout.fillWidth: true
                                Rectangle {
                                    width: 80; height: 36; radius: 10; color: "#1c2633"
                                    border.color: "#2c3949"; border.width: 1
                                    MouseArea {
                                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: stackView.pop()
                                    }
                                    Text {
                                        anchors.centerIn: parent; text: "< Back"; color: "#dfe6ef"; font.pixelSize: 13
                                    }
                                }
                                Text {
                                    text: "Library"; color: "#eef2f7"; font.pixelSize: 26; font.weight: Font.DemiBold
                                }
                                Item { Layout.fillWidth: true }
                            }

                            Text {
                                visible: appWindow.hubData.length === 0
                                text: "No libraries found. Sign in and connect to a server first."
                                color: "#6b7f96"; font.pixelSize: 14
                                Layout.fillWidth: true; wrapMode: Text.WordWrap
                            }

                            Repeater {
                                model: appWindow.hubData
                                delegate: Rectangle {
                                    Layout.fillWidth: true; Layout.preferredHeight: 56; radius: 14
                                    color: "#0f1621"; border.color: "#243041"; border.width: 1

                                    RowLayout {
                                        anchors.fill: parent; anchors.margins: 16; spacing: 14
                                        Text {
                                            text: modelData.title; color: "#e6edf6"; font.pixelSize: 16; font.weight: Font.DemiBold
                                        }
                                        Text {
                                            text: modelData.items.length + " items"; color: "#6b7f96"; font.pixelSize: 13
                                        }
                                        Item { Layout.fillWidth: true }
                                        Text {
                                            text: ">"; color: "#9fb0c4"; font.pixelSize: 18
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            appState.selectHub(index)
                                            appWindow.navigateTo("hubdetail")
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Component {
                id: searchPage
                Rectangle {
                    objectName: "searchPage"
                    anchors.fill: parent; color: "transparent"

                    Flickable {
                        anchors.fill: parent
                        contentWidth: width; contentHeight: searchColumn.implicitHeight + 40
                        clip: true

                        ColumnLayout {
                            id: searchColumn
                            anchors.left: parent.left; anchors.right: parent.right; anchors.margins: 32
                            anchors.top: parent.top; anchors.topMargin: 26
                            spacing: 24

                            RowLayout {
                                Layout.fillWidth: true
                                Rectangle {
                                    width: 80; height: 36; radius: 10; color: "#1c2633"
                                    border.color: "#2c3949"; border.width: 1
                                    MouseArea {
                                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: stackView.pop()
                                    }
                                    Text {
                                        anchors.centerIn: parent; text: "< Back"; color: "#dfe6ef"; font.pixelSize: 13
                                    }
                                }
                                Text {
                                    text: "Search"; color: "#eef2f7"; font.pixelSize: 26; font.weight: Font.DemiBold
                                }
                                Item { Layout.fillWidth: true }
                            }

                            TextField {
                                id: searchField
                                Layout.fillWidth: true; Layout.preferredHeight: 48
                                placeholderText: "Search your library..."
                                background: Rectangle {
                                    radius: 12; color: "#101720"; border.color: "#273244"; border.width: 1
                                }
                                color: "#dbe3ed"; font.pixelSize: 15; padding: 14
                            }

                            Text {
                                text: "Search functionality coming soon."
                                color: "#6b7f96"; font.pixelSize: 14
                            }
                        }
                    }
                }
            }

            Component {
                id: hubDetailPage
                Rectangle {
                    objectName: "hubDetailPage"
                    anchors.fill: parent; color: "transparent"

                    property var hubData: {
                        try { return JSON.parse(appState.currentHubJson) } catch (e) { return null }
                    }

                    ColumnLayout {
                        anchors.fill: parent; anchors.margins: 32; spacing: 20

                        RowLayout {
                            Layout.fillWidth: true
                            Rectangle {
                                width: 80; height: 36; radius: 10; color: "#1c2633"
                                border.color: "#2c3949"; border.width: 1
                                MouseArea {
                                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: stackView.pop()
                                }
                                Text {
                                    anchors.centerIn: parent; text: "< Back"; color: "#dfe6ef"; font.pixelSize: 13
                                }
                            }
                            Text {
                                text: hubData ? hubData.title : "Loading..."
                                color: "#eef2f7"; font.pixelSize: 26; font.weight: Font.DemiBold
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
                                        border.color: "#2a3545"; border.width: 1
                                        clip: true

                                        Image {
                                            anchors.fill: parent
                                            source: appWindow.plexImageUrl(modelData.thumb, 280, 420)
                                            fillMode: Image.PreserveAspectCrop
                                            visible: modelData.thumb && modelData.thumb.length > 0
                                        }

                                        Rectangle {
                                            width: parent.width; height: 42; anchors.bottom: parent.bottom; radius: 16
                                            color: "#0f141b"; opacity: 0.7
                                        }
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
                                            onClicked: console.log("Item", modelData.title, modelData.rating_key)
                                        }
                                    }
                                    Column {
                                        anchors.top: posterCard.bottom; anchors.topMargin: 8
                                        anchors.left: posterCard.left; anchors.right: posterCard.right
                                        spacing: 4
                                        Text {
                                            text: modelData.title || ""; color: "#dbe3ed"; font.pixelSize: 13
                                            elide: Text.ElideRight; maximumLineCount: 2; wrapMode: Text.WordWrap
                                            width: parent.width
                                        }
                                        Text {
                                            text: appWindow.formatDuration(modelData.duration_ms)
                                            color: "#6b7f96"; font.pixelSize: 11
                                            visible: modelData.duration_ms > 0
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Component {
                id: settingsPage
                Rectangle {
                    objectName: "settingsPage"
                    anchors.fill: parent; color: "transparent"

                    Flickable {
                        anchors.fill: parent
                        contentWidth: width; contentHeight: settingsColumn.implicitHeight + 40
                        clip: true

                        ColumnLayout {
                            id: settingsColumn
                            anchors.left: parent.left; anchors.right: parent.right; anchors.margins: 32
                            anchors.top: parent.top; anchors.topMargin: 26
                            spacing: 24

                            RowLayout {
                                Layout.fillWidth: true
                                Rectangle {
                                    width: 80; height: 36; radius: 10; color: "#1c2633"
                                    border.color: "#2c3949"; border.width: 1
                                    MouseArea {
                                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: stackView.pop()
                                    }
                                    Text {
                                        anchors.centerIn: parent; text: "< Back"; color: "#dfe6ef"; font.pixelSize: 13
                                    }
                                }
                                Text {
                                    text: "Settings"; color: "#eef2f7"; font.pixelSize: 26; font.weight: Font.DemiBold
                                }
                                Item { Layout.fillWidth: true }
                            }

                            ColumnLayout {
                                spacing: 14
                                Text { text: "Account"; color: "#eef2f7"; font.pixelSize: 18; font.weight: Font.DemiBold }

                                Rectangle {
                                    Layout.fillWidth: true; Layout.preferredHeight: 1; color: "#1c2633"
                                }

                                Text {
                                    text: "Status: " + appState.loginStatus
                                    color: appWindow.isAuthenticated ? "#7eb87e" : "#9fb0c4"; font.pixelSize: 14
                                }

                                Rectangle {
                                    Layout.fillWidth: true; Layout.preferredHeight: 44; radius: 12; color: "#0f1621"
                                    border.color: "#243041"; border.width: 1
                                    RowLayout {
                                        anchors.fill: parent; anchors.margins: 14; spacing: 12
                                        Text { text: "Token:"; color: "#9fb0c4"; font.pixelSize: 13 }
                                        Text {
                                            text: appState.authToken.length > 0 ? appState.authToken.substring(0, 20) + "..." : "—"
                                            color: "#e6edf6"; font.pixelSize: 13
                                            Layout.fillWidth: true; elide: Text.ElideMiddle
                                        }
                                    }
                                }

                                Row { spacing: 10
                                    Rectangle {
                                        width: 120; height: 36; radius: 10; color: "#1c2633"
                                        border.color: "#2c3949"; border.width: 1
                                        MouseArea {
                                            anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                            onClicked: appState.startDeviceLogin()
                                        }
                                        Text {
                                            anchors.centerIn: parent; text: "Re-auth"; color: "#dfe6ef"; font.pixelSize: 13
                                        }
                                    }
                                }
                            }

                            ColumnLayout {
                                spacing: 14
                                Text { text: "Servers"; color: "#eef2f7"; font.pixelSize: 18; font.weight: Font.DemiBold }

                                Rectangle {
                                    Layout.fillWidth: true; Layout.preferredHeight: 1; color: "#1c2633"
                                }

                                RowLayout { spacing: 14
                                    TextField {
                                        id: manualServerField
                                        Layout.fillWidth: true
                                        text: appState.serverUrl
                                        placeholderText: "Manual server URL (http://host:32400)"
                                        onEditingFinished: appState.serverUrl = text
                                        background: Rectangle {
                                            radius: 10; color: "#101720"; border.color: "#273244"; border.width: 1
                                        }
                                        color: "#dbe3ed"; font.pixelSize: 13; padding: 10
                                    }
                                    Rectangle {
                                        width: 100; height: 40; radius: 10; color: "#f1b66a"
                                        MouseArea {
                                            anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (manualServerField.text.length > 0) {
                                                    appState.serverUrl = manualServerField.text
                                                    appState.refreshHubs()
                                                    stackView.pop()
                                                }
                                            }
                                        }
                                        Text {
                                            anchors.centerIn: parent; text: "Connect"; color: "#1d1406"
                                            font.pixelSize: 13; font.weight: Font.DemiBold
                                        }
                                    }
                                }

                                Rectangle {
                                    width: 120; height: 36; radius: 10; color: "#1c2633"
                                    border.color: "#2c3949"; border.width: 1
                                    MouseArea {
                                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: appState.fetchServers()
                                    }
                                    Text {
                                        anchors.centerIn: parent; text: "Refresh list"; color: "#dfe6ef"; font.pixelSize: 13
                                    }
                                }

                                Text {
                                    visible: appWindow.serverList.length === 0
                                    text: "No servers discovered. Enter a URL manually above."
                                    color: "#6b7f96"; font.pixelSize: 13
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true; spacing: 8
                                    visible: appWindow.serverList.length > 0

                                    Repeater {
                                        model: appWindow.serverList
                                        delegate: Rectangle {
                                            Layout.fillWidth: true; Layout.preferredHeight: 52; radius: 12
                                            color: appState.serverUrl === modelData.uri ? "#1a2d3d" : "#0f1621"
                                            border.color: appState.serverUrl === modelData.uri ? "#3d5a80" : "#243041"
                                            border.width: 1

                                            RowLayout {
                                                anchors.fill: parent; anchors.margins: 14; spacing: 14
                                                ColumnLayout { spacing: 4
                                                    Text {
                                                        text: modelData.name; color: "#e6edf6"; font.pixelSize: 14; font.weight: Font.DemiBold
                                                    }
                                                    Text {
                                                        text: modelData.uri; color: "#6b7f96"; font.pixelSize: 11
                                                        elide: Text.ElideMiddle; Layout.fillWidth: true
                                                    }
                                                }
                                                Item { Layout.fillWidth: true }
                                                Rectangle {
                                                    width: 80; height: 32; radius: 10
                                                    color: appState.serverUrl === modelData.uri ? "#3d5a80" : "#f1b66a"
                                                    MouseArea {
                                                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                        onClicked: {
                                                            appState.serverUrl = modelData.uri
                                                            appState.refreshHubs()
                                                            stackView.pop()
                                                        }
                                                    }
                                                    Text {
                                                        anchors.centerIn: parent
                                                        text: appState.serverUrl === modelData.uri ? "Selected" : "Connect"
                                                        color: appState.serverUrl === modelData.uri ? "#c0d0e6" : "#1d1406"
                                                        font.pixelSize: 12; font.weight: Font.DemiBold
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
    }
}
