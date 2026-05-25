# AGENTS.md — Faun

Faun is a C++17 desktop Plex client. Backend: Qt6 C++ (`src/`). Frontend: Qt Quick QML (`qml/`). Playback: libmpv via `QQuickFramebufferObject`.

## Build

```bash
# macOS (primary dev platform)
cmake -B build -DCMAKE_BUILD_TYPE=Debug -DCMAKE_PREFIX_PATH="$(brew --prefix qt@6)"
cmake --build build

# Linux
cmake -B build -DCMAKE_BUILD_TYPE=Debug
cmake --build build

# Run
./build/faun-app
```

There are **no tests**. Build success is the verification step.

## Architecture

| Layer | C++ files | QML-visible via |
|-------|-----------|-----------------|
| App shell / entrypoint | `src/main.cpp` | — |
| State / data (QObject) | `src/AppContext.h/.cpp` | QML type `AppState` (registered by `com.faun.app` QML module) |
| HTTP client | `src/PlexClient.h/.cpp` | Not QML-exposed (called by AppContext) |
| Data structs | `src/Models.h` | Exposed as JSON strings via Q_PROPERTY (HubInfo, MediaItem, MediaServer) |
| Video surface | `src/VideoSurface.h/.cpp` | QML type `VideoSurface` (registered by `com.faun.native` QML module). Exposes audio/subtitle/chapter track metadata + speed control |

- C++ ↔ QML communication is via JSON `QString` properties. No C++ model classes are exposed; QML parses the JSON.
- `CMAKE_AUTOMOC ON` — MOC runs automatically on headers with Q_OBJECT/Q_GADGET/Q_INVOKABLE.
- `qt_add_qml_module` auto-generates `qmltyperegistrations.cpp` in the build dir.
- `PlexClient` uses async `std::function` callbacks, not Qt signals.

## Playback queue methods

`preparePlayback(key)` detects item kind and delegates to the appropriate handler. Key sub-methods:

| Method | Purpose |
|--------|---------|
| `prepareArtistPlayback(key)` | Fetches artist releases/leaves, flattens playable items |
| `preparePlaylistPlayback(key)` | Fetches playlist items, filters playable, builds queue |
| `prepareFolderPlayback(key)` | Fetches folder contents via `fetchSectionContentsByKey`, filters playable |
| `prepareCollectionPlaybackFromItem(key)` | Recursively flattens collection children |
| `preparePlaybackFromItems(key, items)` | Uses caller-supplied item list (e.g. photo albums) |

## Playback settings

`PlayerOverlay` exposes a **settings drawer** (`settingsDrawerOpen`) controlled from the sliders/settings button in the bottom bar. It also exposes a separate chapter drawer (`chapterDrawerOpen`) when chapter metadata is available. Key properties and methods:

| Source | Property/Method | Description |
|--------|-----------------|-------------|
| `VideoSurface` | `audioTracksJson` / `subtitleTracksJson` / `chaptersJson` | JSON arrays of available tracks/chapters |
| `VideoSurface` | `mpvSelectAudioTrack(id)` / `mpvSelectSubtitleTrack(id)` | Switch audio/subtitle track |
| `VideoSurface` | `mpvSelectChapter(idx)` / `mpvChapterPrevious()` / `mpvChapterNext()` | Chapter navigation |
| `VideoSurface` | `mpvSetSpeed(speed)` / `speed` | Playback speed (0.5x–2.0x) |
| `VideoSurface` | `mpvSetSubtitleColor(color)` / `mpvSetSubtitlePosition(pos)` / `mpvSetSubtitleScale(scale)` | Subtitle appearance controls |
| `VideoSurface` | `setPlexHeaders(token)` | Sets mpv's `http-header-fields` with `X-Plex-Token`, `X-Plex-Client-Identifier`, and `X-Plex-Client-Profile-Name` for all HTTP requests |
| `VideoSurface` | `loading` / `errorText` | Buffering/load state and error messages |
| `AppState` | `playbackItemChaptersJson` | Plex chapter metadata, including thumbnails when available |
| `AppState` | `playbackQuality` / `playbackQualityOptionsJson` | Current quality and available quality options |
| `AppState` | `setPlaybackQuality(quality)` | Switch playback quality (e.g. "original", "transcode:8000") |

- When settings drawer is open, the auto-hide timer is paused (controls remain visible).
- Chapter rail selection prefers timestamp seeking from Plex chapter metadata; it falls back to mpv chapter index selection when no timestamp exists.
- When only one option exists, ComboBoxes are disabled via `enabled: count > 1` (no popup, no interaction).
- Subtitle color/position/size combos are additionally disabled when `video.currentSubtitleId === "no"`.

### Quality switching / transcoding

