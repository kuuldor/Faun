# Faun — Design Document

## Overview

Faun is a cross-platform Plex Media Player built with C++, Qt6, and libmpv. The UI follows a PlexWeb-style layout with a dark theme.

## Technology Choices

| Layer | Choice | Rationale |
|-------|--------|-----------|
| Language | C++17 | Direct Qt6 integration, no FFI bridge |
| UI framework | Qt6 (Quick, Qml) | Native widgets, mature QML declarative UI |
| HTTP | `QNetworkAccessManager` | Async, Qt event-loop integrated |
| JSON | `QJsonDocument` | Qt-native, no external dependency |
| Video | libmpv | Battle-tested media player, OpenGL-renderable output |
| Build | CMake | Standard C++ build system, first-class Qt6 support |

## Source Layout

```
Faun/
  src/
    main.cpp                Application entry point
    AppContext.h/.cpp        QObject — QML-visible state (auth, hubs, servers)
    PlexClient.h/.cpp        HTTP client (QNetworkAccessManager wrappers)
    Models.h                 Shared data structures
    VideoSurface.h/.cpp      QQuickFramebufferObject video surface (stub)
  qml/
    Main.qml                 Full UI layout
  CMakeLists.txt
```

## Component Responsibilities

### `main.cpp`
- Creates `QGuiApplication` and `QQmlApplicationEngine`
- Registers `VideoSurface` QML type (`com.faun.native`)
- Loads `Main.qml` from the Qt resource system

### `AppContext` (QObject, QML type `com.faun.app` / `AppState`)
- QML-visible properties via `Q_PROPERTY`:
  - `authToken`, `loginCode`, `loginStatus`, `serverUrl`, `serverName`
  - `hubDataJson`, `heroItemJson`, `serversJson`, `sectionsJson`
  - `currentHubJson`, `sectionContentsJson`, `itemDetailJson`, `childrenJson`
- QML-invokable methods:
  - `trySavedAuth()` — auto-login with saved token
  - `startDeviceLogin()`, `pollDeviceLogin()` — PIN-based auth
  - `refreshHubs()`, `refreshSections()` — data fetching
  - `fetchServers()` — server discovery
  - `selectHub(int)`, `browseSection(key)`, `showItemDetail(key)` — navigation data
  - `browseChildren(key)` — fetch children (seasons/episodes)
  - `sectionDataJson(key)`, `childrenDataJson(key)` — cached lookups
- Owns a `QNetworkAccessManager` for HTTP requests
- Token, server URL, and server name persisted via `QSettings`
- Section content cached per key in `m_sectionCache`
- Children content cached per key in `m_childrenCache`

### `PlexClient`
- Stateless HTTP helper wrapping `QNetworkAccessManager`
- Methods: `requestPin()`, `checkPin()`, `fetchResources()`, `fetchHubs()`, `fetchLibrarySections()`, `fetchSectionContents()`, `fetchItemDetails()`, `fetchChildren()`
- All calls are async — results delivered via `std::function` callbacks
- Handles Plex-specific headers (`X-Plex-Token`, `X-Plex-Client-Identifier`, etc.)

### `Models.h`
- C++ structs with `Q_GADGET` for QML integration:
  - `MediaServer` — name, uri, machineIdentifier
  - `HubInfo` — title, hubType, size, items[]
  - `MediaItem` — ratingKey, title, summary, year, durationMs, thumb, art, grandparentThumb, mediaType, season/episode info
  - `PlayQueueEntry`, `PlaybackState`, `TimelineState`
- Each struct has `toJson()` / `fromJson()` for serialization

### `VideoSurface`
- C++ `QQuickFramebufferObject` subclass
- Registered as QML type `com.faun.native` 1.0 `VideoSurface`
- Renderer creates an OpenGL FBO — stub (no mpv wiring)

## UI Layout

```
┌─────────────────────────────────────────────────────────┐
│ [☰] Faun  [◂]  [Search...              ]  [⚙] [✓]    │ Top toolbar
├──────────┬──────────────────────────────────────────────┤
│ Home     │  Hero Banner (backdrop art, title, metadata) │
│ Movies   │  [Play]  [Details]                           │
│ TV Shows │                                              │
│ Music    │  Hub Rail: "Continue Watching"               │
│ ...      │  [poster] [poster] [poster] [poster] →      │
│          ├──────────────────────────────────────────────┤
│ Connected│  Hub Rail: "Recently Added"                  │
│          │  [poster] [poster] [poster] [poster] →      │
└──────────┴──────────────────────────────────────────────┘
```

