import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../components"

Item {
    id: root
    objectName: "sectionDetailPage"

    property var appState
    property var helpers
    property string sectionKey: ""
    property string activeTab: "recommended"
    property string selectedShortcutKey: "all"
    property string selectedTypeKey: ""
    property string selectedSortKey: ""
    property string activeCategoryTitle: ""
    property string activeCategoryKey: ""
    property string pendingFilterTitle: ""
    property string pendingFilterKey: ""
    property string pendingFilterName: ""

    signal navigateTo(string view, var key)

    property var sectionDetail: {
        try { return JSON.parse(appState.sectionDetailJson) } catch (e) { return {} }
    }
    property var contents: {
        try { return JSON.parse(appState.sectionContentsJson) } catch (e) { return [] }
    }
    property var sectionHubs: {
        try { return JSON.parse(appState.sectionHubsJson) } catch (e) { return [] }
    }
    property var categories: {
        try { return JSON.parse(appState.sectionCategoriesJson) } catch (e) { return [] }
    }
    property var filterOptions: {
        try { return JSON.parse(appState.sectionFilterOptionsJson) } catch (e) { return [] }
    }
    property var visibleHubs: {
        var result = []
        for (var i = 0; i < sectionHubs.length; i++) {
            var hub = sectionHubs[i]
            if (hub.items && hub.items.length > 0)
                result.push(hub)
        }
        return result
    }
    property var statusShortcuts: statusShortcutChoices()
    property var byImageShortcuts: byImageShortcutChoices()
    property var shortcuts: primaryShortcuts()
    property var typeChoices: typePivots()
    property var activeType: currentType()
    property var sortChoices: allSortChoices()
    property var filterChoices: allFilterChoices()
    property bool titleSortActive: {
        var sort = currentSort()
        var key = sort ? sort.key || "" : ""
        return activeTab === "library" && (key === "titleSort" || key === "title" || key === "artist.titleSort")
    }
    property var quickIndex: buildQuickIndex()

    onSectionKeyChanged: {
        resetSectionState()
        if (sectionKey)
            appState.browseSection(sectionKey)
    }

    onSectionDetailChanged: {
        ensureDefaults()
        refreshLibraryContent()
    }

    onFilterOptionsChanged: {
        if (pendingFilterKey.length > 0 && filterOptions.length > 0)
            filterValueMenu.open()
    }

    onSortChoicesChanged: ensureDefaults()

    Component.onCompleted: {
        resetSectionState()
        if (sectionKey)
            appState.browseSection(sectionKey)
    }

    function resetSectionState() {
        activeTab = "recommended"
        selectedShortcutKey = "all"
        selectedTypeKey = ""
        selectedSortKey = ""
        activeCategoryTitle = ""
        activeCategoryKey = ""
        pendingFilterTitle = ""
        pendingFilterKey = ""
        pendingFilterName = ""
    }

    function sectionTitle() {
        return sectionDetail.title1 || sectionDetail.title || sectionDetail.librarySectionTitle || "Library"
    }

    function isShortcutDirectory(dir) {
        return dir && !dir.search && !dir.Filter && !dir.Sort && dir.key !== "folder"
    }

    function normalizedShortcutTitle(dir) {
        return (dir.title || dir.prompt || dir.key || "").toString().toLowerCase()
    }

    function bySubjectTitle(dir) {
        var title = normalizedShortcutTitle(dir)
        if (title.indexOf("by ") === 0)
            return title.substring(3)
        return title
    }

    function isByImageShortcut(dir) {
        if (!isShortcutDirectory(dir))
            return false
        var subject = bySubjectTitle(dir)
        return subject.indexOf("actor") >= 0
            || subject.indexOf("director") >= 0
            || subject.indexOf("writer") >= 0
            || subject.indexOf("producer") >= 0
            || subject.indexOf("artist") >= 0
    }

    function isMetadataShortcut(dir) {
        var subject = bySubjectTitle(dir)
        return subject === "genre"
            || subject === "year"
            || subject === "decade"
            || subject === "content rating"
            || subject === "collection"
            || subject === "country"
            || subject === "studio"
            || subject === "resolution"
            || subject === "audio language"
            || subject === "subtitle language"
            || subject === "edition"
            || subject === "labels"
            || subject === "folder location"
    }

    function statusShortcutChoices() {
        var result = []
        var dirs = sectionDetail.Directory || []
        for (var i = 0; i < dirs.length; i++) {
            var dir = dirs[i]
            if (isShortcutDirectory(dir) && !isByImageShortcut(dir) && !isMetadataShortcut(dir) && normalizedShortcutTitle(dir).indexOf("by ") !== 0)
                result.push(dir)
        }
        if (result.length === 0)
            result.push({ key: "all", title: "All" })
        return result
    }

    function byImageShortcutChoices() {
        var result = []
        var dirs = sectionDetail.Directory || []
        for (var i = 0; i < dirs.length; i++) {
            var dir = dirs[i]
            if (isByImageShortcut(dir))
                result.push(dir)
        }
        return result
    }

    function primaryShortcuts() {
        return statusShortcutChoices().concat(byImageShortcutChoices())
    }

    function shortcutMenuEntries() {
        var entries = []
        var status = statusShortcuts || []
        var byItems = byImageShortcuts || []
        var filters = filterChoices || []

        for (var i = 0; i < status.length; i++)
            entries.push({ type: "shortcut", item: status[i] })

        if (status.length > 0 && byItems.length > 0)
            entries.push({ type: "separator" })

        for (var j = 0; j < byItems.length; j++)
            entries.push({ type: "shortcut", item: byItems[j] })

        if ((status.length > 0 || byItems.length > 0) && filters.length > 0)
            entries.push({ type: "separator" })

        for (var k = 0; k < filters.length; k++)
            entries.push({ type: "filter", item: filters[k] })

        if (filters.length > 0) {
            entries.push({ type: "separator" })
            entries.push({ type: "advanced" })
        }

        return entries
    }

    function typePivots() {
        var result = []
        var dirs = sectionDetail.Directory || []
        for (var i = 0; i < dirs.length; i++) {
            var dir = dirs[i]
            if (dir.Filter || dir.Sort)
                result.push(dir)
        }
        return result
    }

    function allFilterChoices() {
        var source = []
        if (activeType && activeType.Filter && activeType.Filter.length > 0)
            source = activeType.Filter

        var dirs = sectionDetail.Directory || []
        if (source.length === 0) {
            for (var i = 0; i < dirs.length; i++) {
                if (dirs[i].Filter && dirs[i].Filter.length > 0) {
                    source = dirs[i].Filter
                    break
                }
            }
        }

        var defaults = [
            { title: "Genre", filter: "genre", key: "/library/sections/" + sectionKey + "/genre" },
            { title: "Year", filter: "year", key: "/library/sections/" + sectionKey + "/year" },
            { title: "Decade", filter: "decade", key: "/library/sections/" + sectionKey + "/decade" },
            { title: "Content Rating", filter: "contentRating", key: "/library/sections/" + sectionKey + "/contentRating" },
            { title: "Collection", filter: "collection", key: "/library/sections/" + sectionKey + "/collection" },
            { title: "Director", filter: "director", key: "/library/sections/" + sectionKey + "/director" },
            { title: "Actor", filter: "actor", key: "/library/sections/" + sectionKey + "/actor" },
            { title: "Writer", filter: "writer", key: "/library/sections/" + sectionKey + "/writer" },
            { title: "Producer", filter: "producer", key: "/library/sections/" + sectionKey + "/producer" },
            { title: "Country", filter: "country", key: "/library/sections/" + sectionKey + "/country" },
            { title: "Studio", filter: "studio", key: "/library/sections/" + sectionKey + "/studio" },
            { title: "Resolution", filter: "resolution", key: "/library/sections/" + sectionKey + "/resolution" },
            { title: "Audio Language", filter: "audioLanguage", key: "/library/sections/" + sectionKey + "/audioLanguage" },
            { title: "Subtitle Language", filter: "subtitleLanguage", key: "/library/sections/" + sectionKey + "/subtitleLanguage" },
            { title: "Edition", filter: "editionTitle", key: "/library/sections/" + sectionKey + "/editionTitle" },
            { title: "Labels", filter: "label", key: "/library/sections/" + sectionKey + "/label" },
            { title: "Folder Location", filter: "location", key: "/library/sections/" + sectionKey + "/location" }
        ]

        function matchingFilter(fallback) {
            for (var s = 0; s < source.length; s++) {
                var candidate = source[s]
                if (candidate.filter === fallback.filter || candidate.key === fallback.key)
                    return candidate
            }
            return null
        }

        var ordered = []
        for (var d = 0; d < defaults.length; d++) {
            var fallback = defaults[d]
            var sourceItem = matchingFilter(fallback) || {}
            var actual = {
                title: fallback.title,
                filter: sourceItem.filter || fallback.filter,
                key: sourceItem.key || fallback.key,
                type: sourceItem.type || fallback.type || "",
                filterType: sourceItem.filterType || fallback.filterType || ""
            }
            ordered.push(actual)
        }
        return ordered
    }

    function allSortChoices() {
        var source = []
        if (activeType && activeType.Sort && activeType.Sort.length > 0)
            source = activeType.Sort

        var dirs = sectionDetail.Directory || []
        if (source.length === 0) {
            for (var i = 0; i < dirs.length; i++) {
                if (dirs[i].Sort && dirs[i].Sort.length > 0) {
                    source = dirs[i].Sort
                    break
                }
            }
        }

        var defaults = [
            { title: "Title", key: "titleSort", defaultDirection: "asc" },
            { title: "Year", key: "year", defaultDirection: "desc", descKey: "year:desc" },
            { title: "Release Date", key: "originallyAvailableAt", defaultDirection: "desc", descKey: "originallyAvailableAt:desc" },
            { title: "Critic Rating", key: "rating", defaultDirection: "desc", descKey: "rating:desc" },
            { title: "Audience Rating", key: "audienceRating", defaultDirection: "desc", descKey: "audienceRating:desc" },
            { title: "Rating", key: "userRating", defaultDirection: "desc", descKey: "userRating:desc" },
            { title: "Content Rating", key: "contentRating", defaultDirection: "asc", descKey: "contentRating:desc" },
            { title: "Duration", key: "duration", defaultDirection: "desc", descKey: "duration:desc" },
            { title: "Progress", key: "viewOffset", defaultDirection: "desc", descKey: "viewOffset:desc" },
            { title: "Plays", key: "viewCount", defaultDirection: "desc", descKey: "viewCount:desc" },
            { title: "Date Added", key: "addedAt", defaultDirection: "desc", descKey: "addedAt:desc" },
            { title: "Date Viewed", key: "lastViewedAt", defaultDirection: "desc", descKey: "lastViewedAt:desc" },
            { title: "Resolution", key: "mediaHeight", defaultDirection: "desc", descKey: "mediaHeight:desc" },
            { title: "Bitrate", key: "mediaBitrate", defaultDirection: "desc", descKey: "mediaBitrate:desc" },
            { title: "Randomly", key: "random", defaultDirection: "asc" }
        ]

        function matchingSort(fallback) {
            var wanted = [ fallback.key, fallback.descKey ]
            for (var s = 0; s < source.length; s++) {
                var candidate = source[s]
                var candidateKey = candidate.key || ""
                for (var w = 0; w < wanted.length; w++) {
                    var key = wanted[w] || ""
                    if (key.length === 0)
                        continue
                    if (candidateKey === key || candidateKey === key + ":asc" || candidateKey === key + ":desc")
                        return candidate
                }
            }
            return null
        }

        var ordered = []
        for (var d = 0; d < defaults.length; d++) {
            var fallback = defaults[d]
            var sourceItem = matchingSort(fallback) || {}
            var actual = {
                title: fallback.title,
                key: fallback.key,
                descKey: sourceItem.descKey || fallback.descKey || "",
                defaultDirection: sourceItem.defaultDirection || fallback.defaultDirection || "asc",
                default: sourceItem.default || fallback.default || false
            }
            ordered.push(actual)
        }
        return ordered
    }

    function ensureDefaults() {
        var shortcutList = shortcuts || []
        var typeList = typeChoices || []
        if (!selectedShortcutKey && shortcutList.length > 0)
            selectedShortcutKey = shortcutList[0].key || "all"
        if (!selectedTypeKey && typeList.length > 0)
            selectedTypeKey = typeList[0].key || ""
        if (!selectedSortKey) {
            var choices = allSortChoices()
            for (var i = 0; i < choices.length; i++) {
                var key = choices[i].key || ""
                if (key === "titleSort" || key === "title" || key === "artist.titleSort") {
                    selectedSortKey = key
                    return
                }
            }
            for (var j = 0; j < choices.length; j++) {
                if (choices[j].default) {
                    selectedSortKey = choices[j].key || ""
                    return
                }
            }
            if (choices.length > 0)
                selectedSortKey = choices[0].key || ""
        }
    }

    function currentType() {
        var choices = typeChoices || []
        if (choices.length === 0)
            return null
        for (var i = 0; i < choices.length; i++) {
            if (choices[i].key === selectedTypeKey)
                return choices[i]
        }
        return choices[0]
    }

    function currentShortcut() {
        var choices = shortcuts || []
        for (var i = 0; i < choices.length; i++) {
            if (choices[i].key === selectedShortcutKey)
                return choices[i]
        }
        return choices.length > 0 ? choices[0] : { key: "all", title: "All" }
    }

    function currentSort() {
        var choices = sortChoices || []
        for (var i = 0; i < choices.length; i++) {
            if (choices[i].key === selectedSortKey)
                return choices[i]
        }
        return choices.length > 0 ? choices[0] : null
    }

    function sortDisplayTitle(sort) {
        if (!sort)
            return "Title"
        var title = sort.title || sort.key || "Title"
        return title === "Name" ? "Title" : title
    }

    function displayTitle(value) {
        if (!value)
            return ""
        if (value.indexOf("All ") === 0)
            return "All"
        return value
    }

    function baseSectionAllKey() {
        return "/library/sections/" + sectionKey + "/all"
    }

    function absoluteSectionKey(key) {
        if (!key || key.length === 0)
            return baseSectionAllKey()
        if (key.charAt(0) === "/" || key.indexOf("http://") === 0 || key.indexOf("https://") === 0)
            return key
        return "/library/sections/" + sectionKey + "/" + key
    }

    function keyWithoutQuery(key) {
        var queryIndex = key.indexOf("?")
        if (queryIndex < 0)
            return key
        return key.substring(0, queryIndex)
    }

    function queryParamsFromKey(key) {
        var params = []
        var queryIndex = key.indexOf("?")
        if (queryIndex < 0)
            return params

        var endIndex = key.indexOf("#", queryIndex)
        var query = key.substring(queryIndex + 1, endIndex >= 0 ? endIndex : key.length)
        if (query.length === 0)
            return params

        var parts = query.split("&")
        for (var i = 0; i < parts.length; i++) {
            if (parts[i].length === 0)
                continue
            var equalsIndex = parts[i].indexOf("=")
            var name = equalsIndex >= 0 ? parts[i].substring(0, equalsIndex) : parts[i]
            var value = equalsIndex >= 0 ? parts[i].substring(equalsIndex + 1) : ""
            params.push({ name: decodeURIComponent(name), value: decodeURIComponent(value) })
        }
        return params
    }

    function mergedContentKey(baseKey, params) {
        var base = keyWithoutQuery(baseKey)
        var merged = {}
        var order = []

        function addParam(name, value) {
            if (!name || name.length === 0)
                return
            if (!merged.hasOwnProperty(name))
                order.push(name)
            merged[name] = value || ""
        }

        var baseParams = queryParamsFromKey(baseKey)
        for (var i = 0; i < baseParams.length; i++)
            addParam(baseParams[i].name, baseParams[i].value)
        for (var j = 0; j < params.length; j++)
            addParam(params[j].name, params[j].value)

        if (order.length === 0)
            return base

        var query = []
        for (var k = 0; k < order.length; k++) {
            var name = order[k]
            query.push(encodeURIComponent(name) + "=" + encodeURIComponent(merged[name]))
        }
        return base + "?" + query.join("&")
    }

    function replaceQueryParam(key, name, value) {
        var params = queryParamsFromKey(key)
        var filtered = []
        for (var i = 0; i < params.length; i++) {
            if (params[i].name !== name)
                filtered.push(params[i])
        }
        if (value && value.length > 0)
            filtered.push({ name: name, value: value })
        return mergedContentKey(keyWithoutQuery(key), filtered)
    }

    function sortValue(sort) {
        if (!sort)
            return ""
        if (sort.defaultDirection === "desc" && sort.descKey)
            return sort.descKey
        return sort.key || ""
    }

    function contentKey() {
        if (activeCategoryKey.length > 0)
            return replaceQueryParam(activeCategoryKey, "sort", sortValue(currentSort()))

        var shortcut = currentShortcut()
        var shortcutKey = shortcut ? shortcut.key || "all" : "all"
        var base = ""
        if (shortcutKey === "all" && activeType && activeType.key)
            base = mergedContentKey(baseSectionAllKey(), queryParamsFromKey(activeType.key))
        else if (shortcutKey === "all")
            base = baseSectionAllKey()
        else
            base = absoluteSectionKey(shortcutKey)

        return replaceQueryParam(base, "sort", sortValue(currentSort()))
    }

    function refreshLibraryContent() {
        if (!sectionKey || activeTab !== "library")
            return
        ensureDefaults()
        appState.browseSectionContent(sectionKey, contentKey())
    }

    function selectShortcut(key) {
        selectedShortcutKey = key || "all"
        activeCategoryKey = ""
        activeCategoryTitle = ""
        refreshLibraryContent()
    }

    function selectType(key) {
        selectedTypeKey = key || ""
        selectedSortKey = ""
        ensureDefaults()
        refreshLibraryContent()
    }

    function selectSort(key) {
        selectedSortKey = key || ""
        refreshLibraryContent()
    }

    function chooseMetadataFilter(filter) {
        pendingFilterTitle = filter.title || filter.filter || "Filter"
        pendingFilterKey = filter.key || ""
        pendingFilterName = filter.filter || ""
        if (pendingFilterKey.length > 0)
            appState.fetchSectionFilterOptions(pendingFilterKey)
    }

    function selectFilterOption(option) {
        var value = option.key || option.id || option.ratingKey || option.title || option.tag || ""
        if (value.length === 0 || pendingFilterName.length === 0)
            return
        var key = mergedContentKey(baseSectionAllKey(), [{ name: pendingFilterName, value: value }])
        activeCategoryKey = key
        activeCategoryTitle = option.title || option.tag || pendingFilterTitle
        selectedShortcutKey = "all"
        refreshLibraryContent()
    }

    function filterNameForByShortcut(shortcut) {
        var subject = bySubjectTitle(shortcut)
        if (subject.indexOf("director") >= 0)
            return "director"
        if (subject.indexOf("actor") >= 0 || subject.indexOf("starring") >= 0)
            return "actor"
        if (subject.indexOf("writer") >= 0)
            return "writer"
        if (subject.indexOf("producer") >= 0)
            return "producer"
        if (subject.indexOf("artist") >= 0)
            return "artist"
        return ""
    }

    function selectPersonFilter(item) {
        var itemKey = item.key || ""
        if (itemKey.indexOf("/library/sections/") === 0 || itemKey.indexOf("http://") === 0 || itemKey.indexOf("https://") === 0) {
            activeCategoryKey = itemKey
        } else {
            var filterName = filterNameForByShortcut(currentShortcut())
            var value = itemKey || item.id || item.tagKey || item.tag_key || item.rating_key || item.ratingKey || ""
            if (value === "0")
                value = ""
            if (value.length === 0 || filterName.length === 0)
                return
            activeCategoryKey = mergedContentKey(baseSectionAllKey(), [{ name: filterName, value: value }])
        }
        activeCategoryTitle = item.title || item.tag || "Filtered"
        selectedShortcutKey = "all"
        refreshLibraryContent()
    }

    function activateLibraryItem(item, key) {
        if (item && (item.item_kind === "person" || isByImageShortcut(currentShortcut()))) {
            selectPersonFilter(item)
            return
        }
        if (key && key !== "0")
            root.navigateTo("itemdetail", key)
    }

    function selectCategory(category) {
        activeCategoryKey = category.key || ""
        activeCategoryTitle = category.title || category.tag || "Category"
        activeTab = "library"
        refreshLibraryContent()
    }

    function itemFirstChar(item) {
        var title = item.title || item.tag || ""
        if (title.length === 0)
            return "#"
        var c = title.charAt(0).toUpperCase()
        if (c >= "A" && c <= "Z")
            return c
        if (c >= "0" && c <= "9")
            return "#"
        return c
    }

    function buildQuickIndex() {
        var result = []
        var seen = {}
        for (var i = 0; i < contents.length; i++) {
            var c = itemFirstChar(contents[i])
            if (!seen[c]) {
                seen[c] = true
                result.push(c)
            }
        }
        return result
    }

    function scrollToIndex(label) {
        for (var i = 0; i < contents.length; i++) {
            if (itemFirstChar(contents[i]) === label) {
                libraryGrid.positionViewAtIndex(i, GridView.Beginning)
                return
            }
        }
    }

    function categoryImageUrl(category) {
        if (!category || !category.thumb || !helpers)
            return ""
        var path = category.thumb
        if (path.indexOf("/photo/:/transcode") === 0) {
            var sep = path.indexOf("?") >= 0 ? "&" : "?"
            return appState.serverUrl.replace(/\/+$/, "") + path + sep + "X-Plex-Token=" + encodeURIComponent(appState.authToken)
        }
        return helpers.plexImageUrl(path, 640, 360)
    }

    function scrollByPage(direction) {
        if (activeTab === "library")
            libraryGrid.scrollByPage(direction)
        else
            pageFlick.scrollByPage(direction)
    }

    ColumnLayout {
        id: pageLayout
        anchors.fill: parent
        anchors.margins: 20
        spacing: 12

        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: root.helpers ? root.helpers.dp(34) : 34

            Column {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                width: root.helpers ? root.helpers.dp(220) : 220
                spacing: 0
                Text {
                    width: parent.width
                    text: root.sectionTitle()
                    color: "#eef2f7"
                    font.pixelSize: root.helpers ? root.helpers.sp(15) : 15
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
                Text {
                    width: parent.width
                    text: root.appState.serverName || ""
                    color: "#7f8fa3"
                    font.pixelSize: root.helpers ? root.helpers.sp(11) : 11
                    visible: text.length > 0
                    elide: Text.ElideRight
                }
            }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.verticalCenter: parent.verticalCenter
                spacing: 24
                Repeater {
                    model: [
                        { title: "Recommended", tab: "recommended" },
                        { title: "Library", tab: "library" },
                        { title: "Categories", tab: "categories" }
                    ]
                    delegate: Item {
                        width: label.implicitWidth + 18
                        height: root.helpers ? root.helpers.dp(30) : 30
                        Text {
                            id: label
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.title
                            color: root.activeTab === modelData.tab ? "#f1b66a" : "#8d929c"
                            font.pixelSize: root.helpers ? root.helpers.sp(12) : 12
                            font.weight: Font.DemiBold
                        }
                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            height: 2
                            color: root.activeTab === modelData.tab ? "#f1b66a" : "transparent"
                        }
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.activeTab = modelData.tab
                                if (root.activeTab === "library")
                                    root.refreshLibraryContent()
                            }
                        }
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
                contentHeight: pageColumn.implicitHeight + 20
                clip: true
                visible: root.activeTab !== "library"
                focus: true
                activeFocusOnTab: true
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                function scrollByPage(direction) {
                    var maxY = Math.max(0, contentHeight - height)
                    contentY = Math.max(0, Math.min(maxY, contentY + direction * height * 0.85))
                }

                ColumnLayout {
                    id: pageColumn
                    width: pageFlick.width
                    spacing: 28

                    ColumnLayout {
                        visible: root.activeTab === "recommended"
                        Layout.fillWidth: true
                        spacing: 28

                        Repeater {
                            model: root.visibleHubs
                            delegate: ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 14
                                Text {
                                    text: modelData.title || ""
                                    color: "#eef2f7"
                                    font.pixelSize: root.helpers ? root.helpers.sp(20) : 20
                                    font.weight: Font.DemiBold
                                }
                                Flickable {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: root.helpers ? root.helpers.dp(245) : 245
                                    contentWidth: recRow.implicitWidth
                                    contentHeight: root.helpers ? root.helpers.dp(245) : 245
                                    clip: true
                                    Row {
                                        id: recRow
                                        spacing: 16
                                        Repeater {
                                            model: modelData.items || []
                                            delegate: PosterCard {
                                                itemData: modelData
                                                helpers: root.helpers
                                                showParentTitle: true
                                                onActivated: function(key) { root.navigateTo("itemdetail", key) }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        Text {
                            visible: root.visibleHubs.length === 0
                            text: "No recommendations available."
                            color: "#7f8fa3"
                            font.pixelSize: root.helpers ? root.helpers.sp(14) : 14
                        }
                    }

                    GridLayout {
                        visible: root.activeTab === "categories"
                        Layout.fillWidth: true
                        columns: Math.max(1, Math.floor(pageFlick.width / (root.helpers ? root.helpers.dp(340) : 340)))
                        columnSpacing: root.helpers ? root.helpers.dp(22) : 22
                        rowSpacing: root.helpers ? root.helpers.dp(22) : 22

                        Repeater {
                            model: root.categories
                            delegate: Rectangle {
                                visible: modelData.key && (modelData.title || modelData.tag)
                                property real cellWidth: root.helpers ? root.helpers.dp(318) : 318
                                Layout.preferredWidth: cellWidth
                                Layout.preferredHeight: root.helpers ? root.helpers.dp(160) : 160
                                radius: root.helpers ? root.helpers.dp(8) : 8
                                color: categoryHover.hovered ? "#26354a" : "#1a2430"
                                border.color: categoryHover.hovered ? "#f1b66a" : "#2a3545"
                                border.width: 1
                                clip: true

                                Image {
                                    anchors.fill: parent
                                    source: root.categoryImageUrl(modelData)
                                    fillMode: Image.PreserveAspectCrop
                                    opacity: 0.45
                                }
                                Rectangle {
                                    anchors.fill: parent
                                    color: "#15212c"
                                    opacity: 0.58
                                }
                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.title || modelData.tag || ""
                                    color: "#eef2f7"
                                    font.pixelSize: root.helpers ? root.helpers.sp(22) : 22
                                    font.weight: Font.DemiBold
                                }
                                HoverHandler { id: categoryHover }
                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.selectCategory(modelData)
                                }
                            }
                        }
                    }
                }
            }

            ColumnLayout {
                anchors.fill: parent
                spacing: 14
                visible: root.activeTab === "library"

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 14

                    ToolButton {
                        text: (root.activeCategoryTitle.length > 0 ? root.activeCategoryTitle : root.displayTitle(root.currentShortcut().title || "All")) + " ▾"
                        font.family: "Arial"
                        font.pixelSize: root.helpers ? root.helpers.sp(12) : 12
                        font.weight: Font.DemiBold
                        background: Rectangle { color: "transparent" }
                        onClicked: shortcutMenu.open()
                        Menu {
                            id: shortcutMenu
                            Repeater {
                                model: root.shortcutMenuEntries()
                                delegate: MenuItem {
                                    property bool separator: modelData.type === "separator"
                                    property var entryItem: modelData.item || ({})
                                    text: {
                                        if (modelData.type === "filter")
                                            return entryItem.title || entryItem.filter || ""
                                        if (modelData.type === "advanced")
                                            return "Advanced Filters"
                                        return root.displayTitle(entryItem.title || entryItem.key || "")
                                    }
                                    enabled: !separator && modelData.type !== "advanced"
                                    checkable: modelData.type === "shortcut"
                                    checked: modelData.type === "shortcut" && root.activeCategoryKey.length === 0 && root.selectedShortcutKey === entryItem.key
                                    height: separator ? (root.helpers ? root.helpers.dp(9) : 9) : implicitHeight
                                    contentItem: Text {
                                        visible: !separator
                                        text: parent.text
                                        color: parent.enabled ? "#d7dde6" : "#7f8fa3"
                                        font.pixelSize: root.helpers ? root.helpers.sp(12) : 12
                                        verticalAlignment: Text.AlignVCenter
                                        leftPadding: root.helpers ? root.helpers.dp(12) : 12
                                        rightPadding: root.helpers ? root.helpers.dp(12) : 12
                                    }
                                    background: Item {
                                        Rectangle {
                                            visible: separator
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            anchors.verticalCenter: parent.verticalCenter
                                            anchors.leftMargin: root.helpers ? root.helpers.dp(10) : 10
                                            anchors.rightMargin: root.helpers ? root.helpers.dp(10) : 10
                                            height: 1
                                            color: "#303640"
                                        }
                                    }
                                    onTriggered: {
                                        if (modelData.type === "shortcut")
                                            root.selectShortcut(entryItem.key)
                                        else if (modelData.type === "filter")
                                            root.chooseMetadataFilter(entryItem)
	                                    }
	                            }
	                        }
                        }
	                        Menu {
                            id: filterValueMenu
                            title: root.pendingFilterTitle
                            Repeater {
                                model: root.filterOptions
                                delegate: MenuItem {
                                    text: modelData.title || modelData.tag || modelData.key || ""
                                    onTriggered: root.selectFilterOption(modelData)
                                }
                            }
                        }
                    }

                    ToolButton {
                        visible: root.typeChoices.length > 1
                        text: (root.activeType ? root.activeType.title || "Type" : "Type") + " ▾"
                        font.family: "Arial"
                        font.pixelSize: root.helpers ? root.helpers.sp(12) : 12
                        font.weight: Font.DemiBold
                        background: Rectangle { color: "transparent" }
                        onClicked: typeMenu.open()
                        Menu {
                            id: typeMenu
                            Repeater {
                                model: root.typeChoices
                                delegate: MenuItem {
                                    text: modelData.title || modelData.type || "Type"
                                    checkable: true
                                    checked: root.activeType && root.activeType.key === modelData.key
                                    onTriggered: root.selectType(modelData.key)
                                }
                            }
                        }
                    }

                    ToolButton {
                        text: {
                            var sort = root.currentSort()
                            return "By " + root.sortDisplayTitle(sort) + " ▾"
                        }
                        font.family: "Arial"
                        font.pixelSize: root.helpers ? root.helpers.sp(12) : 12
                        font.weight: Font.DemiBold
                        background: Rectangle { color: "transparent" }
                        onClicked: sortMenu.open()
                        Menu {
                            id: sortMenu
                            Repeater {
                                model: root.sortChoices
                                delegate: MenuItem {
                                    text: modelData.title || modelData.key || ""
                                    checkable: true
                                    checked: root.selectedSortKey === modelData.key
                                    onTriggered: root.selectSort(modelData.key)
                                }
                            }
                        }
                    }

                    Text {
                        text: root.contents.length + " items"
                        color: "#7f8fa3"
                        font.pixelSize: root.helpers ? root.helpers.sp(13) : 13
                    }

                    Item { Layout.fillWidth: true }
                }

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    GridView {
                        id: libraryGrid
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        anchors.left: parent.left
                        anchors.right: quickIndexColumn.visible ? quickIndexColumn.left : parent.right
                        anchors.rightMargin: quickIndexColumn.visible ? (root.helpers ? root.helpers.dp(10) : 10) : 0
                        model: root.contents || []
                        cellWidth: root.helpers ? root.helpers.dp(168) : 168
                        cellHeight: root.helpers ? root.helpers.dp(268) : 268
                        clip: true
                        focus: true
                        activeFocusOnTab: true
                        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                        function scrollByPage(direction) {
                            var maxY = Math.max(0, contentHeight - height)
                            contentY = Math.max(0, Math.min(maxY, contentY + direction * height * 0.85))
                        }

                        delegate: PosterCard {
                            width: root.helpers ? root.helpers.dp(140) : 140
                            baseCardWidth: 140
                            baseCardHeight: modelData.media_type === "artist" || modelData.media_type === "album" ? 170 : 210
                            baseTitleHeight: 44
                            itemData: modelData
                            helpers: root.helpers
                            showParentTitle: true
                            onActivated: function(key) { root.activateLibraryItem(modelData, key) }
                        }
                    }

                    Column {
                        id: quickIndexColumn
                        visible: root.titleSortActive && root.quickIndex.length > 1
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: root.helpers ? root.helpers.dp(22) : 22
                        spacing: 3
                        Repeater {
                            model: root.quickIndex
                            delegate: Text {
                                text: modelData
                                color: quickHover.hovered ? "#f1b66a" : "#7f8fa3"
                                font.pixelSize: root.helpers ? root.helpers.sp(11) : 11
                                horizontalAlignment: Text.AlignHCenter
                                width: root.helpers ? root.helpers.dp(22) : 22
                                HoverHandler { id: quickHover; cursorShape: Qt.PointingHandCursor }
                                TapHandler { onTapped: root.scrollToIndex(modelData) }
                            }
                        }
                    }
                }
            }
        }
    }
}
