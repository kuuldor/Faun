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
    AppContext.h/.cpp        QObject — QML-visible state (auth, hubs, servers, search)
    PlexClient.h/.cpp        HTTP client (QNetworkAccessManager wrappers)
    Models.h                 Shared data structures
    VideoSurface.h/.cpp      QQuickFramebufferObject video surface
  qml/
    Main.qml                 Application shell, navigation, shared helpers
    components/              Reusable poster/detail/metadata controls
    pages/                   StackView pages and typed detail pages
  CMakeLists.txt
  doc/openapi.json           Local Plex Media Server OpenAPI reference
  plan/                      Design, roadmap, and planning documents
```

## Component Responsibilities

### `main.cpp`
- Creates `QGuiApplication` and `QQmlApplicationEngine`
- Installs a QML `QQmlNetworkAccessManagerFactory` with a disk-backed `QNetworkDiskCache` for artwork requests
- Registers `VideoSurface` QML type (`com.faun.native`)
- Loads `Main.qml` from the Qt resource system

### `AppContext` (QObject, QML type `com.faun.app` / `AppState`)
- QML-visible properties via `Q_PROPERTY`:
  - `authToken`, `loginCode`, `loginStatus`, `serverUrl`, `serverName`
  - `hubDataJson`, `heroItemJson`, `serversJson`, `sectionsJson`
  - `currentHubJson`, `sectionDetailJson`, `sectionHubsJson`, `sectionCategoriesJson`, `sectionFilterOptionsJson`, `sectionContentsJson`, `itemDetailJson`, `childrenJson`
  - `personDetailJson`, `personMediaJson`
  - `searchResultsJson` — populated by `performSearch()`, array of HubInfo hubs
  - `uiScale` — persisted UI scaling factor for fonts and key dimensions
  - `playbackStreamUrl`, `playbackItemJson`, `playbackItemChaptersJson`, `playbackQuality`, `playbackQualityOptionsJson`, `playQueueJson`, `playQueueIndex`, `hasPreviousQueueItem`, `hasNextQueueItem`
- QML-invokable methods:
  - `trySavedAuth()` — auto-login with saved token
  - `startDeviceLogin()`, `pollDeviceLogin()` — PIN-based auth
  - `refreshHubs()`, `refreshSections()` — data fetching
  - `fetchServers()` — server discovery
  - `selectHub(int)`, `browseSection(key)`, `showItemDetail(key)` — navigation data
  - `browseChildren(key)` — fetch children (seasons/episodes)
  - `showPersonDetail(person)` — fetch local PMS person/artist detail and related media
  - `performSearch(query)` — fetch `/hubs/search?query=...` and populate `searchResultsJson`
  - `sectionDataJson(key)`, `childrenDataJson(key)` — cached lookups
  - `preparePlayback(key)`, `playQueuePrevious()`, `playQueueNext()`, `playQueueAt(index)`, `removePlayQueueItem(index)`, `movePlayQueueItem(from, to)`, `clearPlayQueue()`
  - `setPlaybackQuality(quality)` — rebuild current playback stream URL with selected quality and preserve playback position in QML
  - `reportTimeline(state, timeMs, durationMs)` — POST to `/:/timeline`
  - `markWatched(ratingKey)`, `markUnwatched(ratingKey)` — PUT to Plex `/:/scrobble` / `/:/unscrobble`
- Owns a `QNetworkAccessManager` for HTTP requests
- Token, server URL, server name, and UI scale persisted via `QSettings`
- Section content cached per key in `m_sectionCache`
- Children content cached per key in `m_childrenCache`

### `PlexClient`
- Stateless HTTP helper wrapping `QNetworkAccessManager`
- Methods: `requestPin()`, `checkPin()`, `fetchResources()`, `fetchHubs()`, `fetchSearch()`, `fetchLibrarySections()`, `fetchSectionContents()`, `fetchSectionContentsByKey()`, `fetchItemDetails()`, `fetchChildren()`, `fetchPersonDetails()`, `fetchPersonMedia()`
- All calls are async — results delivered via `std::function` callbacks
- Handles Plex-specific headers (`X-Plex-Token`, `X-Plex-Client-Identifier`, etc.)
- `fetchSearch()` hits `GET /hubs/search?query=...&limit=6`, returns `QVector<HubInfo>` grouped by type

### `Models.h`
- C++ structs with `Q_GADGET` for QML integration:
  - `MediaServer` — name, uri, machineIdentifier
  - `HubInfo` — title, hubType, size, items[]
  - `MediaItem` — ratingKey, title, tag, id, tagKey, key, summary, year, durationMs, thumb, art, grandparentThumb, mediaType, season/episode info
  - `PlayQueueEntry`, `PlaybackState`, `TimelineState`
- Each struct has `toJson()` / `fromJson()` for serialization
- `MediaItem` includes `id`, `tagKey`, and `key` fields for person identification from search results

### Normalized media taxonomy

Plex's raw `type` is preserved as `media_type`, and Faun also emits a stable app-level routing contract:

| Field | Values | Purpose |
|-------|--------|---------|
| `item_kind` | `playable`, `collection`, `person`, `photo`, `playlist`, `unknown` | Selects the broad detail-page family |
| `item_subtype` | `movie`, `episode`, `show`, `season`, `track`, `album`, `artist`, `clip`, `collection`, `photo`, `playlist` | Selects the concrete page within the family |

Current mappings:
- `movie`, `episode`, `track`, `clip` → `playable`
- `show`, `season`, `album`, `collection` → `collection`
- `artist`, `person`, `role`, `director` → `person`
- `photo` → `photo`
- `playlist` → `playlist`

All QML pages use normalized snake_case fields such as `rating_key`, `duration_ms`, and `parent_rating_key`. Rich Plex fields such as `Media`, `Role`, `Director`, and `Genre` are preserved for detail rendering.

### `VideoSurface`
- C++ `QQuickFramebufferObject` subclass
- Registered as QML type `com.faun.native` 1.0 `VideoSurface`
- mpv handle created on construction, initialized with `vo=libmpv`, `gpu-api=opengl`, `hwdec=auto-safe`
- Renderer creates OpenGL FBO, renders mpv frames via `mpv_render_context_render()`
- Q_PROPERTY: `source` (QUrl), `duration` (qint64), `position` (qint64), `playing` (bool), `volume` (int)
- Q_INVOKABLE: `mpvPlay`, `mpvPause`, `mpvStop`, `mpvSeek(ms)`, `mpvSetVolume(vol)`, `mpvSkipBack(ms)`, `mpvSkipForward(ms)`
- mpv property observation (duration, time-pos, pause, volume) via Q_INVOKABLE `onMpvEvents()` — dispatched by `mpv_set_wakeup_callback` → `QMetaObject::invokeMethod` on main thread
- Frame-ready callback: `mpv_render_context_set_update_callback` → `QMetaObject::invokeMethod(surface, "update")` → triggers `render()`
- Flip-Y: `mirrorVertically(false)` — mpv auto-flips for its OpenGL render API by default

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
- **Right content**: StackView with push/pop navigation and immediate transitions
- **Hero banner**: featured item with backdrop art, dynamic title, year, duration, episode info
- **Hub rails**: horizontal scrollable poster cards with hover effects
- **Continue Watching**: combines Plex Continue Watching and On Deck, de-dupes by item key, and sorts by last viewed time with newest playback first
- **See all**: hidden for hubs where Plex reports no more items than the rail already contains
- **Navigation**: StackView depth drives the back button; back reveals the preserved previous page instance
- **Color palette**: dark blue-grey (`#0b0f14` base, `#1a2331` cards, `#f1b66a` accent)

