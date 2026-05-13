import QtQuick

QtObject {
    id: root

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
    property string sectionTitle: sectionDetail.title1 || sectionDetail.title || sectionDetail.librarySectionTitle || "Library"

    signal navigateTo(string view, var key)
    signal indexScrollRequested(var label)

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
        var seen = {}

        function addPivot(pivot) {
            if (!pivot || !isMediaTypePivot(pivot))
                return
            var key = pivot.key || ""
            if (key.length === 0 || seen[key])
                return
            seen[key] = true
            result.push(pivot)
        }

        var types = sectionDetail.Type || []
        for (var t = 0; t < types.length; t++)
            addPivot(types[t])

        var metaTypes = sectionDetail.Meta && sectionDetail.Meta.Type ? sectionDetail.Meta.Type : []
        for (var m = 0; m < metaTypes.length; m++)
            addPivot(metaTypes[m])

        var dirs = sectionDetail.Directory || []
        for (var i = 0; i < dirs.length; i++) {
            var dir = dirs[i]
            addPivot(dir)
        }

        if (result.length === 0) {
            var fallback = fallbackMediaTypePivot()
            if (fallback)
                addPivot(fallback)
        }

        for (var j = 0; j < dirs.length; j++) {
            var folderDir = dirs[j]
            if (folderDir.key === "folder")
                addPivot({ key: folderDir.key, title: "Folder", type: "folder" })
        }
        return result
    }

    function isMediaTypePivot(pivot) {
        if (!pivot)
            return false
        if (pivot.search || (pivot.key || "").toString().indexOf("search") === 0)
            return false
        if (pivot.key === "folder")
            return true
        var key = (pivot.key || "").toString()
        var typeValue = (pivot.type || "").toString()
        var title = (pivot.title || "").toString().toLowerCase()

        if (key.indexOf("/all?type=") >= 0 || key.indexOf("all?type=") === 0 || key.indexOf("?type=") >= 0)
            return true
        if (pivot.Filter || pivot.Sort)
            return true
        if (typeValue === "1" || typeValue === "2" || typeValue === "3" || typeValue === "4" || typeValue === "8" || typeValue === "9" || typeValue === "10")
            return true
        return title === "movies"
            || title === "movie"
            || title === "tv shows"
            || title === "shows"
            || title === "seasons"
            || title === "episodes"
            || title === "artists"
            || title === "albums"
            || title === "tracks"
    }

    function fallbackMediaTypePivot() {
        var sectionType = (sectionDetail.type || sectionDetail.librarySectionType || sectionDetail.viewGroup || "").toString().toLowerCase()
        if ((!sectionType || sectionType === "secondary") && contents.length > 0)
            sectionType = (contents[0].media_type || contents[0].type || "").toString().toLowerCase()

        var typeNumber = ""
        var title = ""
        if (sectionType === "movie") {
            typeNumber = "1"
            title = "Movies"
        } else if (sectionType === "show") {
            typeNumber = "2"
            title = "TV Shows"
        } else if (sectionType === "season") {
            typeNumber = "3"
            title = "Seasons"
        } else if (sectionType === "episode") {
            typeNumber = "4"
            title = "Episodes"
        } else if (sectionType === "artist") {
            typeNumber = "8"
            title = "Artists"
        } else if (sectionType === "album") {
            typeNumber = "9"
            title = "Albums"
        } else if (sectionType === "track") {
            typeNumber = "10"
            title = "Tracks"
        }

        if (typeNumber.length === 0)
            return null
        return { key: "/library/sections/" + sectionKey + "/all?type=" + typeNumber, title: title, type: typeNumber }
    }

    function mediaTypeTitle(typeChoice) {
        if (!typeChoice)
            return "Media"

        var raw = (typeChoice.title || typeChoice.type || typeChoice.key || "").toString()
        var normalized = raw.toLowerCase()
        if (normalized === "movie" || normalized === "movies")
            return "Movies"
        if (normalized === "show" || normalized === "shows" || normalized === "tv show" || normalized === "tv shows")
            return "TV Shows"
        if (normalized === "season" || normalized === "seasons")
            return "Seasons"
        if (normalized === "episode" || normalized === "episodes")
            return "Episodes"
        if (normalized === "artist" || normalized === "artists")
            return "Artists"
        if (normalized === "album" || normalized === "albums")
            return "Albums"
        if (normalized === "track" || normalized === "tracks")
            return "Tracks"
        if (normalized === "folder" || typeChoice.key === "folder")
            return "Folder"
        return raw.length > 0 ? raw : "Media"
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
            ordered.push({
                title: fallback.title,
                filter: sourceItem.filter || fallback.filter,
                key: sourceItem.key || fallback.key,
                type: sourceItem.type || fallback.type || "",
                filterType: sourceItem.filterType || fallback.filterType || ""
            })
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
            ordered.push({
                title: fallback.title,
                key: fallback.key,
                descKey: sourceItem.descKey || fallback.descKey || "",
                defaultDirection: sourceItem.defaultDirection || fallback.defaultDirection || "asc",
                default: sourceItem.default || fallback.default || false
            })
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
            base = absoluteSectionKey(activeType.key)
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

    function itemIndexTitle(item) {
        if (!item)
            return ""

        var sortTitle = item.titleSort || item.title_sort || item.sortTitle || item.tagSort || item.tag_sort || ""
        sortTitle = sortTitle.toString().trim()
        if (sortTitle.length > 0)
            return sortTitle

        var displayTitle = item.title || item.tag || ""
        displayTitle = displayTitle.toString().trim()
        if (displayTitle.length === 0)
            return ""

        if (titleSortActive) {
            var lower = displayTitle.toLowerCase()
            if (lower.indexOf("the ") === 0)
                return displayTitle.substring(4).trim()
            if (lower.indexOf("an ") === 0)
                return displayTitle.substring(3).trim()
            if (lower.indexOf("a ") === 0)
                return displayTitle.substring(2).trim()
        }
        return displayTitle
    }

    function itemFirstChar(item) {
        var title = itemIndexTitle(item)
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
        indexScrollRequested(label)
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
}
