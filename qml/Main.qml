import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import com.faun.app 1.0
import "pages"

ApplicationWindow {
    id: appWindow
    width: 1400
    height: 820
    visible: true
    title: "Faun"

    palette.window: "#0b0f14"
    palette.text: "#e6ebf2"

    AppState { id: appState }

    Component.onCompleted: appState.trySavedAuth()

    Timer {
        interval: 5000
        repeat: true
        running: appState.loginCode.length > 0 && appState.loginStatus.includes("Enter code")
        onTriggered: appState.pollDeviceLogin()
    }

    property var hubData: {
        try { return JSON.parse(appState.hubDataJson) } catch (e) { return [] }
    }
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
    property var navigationItems: {
        try {
            var items = JSON.parse(appState.navigationItemsJson)
            if (items && items.length > 0)
                return items
        } catch (e) {}
        return sections
    }
    property int lastSectionTabIndex: 0
    property bool hasPlexToken: appState.authToken.length > 0
    property var searchResults: {
        try { return JSON.parse(appState.searchResultsJson) } catch (e) { return [] }
    }
    property bool isAuthenticated: hasPlexToken && appState.serverUrl.length > 0 && appState.loginStatus === "Connected"
    property bool leftPanelOpen: true
    property int historyDepth: 0
    property var stateContext: appState
    property real uiScale: appState.uiScale

    function sp(px) {
        return Math.max(1, Math.round(px * uiScale))
    }

    function dp(px) {
        return Math.max(1, Math.round(px * uiScale))
    }

    function sectionIconType(section) {
        var type = (section.type || section.librarySectionType || "").toString().toLowerCase()
        var agent = (section.agent || section.scanner || "").toString().toLowerCase()
        var title = (section.title || "").toString().toLowerCase()
        if (type.indexOf("video") >= 0 || agent.indexOf("video") >= 0 || title.indexOf("video") >= 0)
            return "video"
        if (type.indexOf("movie") >= 0 || title.indexOf("movie") >= 0)
            return "film"
        if (type.indexOf("show") >= 0 || title.indexOf("tv") >= 0 || title.indexOf("show") >= 0)
            return "tv"
        if (type.indexOf("artist") >= 0 || type.indexOf("music") >= 0 || title.indexOf("music") >= 0)
            return "music"
        if (type.indexOf("photo") >= 0 || title.indexOf("photo") >= 0)
            return "photo"
        return "library"
    }

    function paintSidebarIcon(ctx, iconType, width, height, color) {
        ctx.reset()
        ctx.clearRect(0, 0, width, height)
        ctx.strokeStyle = color
        ctx.fillStyle = color
        ctx.lineWidth = Math.max(1.6, dp(1.6))
        ctx.lineCap = "round"
        ctx.lineJoin = "round"

        var w = width
        var h = height
        var p = Math.max(2, Math.round(width * 0.12))

        if (iconType === "home") {
            ctx.beginPath()
            ctx.moveTo(w * 0.15, h * 0.48)
            ctx.lineTo(w * 0.50, h * 0.18)
            ctx.lineTo(w * 0.85, h * 0.48)
            ctx.lineTo(w * 0.85, h * 0.86)
            ctx.lineTo(w * 0.62, h * 0.86)
            ctx.lineTo(w * 0.62, h * 0.62)
            ctx.lineTo(w * 0.38, h * 0.62)
            ctx.lineTo(w * 0.38, h * 0.86)
            ctx.lineTo(w * 0.15, h * 0.86)
            ctx.closePath()
            ctx.stroke()
            return
        }

        if (iconType === "film") {
            ctx.strokeRect(w * 0.18, h * 0.14, w * 0.64, h * 0.72)
            ctx.beginPath()
            ctx.moveTo(w * 0.32, h * 0.14)
            ctx.lineTo(w * 0.32, h * 0.86)
            ctx.moveTo(w * 0.68, h * 0.14)
            ctx.lineTo(w * 0.68, h * 0.86)
            ctx.moveTo(w * 0.32, h * 0.50)
            ctx.lineTo(w * 0.68, h * 0.50)
            ctx.stroke()
            for (var i = 0; i < 4; i++) {
                var y = h * (0.22 + i * 0.17)
                ctx.fillRect(w * 0.22, y, p, p)
                ctx.fillRect(w * 0.72, y, p, p)
            }
            return
        }

        if (iconType === "tv") {
            ctx.strokeRect(w * 0.18, h * 0.20, w * 0.64, h * 0.48)
            ctx.beginPath()
            ctx.moveTo(w * 0.50, h * 0.68)
            ctx.lineTo(w * 0.50, h * 0.82)
            ctx.moveTo(w * 0.34, h * 0.82)
            ctx.lineTo(w * 0.66, h * 0.82)
            ctx.stroke()
            return
        }

        if (iconType === "video") {
            ctx.strokeRect(w * 0.16, h * 0.30, w * 0.46, h * 0.38)
            ctx.beginPath()
            ctx.moveTo(w * 0.62, h * 0.40)
            ctx.lineTo(w * 0.84, h * 0.28)
            ctx.lineTo(w * 0.84, h * 0.70)
            ctx.lineTo(w * 0.62, h * 0.58)
            ctx.closePath()
            ctx.stroke()
            return
        }

        if (iconType === "music") {
            ctx.beginPath()
            ctx.moveTo(w * 0.25, h * 0.18)
            ctx.lineTo(w * 0.25, h * 0.66)
            ctx.moveTo(w * 0.75, h * 0.18)
            ctx.lineTo(w * 0.75, h * 0.66)
            ctx.moveTo(w * 0.25, h * 0.18)
            ctx.lineTo(w * 0.75, h * 0.18)
            ctx.moveTo(w * 0.25, h * 0.38)
            ctx.lineTo(w * 0.75, h * 0.38)
            ctx.stroke()
            ctx.beginPath()
            ctx.ellipse(w * 0.07, h * 0.70, w * 0.14, h * 0.10, -0.25, 0, Math.PI * 2)
            ctx.stroke()
            ctx.ellipse(w * 0.57, h * 0.70, w * 0.14, h * 0.10, -0.25, 0, Math.PI * 2)
            ctx.stroke()
            ctx.beginPath()
            ctx.moveTo(w * 0.19, h * 0.68)
            ctx.lineTo(w * 0.25, h * 0.66)
            ctx.moveTo(w * 0.69, h * 0.68)
            ctx.lineTo(w * 0.75, h * 0.66)
            ctx.stroke()
            return
        }

        if (iconType === "photo") {
            ctx.strokeRect(w * 0.16, h * 0.22, w * 0.68, h * 0.56)
            ctx.beginPath()
            ctx.arc(w * 0.64, h * 0.36, w * 0.06, 0, Math.PI * 2)
            ctx.stroke()
            ctx.beginPath()
            ctx.moveTo(w * 0.22, h * 0.72)
            ctx.lineTo(w * 0.40, h * 0.54)
            ctx.lineTo(w * 0.52, h * 0.64)
            ctx.lineTo(w * 0.62, h * 0.52)
            ctx.lineTo(w * 0.78, h * 0.72)
            ctx.stroke()
            return
        }

        ctx.beginPath()
        for (var l = 0; l < 3; l++) {
            var ly = h * (0.28 + l * 0.22)
            ctx.moveTo(w * 0.30, ly)
            ctx.lineTo(w * 0.82, ly)
            ctx.fillRect(w * 0.18, ly - p / 2, p, p)
        }
        ctx.stroke()
    }

    function isHomeSelected() {
        return stackView.currentItem && stackView.currentItem.objectName === "homePage"
    }

    function isSectionSelected(sectionKey) {
        return stackView.currentItem
            && stackView.currentItem.objectName === "sectionDetailPage"
            && stackView.currentItem.sectionKey === sectionKey
    }

    function isNavigationSelected(item) {
        if (!item)
            return false
        if ((item.kind || "librarySection") === "librarySection")
            return isSectionSelected(item.sectionKey || item.key || "")
        return stackView.currentItem
            && stackView.currentItem.objectName === "providerDetailPage"
            && JSON.stringify(stackView.currentItem.navigationItem || {}) === JSON.stringify(item || {})
    }

    function openNavigationItem(item) {
        if (!item)
            return
        var kind = item.kind || "librarySection"
        if (kind === "librarySection") {
            navigateTo("sectiondetail", item.sectionKey || item.key || "")
            return
        }
        stackView.push(providerDetailPage, { navigationItem: item }, StackView.Immediate)
    }

    function goHome() {
        if (playerOverlay.visible) playerOverlay.close()
        stackView.clear(StackView.Immediate)
        stackView.push(homePage, {}, StackView.Immediate)
    }

    function goBack() {
        var item = stackView.currentItem
        if (item && item.handleBack && item.handleBack())
            return
        if (stackView.depth <= 1)
            return
        if (playerOverlay.visible) playerOverlay.close()
        stackView.pop(StackView.Immediate)
        resumeCurrentPageData()
    }

    function resumeCurrentPageData() {
        var item = stackView.currentItem
        if (!item)
            return

        if (item.objectName === "sectionDetailPage"
                || item.objectName === "hubDetailPage"
                || item.objectName === "searchPage") {
            return
        } else if (item.objectName === "detailRouterPage" && item.ratingKey) {
            appState.showItemDetail(item.ratingKey)
        } else if ((item.objectName === "movieDetailPage"
                || item.objectName === "episodeDetailPage"
                || item.objectName === "trackDetailPage"
                || item.objectName === "photoDetailPage") && item.ratingKey) {
            appState.showItemDetail(item.ratingKey)
        } else if (item.objectName === "showDetailPage" && item.ratingKey) {
            appState.showItemDetail(item.ratingKey)
            item.loadShowChildren()
        } else if (item.objectName === "seasonDetailPage") {
            item.loadSeason()
        } else if (item.objectName === "albumDetailPage") {
            item.loadAlbum()
        } else if (item.objectName === "collectionDetailPage") {
            item.loadCollection()
        } else if (item.objectName === "playlistDetailPage") {
            item.loadPlaylist()
        } else if (item.objectName === "personDetailPage") {
            appState.showPersonDetail(item.person || {})
        } else if (item.objectName === "providerDetailPage") {
            item.loadActivePivot()
        } else if (item.objectName === "providerItemDetailPage") {
            return
        } else if (item.objectName === "settingsPage") {
            appState.fetchServers()
        }
    }

    function navigateTo(view, key) {
        if (view === "persondetail") {
            stackView.push(personDetailPage, { person: key || {} }, StackView.Immediate)
            return
        }

        if (view === "provideritemdetail") {
            stackView.push(providerItemDetailPage, { itemData: key.item || {}, providerIdentifier: key.providerIdentifier || "" }, StackView.Immediate)
            return
        }

        if (view === "settings") {
            appState.fetchServers()
            stackView.push(settingsPage, {}, StackView.Immediate)
        } else if (view === "sectiondetail") {
            if (stackView.currentItem
                    && stackView.currentItem.objectName === "sectionDetailPage"
                    && stackView.currentItem.activeTabIndex !== undefined) {
                lastSectionTabIndex = stackView.currentItem.activeTabIndex
                stackView.currentItem.initialActiveTabIndex = lastSectionTabIndex
                stackView.currentItem.sectionKey = key
                return
            }
            stackView.clear(StackView.Immediate)
            stackView.push(sectionDetailPage, { sectionKey: key, initialActiveTabIndex: lastSectionTabIndex }, StackView.Immediate)
        } else if (view === "hubdetail") {
            appState.selectHub(key)
            stackView.push(hubDetailPage, { hubIndex: key }, StackView.Immediate)
        } else if (view === "itemdetail") {
            var detailKey = key
            var sourceItem = {}
            if (key && typeof key === "object") {
                sourceItem = key.sourceItem || key.item || {}
                detailKey = key.ratingKey || key.rating_key || (sourceItem ? sourceItem.rating_key || sourceItem.ratingKey : "")
            }
            if ((!detailKey || detailKey.length === 0) && sourceItem && Object.keys(sourceItem).length > 0) {
                stackView.push(providerItemDetailPage, { itemData: sourceItem }, StackView.Immediate)
                return
            }
            stackView.push(detailRouterPage, { ratingKey: detailKey || "", sourceItem: sourceItem }, StackView.Immediate)
        } else if (view === "search") {
            appState.performSearch(key)
            stackView.push(searchPage, { searchQuery: key }, StackView.Immediate)
        }
    }

    function showCombinedHub(hub) {
        stackView.push(hubDetailPage, { explicitHubData: hub || null }, StackView.Immediate)
    }

    function replaceDetailPage(itemKind, itemSubtype, key) {
        var routerPage = stackView.currentItem
        var sourceItem = routerPage && routerPage.sourceItem ? routerPage.sourceItem : {}
        if (itemKind === "playable" && itemSubtype === "movie") {
            stackView.replace(routerPage, movieDetailPage, { ratingKey: key }, StackView.Immediate)
        } else if (itemKind === "playable" && itemSubtype === "episode") {
            stackView.replace(routerPage, episodeDetailPage, { ratingKey: key }, StackView.Immediate)
        } else if (itemKind === "playable" && itemSubtype === "track") {
            stackView.replace(routerPage, trackDetailPage, { ratingKey: key }, StackView.Immediate)
        } else if (itemKind === "playable" && itemSubtype === "clip") {
            stackView.replace(routerPage, movieDetailPage, { ratingKey: key }, StackView.Immediate)
        } else if (itemKind === "collection" && itemSubtype === "show") {
            stackView.replace(routerPage, showDetailPage, { ratingKey: key }, StackView.Immediate)
        } else if (itemKind === "collection" && itemSubtype === "season") {
            stackView.replace(routerPage, seasonDetailPage, { seasonKey: key }, StackView.Immediate)
        } else if (itemKind === "collection" && itemSubtype === "album") {
            if (currentDetailIsPhotoAlbum(sourceItem))
                stackView.replace(routerPage, collectionDetailPage, { collectionKey: key, sourceItem: sourceItem }, StackView.Immediate)
            else
                stackView.replace(routerPage, albumDetailPage, { albumKey: key }, StackView.Immediate)
        } else if (itemKind === "collection" && itemSubtype === "photoalbum") {
            stackView.replace(routerPage, collectionDetailPage, { collectionKey: key, sourceItem: sourceItem }, StackView.Immediate)
        } else if (itemKind === "collection" && itemSubtype === "collection") {
            stackView.replace(routerPage, collectionDetailPage, { collectionKey: key, sourceItem: sourceItem }, StackView.Immediate)
        } else if (sourceItemIsPhotoAlbum(sourceItem)) {
            stackView.replace(routerPage, collectionDetailPage, { collectionKey: key, sourceItem: sourceItem }, StackView.Immediate)
        } else if (sourceItemIsPhoto(sourceItem)) {
            stackView.replace(routerPage, photoDetailPage, { ratingKey: key, sourceItem: sourceItem }, StackView.Immediate)
        } else if (itemKind === "person") {
            var person = {}
            try {
                person = JSON.parse(appState.itemDetailJson)
            } catch (e) {
                person = { title: key, rating_key: key, item_subtype: itemSubtype }
            }
            stackView.replace(routerPage, personDetailPage, { person: person }, StackView.Immediate)
        } else if (itemKind === "photo") {
            stackView.replace(routerPage, photoDetailPage, { ratingKey: key, sourceItem: sourceItem }, StackView.Immediate)
        } else if (itemKind === "playlist") {
            stackView.replace(routerPage, playlistDetailPage, { playlistKey: key }, StackView.Immediate)
        } else {
            stackView.replace(routerPage, unknownDetailPage, {}, StackView.Immediate)
        }
    }

    function currentDetailIsPhotoAlbum(sourceItem) {
        try {
            var detail = JSON.parse(appState.itemDetailJson)
            var subtype = (detail.item_subtype || detail.media_type || detail.type || "").toString().toLowerCase()
            var sectionType = (detail.librarySectionType || detail.library_section_type || detail.viewGroup || detail.view_group || "").toString().toLowerCase()
            var sectionTitle = (detail.librarySectionTitle || detail.library_section_title || "").toString().toLowerCase()
            return sourceItemIsPhotoAlbum(sourceItem) || subtype === "photoalbum" || (subtype === "album" && (sectionType.indexOf("photo") >= 0 || sectionTitle.indexOf("photo") >= 0 || currentSectionIsPhotoLibrary()))
        } catch (e) {
            return sourceItemIsPhotoAlbum(sourceItem)
        }
    }

    function sourceItemSubtype(item) {
        if (!item)
            return ""
        return (item.item_subtype || item.media_type || item.type || "").toString().toLowerCase()
    }

    function sourceItemIsPhotoAlbum(item) {
        var subtype = sourceItemSubtype(item)
        if (subtype === "photoalbum" || (subtype === "album" && currentSectionIsPhotoLibrary()))
            return true
        if (subtype === "photo" && currentSectionIsPhotoLibrary()) {
            var key = (item.key || "").toString()
            return key.indexOf("/children") >= 0
        }
        return false
    }

    function sourceItemIsPhoto(item) {
        var subtype = sourceItemSubtype(item)
        if (subtype !== "photo")
            return false
        var key = (item.key || "").toString()
        return key.indexOf("/children") < 0
    }

    function currentSectionIsPhotoLibrary() {
        try {
            var payload = JSON.parse(appState.sectionDetailJson)
            var section = payload.item || payload
            var sectionType = (section.type || section.librarySectionType || section.viewGroup || "").toString().toLowerCase()
            var sectionTitle = (section.title || section.title1 || section.librarySectionTitle || "").toString().toLowerCase()
            return sectionType.indexOf("photo") >= 0 || sectionTitle.indexOf("photo") >= 0
        } catch (e) {
            return false
        }
    }

    function plexImageUrl(path, width, height) {
        if (!path || !appState.serverUrl || !appState.authToken) return ""
        if (path.indexOf("http://") === 0 || path.indexOf("https://") === 0)
            return path
        var base = appState.serverUrl.replace(/\/+$/, "")
        var dims = ""
        if (width > 0 || height > 0) dims = "&width=" + width + "&height=" + height
        else dims = "&width=1920&height=1080"
        return base + "/photo/:/transcode?url=" + encodeURIComponent(path) + dims + "&X-Plex-Token=" + encodeURIComponent(appState.authToken)
    }

    function posterUrl(item) {
        if (!item) return ""
        var path = ""
        var subtype = (item.item_subtype || item.media_type || item.type || "").toString().toLowerCase()
        if (subtype === "track") {
            if (item.parent_thumb && item.parent_thumb.length > 0) path = item.parent_thumb
            else if (item.parentThumb && item.parentThumb.length > 0) path = item.parentThumb
            else if (item.thumb && item.thumb.length > 0) path = item.thumb
            else if (item.grandparent_thumb && item.grandparent_thumb.length > 0) path = item.grandparent_thumb
            else if (item.grandparentThumb && item.grandparentThumb.length > 0) path = item.grandparentThumb
        } else if (item.grandparent_thumb && item.grandparent_thumb.length > 0) path = item.grandparent_thumb
        else if (item.grandparentThumb && item.grandparentThumb.length > 0) path = item.grandparentThumb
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
        if (item
                && (item.item_subtype === "episode" || item.media_type === "episode")
                && item.season_number
                && item.episode_number)
            return "S" + item.season_number + " E" + item.episode_number
        return ""
    }

    function scrollCurrentPage(direction) {
        var item = stackView.currentItem
        if (item && item.scrollByPage) {
            item.scrollByPage(direction)
            return true
        }
        return false
    }

    Shortcut {
        sequences: [ StandardKey.MoveToNextPage ]
        onActivated: appWindow.scrollCurrentPage(1)
    }

    Shortcut {
        sequences: [ StandardKey.MoveToPreviousPage ]
        onActivated: appWindow.scrollCurrentPage(-1)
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
        anchors.fill: parent
        spacing: 0

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: dp(56)
            color: "#0a0f15"
            border.color: "#141b24"
            border.width: 1

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 10

                Rectangle {
                    width: dp(36)
                    height: dp(36)
                    radius: dp(8)
                    color: "transparent"
                    MouseArea { anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: leftPanelOpen = !leftPanelOpen }
                    Text { anchors.centerIn: parent; text: "☰"; color: "#b4bfcc"; font.pixelSize: sp(18) }
                }

                Text { text: "Faun"; color: "#f1b66a"; font.pixelSize: sp(18); font.weight: Font.Bold }

                Rectangle {
                    width: dp(36)
                    height: dp(36)
                    radius: dp(8)
                    color: historyDepth > 0 ? "#1c2633" : "#0f131a"
                    opacity: historyDepth > 0 ? 1.0 : 0.4
                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: if (historyDepth > 0) appWindow.goBack()
                    }
                    Canvas {
                        anchors.centerIn: parent
                        width: dp(18)
                        height: dp(18)
                        onPaint: {
                            var ctx = getContext("2d")
                            ctx.clearRect(0, 0, width, height)
                            ctx.strokeStyle = "#dfe6ef"
                            ctx.lineWidth = Math.max(1.5, dp(2))
                            ctx.lineCap = "round"
                            ctx.lineJoin = "round"
                            ctx.beginPath()
                            ctx.moveTo(width * 0.42, height * 0.22)
                            ctx.lineTo(width * 0.16, height * 0.5)
                            ctx.lineTo(width * 0.42, height * 0.78)
                            ctx.moveTo(width * 0.18, height * 0.5)
                            ctx.lineTo(width * 0.88, height * 0.5)
                            ctx.stroke()
                        }
                    }
                }

                Rectangle {
                    Layout.preferredWidth: dp(448)
                    Layout.maximumWidth: dp(448)
                    Layout.preferredHeight: dp(36)
                    radius: dp(10)
                    color: "#0f1621"
                    border.color: "#243041"
                    border.width: 1

                    Item {
                        width: dp(18)
                        height: dp(18)
                        anchors.left: parent.left
                        anchors.leftMargin: dp(12)
                        anchors.verticalCenter: parent.verticalCenter

                        Rectangle {
                            width: dp(10)
                            height: dp(10)
                            radius: width / 2
                            color: "transparent"
                            border.color: "#5a6b7f"
                            border.width: 1.5
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.leftMargin: dp(1)
                            anchors.topMargin: dp(1)
                        }

                        Rectangle {
                            width: dp(8)
                            height: dp(1.5)
                            radius: height / 2
                            color: "#5a6b7f"
                            rotation: 45
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.rightMargin: dp(2)
                            anchors.bottomMargin: dp(3)
                        }
                    }

                    TextInput {
                        id: toolbarSearch
                        anchors.fill: parent
                        anchors.leftMargin: dp(38)
                        anchors.rightMargin: dp(14)
                        color: "#dbe3ed"
                        font.pixelSize: sp(14)
                        verticalAlignment: TextInput.AlignVCenter
                        Keys.onReturnPressed: appWindow.navigateTo("search", text)
                        Text {
                            anchors.fill: parent
                            verticalAlignment: Text.AlignVCenter
                            text: "Search..."
                            color: "#5a6b7f"
                            font.pixelSize: sp(14)
                            visible: !toolbarSearch.text && !toolbarSearch.activeFocus
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                Rectangle {
                    width: dp(36)
                    height: dp(36)
                    radius: dp(8)
                    color: "transparent"
                    MouseArea { anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: appWindow.navigateTo("settings", "") }
                    Canvas {
                        anchors.centerIn: parent
                        width: dp(20)
                        height: dp(20)
                        onPaint: {
                            var ctx = getContext("2d")
                            ctx.clearRect(0, 0, width, height)
                            ctx.strokeStyle = "#b4bfcc"
                            ctx.lineWidth = Math.max(1.3, dp(1.6))
                            ctx.lineCap = "round"
                            ctx.lineJoin = "round"

                            var cx = width * 0.5
                            var cy = height * 0.5
                            var inner = width * 0.29
                            var outer = width * 0.42
                            var teeth = 8

                            ctx.beginPath()
                            for (var i = 0; i < teeth * 2; i++) {
                                var angle = -Math.PI / 2 + i * Math.PI / teeth
                                var radius = (i % 2 === 0) ? outer : inner
                                var x = cx + Math.cos(angle) * radius
                                var y = cy + Math.sin(angle) * radius
                                if (i === 0)
                                    ctx.moveTo(x, y)
                                else
                                    ctx.lineTo(x, y)
                            }
                            ctx.closePath()
                            ctx.stroke()

                            ctx.beginPath()
                            ctx.arc(cx, cy, width * 0.13, 0, Math.PI * 2)
                            ctx.stroke()
                        }
                    }
                }

                Rectangle {
                    width: dp(36)
                    height: dp(36)
                    radius: dp(8)
                    color: appWindow.isAuthenticated ? "#1e2d3d" : "#1c2633"
                    border.color: appWindow.isAuthenticated ? "#3d5a80" : "#2c3949"
                    border.width: 1
                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: if (!appWindow.isAuthenticated) appState.startDeviceLogin()
                    }
                    Text {
                        anchors.centerIn: parent
                        text: appWindow.isAuthenticated ? "✓" : "↗"
                        color: appWindow.isAuthenticated ? "#7eb87e" : "#dfe6ef"
                        font.pixelSize: sp(16)
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            Rectangle {
                Layout.preferredWidth: leftPanelOpen ? dp(220) : dp(58)
                Layout.fillHeight: true
                clip: true
                color: "#080b10"
                border.color: "#141b24"
                border.width: 1
                Behavior on Layout.preferredWidth { NumberAnimation { duration: 200; easing.type: Easing.InOutQuad } }

                Flickable {
                    id: sidebarFlick
                    anchors.fill: parent
                    contentWidth: width
                    contentHeight: leftColumn.implicitHeight + 20
                    clip: true
                    focus: true
                    activeFocusOnTab: true
                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                    function scrollByPage(direction) {
                        var maxY = Math.max(0, contentHeight - height)
                        contentY = Math.max(0, Math.min(maxY, contentY + direction * height * 0.85))
                    }

                    Keys.onPressed: function(event) {
                        if (event.key === Qt.Key_PageDown) {
                            scrollByPage(1)
                            event.accepted = true
                        } else if (event.key === Qt.Key_PageUp) {
                            scrollByPage(-1)
                            event.accepted = true
                        }
                    }

                    ColumnLayout {
                        id: leftColumn
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.topMargin: 14
                        spacing: 6

                        Rectangle {
                            id: homeSidebarRow
                            property bool selected: appWindow.isHomeSelected()
                            property string itemColor: selected ? "#f2f5f9" : "#8b9bb5"
                            Layout.fillWidth: true
                            Layout.preferredHeight: dp(40)
                            radius: dp(10)
                            color: selected ? "#1e2b3d" : "transparent"
                            MouseArea { anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: appWindow.goHome() }
                            Canvas {
                                id: homeIconCanvas
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left
                                anchors.leftMargin: dp(16)
                                width: dp(20)
                                height: dp(20)
                                onPaint: appWindow.paintSidebarIcon(getContext("2d"), "home", width, height, homeSidebarRow.itemColor)
                                Connections { target: homeSidebarRow; function onItemColorChanged() { homeIconCanvas.requestPaint() } }
                            }
                            Text {
                                visible: leftPanelOpen
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left
                                anchors.leftMargin: dp(46)
                                text: "Home"
                                color: parent.itemColor
                                font.pixelSize: sp(14)
                                font.weight: Font.Medium
                            }
                        }

                        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; Layout.leftMargin: 12; Layout.rightMargin: 12; color: "#141b24" }

                        ColumnLayout {
                            visible: leftPanelOpen && !appWindow.isAuthenticated
                            Layout.fillWidth: true
                            spacing: 6
                            Layout.leftMargin: 16
                            Layout.rightMargin: 16
                            Text { text: appState.loginStatus; color: "#9fb0c4"; font.pixelSize: sp(12); wrapMode: Text.WordWrap; Layout.fillWidth: true }
                            Text { visible: appState.loginCode.length > 0; text: "Code: " + appState.loginCode; color: "#f1b66a"; font.pixelSize: sp(13); font.weight: Font.DemiBold }
                            Rectangle {
                                visible: appState.loginCode.length > 0
                                Layout.fillWidth: true
                                Layout.preferredHeight: dp(32)
                                radius: dp(8)
                                color: "#f1b66a"
                                MouseArea { anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Qt.openUrlExternally("https://plex.tv/link") }
                                Text { anchors.centerIn: parent; text: "Open plex.tv/link"; color: "#1d1406"; font.pixelSize: sp(12); font.weight: Font.DemiBold }
                            }
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: dp(32)
                                radius: dp(8)
                                color: appState.loginCode.length > 0 ? "#1c2633" : "#f1b66a"
                                border.color: "#2c3949"
                                border.width: 1
                                MouseArea { anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: appState.startDeviceLogin() }
                                Text {
                                    anchors.centerIn: parent
                                    text: appState.loginCode.length > 0 ? "New Code" : "Get Code"
                                    color: appState.loginCode.length > 0 ? "#dfe6ef" : "#1d1406"
                                    font.pixelSize: sp(12)
                                    font.weight: Font.DemiBold
                                }
                            }
                        }

                        RowLayout {
                            visible: leftPanelOpen && appWindow.isAuthenticated
                            Layout.leftMargin: 16
                            Layout.rightMargin: 16
                            Layout.fillWidth: true
                            spacing: 8

                            Canvas {
                                Layout.preferredWidth: dp(20)
                                Layout.preferredHeight: dp(20)
                                Layout.alignment: Qt.AlignVCenter
                                onPaint: appWindow.paintSidebarIcon(getContext("2d"), "server", width, height, "#7eb87e")
                            }

                            Text {
                                text: appState.serverName || "Connected"
                                color: "#7eb87e"
                                font.pixelSize: sp(12)
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                            }
                        }

                        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; Layout.leftMargin: 12; Layout.rightMargin: 12; color: "#141b24" }

                        Repeater {
                            model: appWindow.navigationItems
                            delegate: Rectangle {
                                id: sectionSidebarRow
                                property bool selected: appWindow.isNavigationSelected(modelData)
                                property string itemColor: selected ? "#f2f5f9" : "#8b9bb5"
                                Layout.fillWidth: true
                                Layout.preferredHeight: dp(40)
                                radius: dp(10)
                                color: selected ? "#1e2b3d" : "transparent"
                                MouseArea { anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: appWindow.openNavigationItem(modelData) }
                                Canvas {
                                    id: sectionIconCanvas
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.left: parent.left
                                    anchors.leftMargin: dp(16)
                                    width: dp(20)
                                    height: dp(20)
                                    onPaint: appWindow.paintSidebarIcon(getContext("2d"), appWindow.sectionIconType(modelData), width, height, sectionSidebarRow.itemColor)
                                    Connections { target: sectionSidebarRow; function onItemColorChanged() { sectionIconCanvas.requestPaint() } }
                                }
                                Text {
                                    visible: leftPanelOpen
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.left: parent.left
                                    anchors.leftMargin: dp(46)
                                    anchors.right: parent.right
                                    anchors.rightMargin: dp(12)
                                    text: modelData.title || ""
                                    color: parent.itemColor
                                    font.pixelSize: sp(14)
                                    elide: Text.ElideRight
                                }
                            }
                        }

                        Item { Layout.fillHeight: true }
                    }
                }
            }

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                StackView {
                    id: stackView
                    anchors.fill: parent
                    initialItem: homePage
                    onDepthChanged: historyDepth = Math.max(0, depth - 1)
                    Component.onCompleted: historyDepth = Math.max(0, depth - 1)
                }
            }
        }
    }

    PlayerOverlay {
        id: playerOverlay
        anchors.fill: parent
        z: 10

        appState: appWindow.stateContext
        helpers: appWindow
        title: {
            try {
                var item = JSON.parse(appState.playbackItemJson)
                return item.title || ""
            } catch (e) { return "" }
        }
        posterUrl: {
            try {
                var item = JSON.parse(appState.playbackItemJson)
                return helpers.posterUrl(item)
            } catch (e) { return "" }
        }
        onClosed: {
            appState.clearPlayQueue()
            appState.refreshHubs()
        }
    }

    Rectangle {
        id: toastBanner
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: dp(22)
        width: Math.min(parent.width - dp(48), Math.max(dp(320), toastText.implicitWidth + dp(56)))
        height: Math.max(dp(48), toastText.implicitHeight + dp(24))
        radius: dp(16)
        color: "#202a36"
        border.color: "#3a4756"
        border.width: 1
        opacity: appState.toastMessage.length > 0 ? 1 : 0
        visible: opacity > 0
        z: 30

        Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

        Text {
            id: toastText
            anchors.centerIn: parent
            width: parent.width - dp(32)
            text: appState.toastMessage
            color: "#f2f6fb"
            font.pixelSize: sp(14)
            font.weight: Font.DemiBold
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            maximumLineCount: 2
            elide: Text.ElideRight
        }

        MouseArea {
            anchors.fill: parent
            onClicked: appState.clearToastMessage()
        }
    }

    Timer {
        id: toastDismissTimer
        interval: 4500
        repeat: false
        onTriggered: appState.clearToastMessage()
    }

    Connections {
        target: appState
        function onToastMessageChanged() {
            if (appState.toastMessage.length > 0)
                toastDismissTimer.restart()
            else
                toastDismissTimer.stop()
        }
    }

    Component {
        id: homePage
        HomePage {
            appState: appWindow.stateContext
            helpers: appWindow
            hubData: appWindow.hubData
            heroItem: appWindow.heroItem
            onNavigateTo: function(view, key) { appWindow.navigateTo(view, key) }
            onShowHub: function(hub) { appWindow.showCombinedHub(hub) }
        }
    }

    Component {
        id: sectionDetailPage
        SectionDetailPage {
            appState: appWindow.stateContext
            helpers: appWindow
            onNavigateTo: function(view, key) { appWindow.navigateTo(view, key) }
        }
    }

    Component {
        id: providerDetailPage
        ProviderDetailPage {
            appState: appWindow.stateContext
            helpers: appWindow
            onNavigateTo: function(view, key) { appWindow.navigateTo(view, key) }
        }
    }

    Component {
        id: providerItemDetailPage
        ProviderItemDetailPage {
            appState: appWindow.stateContext
            helpers: appWindow
        }
    }

    Component {
        id: hubDetailPage
        HubDetailPage {
            appState: appWindow.stateContext
            helpers: appWindow
            onNavigateTo: function(view, key) { appWindow.navigateTo(view, key) }
        }
    }

    Component {
        id: detailRouterPage
        DetailRouterPage {
            appState: appWindow.stateContext
            helpers: appWindow
            onRouteResolved: function(itemKind, itemSubtype, key) { appWindow.replaceDetailPage(itemKind, itemSubtype, key) }
        }
    }

    Component {
        id: movieDetailPage
        MovieDetailPage {
            appState: appWindow.stateContext
            helpers: appWindow
            onNavigateTo: function(view, key) { appWindow.navigateTo(view, key) }
            onPersonSelected: function(person) { appWindow.navigateTo("persondetail", person) }
        }
    }

    Component {
        id: showDetailPage
        ShowDetailPage {
            appState: appWindow.stateContext
            helpers: appWindow
            onNavigateTo: function(view, key) { appWindow.navigateTo(view, key) }
            onPersonSelected: function(person) { appWindow.navigateTo("persondetail", person) }
        }
    }

    Component {
        id: episodeDetailPage
        EpisodeDetailPage {
            appState: appWindow.stateContext
            helpers: appWindow
            onNavigateTo: function(view, key) { appWindow.navigateTo(view, key) }
            onPersonSelected: function(person) { appWindow.navigateTo("persondetail", person) }
        }
    }

    Component {
        id: seasonDetailPage
        SeasonDetailPage {
            appState: appWindow.stateContext
            helpers: appWindow
            onNavigateTo: function(view, key) { appWindow.navigateTo(view, key) }
        }
    }

    Component {
        id: personDetailPage
        PersonDetailPage {
            appState: appWindow.stateContext
            helpers: appWindow
            onNavigateTo: function(view, key) { appWindow.navigateTo(view, key) }
        }
    }

    Component {
        id: settingsPage
        SettingsPage {
            appState: appWindow.stateContext
            serverList: appWindow.serverList
            helpers: appWindow
            onGoBack: appWindow.goBack()
        }
    }

    Component {
        id: unknownDetailPage
        Item {
            objectName: "unknownDetailPage"
            Text {
                anchors.centerIn: parent
                text: "Unsupported item"
                color: "#dbe3ed"
                font.pixelSize: sp(18)
            }
        }
    }

    Component {
        id: searchPage
        SearchPage {
            objectName: "searchPage"
            appState: appWindow.stateContext
            helpers: appWindow
            onNavigateTo: function(view, key) { appWindow.navigateTo(view, key) }
        }
    }

    Component {
        id: trackDetailPage
        TrackDetailPage {
            objectName: "trackDetailPage"
            appState: appWindow.stateContext
            helpers: appWindow
            onNavigateTo: function(view, key) { appWindow.navigateTo(view, key) }
            onPersonSelected: function(person) { appWindow.navigateTo("persondetail", person) }
        }
    }

    Component {
        id: albumDetailPage
        AlbumDetailPage {
            objectName: "albumDetailPage"
            appState: appWindow.stateContext
            helpers: appWindow
            onNavigateTo: function(view, key) { appWindow.navigateTo(view, key) }
        }
    }

    Component {
        id: collectionDetailPage
        CollectionDetailPage {
            objectName: "collectionDetailPage"
            appState: appWindow.stateContext
            helpers: appWindow
            onNavigateTo: function(view, key) { appWindow.navigateTo(view, key) }
        }
    }

    Component {
        id: photoDetailPage
        PhotoDetailPage {
            objectName: "photoDetailPage"
            appState: appWindow.stateContext
            helpers: appWindow
        }
    }

    Component {
        id: playlistDetailPage
        PlaylistDetailPage {
            objectName: "playlistDetailPage"
            appState: appWindow.stateContext
            helpers: appWindow
            onNavigateTo: function(view, key) { appWindow.navigateTo(view, key) }
        }
    }
}