### Pages

| Page | Navigation | Content |
|------|-----------|---------|
| Home | Stack root | Hero banner + hub rails |
| Search | Push | Search query, hub-style results by type with poster cards |
| Section Detail | Library root on selection | Recommended, Library, and Categories tabs for a library section; music libraries use Playlists as the third tab |
| Hub Detail | Push | Grid of items in a hub |
| Detail Router | Push, then replace self | Fetches metadata and routes by `item_kind` / `item_subtype` |
| Movie Detail | Router target | Playable movie metadata, Cast & Crew, Media Info, Related |
| Show Detail | Router target | Collection metadata and seasons rail |
| Season Detail | Router target | Season poster, episode count, episode list with grid/list toggle |
| Episode Detail | Router target | Playable episode metadata and parent links |
| Track Detail | Router target | Playable track metadata, artist/album links, Play button, Media Info |
| Album Detail | Router target | Album art, track listing with media info pills, Play button |
| Person Detail | Push or router target | Local PMS person/artist profile, biography, related media |
| Collection Detail | Router target | Plex collection poster, metadata, child items grid |
| Photo Detail | Router target | Full-size image, title, metadata |
| Playlist Detail | Router target | Playlist title, item count, child items grid |
| Settings | Push | UI scale, server list, manual URL, token, re-auth |