`setPlaybackQuality(quality)` synchronously builds a stream URL and sets `playbackStreamUrl`, which QML feeds to `VideoSurface.source`. The URL format differs by quality:

| Quality | Endpoint | Key params |
|---------|----------|------------|
| original | `/library/parts/{id}/.../file.mkv?X-Plex-Token={token}` | Direct file access via Part key |
| transcode:{kbps} | `/video/:/transcode/universal/start.m3u8?path=/library/metadata/{key}&mediaIndex=0&offset=0&copyts=1&videoResolution={WxH}&maxVideoBitrate={kbps}&X-Plex-Platform=Chrome&X-Plex-Token={token}&X-Plex-Client-Identifier=faun-desktop` | Plex transcoder HLS stream |

**Critical transcoding details:**

- `X-Plex-Platform=Chrome` is **required** — Plex's transcoder matches known platform names against built-in transcode profiles. `"Desktop"` is not a recognized profile; `"Chrome"` produces a standard H.264/AAC HLS stream compatible with mpv.
- `copyts=1` tells Plex to copy source timestamps rather than resetting them.
- `videoResolution` is first looked up from the quality option's `videoResolution` field (set in `qualityOptionsForItem`). If not found, falls back to bitrate-based mapping: `≥8000→1920x1080`, `≥4000→1280x720`, `≥1500→720x480`, else `640x360`.
- `maxVideoBitrate` is the bandwidth cap in kbps.
- The URL is passed directly to mpv via `loadfile` — no intermediate decision/M3U8 fetching required.
- The transcode uses `start.m3u8` with `protocol=hls`. mpv handles the HLS master playlist and segment fetching natively. `demuxer-lavf-probe-info=yes` is set in `VideoSurface` constructor to ensure proper HLS stream detection.
- Quality options are built in `qualityOptionsForItem(item)` at `src/AppContext.cpp:979`, which includes `videoResolution` for each preset alongside `bitrate` and `label`.

## Library tab rendering

- `SectionLibraryGrid` switches between `GridView` (poster cards) and `ListView` (rows) based on the active type pivot.
- **Playlists** in music libraries render as a **list view** (thumbnail + title + track count + summary, with play button). Type pivot `"15"` triggers `isPlaylistView()`.
- **Folder** pivots use list view with folder-icon rows and folder-navigation click handling.
- Both playlist and folder rows have a hover play button (z:2 sibling of `folderHover`) that fades in and queues all contained playable items. Button fill/color matches `PosterCard`.

## Critical init order (main.cpp)

```
setlocale(LC_NUMERIC, "C") + qputenv("LC_NUMERIC", "C")  // before QGuiApplication, required for mpv
QQuickWindow::setGraphicsApi(QSGRendererInterface::OpenGL) // before QGuiApplication, forces OpenGL for mpv
→ create QGuiApplication
→ install QmlNetworkAccessManagerFactory (disk cache for Plex artwork transcode images)
→ register VideoSurface QML type
→ load Main.qml
```

## QML network layer

- A custom `QQmlNetworkAccessManagerFactory` installs a 512 MB `QNetworkDiskCache` for Plex transcode artwork (`/photo/:/transcode` requests only).
- Metadata API calls go through `AppContext`'s own `QNetworkAccessManager`, bypassing this cache.
- SSL errors are auto-ignored for the server host when `auth/manualServerUrl=true` and `auth/verifyServerCertificate=false`.

## QSettings keys

`auth/token`, `auth/serverUrl`, `auth/serverName`, `auth/manualServerUrl`, `auth/verifyServerCertificate`, `ui/scale` (float).

## Live TV Guide

### Architecture

The guide data comes from Plex's Cloud EPG service, proxied through the local PMS at:
```
https://{server}:32400/tv.plex.providers.epg.cloud:{id}/...
```

The PMS proxies requests to the EPG cloud. The EPG provider ID (e.g. `tv.plex.providers.epg.cloud:23`) is obtained from the `/media/providers` response.

### API Endpoints

| Endpoint | Returns | Status |
|----------|---------|--------|
| `/{providerId}/hubs/whats_on_now` | Currently-airing programs (one per channel or fewer) | **Working** |
| `/{providerId}/watchnow/all` | Currently-airing programs per channel (one per channel) | **Working** |
| `/{providerId}/watchnow` | Type categories with content keys (no actual items) | **Working** |
| `/{providerId}/grid?beginsAt=X&endsAt=Y` | Grid guide data for time window | **Returns 0 items** |
| `/{providerId}/grid?startTime=X&duration=Y` | Grid guide data for time window | **Returns 0 items** |
| `/{providerId}/grid?beginsAt=X&endsAt=Y&includeChannels=1&includePrograms=1` | Grid with expanded data | **Returns 0 items** |
| `/{providerId}/lineups/dvr/channels` | Channel list (13 channels) | **Working** |
| `/{providerId}/lineups/{lineupId}/grid?beginsAt=X&endsAt=Y` | Lineup-specific grid | **Returns 0 items or errors** |
| `/{providerId}/hubs/dvr.guide` | DVR guide hub | **404 Not Found** |
| `/livetv/dvrs` | DVR device list (key: `23`, lineup: `5fc76b2b598c41002dbde831`) | **Working** |
| `/{providerId}/metadata/{channelId}?beginsAt=X&endsAt=Y` | Per-channel program data | **404 Not Found** |

