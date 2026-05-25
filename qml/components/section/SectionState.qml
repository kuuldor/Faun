import QtQuick

QtObject {
    id: root

    property var appState
    property var helpers
    property string sectionKey: ""
    property int initialActiveTabIndex: 0
    property string activeTab: "recommended"
    property int activeTabIndex: tabIndex(activeTab)
    property string selectedShortcutKey: "all"
    property string selectedTypeKey: ""
    property string selectedSortKey: ""
    property string selectedSortDirection: "asc"
    property string activeCategoryTitle: ""
    property string activeCategoryKey: ""
    property string pendingFilterTitle: ""
    property string pendingFilterKey: ""
    property string pendingFilterName: ""
    property bool typeSelectedExplicitly: false
    property var folderHistory: []
    property var typeCapabilityCache: ({})
    property string loadedSectionKey: ""
    property string sectionTitle: sectionDetail.title1 || sectionDetail.title || sectionDetail.librarySectionTitle || "Library"

    signal navigateTo(string view, var key)
    signal indexScrollRequested(var label)

    property var sectionDetail: {
        if (!appState)
            return {}
        try {
            var payload = JSON.parse(appState.sectionDetailJson)
            return payload.sectionKey === sectionKey ? (payload.item || {}) : {}
        } catch (e) {
            return {}
        }
    }
    property var contents: {
        if (!appState)
            return []
        try {
            var payload = JSON.parse(appState.sectionContentsJson)
            return payload.sectionKey === sectionKey ? (payload.items || []) : []
        } catch (e) {
            return []
        }
    }
    property var sectionHubs: {
        if (!appState)
            return []
        try {
            var payload = JSON.parse(appState.sectionHubsJson)
            return payload.sectionKey === sectionKey ? (payload.items || []) : []
        } catch (e) {
            return []
        }
    }
    property var categories: {
        if (!appState)
            return []
        try {
            var payload = JSON.parse(appState.sectionCategoriesJson)
            return payload.sectionKey === sectionKey ? (payload.items || []) : []
        } catch (e) {
            return []
        }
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
    property var tabs: sectionTabs()
    property var typeChoices: typePivots()
    property var activeType: currentType()
    property var sortChoices: allSortChoicesForType(activeType)
    property var filterChoices: allFilterChoices()
    property bool titleSortActive: {
        var sort = currentSort()
        var key = sort ? sort.key || "" : ""
        return activeTab === "library" && (key === "titleSort" || key === "title" || key === "artist.titleSort")
    }
    property var quickIndex: []

    onSectionKeyChanged: {
        browseCurrentSection()
    }

    onActiveTabChanged: {
        refreshLibraryContent()
    }

    onSectionDetailChanged: {
        if (loadedSectionKey !== sectionKey)
            return
        reconcileActiveTab()
        rebuildTypeCapabilityCache()
        ensureDefaults()
        refreshLibraryContent()
    }

    onTabsChanged: reconcileActiveTab()
    onSortChoicesChanged: ensureSortDefault()
    onContentsChanged: rebuildQuickIndex()
    onTitleSortActiveChanged: rebuildQuickIndex()

    Component.onCompleted: {
        browseCurrentSection()
    }

    function browseCurrentSection() {
        if (sectionKey.length === 0 || sectionKey === loadedSectionKey)
            return
        resetSectionState()
        rebuildQuickIndex()
        loadedSectionKey = sectionKey
        appState.browseSection(sectionKey)
    }

    function resetSectionState() {
        activeTab = tabName(initialActiveTabIndex)
        selectedShortcutKey = "all"
        selectedTypeKey = ""
        selectedSortKey = ""
        selectedSortDirection = "asc"
        activeCategoryTitle = ""
        activeCategoryKey = ""
        pendingFilterTitle = ""
        pendingFilterKey = ""
        pendingFilterName = ""
        typeSelectedExplicitly = false
        folderHistory = []
        typeCapabilityCache = ({})
    }

    function tabName(index) {
        var list = tabs || sectionTabs()
        if (index >= 0 && index < list.length)
            return list[index].tab || "recommended"
        return "recommended"
    }

    function tabIndex(tab) {
        var list = tabs || sectionTabs()
        for (var i = 0; i < list.length; i++) {
            if (list[i].tab === tab)
                return i
        }
        return 0
    }

    function tabExists(tab) {
        var list = tabs || sectionTabs()
        for (var i = 0; i < list.length; i++) {
            if (list[i].tab === tab)
                return true
        }
        return false
    }

    function reconcileActiveTab() {
        if (!tabExists(activeTab))
            activeTab = tabName(initialActiveTabIndex)
    }

    function sectionTabs() {
        return [
            { title: "Recommended", tab: "recommended" },
            { title: "Library", tab: "library" },
            isMusicSection()
                ? { title: "Playlists", tab: "playlists" }
                : { title: "Categories", tab: "categories" }
        ]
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
        var filters = filterChoices || []
        var statusFilters = []
        var contentFilters = []
        var otherFilters = []

        entries.push({ type: "allFilters", item: { title: "All" } })
        if (filters.length > 0)
            entries.push({ type: "separator" })

        for (var k = 0; k < filters.length; k++) {
            if (isStatusFilter(filters[k]))
                statusFilters.push(filters[k])
            else if (isContentMetadataFilter(filters[k]))
                contentFilters.push(filters[k])
            else
                otherFilters.push(filters[k])
        }

        for (var s = 0; s < statusFilters.length; s++)
            entries.push({ type: "filter", item: statusFilters[s] })

        if (statusFilters.length > 0 && contentFilters.length > 0)
            entries.push({ type: "separator" })

        for (var c = 0; c < contentFilters.length; c++)
            entries.push({ type: "filter", item: contentFilters[c] })

        if ((statusFilters.length > 0 || contentFilters.length > 0) && otherFilters.length > 0)
            entries.push({ type: "separator" })

        for (var o = 0; o < otherFilters.length; o++)
            entries.push({ type: "filter", item: otherFilters[o] })

        if (filters.length > 0) {
            entries.push({ type: "separator" })
            entries.push({ type: "advanced" })
        }

        return entries
    }

    function isStatusFilter(filter) {
        var name = (filter.filter || filter.key || filter.title || "").toString().toLowerCase()
        var statusNames = {
            watched: true,
            unwatched: true,
            unmatched: true,
            duplicate: true,
            duplicates: true,
            inprogress: true,
            progress: true,
            viewoffset: true
        }
        return statusNames[name] === true || filter.filterType === "boolean"
    }

    function isContentMetadataFilter(filter) {
        var name = (filter.filter || filter.key || filter.title || "").toString()
        var normalized = name.toLowerCase()
        var contentNames = {
            genre: true,
            year: true,
            decade: true,
            contentrating: true,
            collection: true,
            director: true,
            actor: true,
            writer: true,
            producer: true,
            country: true,
            studio: true,
            label: true,
            labels: true,
            artist: true,
            album: true,
            track: true,
            style: true,
            mood: true,
            audioLanguage: true,
            audiolanguage: true,
            subtitleLanguage: true,
            subtitlelanguage: true,
            language: true,
            originallanguage: true
        }
        return contentNames[normalized] === true
    }

    function typePivots() {
        var result = []
        var seen = {}
        var seenPhotoTypes = {}

        function capabilityCount(pivot) {
            if (!pivot)
                return 0
            return (pivot.Filter ? pivot.Filter.length : 0) + (pivot.Sort ? pivot.Sort.length : 0)
        }

        function mergePivot(existing, incoming) {
            var merged = {}
            for (var oldKey in existing)
                merged[oldKey] = existing[oldKey]
            for (var newKey in incoming) {
                if (newKey === "Filter" || newKey === "Sort") {
                    if (incoming[newKey] && incoming[newKey].length > 0)
                        merged[newKey] = incoming[newKey]
                } else if (incoming[newKey] !== undefined && incoming[newKey] !== null && incoming[newKey] !== "") {
                    merged[newKey] = incoming[newKey]
                }
            }
            return merged
        }

        function addPivot(pivot) {
            if (!pivot || !isMediaTypePivot(pivot))
                return
            if (isPhotoSection())
                pivot = normalizedPhotoPivot(pivot)
            var key = pivot.key || ""
            if (key.length === 0)
                return
            if (isPhotoSection()) {
                var photoType = mediaTypeNumber(pivot)
                if ((photoType === "13" || photoType === "14") && seenPhotoTypes[photoType])
                    return
                if (photoType === "13" || photoType === "14")
                    seenPhotoTypes[photoType] = true
            }
            if (seen[key] !== undefined) {
                var index = seen[key]
                var existing = result[index]
                if (capabilityCount(pivot) > capabilityCount(existing))
                    result[index] = mergePivot(existing, pivot)
                return
            }
            seen[key] = result.length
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

        if (isPhotoSection()) {
            if (!seenPhotoTypes["13"])
                addPivot({ key: "/library/sections/" + sectionKey + "/all?type=13", title: "Photos", type: "13" })
            if (!seenPhotoTypes["14"])
                addPivot({ key: "/library/sections/" + sectionKey + "/all?type=14", title: "Albums", type: "14" })
        }
        return result
    }

    function normalizedPhotoPivot(pivot) {
        var normalized = {}
        for (var field in pivot)
            normalized[field] = pivot[field]

        var photoType = mediaTypeNumber(normalized)
        if (photoType === "13" || photoType === "14") {
            normalized.type = photoType
        if (photoType === "13") {
            normalized.key = "/__faun/photo-flat/" + sectionKey
            normalized.title = "Photos"
        } else {
            normalized.key = baseSectionAllKey()
            if (!normalized.title || normalized.title.toString().toLowerCase() === "photos")
                normalized.title = "Albums"
        }
        }
        return normalized
    }

    function mediaTypeNumber(pivot) {
        if (!pivot)
            return ""
        var typeValue = (pivot.type || "").toString()
        if (typeValue.length > 0 && typeValue.match(/^[0-9]+$/))
            return typeValue
        var normalizedType = typeValue.toLowerCase()
        if (normalizedType === "photo")
            return "13"
        if (normalizedType === "photoalbum")
            return "14"
        if (normalizedType === "playlist")
            return "15"

        var key = (pivot.key || "").toString()
        var match = key.match(/[?&]type=([^&]+)/)
        if (match && match.length > 1)
            return decodeURIComponent(match[1])

        var title = (pivot.title || pivot.prompt || "").toString().toLowerCase()
        if (title === "photo" || title === "photos")
            return "13"
        if (title === "album" || title === "albums" || title === "photo album" || title === "photo albums")
            return "14"
        return ""
    }

    function isPhotoSection() {
        var sectionType = (sectionDetail.type || sectionDetail.librarySectionType || sectionDetail.viewGroup || "").toString().toLowerCase()
        var title = (sectionDetail.title || sectionDetail.title1 || sectionDetail.librarySectionTitle || "").toString().toLowerCase()
        return sectionType.indexOf("photo") >= 0 || title.indexOf("photo") >= 0
    }

    function isMusicSection() {
        if (isPhotoSection())
            return false
        var sectionType = (sectionDetail.type || sectionDetail.librarySectionType || sectionDetail.viewGroup || "").toString().toLowerCase()
        var title = (sectionDetail.title || sectionDetail.title1 || sectionDetail.librarySectionTitle || "").toString().toLowerCase()
        return sectionType === "artist" || sectionType === "album" || sectionType === "track"
            || sectionType.indexOf("music") >= 0 || title.indexOf("music") >= 0
    }

    function capabilityCacheKey(typeChoice) {
        if (!typeChoice)
            return sectionKey + "|"
        return sectionKey + "|" + (typeChoice.key || typeChoice.type || typeChoice.title || "")
    }

    function rebuildTypeCapabilityCache() {
        var cache = {}
        var choices = typePivots()
        for (var i = 0; i < choices.length; i++) {
            var choice = choices[i]
            cache[capabilityCacheKey(choice)] = {
                filters: normalizedFilterChoices(choice.Filter || []),
                sorts: normalizedSortChoices(choice.Sort || [])
            }
        }
        typeCapabilityCache = cache
    }

    function capabilitiesForType(typeChoice) {
        if (!typeChoice)
            return { filters: [], sorts: [] }

        var key = capabilityCacheKey(typeChoice)
        if (typeCapabilityCache && typeCapabilityCache[key])
            return typeCapabilityCache[key]

        return {
            filters: normalizedFilterChoices(typeChoice.Filter || []),
            sorts: normalizedSortChoices(typeChoice.Sort || [])
        }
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
        if (typeValue === "1" || typeValue === "2" || typeValue === "3" || typeValue === "4" || typeValue === "8" || typeValue === "9" || typeValue === "10" || typeValue === "13" || typeValue === "14" || typeValue === "15")
            return true
        return title === "movies"
            || title === "movie"
            || title === "tv shows"
            || title === "shows"
            || title === "seasons"
            || title === "episodes"
            || title === "artists"
            || title === "albums"
            || title === "photo albums"
            || title === "playlists"
            || title === "playlist"
            || title === "photos"
            || title === "photo"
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
        } else if (sectionType === "playlist") {
            typeNumber = "15"
            title = "Playlists"
        } else if (sectionType === "photo") {
            typeNumber = "13"
            title = "Photos"
        } else if (sectionType === "photoalbum") {
            typeNumber = "14"
            title = "Albums"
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
        if (normalized === "photo" || normalized === "photos")
            return "Photos"
        if (normalized === "photoalbum" || normalized === "photo albums")
            return "Albums"
        if (normalized === "track" || normalized === "tracks")
            return "Tracks"
        if (normalized === "playlist" || normalized === "playlists")
            return "Playlists"
        if (normalized === "folder" || typeChoice.key === "folder")
            return "Folder"
        return raw.length > 0 ? raw : "Media"
    }

    function isFolderView() {
        var type = displayType()
        return type && (type.key === "folder" || type.type === "folder")
    }

    function isFolderItem(item) {
        if (!item) return false
        if (item.__folderParent) return true
        var ratingKey = (item.rating_key || item.ratingKey || "").toString()
        if (ratingKey.length > 0 && ratingKey !== "0")
            return false
        return !!item.key
    }

    function isPlaylistView() {
        if (activeTab === "playlists")
            return true
        var type = displayType()
        return type ? mediaTypeNumber(type) === "15" : false
    }

    function currentFolderTitle() {
        if (activeCategoryTitle.length > 0)
            return activeCategoryTitle
        return mediaTypeTitle(displayType())
    }

    function canNavigateFolderUp() {
        return isFolderView() && folderHistory.length > 0
    }

    function folderContentsWithParent() {
        var result = (contents || []).slice()
        if (canNavigateFolderUp())
            result.unshift({ __folderParent: true, title: ".." })
        return result
    }

    function normalizedFilterChoices(source) {
        var result = []
        for (var i = 0; i < source.length; i++) {
            var item = source[i]
            var key = item.key || ""
            var filter = item.filter || item.name || ""
            if (key.length === 0 || filter.length === 0)
                continue
            result.push({
                title: item.title || item.prompt || filter,
                filter: filter,
                key: key,
                type: item.type || "",
                filterType: item.filterType || "",
                advanced: item.advanced || false
            })
        }
        return result
    }

    function allFilterChoices() {
        return capabilitiesForType(displayType()).filters
    }

    function normalizedSortChoices(source) {
        var result = []
        for (var i = 0; i < source.length; i++) {
            var item = source[i]
            var key = item.key || ""
            if (key.length === 0)
                continue
            result.push({
                title: item.title || key,
                key: key,
                descKey: item.descKey || "",
                defaultDirection: item.defaultDirection || "asc",
                default: item.default || false
            })
        }
        return result
    }

    function allSortChoicesForType(typeChoice) {
        var choices = capabilitiesForType(typeChoice).sorts
        if (choices.length > 0)
            return choices
        return [{ title: "Title", key: "titleSort", defaultDirection: "asc", default: true }]
    }

    function allSortChoices() {
        return allSortChoicesForType(displayType())
    }

    function ensureSortDefault() {
        var choices = sortChoices || []
        var selectedSortExists = false
        for (var existing = 0; existing < choices.length; existing++) {
            if (choices[existing].key === selectedSortKey) {
                selectedSortExists = true
                break
            }
        }
        if (selectedSortExists)
            return

        selectedSortKey = ""
        if (choices.length === 0)
            return

        for (var i = 0; i < choices.length; i++) {
            var key = choices[i].key || ""
            if (key === "titleSort" || key === "title" || key === "artist.titleSort") {
                selectedSortKey = key
                selectedSortDirection = choices[i].defaultDirection || "asc"
                return
            }
        }
        for (var j = 0; j < choices.length; j++) {
            if (choices[j].default) {
                selectedSortKey = choices[j].key || ""
                selectedSortDirection = choices[j].defaultDirection || "asc"
                return
            }
        }
        selectedSortKey = choices[0].key || ""
        selectedSortDirection = choices[0].defaultDirection || "asc"
    }

    function ensureDefaults() {
        var shortcutList = shortcuts || []
        var typeList = typeChoices || []
        if (!selectedShortcutKey && shortcutList.length > 0)
            selectedShortcutKey = shortcutList[0].key || "all"
        if (selectedTypeKey) {
            var selectedTypeExists = false
            for (var t = 0; t < typeList.length; t++) {
                if (typeList[t].key === selectedTypeKey) {
                    selectedTypeExists = true
                    break
                }
            }
            if (!selectedTypeExists) {
                selectedTypeKey = ""
                typeSelectedExplicitly = false
            }
        }
        if (!typeSelectedExplicitly && isPhotoSection() && activeCategoryKey.length === 0 && selectedTypeKey.indexOf("/__faun/photo-flat/") === 0)
            selectedTypeKey = ""
        if (!selectedTypeKey && typeList.length > 0) {
            if (isPhotoSection()) {
                for (var p = 0; p < typeList.length; p++) {
                    if (mediaTypeNumber(typeList[p]) === "14") {
                        selectedTypeKey = typeList[p].key || ""
                        break
                    }
                }
            }
            if (!selectedTypeKey)
                selectedTypeKey = typeList[0].key || ""
        }
        ensureSortDefault()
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

    function displayType() {
        var choices = typeChoices || []
        for (var i = 0; i < choices.length; i++) {
            if (choices[i].key === selectedTypeKey)
                return choices[i]
        }
        return choices.length > 0 ? choices[0] : null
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

    function sortDirectionIndicator() {
        return selectedSortDirection === "desc" ? "↓" : "↑"
    }

    function normalizedSortKey(sort) {
        if (!sort)
            return ""
        var key = (sort.key || "").toString()
        key = key.replace(":desc", "")
        var dot = key.lastIndexOf(".")
        if (dot >= 0)
            key = key.substring(dot + 1)
        return key
    }

    function rawSortKey(sort) {
        if (!sort)
            return ""
        return (sort.key || "").toString().replace(":desc", "")
    }

    function sortExtraVisible() {
        var key = normalizedSortKey(currentSort()).toLowerCase()
        var rawKey = rawSortKey(currentSort()).toLowerCase()
        return key.length > 0
            && !(rawKey.indexOf("episode") >= 0 && rawKey.indexOf("addedat") >= 0)
            && !(rawKey.indexOf("leaf") >= 0 && rawKey.indexOf("addedat") >= 0)
            && key !== "title"
            && key !== "titlesort"
            && key !== "sorttitle"
            && key !== "tagsort"
            && key !== "year"
    }

    function fieldPathValue(item, name) {
        if (!item || !name)
            return undefined

        var literal = item[name]
        if (literal !== undefined && literal !== null && literal !== "")
            return literal

        var parts = name.toString().split(".")
        if (parts.length < 2)
            return undefined

        var value = item
        for (var i = 0; i < parts.length; i++) {
            if (value === undefined || value === null)
                return undefined
            value = value[parts[i]]
        }

        return value !== undefined && value !== null && value !== "" ? value : undefined
    }

    function fieldValue(item, names) {
        if (!item)
            return undefined
        for (var i = 0; i < names.length; i++) {
            var value = fieldPathValue(item, names[i])
            if (value !== undefined)
                return value
        }
        return undefined
    }

    function formatDateValue(value) {
        if (value === undefined || value === null || value === "")
            return ""
        if (typeof value === "number") {
            if (value <= 0)
                return ""
            return Qt.formatDate(new Date(value * 1000), "MMM d, yyyy")
        }
        var text = value.toString()
        if (text.length >= 10 && text.charAt(4) === "-" && text.charAt(7) === "-")
            return Qt.formatDate(new Date(text), "MMM d, yyyy")
        return text
    }

    function formatNumberValue(value, decimals) {
        var number = Number(value)
        if (!isFinite(number) || number <= 0)
            return ""
        return decimals > 0 ? number.toFixed(decimals) : Math.round(number).toString()
    }

    function itemResolution(item) {
        if (!item)
            return ""

        var direct = fieldValue(item, ["videoResolution", "video_resolution", "resolution"])
        if (direct !== undefined && direct !== null && direct.toString().length > 0)
            return resolutionLabel(direct)

        var media = item.Media || item.media || []
        if (!media || media.length === 0)
            return ""

        var first = media[0] || {}
        if (first.videoResolution)
            return resolutionLabel(first.videoResolution)

        var height = Number(first.height || first.videoHeight || 0)
        if (height > 0)
            return resolutionLabel(height)
        return ""
    }

    function resolutionLabel(value) {
        if (value === undefined || value === null)
            return ""
        var text = value.toString()
        if (text.length === 0)
            return ""

        var lower = text.toLowerCase()
        if (lower === "4k" || lower === "uhd")
            return "4K"
        if (lower === "sd")
            return "SD"
        if (lower.charAt(lower.length - 1) === "p")
            return text

        var height = Number(text)
        if (!isFinite(height) || height <= 0)
            return text
        if (height >= 2000)
            return "4K"
        if (height >= 720)
            return Math.round(height) + "p"
        if (height >= 480)
            return Math.round(height) + "p"
        return "SD"
    }

    function sortExtraValue(item) {
        if (!sortExtraVisible())
            return ""

        var sort = currentSort()
        var key = normalizedSortKey(sort)
        var rawKey = rawSortKey(sort)
        var lower = key.toLowerCase()
        var rawLower = rawKey.toLowerCase()
        var value

        if (lower === "duration") {
            value = fieldValue(item, ["duration_ms", "duration"])
            return value && helpers ? helpers.formatDuration(value) : ""
        }
        if (lower === "mediaheight" || lower === "resolution" || lower === "videoresolution") {
            return itemResolution(item)
        }
        if (lower === "rating" || lower === "audiencerating" || lower === "userrating") {
            value = fieldValue(item, [key, lower, "rating", "audienceRating", "userRating"])
            var rating = formatNumberValue(value, 1)
            return rating.length > 0 ? rating : ""
        }
        if (lower === "addedat" || lower === "updatedat" || lower === "viewedat" || lower === "lastviewedat"
                || lower === "originallyavailableat") {
            value = fieldValue(item, [key, lower, "addedAt", "updatedAt", "viewedAt", "lastViewedAt",
                "originallyAvailableAt", "originally_available_at"])
            var date = formatDateValue(value)
            return date.length > 0 ? date : ""
        }
        if (lower === "contentrating") {
            value = fieldValue(item, ["contentRating", "content_rating"])
        } else {
            value = fieldValue(item, [key, lower])
        }
        return value !== undefined && value !== null && value.toString().length > 0 ? value : ""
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

    function activeTypeBaseKey() {
        var type = displayType()
        if (type && type.key) {
            var key = type.key || ""
            if (key.indexOf("/__faun/photo-flat/") === 0)
                return baseSectionAllKey()
            return absoluteSectionKey(type.key)
        }
        return baseSectionAllKey()
    }

    function absoluteSectionKey(key) {
        if (!key || key.length === 0)
            return baseSectionAllKey()
        if (key.charAt(0) === "/" || key.indexOf("http://") === 0 || key.indexOf("https://") === 0)
            return key
        return "/library/sections/" + sectionKey + "/" + key
    }

    function childContentKey(parentKey, childKey) {
        if (!childKey || childKey.length === 0)
            return parentKey || baseSectionAllKey()
        if (childKey.charAt(0) === "/" || childKey.indexOf("http://") === 0 || childKey.indexOf("https://") === 0)
            return childKey

        var parent = parentKey && parentKey.length > 0 ? parentKey : activeTypeBaseKey()
        parent = keyWithoutQuery(parent)
        while (parent.length > 1 && parent.charAt(parent.length - 1) === "/")
            parent = parent.substring(0, parent.length - 1)
        return parent + "/" + childKey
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
        var direction = selectedSortDirection || sort.defaultDirection || "asc"
        var key = sort.key || ""
        if (direction === "desc" && sort.descKey)
            return sort.descKey
        if (direction === "desc")
            return key.indexOf(":desc") >= 0 ? key : key + ":desc"
        if (key.indexOf(":desc") >= 0)
            return key.replace(":desc", "")
        return key
    }

    function contentKey() {
        if (activeCategoryKey.length > 0)
            return isFolderView() ? activeCategoryKey : replaceQueryParam(activeCategoryKey, "sort", sortValue(currentSort()))

        var shortcut = currentShortcut()
        var shortcutKey = shortcut ? shortcut.key || "all" : "all"
        var base = ""
        if (shortcutKey === "all" && selectedTypeKey.length > 0)
            base = absoluteSectionKey(selectedTypeKey)
        else if (shortcutKey === "all" && activeType && activeType.key)
            base = absoluteSectionKey(activeType.key)
        else if (shortcutKey === "all")
            base = baseSectionAllKey()
        else
            base = absoluteSectionKey(shortcutKey)

        var key = replaceQueryParam(base, "sort", sortValue(currentSort()))
        return key
    }

    function refreshLibraryContent() {
        if (!sectionKey || loadedSectionKey !== sectionKey)
            return
        if (activeTab === "playlists") {
            appState.browseSectionContent(sectionKey, "/playlists?playlistType=audio")
            return
        }
        if (activeTab !== "library")
            return
        ensureDefaults()
        appState.browseSectionContent(sectionKey, contentKey())
    }

    function selectShortcut(key) {
        selectedShortcutKey = key || "all"
        activeCategoryKey = ""
        activeCategoryTitle = ""
        folderHistory = []
        refreshLibraryContent()
    }

    function clearFilter() {
        activeCategoryKey = ""
        activeCategoryTitle = ""
        pendingFilterTitle = ""
        pendingFilterKey = ""
        pendingFilterName = ""
        selectedShortcutKey = "all"
        folderHistory = []
        refreshLibraryContent()
    }

    function selectType(key) {
        selectedTypeKey = key || ""
        typeSelectedExplicitly = true
        selectedSortKey = ""
        selectedSortDirection = "asc"
        selectedShortcutKey = "all"
        activeCategoryKey = ""
        activeCategoryTitle = ""
        pendingFilterTitle = ""
        pendingFilterKey = ""
        pendingFilterName = ""
        folderHistory = []
        ensureDefaults()
        refreshLibraryContent()
    }

    function selectSort(key) {
        var nextKey = key || ""
        if (nextKey.length > 0 && nextKey === selectedSortKey) {
            selectedSortDirection = selectedSortDirection === "desc" ? "asc" : "desc"
        } else {
            selectedSortKey = nextKey
            var sort = currentSort()
            selectedSortDirection = sort ? sort.defaultDirection || "asc" : "asc"
        }
        refreshLibraryContent()
    }

    function chooseMetadataFilter(filter) {
        pendingFilterTitle = filter.title || filter.filter || "Filter"
        pendingFilterKey = filter.key || ""
        pendingFilterName = filter.filter || ""
        if (filter.filterType === "boolean") {
            applyDirectFilter(filter, "1")
            return
        }
        if (pendingFilterKey.length > 0)
            appState.fetchSectionFilterOptions(pendingFilterKey)
    }

    function applyDirectFilter(filter, value) {
        var filterName = filter.filter || ""
        if (filterName.length === 0)
            return
        activeCategoryKey = mergedContentKey(activeTypeBaseKey(), [{ name: filterName, value: value }])
        activeCategoryTitle = filter.title || filter.filter || "Filtered"
        pendingFilterTitle = ""
        pendingFilterKey = ""
        pendingFilterName = ""
        selectedShortcutKey = "all"
        folderHistory = []
        refreshLibraryContent()
    }

    function selectFilterOption(option) {
        var value = option.key || option.id || option.ratingKey || option.title || option.tag || ""
        if (value.length === 0 || pendingFilterName.length === 0)
            return
        var key = mergedContentKey(activeTypeBaseKey(), [{ name: pendingFilterName, value: value }])
        activeCategoryKey = key
        activeCategoryTitle = option.title || option.tag || pendingFilterTitle
        selectedShortcutKey = "all"
        folderHistory = []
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
            activeCategoryKey = mergedContentKey(activeTypeBaseKey(), [{ name: filterName, value: value }])
        }
        activeCategoryTitle = item.title || item.tag || "Filtered"
        selectedShortcutKey = "all"
        folderHistory = []
        refreshLibraryContent()
    }

    function activateLibraryItem(item, key, queueItems) {
        if (key && key !== "0") {
            if (isPhotoItem(item)) {
                appState.preparePlaybackFromItems(key, JSON.stringify(queueItems || []))
                return
            }
            root.navigateTo("itemdetail", { ratingKey: key, sourceItem: item || {} })
            return
        }
        if (isPhotoSection() && item && (item.item_kind === "collection" || item.item_kind === "playable" || isPhotoContainer(item))) {
            var extractedKey = extractRatingKeyFromItem(item)
            if (isPhotoItem(item)) {
                appState.preparePlaybackFromItems(extractedKey, JSON.stringify(queueItems || []))
            } else {
                root.navigateTo("itemdetail", { ratingKey: extractedKey, sourceItem: item || {} })
            }
            return
        }
        if (item && item.key && isPhotoSection()) {
            activeCategoryKey = item.key
            activeCategoryTitle = item.title || item.tag || "Album"
            selectedShortcutKey = "all"
            folderHistory = []
            refreshLibraryContent()
            return
        }
        if (item && (item.item_kind === "person" || isByImageShortcut(currentShortcut()))) {
            selectPersonFilter(item)
        }
    }

    function playLibraryItem(item, key, queueItems) {
        if (!key || key === "0")
            return
        if (isPhotoItem(item)) {
            appState.preparePlaybackFromItems(key, JSON.stringify(queueItems || contents || []))
            return
        }
        if (isFolderItem(item) && !item.__folderParent) {
            var fullKey = childContentKey(contentKey(), key)
            appState.prepareFolderPlayback(fullKey)
            return
        }
        appState.preparePlayback(key)
    }

    function extractRatingKeyFromItem(item) {
        if (!item)
            return ""
        var ratingKey = (item.rating_key || item.ratingKey || "").toString()
        if (ratingKey.length > 0 && ratingKey !== "0")
            return ratingKey
        if (item.key) {
            var match = item.key.toString().match(/\/library\/metadata\/([0-9]+)/)
            if (match && match.length > 1)
                return match[1]
        }
        return ""
    }

    function isPhotoItem(item) {
        if (!item)
            return false
        var subtype = (item.item_subtype || item.media_type || item.type || "").toString().toLowerCase()
        return subtype === "photo" && !isPhotoContainer(item)
    }

    function isPhotoContainer(item) {
        if (!item)
            return false
        var subtype = (item.item_subtype || item.media_type || item.type || "").toString().toLowerCase()
        if (subtype !== "photo")
            return false
        var key = (item.key || "").toString()
        return key.indexOf("/children") >= 0
    }

    function selectCategory(category) {
        if (isFolderView()) {
            var history = folderHistory.slice()
            history.push({ key: contentKey(), title: currentFolderTitle() })
            folderHistory = history
            activeCategoryKey = childContentKey(contentKey(), category.key || "")
        } else {
            folderHistory = []
            activeCategoryKey = absoluteSectionKey(category.key || "")
        }
        activeCategoryTitle = category.title || category.tag || "Category"
        activeTab = "library"
        refreshLibraryContent()
    }

    function navigateFolderUp() {
        if (!canNavigateFolderUp())
            return

        var history = folderHistory.slice()
        var parent = history.pop()
        folderHistory = history
        activeCategoryKey = parent.key || ""
        activeCategoryTitle = parent.title || mediaTypeTitle(displayType())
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

    function rebuildQuickIndex() {
        quickIndex = buildQuickIndex()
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