### QML Modularization

`Main.qml` is intentionally the application shell only:
- owns `ApplicationWindow`, `AppState`, toolbar/sidebar, `StackView`, and history
- exposes shared helper functions such as `plexImageUrl()`, `posterUrl()`, `formatDuration()`, `sp()`, and `dp()`
- passes `appState` and helpers explicitly into page components

Reusable controls live in `qml/components/`:
- `PosterCard.qml` — poster card with hover effects, watched/progress indicators, dual-title support, person detection, `personSelected` signal
- `DetailHeader.qml` — poster + metadata header with play and watched-state controls
- `CastCrewRail.qml` — horizontal cast/crew avatar rail
- `MediaInfoTags.qml` — video/audio codec tag pills
- `PlayerOverlay.qml` — full-window playback overlay with seek, editable queue, volume

Section-specific controls live in `qml/components/section/`:
- `SectionState.qml` owns section metadata parsing, active tab/filter/type/sort state, content key construction, and quick-index buckets.
- `SectionHeader.qml` renders the compact title/server area and centered section tabs. The third tab is dynamic: Categories for most libraries, Playlists for music libraries.
- `SectionRecommendedView.qml` renders section hub rails.
- `SectionLibraryToolbar.qml` renders filter, media type, sort, and count controls.
- `SectionLibraryGrid.qml` renders the poster grid and title quick index. Switches between `GridView` (poster cards) and `ListView` (rows) based on the active type pivot or the music Playlists tab. Playlist and folder rows render as a list view with a hover play button that queues all contained playable items.
- `SectionCategoriesView.qml` renders genre/category cards and forwards category selection.

`CastCrewRail` preserves Plex person identifiers (`id`, `tagKey`, and `filter`) when creating person entries. Avatars are circular; photos use `Qt5Compat.GraphicalEffects.OpacityMask`, and missing photos fall back to first/last initials.

StackView pages live in `qml/pages/`:
- `DetailRouterPage.qml`, `HomePage.qml`, `HubDetailPage.qml`, `SearchPage.qml`
- `MovieDetailPage.qml`, `ShowDetailPage.qml`, `SeasonDetailPage.qml`, `EpisodeDetailPage.qml`
- `TrackDetailPage.qml`, `AlbumDetailPage.qml`
- `PersonDetailPage.qml`, `CollectionDetailPage.qml`, `PhotoDetailPage.qml`, `PlaylistDetailPage.qml`
- `SettingsPage.qml`

### UI Scale

Settings exposes a live UI Scale slider from 80% to 150%. The value is persisted as `ui/scale` and surfaced as `AppState.uiScale`.

QML uses two helpers from `Main.qml`:
- `sp(px)` for font sizes
- `dp(px)` for fixed dimensions such as poster cards, toolbar controls, avatars, and readable content widths

Not every pixel value is scaled. Decorative dividers and some spacing remain fixed or lightly constrained to keep the layout from becoming too loose.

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
│ [large photo] [large photo] [large photo] →   │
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

### Person / Artist Detail Page