- **Top toolbar**: hamburger (toggle left panel), "Faun" logo, back button (history-aware), search bar, settings icon, login status icon
- **Left panel** (collapsible, 220px): Home + library sections from Plex API + login panel / server name
- **Right content**: StackView with replace-based navigation (no push animation)
- **Hero banner**: featured item with backdrop art, dynamic title, year, duration, episode info
- **Hub rails**: horizontal scrollable poster cards with hover effects
- **Navigation**: `historyDepth`-tracked replace-based, back restores exact previous page
- **Color palette**: dark blue-grey (`#0b0f14` base, `#1a2331` cards, `#f1b66a` accent)

### Pages

| Page | Navigation | Content |
|------|-----------|---------|
| Home | Root (`replace`) | Hero banner + hub rails |
| Section Detail | Replace + history | Grid of all items in a library section |
| Hub Detail | Replace + history | Grid of items in a hub |
| Item Detail | Replace + history | Poster, backdrop, metadata, Cast & Crew, Media Info, Related |
| Settings | Replace + history | Server list, manual URL, token, re-auth |
| Season Detail | Replace + history | Season poster, episode count, episode list with thumbnails |

### Item Detail Page (Movie)

```
┌──────────────────────────────────────────────┐
│ ▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓│ Backdrop art (dimmed)
│ ┌──────┐  Title                              │
│ │Poster│  Year • Duration • Rating • ★ score  │
│ │      │  [Genre] [Genre] [Genre]            │
│ └──────┘  Directed by ...                    │
│          Studio                              │
│          [▶ Play] [✓] [⋯]                    │
│          Summary text...                     │
│                                              │
│ Cast & Crew ─────────────────────────────────│
│ [photo] [photo] [photo] [photo] →            │
│ Name     Name     Name     Name              │
│ Role     Role     Role     Role              │
│                                              │
│ Media Info ──────────────────────────────────│
│ [1080p] [H264] [AAC] [5.1 ch] [Sub: English]│
│                                              │
│ More Like This ──────────────────────────────│
│ [poster] [poster] [poster] →                 │
└──────────────────────────────────────────────┘
```

### Item Detail Page (TV Show)

```
┌──────────────────────────────────────────────┐
│ ▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓│ Backdrop art (dimmed)
│ ┌──────┐  Title                              │
│ │Poster│  Year • Duration • Rating • ★ score  │
│ │      │  [Genre] [Genre] [Genre]            │
│ └──────┘  Directed by ...                    │
│          Studio                              │
│          [▶ Play] [✓] [⋯]                    │
│          Summary text...                     │
│                                              │
│ Cast & Crew ─────────────────────────────────│
│ [photo] [photo] [photo] [photo] →            │
│                                              │
│ Seasons ─────────────────────────────────────│
│ [S1 poster] [S2 poster] [S3 poster] →        │
│ Season 1    Season 2    Season 3             │
│                                              │
│ Media Info ──────────────────────────────────│
│ [1080p] [H264] [AAC] [5.1 ch] [Sub: English]│
│                                              │
│ More Like This ──────────────────────────────│
│ [poster] [poster] [poster] →                 │
└──────────────────────────────────────────────┘
```

### Season Detail Page

```
┌──────────────────────────────────────────────┐
│ Show Name (clickable link)                    │
│ Season 1                                      │
│ ┌─────────┐  10 episodes                      │
│ │Season   │  Summary text...                  │
│ │Poster   │                                   │
│ └─────────┘                                   │
│ ───────────────────────────────────────────── │
│ Episodes                                      │
│                                               │
│ 1 [thumb] Episode Title        42 min    ✓    │
│ 2 [thumb] Episode Title        38 min    ✓    │
│ 3 [thumb] Episode Title        45 min         │
│ ...                                           │
└──────────────────────────────────────────────┘
```

### Poster Card Hover Effects

- Scale up to 1.05× with spring animation
- Amber ▶ play button fades in at center
- Border color lightens
- Bottom gradient for label readability
- Shared `posterCardDelegate` component for home rails
- Clickable item titles with hover underline and hand cursor

## AppContext → QML Contract

### Properties

| Property | Description |
|----------|-------------|
| `authToken` | Plex auth token (persisted, used for image URLs) |
| `loginCode` | PIN code for device login |
| `loginStatus` | Current auth status message |
| `serverUrl` | Selected Plex server URL (persisted) |
| `serverName` | Selected Plex server name (persisted) |
| `hubDataJson` | JSON array of HubInfo objects |
| `heroItemJson` | JSON object — first item from first non-empty hub |
| `serversJson` | JSON array of MediaServer objects |
| `sectionsJson` | JSON array of library section directories |
| `sectionContentsJson` | JSON array — items in browsed section |
| `currentHubJson` | JSON object — hub selected via `selectHub()` |
| `itemDetailJson` | JSON object — full metadata for selected item |
| `childrenJson` | JSON array — children (seasons/episodes) fetched via browseChildren |

### Methods

