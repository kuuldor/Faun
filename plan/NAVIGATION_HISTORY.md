# Navigation History Restoration — Implementation Plan

## Objective

Restore exact page state (tab, filter, sort, category drill-down, folder breadcrumbs, scroll position) when navigating back. Works across all libraries and page types. Uses existing `navigationHistory` array enriched with state.

## Architecture

The existing navigation system uses `StackView.replace()` (pages destroyed/recreated) with manual `navigationHistory[]` breadcrumbs. We expand each breadcrumb entry to carry full page state, and each page applies its saved state on re-creation.

```
Navigate away:   currentHistoryEntry() captures full state → pushed to history[]
Navigate back:    history.pop() → replaceFromHistory() passes state → new page restores it
```

---

## Step 1 — Add `historyState` property to each page

Every page that needs state preservation adds:

```qml
property var historyState: ({})
```

Pages to modify:
- `qml/pages/SectionDetailPage.qml` (after `property string sectionKey: ""`)
- `qml/pages/SearchPage.qml` (after `property string searchQuery: ""`)
- `qml/pages/HubDetailPage.qml` (after `property var explicitHubData: null`)
- `qml/pages/HomePage.qml` (after `property var displayHubs: mergedHomeHubs()`)

---

## Step 2 — Add `savePageState()` function to each page

Each page exposes its current state. These functions are called by Main.qml's `currentHistoryEntry()`.

### 2a — `SectionDetailPage.savePageState()`

Add to `SectionDetailPage.qml` after the `scrollByPage` function:

```qml
function savePageState() {
    var state = {
        activeTab: sectionState.activeTab,
        selectedShortcutKey: sectionState.selectedShortcutKey,
        selectedTypeKey: sectionState.selectedTypeKey,
        selectedSortKey: sectionState.selectedSortKey,
        activeCategoryKey: sectionState.activeCategoryKey,
        activeCategoryTitle: sectionState.activeCategoryTitle,
        folderHistory: sectionState.folderHistory.slice(),
        scrollY_tab: pageFlick.contentY,
        scrollY_grid: libraryGrid.gridViewContentY(),
        scrollY_folder: libraryGrid.folderListContentY()
    }
    return state
}
```

### 2b — `SectionLibraryGrid` scroll accessors

Add to `SectionLibraryGrid.qml` after the `scrollByPage` function:

```qml
function gridViewContentY() { return libraryGrid.contentY }
function folderListContentY() { return folderList.contentY }
```

### 2c — `SearchPage.savePageState()`

Add to `SearchPage.qml` after the `scrollByPage` function:

```qml
function savePageState() {
    return { scrollY: searchFlickable.contentY }
}
```

### 2d — `HubDetailPage.savePageState()`

Add to `HubDetailPage.qml` after the `scrollByPage` function:

```qml
function savePageState() {
    return { scrollY: gridView.contentY }
}
```

### 2e — `HomePage.savePageState()`

Add to `HomePage.qml` after the `mergedHomeHubs` function or `scrollByPage`:

```qml
function savePageState() {
    return { scrollY: contentY }
}
```

---

## Step 3 — Update `currentHistoryEntry()` in Main.qml

File: `qml/Main.qml`, function `currentHistoryEntry()`.

Replace the entire function. Each branch calls `item.savePageState()` (duck-typed, via `typeof === "function"` check) and attaches the result to `entry.state`:

```qml
function currentHistoryEntry() {
    var item = stackView.currentItem
    if (!item) return { view: "home" }

    var entry = { view: "" }

    if (item.objectName === "sectionDetailPage") {
        entry.view = "sectiondetail"
        entry.key = item.sectionKey
        if (typeof item.savePageState === "function")
            entry.state = item.savePageState()
    } else if (item.objectName === "hubDetailPage" && item.explicitHubData) {
        entry.view = "combinedhub"
        entry.hub = item.explicitHubData
        if (typeof item.savePageState === "function")
            entry.state = item.savePageState()
    } else if (item.objectName === "hubDetailPage") {
        entry.view = "hubdetail"
        entry.key = item.hubIndex
        if (typeof item.savePageState === "function")
            entry.state = item.savePageState()
    } else if (item.objectName === "detailRouterPage") {
        entry.view = "itemdetail"
        entry.key = item.ratingKey
    } else if (item.objectName === "seasonDetailPage") {
        entry.view = "itemdetail"
        entry.key = item.seasonKey
    } else if (item.objectName === "movieDetailPage" || item.objectName === "showDetailPage"
            || item.objectName === "episodeDetailPage" || item.objectName === "trackDetailPage") {
        entry.view = "itemdetail"
        entry.key = detailKey()
    } else if (item.objectName === "personDetailPage") {
        entry.view = "persondetail"
        entry.person = currentPerson
    } else if (item.objectName === "searchPage") {
        entry.view = "search"
        entry.key = item.searchQuery
        if (typeof item.savePageState === "function")
            entry.state = item.savePageState()
    } else if (item.objectName === "settingsPage") {
        entry.view = "settings"
    } else if (item.objectName === "homePage") {
        entry.view = "home"
        if (typeof item.savePageState === "function")
            entry.state = item.savePageState()
    } else {
        return { view: "home" }
    }

    return entry
}
```

---

## Step 4 — Update `replaceFromHistory()` in Main.qml

File: `qml/Main.qml`, function `replaceFromHistory()`.

Pass `entry.state` as `historyState` property to each new page:

```qml
function replaceFromHistory(entry) {
    if (entry.view === "sectiondetail") {
        appState.browseSection(entry.key)
        stackView.replace(null, sectionDetailPage,
            { sectionKey: entry.key, historyState: entry.state || {} }, StackView.Immediate)
    } else if (entry.view === "hubdetail") {
        appState.selectHub(entry.key)
        currentExplicitHub = null
        stackView.replace(null, hubDetailPage,
            { hubIndex: entry.key, historyState: entry.state || {} }, StackView.Immediate)
    } else if (entry.view === "combinedhub") {
        currentExplicitHub = entry.hub || null
        stackView.replace(null, hubDetailPage,
            { explicitHubData: currentExplicitHub, historyState: entry.state || {} }, StackView.Immediate)
    } else if (entry.view === "itemdetail") {
        stackView.replace(null, detailRouterPage,
            { ratingKey: entry.key }, StackView.Immediate)
    } else if (entry.view === "persondetail") {
        currentPerson = entry.person || {}
        stackView.replace(null, personDetailPage, {}, StackView.Immediate)
    } else if (entry.view === "search") {
        appState.performSearch(entry.key)
        stackView.replace(null, searchPage,
            { searchQuery: entry.key, historyState: entry.state || {} }, StackView.Immediate)
    } else if (entry.view === "settings") {
        appState.fetchServers()
        stackView.replace(null, settingsPage, {}, StackView.Immediate)
    } else {
        stackView.replace(null, homePage,
            { historyState: entry.state || {} }, StackView.Immediate)
    }
}
```

---

## Step 5 — SectionState restoration from history

File: `qml/components/section/SectionState.qml`.

### 5a — Add `historyState` and `_restoringFromHistory` properties

After the existing property declarations (after `property var typeCapabilityCache: ({})`):

```qml
property var historyState: ({})
property bool _restoringFromHistory: false
```

### 5b — Fix double-fetch

Replace the `onSectionKeyChanged` and `Component.onCompleted` handlers. The current code (lines ~63-81) resets state and calls `browseSection` from both places, causing a redundant API call when navigating. The fix:

```qml
onSectionKeyChanged: {
    if (_restoringFromHistory)
        return
    resetSectionState()
    if (sectionKey)
        appState.browseSection(sectionKey)
}

Component.onCompleted: {
    if (_restoringFromHistory)
        return
    resetSectionState()
    if (sectionKey)
        appState.browseSection(sectionKey)
}
```

### 5c — Add `restoreHistoryState()` function

Add after `resetSectionState()`:

```qml
function restoreHistoryState(state) {
    if (!state) return
    _restoringFromHistory = true
    if (state.activeTab) activeTab = state.activeTab
    if (state.selectedShortcutKey) selectedShortcutKey = state.selectedShortcutKey
    if (state.selectedTypeKey) selectedTypeKey = state.selectedTypeKey
    if (state.selectedSortKey) selectedSortKey = state.selectedSortKey
    if (state.activeCategoryKey) activeCategoryKey = state.activeCategoryKey
    if (state.activeCategoryTitle) activeCategoryTitle = state.activeCategoryTitle
    if (state.folderHistory && state.folderHistory.length > 0)
        folderHistory = state.folderHistory.slice()
}
```

**How the double-fetch fix works**: When `_restoringFromHistory` is true, both `onSectionKeyChanged` and `Component.onCompleted` skip `browseSection()`. The data was already fetched by `replaceFromHistory()` calling `appState.browseSection(key)`. The `onSectionDetailChanged` handler fires from the already-set section data and calls `refreshLibraryContent()`, which restores the library view with the correct filters.

---

## Step 6 — `SectionDetailPage` connects historyState

File: `qml/pages/SectionDetailPage.qml`.

### 6a — Add `historyState` property

After `property string sectionKey: ""`:

```qml
property var historyState: ({})
```

### 6b — Pass `historyState` to `SectionState`

Modify the `SectionState` block:

```qml
SectionState {
    id: sectionState
    appState: root.appState
    helpers: root.helpers
    sectionKey: root.sectionKey
    historyState: root.historyState
    onNavigateTo: function(view, key) { root.navigateTo(view, key) }
}
```

### 6c — Call `restoreHistoryState` and restore scroll

Add after the `SectionState` block (before the closing `}` of the root Item):

```qml
Component.onCompleted: {
    if (historyState && Object.keys(historyState).length > 0) {
        sectionState.restoreHistoryState(historyState)
        scrollRestoreTimer.start()
    }
}

Timer {
    id: scrollRestoreTimer
    interval: 0
    repeat: false
    onTriggered: {
        if (historyState.scrollY_tab !== undefined) {
            var maxY = Math.max(0, pageFlick.contentHeight - pageFlick.height)
            pageFlick.contentY = Math.min(historyState.scrollY_tab, maxY)
        }
        if (historyState.scrollY_grid !== undefined)
            libraryGrid.restoreScroll(historyState.scrollY_grid)
        if (historyState.scrollY_folder !== undefined)
            libraryGrid.restoreFolderScroll(historyState.scrollY_folder)
    }
}
```

### 6d — Add scroll restore helpers to `SectionLibraryGrid`

File: `qml/components/section/SectionLibraryGrid.qml`, after the contentY accessor functions from Step 2b:

```qml
function restoreScroll(y) {
    var maxY = Math.max(0, libraryGrid.contentHeight - libraryGrid.height)
    libraryGrid.contentY = Math.min(y, maxY)
}

function restoreFolderScroll(y) {
    var maxY = Math.max(0, folderList.contentHeight - folderList.height)
    folderList.contentY = Math.min(y, maxY)
}
```

---

## Step 7 — Scroll restoration for other pages

Each page follows the same pattern: a `Component.onCompleted` handler that starts a zero-interval Timer, and the Timer sets `contentY` from `historyState`.

### 7a — HomePage

Add to `HomePage.qml` at the end of the root Flickable:

```qml
Component.onCompleted: {
    if (historyState && historyState.scrollY !== undefined)
        scrollRestoreTimer.start()
}

Timer {
    id: scrollRestoreTimer
    interval: 0
    repeat: false
    onTriggered: {
        if (historyState.scrollY !== undefined) {
            var maxY = Math.max(0, contentHeight - height)
            contentY = Math.min(historyState.scrollY, maxY)
        }
    }
}
```

### 7b — SearchPage

Add to `SearchPage.qml` at the end of the root Item:

```qml
Component.onCompleted: {
    if (historyState && historyState.scrollY !== undefined) {
        scrollRestoreTimer.start()
    }
}

Timer {
    id: scrollRestoreTimer
    interval: 10
    repeat: true
    property int attempts: 0
    onTriggered: {
        attempts++
        var targetY = historyState.scrollY || 0
        if (searchFlickable.contentHeight > targetY || attempts > 20) {
            var maxY = Math.max(0, searchFlickable.contentHeight - searchFlickable.height)
            searchFlickable.contentY = Math.min(targetY, maxY)
            stop()
        }
    }
}
```