```
┌──────────────────────────────────────────────┐
│ ┌─────────┐  Name                             │
│ │Portrait │  Role / type / profession          │
│ │         │  Born / Died / Country / Style     │
│ └─────────┘  Biography, fixed readable width   │
│             More > / Less < for long text      │
│                                              │
│ Movies & Shows in Media Libraries             │
│ [poster] [poster] [poster] →                  │
│                                              │
│ or, for artists:                              │
│ Albums                                        │
│ [album] [album] [album] →                     │
└──────────────────────────────────────────────┘
```

Person pages use PMS `/library/people/{personId}` and `/library/people/{personId}/media`. Music artists use normal metadata and children endpoints so artist biographies and album rails can use local library data. Long biographies are clipped by default and can be expanded/collapsed in place.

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

### Playback Overlay

`PlayerOverlay.qml` — full-window overlay (z: 10 on ApplicationWindow):

```
┌──────────────────────────────────────────────────┐
│ [▼]                                    [⛶]      │ Top bar (gradient #cc000000 → transparent)
│                                                  │
│              (VideoSurface area)                 │
│                                                  │
│ ───●──────────────────────────────────           │ Seek slider
│                                                  │
│ Title                          ◀◀ ⟲10 ▶⏸ ⟳30 ▶▶ ■ │
│ Year / SxEx                                       │
│ 0:42 / 1:30                         ⋯ 🔄 🔀 ⚙ 📋 🔊 │ │
│                                      ┌─────────────┐ │
│                                      │ Play Queue  │ │
│                                      │ ▶ Episode 2 │ │
│                                      │   Episode 3 │ │
│                                      └─────────────┘ │
└──────────────────────────────────────────────────┘
```

- **Top bar**: minimize ▼, fullscreen ⛶, auto-hides after 3s idle
- **Bottom bar**: seek slider, 3-line video info (title, year/SxEx, timestamp), centered controls (previous, skip back 10s, play/pause, skip forward 30s, next, stop/close), right menu (more/repeat/shuffle/settings, queue drawer, mute + vertical volume slider)
- **Playback settings**: settings button opens an overlay panel for playback quality, audio track selection, subtitle selection/off, subtitle color/position/scale, and playback speed.
- **Chapter rail**: chapter button opens a bottom overlay rail when Plex or mpv chapter data is available. Plex chapter thumbnails are rendered through the artwork transcode helper, and chapter selection seeks by timestamp when available.
- **Play queue**: `preparePlayback(key)` always creates a queue. Movies and standalone playable items create a single-item queue. Episodes queue playable siblings from the parent season and start on the selected episode. Playlists call `preparePlaylistPlayback`, folders call `prepareFolderPlayback`, collections call `prepareCollectionPlaybackFromItem`, and artists call `prepareArtistPlayback`.
- **Queue drawer**: right-side overlay over video, shows queue count, current item highlight, poster/thumb, title, episode info, and duration. Clicking an item calls `playQueueAt(index)`. Queue rows expose a compact drag handle: vertical dragging previews row displacement and calls `movePlayQueueItem(from, to)` on drop; horizontal swiping reveals a red `DELETE` underlay, and clicking it removes the item with a fade/collapse animation before `removePlayQueueItem(index)` mutates the queue. The `Clear` button calls `clearPlayQueue()`.
- **Queue navigation**: previous/next buttons are enabled only when the queue has an adjacent item. `VideoSurface.playbackEnded` auto-advances to the next item or closes playback at the end of the queue.
- **Playback status**: overlay surfaces loading/buffering state and mpv load errors instead of failing silently.
- Auto-hide controls after 3s idle and reappear on mouse movement. In fullscreen, the pointer hides with the controls and reappears on movement, fullscreen exit, or playback stop.
- Keyboard shortcuts: Space/K (play/pause), Left/Right (skip 10s/30s), Up/Down (volume), M (mute), F (fullscreen), A/S (audio/subtitles), C (next chapter), `[`/`]` (speed), Esc (close)
- Click video toggles play/pause
- 10-second timeline reporting timer, auto-stops on pause/close

### Playback State Contract

`VideoSurface` owns libmpv and is the source for playback-specific state:

| Property | Description |
|----------|-------------|
| `audioTracksJson` | JSON array derived from mpv `track-list` entries where `type == audio` |
| `subtitleTracksJson` | JSON array derived from mpv `track-list` entries where `type == sub` |
| `chaptersJson` | JSON array derived from mpv `chapter-list` |
| `currentAudioId` | Current mpv `aid` value |
| `currentSubtitleId` | Current mpv `sid` value, with explicit `no` state |
| `speed` | Current mpv `speed` value |
| `loading` | True while mpv is opening/buffering enough that playback should show a status indicator |
| `errorText` | Last user-visible mpv load/playback error |
| `subtitleColor` | Current mpv subtitle text color |
| `subtitlePosition` | Current mpv subtitle vertical position |
| `subtitleScale` | Current mpv subtitle scale |

- `AppContext.playbackItemChaptersJson` stores Plex chapter metadata for the current queue item, including chapter thumbnails when PMS provides them.
- `AppContext.playbackQualityOptionsJson` stores available stream quality choices, and `setPlaybackQuality(quality)` reloads the active queue item with the selected quality.

Playback controls:
- `mpvSelectAudioTrack(id)`
- `mpvSelectSubtitleTrack(id)`, passing `no` to disable subtitles
- `mpvSelectChapter(index)`, `mpvChapterNext()`, `mpvChapterPrevious()`
- `mpvSetSpeed(speed)`
- `mpvSetSubtitleColor(color)`, `mpvSetSubtitlePosition(position)`, `mpvSetSubtitleScale(scale)`

Queue editing remains in `AppContext`, not `VideoSurface`, because queue order and current item ownership live in `playQueueJson` / `playQueueIndex`. `PlayerOverlay` owns only gesture state and preview animation; the queue model is mutated after a drop/delete action.

### Poster Card Hover Effects

- Scale up to 1.05× with spring animation
- Amber ▶ play button fades in at center
- Border color lightens
- Bottom gradient for label readability
- Shared `posterCardDelegate` component for home rails
- Clickable item titles with hover underline and hand cursor
- TV episode cards on Home can show the show name above the episode title; the episode title is smaller and dimmer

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
| `sectionDetailJson` | JSON object — PMS section metadata, filters, sorts, and type pivots |
| `sectionHubsJson` | JSON array — section-specific recommended hubs |
| `sectionCategoriesJson` | JSON array — section categories/genres |
| `sectionFilterOptionsJson` | JSON array — current metadata filter option list |
| `sectionContentsJson` | JSON array — items in browsed section or active section filter |
| `currentHubJson` | JSON object — hub selected via `selectHub()` |
| `itemDetailJson` | JSON object — full metadata for selected item |
| `childrenJson` | JSON array — children (seasons/episodes) fetched via browseChildren |
| `personDetailJson` | JSON object — local PMS person/artist detail |
| `personMediaJson` | JSON array — local PMS person media or artist children |
| `searchResultsJson` | JSON array of HubInfo objects — results from `performSearch()` |
| `playbackStreamUrl` | Stream URL for the current play queue item — Part key for original, Plex transcode endpoint for quality presets |
| `playbackItemJson` | JSON object — current play queue item metadata for now-playing display |
| `playbackItemChaptersJson` | JSON array — Plex chapter metadata for the current play queue item, including thumbnail paths when available |
| `playbackQuality` | Current playback quality choice such as `original` or a generated transcode profile id |
| `playbackQualityOptionsJson` | JSON array — available quality choices for the current play queue item |
| `playQueueJson` | JSON array — normalized playable items in the active queue |
| `playQueueIndex` | Current zero-based queue index, or -1 when no queue is active |
| `hasPreviousQueueItem` | True when previous queue navigation is available |
| `hasNextQueueItem` | True when next queue navigation is available |
| `uiScale` | UI scale factor (0.8–1.5) persisted in QSettings |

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
| `showPersonDetail(person)` | Fetch person/artist detail plus related media |
| `performSearch(query)` | Search via `/hubs/search?query=...`, populate `searchResultsJson` |
| `sectionDataJson(key)` | Return cached section data |
| `childrenDataJson(key)` | Return cached children data |
| `preparePlayback(key)` | Build a play queue for the item, select the requested item, and load the current queue item |
| `prepareFolderPlayback(contentKey)` | Fetch folder contents, filter playable items, build queue |
| `playQueuePrevious()` | Switch to previous queue item when available |
| `playQueueNext()` | Switch to next queue item when available |
| `playQueueAt(index)` | Switch to a specific queue index |
| `removePlayQueueItem(index)` | Remove an item from the active queue, adjusting the current index or loading the next item when needed |
| `movePlayQueueItem(from, to)` | Reorder an item in the active queue while preserving the current item index |
| `clearPlayQueue()` | Clear active queue and playback item/stream state |
| `setPlaybackQuality(quality)` | Select playback quality for the current item and emit a new playback stream URL |
| `reportTimeline(state, timeMs, durationMs)` | POST to `/:/timeline` for Plex progress tracking |
| `markWatched(ratingKey)` | Mark an item watched via Plex `/:/scrobble`, then refresh stale detail/home/cache data |
| `markUnwatched(ratingKey)` | Mark an item unwatched via Plex `/:/unscrobble`, then refresh stale detail/home/cache data |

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
  → AppContext::browseSection(key)
    → Plex PMS /library/sections/{key}?includeDetails=1
    → Plex PMS /hubs/sections/{key}?count=18
    → Plex PMS /library/sections/{key}/categories
    → Plex PMS /library/sections/{key}/all
  → updates sectionDetailJson, sectionHubsJson, sectionCategoriesJson, sectionContentsJson
  ← SectionDetailPage shows Recommended, Library, Categories, or music Playlists tab