### Key Discoveries

- **`watchnow/all` without params** returns currently-airing programs (one program per channel with `beginsAt`/`endsAt`, each 30 min). This is used as the fallback guide data.
- **`/grid`** is the canonical guide endpoint for time-windowed data but returns 0 items for this server. Reason unknown — possibly needs guide reload via DVR (`POST /livetv/dvrs/{dvrId}/reloadGuide`) or the data isn't loaded.
- **`<` and `>` comparison operators** (`beginsAt<=X`, `endsAt>=Y`) are needed for Plex's time-filtered queries, but Qt6's `QUrl` always percent-encodes them to `%3C`/`%3E`, which the EPG cloud rejects with "Bad Request". There's no workaround within QUrl.
- **DVR response** includes: `dvrId=23`, `epgIdentifier=tv.plex.providers.epg.cloud:23`, `lineup=lineup://tv.plex.providers.epg.cloud/5fc76b2b598c41002dbde831`. Channel IDs follow the format `{lineupUuid}-{channelUuid}`.
- **Channel objects** from `/lineups/dvr/channels` have `id`, `gridKey`, `vcn`, `callSign`, `thumb`, `title`. They do NOT nest program data even with `includePrograms=1`.

### Guide Tab Flow

```
ProviderDetailPage.qml
  → providerTabs() creates Guide pivot { type: "guide", key: "livetv-guide" }
  → loadActivePivot() calls browseLiveTvGuide(providerIdentifier, beginsAt, endsAt)
    → AppContext::browseLiveTvGuide()
      → PlexClient::fetchLiveTvGuide()
        → Probe 1: GET /{providerId}/watchnow/all (returns "now" programs)
        → Probe 2: GET /{providerId}/lineups/{lineupId}/grid?beginsAt=X&endsAt=Y
        → Both probes run in parallel, results merged
      → liveTvGuideRowsFromPrograms(items)
        → Groups programs by channelKey, orders by VCN (float sort)
        → Returns rows: [{ channelKey, channel: {...}, programs: [...] }]
    → setSectionContentsJson() → root.contents
```

### QML Guide Layout

```
Flickable (synced horizontal+vertical scroll)
  ├── Content Item
  │   ├── Repeater: vertical grid lines (1-hour slots)
  │   └── Repeater: guide rows (model: root.contents)
  │       └── Each row: logo column + program Repeater
  ├── Sticky time header (z:5, scrolls with contentX)
  │   └── Repeater: hour labels after guideLogoWidth
  └── Button bar (z:6, viewport-pinned)
      ├── "<" (shift -1h)
      ├── "|>" (reset to now)
      └── ">" (shift +1h)
```

Key QML properties:
- `guideStepSeconds: 3600` (1h shifts)
- `guideWindowSeconds: 43200` (12h window)
- `alignedGuideStartSeconds()` snaps to hour boundary
- `guideLogoWidth: 118`, `guideTimelineWidth: max(viewport-logo, 1440)`
- `contentHeight: guideHeaderHeight + rows.length * guideRowHeight(76)`

### Current Limitation

`watchnow/all` returns only one program per channel (the currently-airing program). The `/grid` endpoint (intended for full time-windowed guide data) returns 0 items. Potential fix: trigger a DVR guide reload via `POST /livetv/dvrs/23/reloadGuide` and retry `/grid`.

## Live TV DVR Schedule and Recording

### API Endpoints

| Endpoint | Purpose | Notes |
|----------|---------|-------|
| `GET /media/subscriptions` | DVR recording subscriptions | Use `includeGrabs=1` to include grab operations; `includeStorage=1` can include storage/duration totals |
| `GET /media/subscriptions/scheduled` | Scheduled DVR grab operations | Some servers return `MediaGrabOperation`; others return recording metadata under `Video` or `Metadata`, so the client wraps those rows as grab-like objects |
| `GET /media/subscriptions/template?guid={guid}` | Recording options for a guide program | Returns subscription template rows with prebuilt `parameters` strings |
| `POST /media/subscriptions?...` | Create a recording subscription | The template's `parameters` string is passed as the POST query string; no request body |
| `DELETE /media/subscriptions/{subscriptionId}` | Delete a subscription | Used from the Recordings tab |
| `DELETE /media/grabbers/operations/{operationId}` | Cancel an individual scheduled recording | Used from the schedule detail dialog |