Note: SearchPage uses a retry Timer (interval 10ms, up to 20 attempts) because search results load asynchronously from the network. The retry waits until `contentHeight > targetY`, meaning content has loaded far enough to scroll.

### 7c — HubDetailPage

Add to `HubDetailPage.qml` at the end of the root Item:

```qml
Component.onCompleted: {
    if (historyState && historyState.scrollY !== undefined) {
        scrollRestoreTimer.start()
    }
}

Timer {
    id: scrollRestoreTimer
    interval: 10
    repeat: true
    property int attempts: 0
    onTriggered: {
        attempts++
        var targetY = historyState.scrollY || 0
        if (gridView.contentHeight > targetY || attempts > 20) {
            var maxY = Math.max(0, gridView.contentHeight - gridView.height)
            gridView.contentY = Math.min(targetY, maxY)
            stop()
        }
    }
}
```

Same retry approach as SearchPage — hub detail data may load asynchronously.

---

## Step 8 — Edge cases

### 8a — Content not tall enough yet

For pages with async data loading (SearchPage, HubDetailPage), the scroll restore uses a repeating Timer with retry counts (max 20 attempts = 200ms). This waits for the data to load and the Flickable's `contentHeight` to grow beyond the saved scroll position. For pages with cached/synchronous content (SectionDetailPage, HomePage), the `interval: 0` single-shot Timer is sufficient since bindings resolve before the timer fires.

### 8b — Scroll position beyond available content

All scroll restoration clamps to `Math.min(targetY, contentHeight - height)`. If the restored view has fewer items than before (e.g., a filter was applied), the scroll won't exceed available content.

### 8c — Cross-library navigation

History entries store `sectionKey` which uniquely identifies each library section. Navigation flow example:

```
Home → Movies section (key="1") → TV Shows section (key="2") → movie detail
  → Back: returns to TV Shows section (key="2"), restores TV Shows state
  → Back: returns to Movies section (key="1"), restores Movies state
  → Back: returns to Home
```

Each section's state is independent. No cross-contamination.

---

## Implementation Order

1. **Step 1** — Add `historyState` property to all 4 page files (SectionDetailPage, SearchPage, HubDetailPage, HomePage)
2. **Step 2** — Add `savePageState()` and scroll accessors to all pages
3. **Step 3** — Rewrite `currentHistoryEntry()` in Main.qml
4. **Step 4** — Update `replaceFromHistory()` in Main.qml
5. **Step 5** — Modify `SectionState.qml` (flag + restore + skip double-fetch)
6. **Step 6** — Wire `SectionDetailPage` with timer-based scroll restore
7. **Step 7** — Add scroll restoration to SearchPage, HubDetailPage, HomePage
8. **Step 8** — Edge case handling is already built into Steps 6-7
9. **Build and verify**

---

## Files modified

| File | Changes |
|---|---|
| `qml/Main.qml` | Rewrite `currentHistoryEntry()`, update `replaceFromHistory()` |
| `qml/components/section/SectionState.qml` | Add `historyState`, `_restoringFromHistory`, `restoreHistoryState()`, fix double-fetch in `onSectionKeyChanged`/`Component.onCompleted` |
| `qml/pages/SectionDetailPage.qml` | Add `historyState`, pass to SectionState, add `Component.onCompleted` + scroll timer |
| `qml/components/section/SectionLibraryGrid.qml` | Add `gridViewContentY()`, `folderListContentY()`, `restoreScroll()`, `restoreFolderScroll()` |
| `qml/pages/SearchPage.qml` | Add `historyState`, `savePageState()`, retry-based scroll timer |
| `qml/pages/HubDetailPage.qml` | Add `historyState`, `savePageState()`, retry-based scroll timer |
| `qml/pages/HomePage.qml` | Add `historyState`, `savePageState()`, single-shot scroll timer |

No C++ changes. Pure QML.
