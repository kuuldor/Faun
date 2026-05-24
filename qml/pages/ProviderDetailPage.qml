import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../components"
import "../components/section"

Item {
    id: root
    objectName: "providerDetailPage"

    property var appState
    property var helpers
    property var navigationItem: ({})
    property string pageKey: navigationItem ? (navigationItem.providerIdentifier || "provider") + "|" + (navigationItem.key || navigationItem.hubKey || navigationItem.title || "") : "provider"
    property var activePivot: tabs.length > 0 ? tabs[activeTabIndex] : ({})
    property int activeTabIndex: 0
    property string activeTab: activePivot ? (activePivot.id || activePivot.title || activePivot.key || "") : ""
    property var tabs: providerTabs()
    property int guideSlotSeconds: 30 * 60
    property int guideVisibleSeconds: 2 * 60 * 60
    property int guidePastSeconds: 2 * 60 * 60
    property int guideFutureSeconds: 12 * 60 * 60
    property int guideWindowSeconds: guidePastSeconds + guideFutureSeconds
    property int guideStartSeconds: alignedGuideStartSeconds()
    property int guideNowSeconds: Math.floor(Date.now() / 1000)
    property int guideLogoWidth: helpers ? helpers.dp(118) : 118
    property int guideViewportTimelineWidth: Math.max(width - guideLogoWidth - (helpers ? helpers.dp(40) : 40), helpers ? helpers.dp(480) : 480)
    property int guideTimelineWidth: Math.max(guideViewportTimelineWidth * guideWindowSeconds / guideVisibleSeconds, helpers ? helpers.dp(1440) : 1440)
    property int guideHeaderHeight: helpers ? helpers.dp(42) : 42
    property int guideRowHeight: helpers ? helpers.dp(76) : 76
    property var providerHubs: {
        try {
            var payload = JSON.parse(appState.providerHubsJson)
            return payload.sectionKey === pageKey ? (payload.items || []) : []
        } catch (e) { return [] }
    }
    property var contents: {
        try {
            var payload = JSON.parse(appState.sectionContentsJson)
            return payload.sectionKey === pageKey ? (payload.items || []) : []
        } catch (e) { return [] }
    }

    signal navigateTo(string view, var key)

    onNavigationItemChanged: {
        activeTabIndex = 0
        loadActivePivot()
    }
    Component.onCompleted: loadActivePivot()

    Timer {
        interval: 30000
        repeat: true
        running: (root.activePivot.type || "") === "guide"
        onTriggered: root.guideNowSeconds = Math.floor(Date.now() / 1000)
    }

    function providerTabs() {
        var pivots = navigationItem && navigationItem.Pivot ? navigationItem.Pivot : []
        var result = []
        if (pivots && pivots.length > 0) {
            result = pivots.slice()
            if (isLiveTvProvider()) {
                for (var i = 0; i < result.length; i++) {
                    if ((result[i].id || "") === "dvr.guide" || (result[i].key || "") === "view://dvr/guide") {
                        result[i] = { id: "dvr.guide", key: "livetv-guide", type: "guide", title: result[i].title || "Guide", sourceKey: result[i].key || "" }
                    }
                }
                result = result.filter(function(tab) { return (tab.id || "") !== "channels" && (tab.key || "") !== "livetv-channels" })
            }
        }
        if (result.length === 0) {
            if (navigationItem && navigationItem.hubKey)
                result.push({ id: "recommended", key: navigationItem.hubKey, type: "hub", title: "Recommended" })
            if (navigationItem && navigationItem.key)
                result.push({ id: "browse", key: navigationItem.key, type: "list", title: "Browse" })
        }
        if (isLiveTvProvider()) {
            var guideIndex = result.findIndex(function(tab) { return (tab.id || "") === "dvr.guide" })
            var guideTab = guideIndex >= 0 ? result.splice(guideIndex, 1)[0] : { id: "dvr.guide", key: "livetv-guide", type: "guide", title: "Guide" }
            result.unshift(guideTab)
        }
        return result
    }

    function alignedGuideStartSeconds() {
        var now = Math.floor(Date.now() / 1000)
        var alignedNow = now - (now % 3600)
        return alignedNow - guidePastSeconds
    }

    function alignedGuideViewportSeconds() {
        var now = Math.floor(Date.now() / 1000)
        return now - (now % guideSlotSeconds)
    }

    function guideTimelineX(seconds) {
        return guideLogoWidth + ((seconds - guideStartSeconds) / guideWindowSeconds) * guideTimelineWidth
    }

    function guideDateLabel(seconds) {
        var date = new Date(seconds * 1000)
        var today = new Date()
        if (date.getFullYear() === today.getFullYear() && date.getMonth() === today.getMonth() && date.getDate() === today.getDate())
            return "Today"
        return Qt.formatDate(date, "dddd")
    }

    function isLiveTvProvider() {
        var protocols = (navigationItem.providerProtocols || "").toString().toLowerCase()
        var identifier = (navigationItem.providerIdentifier || "").toString().toLowerCase()
        var title = (navigationItem.title || navigationItem.providerTitle || "").toString().toLowerCase()
        return protocols.indexOf("livetv") >= 0 || identifier.indexOf("tv.plex.providers.epg") === 0 || title.indexOf("live tv") >= 0
    }

    function loadActivePivot() {
        var pivot = activePivot || {}
        var type = (pivot.type || "").toString().toLowerCase()
        var key = pivot.key || ""
        if (!key)
            return
        if (type === "hub") {
            appState.browseProviderHubs(pageKey, key)
        } else if (type === "list" || type === "mixed" || key.indexOf("/sections/") >= 0 || key.indexOf("/watchnow") >= 0) {
            appState.browseProviderContent(pageKey, key)
        } else if (type === "channels") {
            appState.browseLiveTvChannels(pageKey, navigationItem.providerIdentifier || "")
        } else if (type === "guide") {
            appState.browseLiveTvGuide(pageKey, navigationItem.providerIdentifier || "", guideStartSeconds, guideStartSeconds + guideWindowSeconds)
            guideFlick.positionAtSeconds(alignedGuideViewportSeconds())
        } else if (type === "view") {
            appState.showToast((pivot.title || "Provider view") + " is not implemented yet")
        }
    }

    function shiftGuide(direction) {
        guideFlick.shiftBySlots(direction)
    }

    function resetGuide() {
        guideStartSeconds = alignedGuideStartSeconds()
        loadActivePivot()
    }

    function timeLabel(seconds) {
        var d = new Date(seconds * 1000)
        var h = d.getHours()
        var m = d.getMinutes()
        var suffix = h >= 12 ? "PM" : "AM"
        h = h % 12
        if (h === 0)
            h = 12
        return h + ":" + (m < 10 ? "0" + m : m) + " " + suffix
    }

    function programTitle(program) {
        return program.title || program.grandparentTitle || "Untitled"
    }

    function programSubtitle(program) {
        if (program.parentIndex && program.index)
            return "S" + program.parentIndex + "E" + program.index
        if (program.parent_title || program.parentTitle)
            return program.parent_title || program.parentTitle
        return timeLabel(program.beginsAt || guideStartSeconds) + " - " + timeLabel(program.endsAt || guideStartSeconds)
    }

    function textValue(value, fallback) {
        if (value === undefined || value === null)
            return fallback || ""
        if (typeof value === "object")
            return fallback || ""
        return value.toString()
    }

    function activateItem(item, key) {
        if (isLocalMetadataKey(key)) {
            navigateTo("itemdetail", key)
            return
        }
        navigateTo("provideritemdetail", { item: item || {}, providerIdentifier: isLiveTvProvider() ? (navigationItem.providerIdentifier || "") : "" })
    }

    function playItem(item, key) {
        if (isLiveTvProvider()) {
            console.warn("LIVE_TV_QML_PLAY_ITEM " + JSON.stringify(item || {}))
            if (!isLiveTvChannel(item)) {
                appState.showToast("Select a channel from the Channels tab to play Live TV")
                return
            }
            appState.prepareLiveTvChannelPlayback(navigationItem.providerIdentifier || "", item || {})
            return
        }
        if (isLocalMetadataKey(key)) {
            appState.preparePlayback(key)
            return
        }
        appState.showToast("Provider playback is not implemented yet")
    }

    function isLocalMetadataKey(key) {
        if (!key)
            return false
        return /^[0-9]+$/.test(key.toString())
    }

    function isLiveTvChannel(item) {
        if (!item)
            return false
        if (item.vcn || item.gridKey || item.channelIdentifier || item.channelId || item.channelID || item.channelNumber || item.identifier)
            return true
        if (item.Channel) {
            if (item.Channel.length !== undefined && item.Channel.length > 0)
                return true
            if (typeof item.Channel === "object")
                return true
        }
        if (item.Media && item.Media.length !== undefined) {
            for (var i = 0; i < item.Media.length; i++) {
                var media = item.Media[i] || {}
                if (media.channelIdentifier || media.channel || media.channelId || media.channelID || media.channelNumber)
                    return true
            }
        }
        return false
    }

    function scrollByPage(direction) {
        if (contentGrid.visible)
            contentGrid.scrollByPage(direction)
        else if (channelList.visible)
            channelList.scrollByPage(direction)
        else if (guideFlick.visible)
            guideFlick.scrollByPage(direction)
        else
            pageFlick.scrollByPage(direction)
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: root.helpers ? root.helpers.dp(20) : 20
        spacing: 12

        SectionHeader {
            helpers: root.helpers
            title: root.navigationItem.title || "Provider"
            serverName: root.navigationItem.providerTitle || root.appState.serverName || ""
            activeTab: root.activeTab
            tabs: root.tabs.map(function(tab) { return { title: tab.title || tab.id || "Browse", tab: tab.id || tab.title || tab.key || "" } })
            onTabSelected: function(tab) {
                for (var i = 0; i < root.tabs.length; i++) {
                    var candidate = root.tabs[i]
                    if ((candidate.id || candidate.title || candidate.key || "") === tab) {
                        root.activeTabIndex = i
                        root.loadActivePivot()
                        return
                    }
                }
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            Flickable {
                id: pageFlick
                anchors.fill: parent
                contentWidth: width
                contentHeight: hubColumn.implicitHeight + (root.helpers ? root.helpers.dp(20) : 20)
                clip: true
                visible: (root.activePivot.type || "") === "hub"
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                function scrollByPage(direction) {
                    var maxY = Math.max(0, contentHeight - height)
                    contentY = Math.max(0, Math.min(maxY, contentY + direction * height * 0.85))
                }

                SectionRecommendedView {
                    id: hubColumn
                    width: pageFlick.width
                    helpers: root.helpers
                    hubs: root.providerHubs
                    onItemActivated: function(item, key) { root.activateItem(item, key) }
                    onPlayRequested: function(item, key) { root.playItem(item, key) }
                }
            }

            GridView {
                id: contentGrid
                anchors.fill: parent
                visible: !pageFlick.visible && (root.activePivot.type || "") !== "view"
                    && (root.activePivot.type || "") !== "channels"
                    && (root.activePivot.type || "") !== "guide"
                model: root.contents
                cellWidth: root.helpers ? root.helpers.dp(160) : 160
                cellHeight: root.helpers ? root.helpers.dp(274) : 274
                clip: true
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                function scrollByPage(direction) {
                    var maxY = Math.max(0, contentHeight - height)
                    contentY = Math.max(0, Math.min(maxY, contentY + direction * height * 0.85))
                }

                delegate: PosterCard {
                    width: root.helpers ? root.helpers.dp(140) : 140
                    baseCardWidth: 140
                    baseCardHeight: 210
                    baseTitleHeight: 40
                    itemData: modelData
                    helpers: root.helpers
                    showParentTitle: true
                    onActivated: function(key) { root.activateItem(modelData, key) }
                    onPlayRequested: function(key) { root.playItem(modelData, key) }
                }
            }

            Flickable {
                id: guideFlick
                anchors.fill: parent
                visible: (root.activePivot.type || "") === "guide"
                clip: true
                contentWidth: root.guideLogoWidth + root.guideTimelineWidth
                contentHeight: root.guideHeaderHeight + root.contents.length * root.guideRowHeight
                flickableDirection: Flickable.VerticalFlick
                ScrollBar.horizontal: ScrollBar { policy: ScrollBar.AlwaysOff }
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                function scrollByPage(direction) {
                    var maxY = Math.max(0, contentHeight - height)
                    contentY = Math.max(0, Math.min(maxY, contentY + direction * height * 0.85))
                }

                function positionAtSeconds(seconds) {
                    var timelineX = root.guideTimelineX(seconds)
                    contentX = Math.max(0, Math.min(Math.max(0, contentWidth - width), timelineX - root.guideLogoWidth))
                }

                function shiftBySlots(direction) {
                    var slotWidth = root.guideTimelineWidth / (root.guideWindowSeconds / root.guideSlotSeconds)
                    contentX = Math.max(0, Math.min(Math.max(0, contentWidth - width), contentX + direction * slotWidth))
                }

                Item {
                    width: guideFlick.contentWidth
                    height: guideFlick.contentHeight

                    Repeater {
                        model: Math.floor(root.guideWindowSeconds / root.guideSlotSeconds) + 1

                        delegate: Rectangle {
                            x: root.guideLogoWidth + index * (root.guideTimelineWidth / (root.guideWindowSeconds / root.guideSlotSeconds))
                            y: 0
                            width: 1
                            height: guideFlick.contentHeight
                            color: "#1e2b39"
                        }
                    }

                    Repeater {
                        model: root.contents

                        delegate: Item {
                            id: guideRow
                            property var rowData: modelData || {}
                            property var channelData: rowData.channel || {}
                            property var programs: rowData.programs || []
                            x: 0
                            y: root.guideHeaderHeight + index * root.guideRowHeight
                            width: guideFlick.contentWidth
                            height: root.guideRowHeight

                            Rectangle {
                                anchors.fill: parent
                                color: index % 2 === 0 ? "#101720" : "#0d141d"
                                border.color: "#1d2a38"
                                border.width: 1
                            }

                            Rectangle {
                                x: guideFlick.contentX
                                y: 0
                                z: 3
                                width: root.guideLogoWidth
                                height: parent.height
                                color: logoHover.hovered ? "#172233" : "#101720"
                                border.color: logoHover.hovered ? "#31455e" : "#1d2a38"
                                border.width: 1

                                HoverHandler { id: logoHover; cursorShape: Qt.PointingHandCursor }
                                TapHandler { onTapped: root.playItem(guideRow.channelData, "") }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: root.helpers ? root.helpers.dp(8) : 8
                                    spacing: root.helpers ? root.helpers.dp(8) : 8

                                    Image {
                                        Layout.preferredWidth: root.helpers ? root.helpers.dp(42) : 42
                                        Layout.preferredHeight: root.helpers ? root.helpers.dp(32) : 32
                                        source: root.helpers ? root.helpers.posterUrl(guideRow.channelData) : ""
                                        fillMode: Image.PreserveAspectFit
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 1

                                        Text {
                                            Layout.fillWidth: true
                                            text: guideRow.channelData.vcn || ""
                                            color: "#f1b66a"
                                            font.pixelSize: root.helpers ? root.helpers.sp(12) : 12
                                            font.weight: Font.DemiBold
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: guideRow.channelData.callSign || guideRow.channelData.title || "Channel"
                                            color: "#dfe6ef"
                                            font.pixelSize: root.helpers ? root.helpers.sp(11) : 11
                                            elide: Text.ElideRight
                                        }
                                    }
                                }
                            }

                            Repeater {
                                model: guideRow.programs

                                delegate: Rectangle {
                                    id: programBlock
                                    property real startSeconds: Math.max(root.guideStartSeconds, modelData.beginsAt || root.guideStartSeconds)
                                    property real endSeconds: Math.min(root.guideStartSeconds + root.guideWindowSeconds, modelData.endsAt || root.guideStartSeconds + root.guideSlotSeconds)
                                    property real visibleInset: Math.max(0, guideFlick.contentX + root.guideLogoWidth - x)
                                    property real labelInset: Math.min(visibleInset, Math.max(0, width - contentMargin * 2))
                                    property real contentMargin: root.helpers ? root.helpers.dp(8) : 8
                                    x: root.guideTimelineX(startSeconds)
                                    y: root.helpers ? root.helpers.dp(6) : 6
                                    width: Math.max(root.helpers ? root.helpers.dp(56) : 56, ((endSeconds - startSeconds) / root.guideWindowSeconds) * root.guideTimelineWidth - (root.helpers ? root.helpers.dp(4) : 4))
                                    height: parent.height - (root.helpers ? root.helpers.dp(12) : 12)
                                    radius: root.helpers ? root.helpers.dp(8) : 8
                                    color: programHover.hovered ? "#223249" : "#182436"
                                    border.color: programHover.hovered ? "#3e5f85" : "#26384e"
                                    border.width: 1
                                    clip: true

                                    HoverHandler { id: programHover; cursorShape: Qt.PointingHandCursor }
                                    TapHandler { onTapped: root.playItem(modelData, "") }

                                    ColumnLayout {
                                        x: programBlock.labelInset + programBlock.contentMargin
                                        y: programBlock.contentMargin
                                        width: Math.max(0, programBlock.width - programBlock.labelInset - programBlock.contentMargin * 2)
                                        height: programBlock.height - programBlock.contentMargin * 2
                                        spacing: 1

                                        Text {
                                            Layout.fillWidth: true
                                            text: root.programTitle(modelData)
                                            color: "#eef2f7"
                                            font.pixelSize: root.helpers ? root.helpers.sp(12) : 12
                                            font.weight: Font.DemiBold
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: root.programSubtitle(modelData)
                                            color: "#9fb0c4"
                                            font.pixelSize: root.helpers ? root.helpers.sp(11) : 11
                                            elide: Text.ElideRight
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Rectangle {
                        property real nowX: root.guideTimelineX(root.guideNowSeconds)
                        property real programVisibleLeft: guideFlick.contentX + root.guideLogoWidth
                        x: Math.max(root.guideLogoWidth, programVisibleLeft)
                        y: root.guideHeaderHeight
                        z: 2
                        width: Math.max(0, Math.min(nowX, guideFlick.contentX + guideFlick.width) - x)
                        height: Math.max(0, guideFlick.contentHeight - root.guideHeaderHeight)
                        color: "#66080d14"
                        visible: width > 0
                    }

                    Rectangle {
                        property real nowX: root.guideTimelineX(root.guideNowSeconds)
                        property real programVisibleLeft: guideFlick.contentX + root.guideLogoWidth
                        x: root.guideTimelineX(root.guideNowSeconds) - width / 2
                        y: root.guideHeaderHeight
                        z: 4
                        width: 1
                        height: Math.max(0, guideFlick.contentHeight - root.guideHeaderHeight)
                        color: "#66080d14"
                        visible: nowX >= programVisibleLeft && nowX <= guideFlick.contentX + guideFlick.width
                    }

                    Text {
                        visible: root.contents.length === 0
                        anchors.centerIn: parent
                        text: "No guide data available."
                        color: "#8b9bb5"
                        font.pixelSize: root.helpers ? root.helpers.sp(16) : 16
                    }
                }

                Rectangle {
                    x: guideFlick.contentX
                    y: guideFlick.contentY
                    z: 5
                    width: guideFlick.width
                    height: root.guideHeaderHeight
                    color: "#0c121a"
                    border.color: "#1e2b39"
                    border.width: 1
                    clip: true

                    Rectangle {
                        x: 0
                        y: 0
                        z: 2
                        width: root.guideLogoWidth
                        height: parent.height
                        color: "#101720"
                        border.color: "#1e2b39"
                        border.width: 1

                        Text {
                            anchors.fill: parent
                            anchors.leftMargin: root.helpers ? root.helpers.dp(10) : 10
                            anchors.rightMargin: root.helpers ? root.helpers.dp(8) : 8
                            verticalAlignment: Text.AlignVCenter
                            text: root.guideDateLabel(root.guideStartSeconds + (guideFlick.contentX / root.guideTimelineWidth) * root.guideWindowSeconds)
                            color: "#dfe6ef"
                            font.pixelSize: root.helpers ? root.helpers.sp(12) : 12
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                        }
                    }

                    Repeater {
                        model: Math.floor(root.guideWindowSeconds / root.guideSlotSeconds) + 1

                        delegate: Text {
                            x: root.guideLogoWidth + index * (root.guideTimelineWidth / (root.guideWindowSeconds / root.guideSlotSeconds)) - guideFlick.contentX + (root.helpers ? root.helpers.dp(8) : 8)
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.timeLabel(root.guideStartSeconds + index * root.guideSlotSeconds)
                            color: "#96a8bd"
                            font.pixelSize: root.helpers ? root.helpers.sp(12) : 12
                        }
                    }
                }

                Rectangle {
                    x: guideFlick.contentX + guideFlick.width - width
                    y: guideFlick.contentY
                    z: 6
                    width: root.helpers ? root.helpers.dp(76) : 76
                    height: root.guideHeaderHeight
                    color: "#0c121a"

                    Row {
                        anchors.centerIn: parent
                        spacing: root.helpers ? root.helpers.dp(4) : 4

                        Button {
                            text: "<"
                            width: root.helpers ? root.helpers.dp(30) : 30
                            height: root.helpers ? root.helpers.dp(28) : 28
                            onClicked: root.shiftGuide(-1)
                        }

                        Button {
                            text: ">"
                            width: root.helpers ? root.helpers.dp(30) : 30
                            height: root.helpers ? root.helpers.dp(28) : 28
                            onClicked: root.shiftGuide(1)
                        }
                    }
                }

            }

            ListView {
                id: channelList
                anchors.fill: parent
                visible: (root.activePivot.type || "") === "channels"
                model: root.contents
                clip: true
                spacing: root.helpers ? root.helpers.dp(8) : 8
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                function scrollByPage(direction) {
                    var maxY = Math.max(0, contentHeight - height)
                    contentY = Math.max(0, Math.min(maxY, contentY + direction * height * 0.85))
                }

                delegate: Rectangle {
                    width: channelList.width
                    height: root.helpers ? root.helpers.dp(72) : 72
                    radius: root.helpers ? root.helpers.dp(12) : 12
                    color: channelHover.hovered ? "#172233" : "#101720"
                    border.color: channelHover.hovered ? "#31455e" : "#1d2a38"
                    border.width: 1

                    HoverHandler { id: channelHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: root.playItem(modelData, "") }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: root.helpers ? root.helpers.dp(14) : 14
                        anchors.rightMargin: root.helpers ? root.helpers.dp(14) : 14
                        spacing: root.helpers ? root.helpers.dp(14) : 14

                        Text {
                            Layout.preferredWidth: root.helpers ? root.helpers.dp(52) : 52
                            text: root.textValue(modelData.vcn || modelData.channelIdentifier || modelData.number || modelData.index, "")
                            color: "#f1b66a"
                            font.pixelSize: root.helpers ? root.helpers.sp(15) : 15
                            font.weight: Font.DemiBold
                            horizontalAlignment: Text.AlignRight
                        }

                        Image {
                            Layout.preferredWidth: root.helpers ? root.helpers.dp(48) : 48
                            Layout.preferredHeight: root.helpers ? root.helpers.dp(36) : 36
                            source: root.helpers ? root.helpers.posterUrl(modelData) : ""
                            fillMode: Image.PreserveAspectFit
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            Text {
                                Layout.fillWidth: true
                                text: modelData.title || modelData.callsign || modelData.name || modelData.key || "Channel"
                                color: "#eef2f7"
                                font.pixelSize: root.helpers ? root.helpers.sp(15) : 15
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                            }

                            Text {
                                Layout.fillWidth: true
                                text: modelData.summary || modelData.providerTitle || ""
                                color: "#8b9bb5"
                                font.pixelSize: root.helpers ? root.helpers.sp(12) : 12
                                elide: Text.ElideRight
                                visible: text.length > 0
                            }
                        }
                    }
                }
            }

            Text {
                anchors.centerIn: parent
                visible: (root.activePivot.type || "") === "view"
                text: (root.activePivot.title || "Provider view") + " is not implemented yet."
                color: "#8b9bb5"
                font.pixelSize: root.helpers ? root.helpers.sp(16) : 16
            }
        }
    }
}