### Schedule Tab Flow

```
ProviderDetailPage.qml
  → providerTabs() injects { id: "dvr.schedule", key: "livetv-schedule", type: "schedule" }
  → loadActivePivot() calls browseDvrSchedule(pageKey, providerIdentifier)
    → AppContext::browseDvrSchedule()
      → fetchLiveTvChannels() for channel labels/logos
      → fetchScheduledRecordings() for upcoming grabs
      → fetchSubscriptions(includeGrabs=1, includeStorage=1) for subscription grab history
      → merge/dedupe grab-like objects by id/key/title+time
      → flatten Metadata/Video into rows with beginsAt/endsAt/title/channel fields
    → setSectionContentsJson(pageKey, rows)
  → QML groups rows into a weekly calendar table
```

Schedule rows are **recording rows only**. The schedule tab must not render guide programs or the generic `contentGrid`; `contentGrid.visible` explicitly excludes `type === "schedule"` and `type === "recordings"`.

The weekly grid shows seven day columns. The top label uses a range like `MAY 23 – MAY 29, 2026`; each column header uses `Wed 5/27`. If the current week has no recordings but returned rows exist, QML auto-selects the nearest week containing a recording. The `<` and `>` buttons shift by one week.

Clicking a recording cell opens a modal detail dialog with a semi-transparent white overlay. The dialog shows Plex-style details: show title, season/episode/title (`S2·E16—Senses`), AIRS row, VIDEO row, summary, and cancel/close actions. Channel labels prefer `channelVcn channelCallSign (network)`, e.g. `11.3 KSTSDT3 (NBC)`, falling back to server metadata when pieces are missing.

### Recording Creation Flow

```
Guide program record button
  → requestRecordingOptions(programJson)
    → fetchSubscriptionTemplate(guid)
    → recordingOptionsJson exposes template choices to QML
  → user selects option in Record dialog
  → createRecording(optionIndex)
    → POST /media/subscriptions with selected template parameters
    → invalidate schedule/recordings cache
```

Guide program record button states:
- Normal hover-visible state: transparent/dark center ring, white outline, solid white center dot.
- Hovered state: red filled circle/ring with solid white center dot.

Live TV tune failures can arrive after playback already started because Plex may return transient `status:-1` retries while an earlier attempt has produced a playable stream. `prepareLiveTvChannelPlayback()` suppresses failed tune toasts when `playbackStreamUrl` is already active, but it does not ignore callbacks by playback serial because that can incorrectly drop the successful tune response.

### Relavent Files
- `src/PlexClient.cpp:639` — `fetchLiveTvGuide()`
- `src/PlexClient.cpp` — `fetchSubscriptions()`, `fetchScheduledRecordings()`, `fetchSubscriptionTemplate()`, `createSubscription()`, `deleteSubscription()`, `cancelGrabOperation()`, `reloadDvrGuide()`
- `src/AppContext.cpp:600-651` — `liveTvGuideRowsFromPrograms()` guide row normalization
- `src/AppContext.cpp:1121-1146` — `browseLiveTvGuide()`
- `src/AppContext.cpp` — `browseDvrSchedule()`, `browseDvrRecordings()`, `requestRecordingOptions()`, `createRecording()`, `cancelScheduledRecording()`, `deleteSubscription()`, `reloadDvrGuide()`
- `qml/pages/ProviderDetailPage.qml:19-25` — Guide layout properties
- `qml/pages/ProviderDetailPage.qml:47-71` — `providerTabs()` pivot creation
- `qml/pages/ProviderDetailPage.qml:85-107` — `loadActivePivot()` + `shiftGuide()`

- `doc/openapi.json` (1.3 MB) — Plex Media Server OpenAPI spec. The canonical reference for endpoint shapes.
- `plan/DESIGN.md` — Full architecture, data flow diagrams, QML contract, and threading model.
- `plan/ROADMAP.md` — Completed and planned features.
- `doc/build.md` — Distro-specific dependency install commands.

## Conventions

- No comments in new code unless the logic is truly non-obvious.
- QML pages live in `qml/pages/`, reusable components in `qml/components/`, section-specific components in `qml/components/section/`.
- `Main.qml` is the shell only: ApplicationWindow, toolbar, sidebar, StackView, and shared helper functions (`plexImageUrl`, `posterUrl`, `sp`, `dp`).
- Never commit changes unless asked explicitly.