Library tab controls
  → SectionState reads PMS section metadata for status shortcuts, media type pivots, filters, and sorts
  → media type dropdown uses PMS Type/Meta.Type/Directory pivots and hides search-only entries; music playlists live in the top-level Playlists tab, not this dropdown
  → content fetches preserve Plex-provided keys when available, otherwise use /library/sections/{key}/all
  → title quick index is generated from active section contents using Plex sort-title fields when available

Library tab rendering
  → SectionLibraryGrid switches between GridView (poster cards) and ListView (rows) based on active type pivot or the music Playlists tab
  → Music Playlists tab fetches /playlists?playlistType=audio and renders playlist icon rows with title, track count, and hover play button
  → Folder pivots render as a list view with folder icon and folder-navigation click handling
  → Both playlist and folder rows show a hover play button (z:2) that fades in and queues all contained playable items
  → Clicking a folder's play button calls prepareFolderPlayback(contentKey) to build a queue from the folder contents
```

### Item Detail

```
Poster card click
  → navigateTo("itemdetail", key)
  → DetailRouterPage calls AppContext::showItemDetail(key)
  ← itemDetailJson with item_kind + item_subtype
  → Router replaces itself with MovieDetailPage, ShowDetailPage, SeasonDetailPage, EpisodeDetailPage, or PersonDetailPage
  → Collection pages call AppContext::browseChildren(key) when they need seasons or episodes