| Method | Description |
|--------|-------------|
| `trySavedAuth()` | Auto-connect with persisted token/server |
| `startDeviceLogin()` | Request PIN from plex.tv |
| `pollDeviceLogin()` | Check if PIN was authorized |
| `refreshHubs()` | Fetch hubs from selected PMS |
| `refreshSections()` | Fetch library sections from PMS |
| `fetchServers()` | Fetch server list from plex.tv |
| `selectHub(int)` | Set `currentHubJson` for hub detail |
| `browseSection(key)` | Fetch and cache section contents |
| `showItemDetail(key)` | Fetch full item metadata |
| `browseChildren(key)` | Fetch children (seasons or episodes) |
| `sectionDataJson(key)` | Return cached section data |
| `childrenDataJson(key)` | Return cached children data |

## Data Flow

### Device Login

```
QML "Get Code" / "Open plex.tv/link"
  → AppContext::startDeviceLogin()
    → PlexClient::requestPin()       ──→ plex.tv API
  ← loginCode, loginStatus

QML Timer (5s interval)
  → AppContext::pollDeviceLogin()
    → PlexClient::checkPin()         ──→ plex.tv API
    → PlexClient::fetchResources()   ──→ plex.tv API
  ← authToken, serverUrl, serverName, serversJson
  → refreshHubs(), refreshSections()
```

### Auto-login (restart)

```
QML Component.onCompleted
  → AppContext::trySavedAuth()
    → loads token + serverUrl + serverName from QSettings
    → PlexClient::fetchResources()   ──→ plex.tv API (get fresh servers)
    → matches serverName to cached URL
  → refreshHubs(), refreshSections()
```

### Library Section Browsing

```
Left panel section click
  → AppContext::browseSection(key)   ──→ Plex PMS /library/sections/{key}/all
  → caches result in m_sectionCache[key]
  → updates sectionContentsJson
  ← sectionDetailPage shows grid of items
```

### Item Detail

```
Poster card click
  → AppContext::showItemDetail(key)  ──→ Plex PMS /library/metadata/{key}
  → AppContext::browseChildren(key)  ──→ Plex PMS /library/metadata/{key}/children
  ← itemDetailJson (full metadata: genres, director, cast, art, media info)
  ← childrenJson (seasons for shows, episodes for seasons)
  ← itemDetailPage renders with backdrop, poster, Cast & Crew, Media Info
  ← If type is "show": seasons grid displayed between Cast & Crew and Media Info
```

### TV Show Navigation

```
Season poster click (from show's seasons grid)
  → navigateTo("seasondetail", seasonKey)
  → seasonDetailPage sets seasonKey → triggers onSeasonKeyChanged
    → showItemDetail(seasonKey)     ──→ Plex PMS /library/metadata/{seasonKey}
    → browseChildren(seasonKey)     ──→ Plex PMS /library/metadata/{seasonKey}/children
    ← season metadata + episode list
    ← seasonDetailPage renders poster, episode count, episode rows

Episode click (from season detail)
  → navigateTo("itemdetail", episodeKey) → reuses itemDetailPage
  → showItemDetail + browseChildren → episode metadata + media info
  → itemDetailPage renders backup, poster, play button, Cast & Crew, Media Info
```

Back navigation between Show → Season → Episode is tracked via `navigationHistory` with `currentHistoryEntry()` storing view + key pairs.

## QML Image Proxy

Plex artwork requires transcode URLs with auth tokens:

- `plexImageUrl(path, width, height)` — constructs `{server}/photo/:/transcode?...&X-Plex-Token={token}`
- `posterUrl(item)` — prefers `grandparent_thumb` (show poster) over `thumb` (episode screenshot)

## Token Persistence

Auth token, server URL, and server name are saved to `QSettings` on change and loaded at startup. `trySavedAuth()` skips the PIN flow if valid credentials exist, directly fetching hubs and library sections.

## Navigation

Uses a `StackView` with history-managed replacement (no push animation for all pages):

- `navigationHistory` stores `{view, key}` pairs
- `historyDepth` (reactive `int`) drives back button state (dim when no history)
- `goBack()` pops from history, re-fetches data from cache, replaces page instantly
- `goHome()` clears history, replaces to home
- All pages use `replace()` with `StackView.Immediate` — StackView depth stays at 1

## Threading Model (mpv + Qt)

| Thread | What runs | Constraint |
|--------|-----------|------------|
| Qt main | QML, Q_INVOKABLE methods, Plex HTTP callbacks | Must not block |
| Qt Quick render | `VideoSurfaceRenderer::render()` | Owns OpenGL FBO context |
| mpv internal | Demuxing, decoding, audio output | Fires update callback |

Since `AppContext` is a regular QObject and `VideoSurface` is already C++, the threading design is straightforward:
1. Commands via Q_INVOKABLE on Qt main thread
2. `mpv_render_context_render()` called directly from `VideoSurfaceRenderer::render()`
3. Frame-ready callback → `QMetaObject::invokeMethod(surface, "update", Qt::QueuedConnection)` for thread-safe update scheduling