```

### TV Show Navigation

```
Season poster click (from show's seasons grid)
  → navigateTo("itemdetail", seasonKey)
  → DetailRouterPage resolves collection/season
  → SeasonDetailPage sets seasonKey
    → showItemDetail(seasonKey)     ──→ Plex PMS /library/metadata/{seasonKey}
    → browseChildren(seasonKey)     ──→ Plex PMS /library/metadata/{seasonKey}/children
    ← season metadata + episode list
    ← SeasonDetailPage renders poster, episode count, episode rows

Episode click (from season detail)
  → navigateTo("itemdetail", episodeKey)
  → DetailRouterPage resolves playable/episode
  → EpisodeDetailPage renders parent links, metadata, play button, Cast & Crew, Media Info
```

Back navigation between Show -> Season -> Episode is handled by `StackView.pop()`. Each visible page instance remains on the stack, so local QML state such as scroll position and view mode is preserved. `DetailRouterPage` is a temporary loader and replaces only itself with the resolved typed detail page.

### Person / Artist Detail

```
Cast/Crew avatar click
  → navigateTo("persondetail", person)
  → AppContext::showPersonDetail(person)
    → Plex PMS /library/people/{id or tagKey}
    → Plex PMS /library/people/{id or tagKey}/media
  ← personDetailJson + personMediaJson
  ← PersonDetailPage renders portrait, facts, optional biography, related media rail

Artist item click
  → typed router resolves person/artist
  → AppContext::showPersonDetail(artist)
    → Plex PMS /library/metadata/{artistRatingKey}
    → Plex PMS /library/metadata/{artistRatingKey}/children
  ← artist metadata and albums
```

Plex Web-style rich actor biographies are not currently available through the documented PMS `/library/people/{personId}` response. The local OpenAPI spec notes that `tagKey` can be used with plex.tv services, but direct Plex cloud metadata fetches returned authentication errors with the current token flow, so Faun currently avoids that endpoint and uses local PMS data only.

### Search

```
Toolbar Search Bar Enter key
  → AppContext::performSearch(query)
    → PlexClient::fetchSearch()        ──→ PMS /hubs/search?query=...&limit=6
  ← searchResultsJson (array of HubInfo)

SearchPage renders hubs with poster cards
  → Person results route via personSelected → PersonDetailPage
  → Non-person results route via activated → DetailRouterPage
```

### Person from Search Results

```
Search result poster card click (person-type)
  → PosterCard.personSelected(personObject)
    → personObject constructs from itemData: tagKey, id, key, title, thumb
  → SearchPage → navigateTo("persondetail", person)
  → AppContext::showPersonDetail(person)
    → fetchPersonDetails:  PMS /library/people/{tagKey}       ──→ personDetailJson
    → fetchSectionContentsByKey: person.key URL                 ──→ personMediaJson (related media)
  ← PersonDetailPage renders portrait, facts, biography, media rail
```

## QML Image Proxy

Plex artwork requires transcode URLs with auth tokens:

- `plexImageUrl(path, width, height)` — constructs `{server}/photo/:/transcode?...&X-Plex-Token={token}`
- `posterUrl(item)` — prefers `grandparent_thumb` (show poster) over `thumb` (episode screenshot)

`main.cpp` installs a QML network access manager with `QNetworkDiskCache`. Artwork transcode GET requests use `PreferCache` and are saved to a 512 MB cache under Qt's standard cache location. API/metadata calls continue through `AppContext`'s normal `QNetworkAccessManager`.

## API Reference

The Plex Media Server OpenAPI document lives at `doc/openapi.json` and should be used as the primary reference for endpoint shape and documented fields. The file documents PMS endpoints; Plex Web may call additional cloud services that are not available through this PMS spec.

## Persistence

Auth token, server URL, server name, and UI scale are saved to `QSettings` on change and loaded at startup. `trySavedAuth()` skips the PIN flow if valid credentials exist, directly fetching hubs and library sections.

## Navigation

Uses a `StackView` with immediate push/pop navigation:

- User-visible navigation calls `push()` so the previous page instance remains alive with its tab, filter, sort, folder drill-down, scroll position, and other local QML state intact.
- `DetailRouterPage` is the exception: it is pushed as a temporary loader, then `replace(currentItem, typedDetailPage, ..., StackView.Immediate)` swaps only the router for the resolved detail page.
- `goBack()` first lets the current page handle local back behavior, such as folder-up navigation in a section folder view, then calls one-step `pop(StackView.Immediate)`.
- Selecting a new library clears the stack and pushes that `SectionDetailPage` as the new root.
- `historyDepth` mirrors `StackView.depth - 1` and only drives back button enabled/disabled styling.
- Preserved list pages are not refetched on back because changing their model would reset scroll position. Detail pages may reload their keyed data because they bind to shared `AppState` detail JSON.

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

Qt Quick is explicitly forced to the OpenGL scene graph before `QGuiApplication` is created, because `VideoSurface` embeds libmpv through `QQuickFramebufferObject` and `MPV_RENDER_API_TYPE_OPENGL`. This avoids Qt 6 choosing a non-OpenGL backend such as Metal on macOS.
