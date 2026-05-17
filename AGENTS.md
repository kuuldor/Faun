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
| `VideoSurface` | `loading` / `errorText` | Buffering/load state and error messages |
| `AppState` | `playbackItemChaptersJson` | Plex chapter metadata, including thumbnails when available |
| `AppState` | `playbackQuality` / `playbackQualityOptionsJson` | Current quality and available quality options |
| `AppState` | `setPlaybackQuality(quality)` | Switch playback quality (e.g. "original", "1080p") |

- When settings drawer is open, the auto-hide timer is paused (controls remain visible).
- Chapter rail selection prefers timestamp seeking from Plex chapter metadata; it falls back to mpv chapter index selection when no timestamp exists.
- Quality selection reconstructs the stream URL from the current item's Part metadata.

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

## Key reference files

- `doc/openapi.json` (1.3 MB) — Plex Media Server OpenAPI spec. The canonical reference for endpoint shapes.
- `plan/DESIGN.md` — Full architecture, data flow diagrams, QML contract, and threading model.
- `plan/ROADMAP.md` — Completed and planned features.
- `doc/build.md` — Distro-specific dependency install commands.

## Conventions

- No comments in new code unless the logic is truly non-obvious.
- QML pages live in `qml/pages/`, reusable components in `qml/components/`, section-specific components in `qml/components/section/`.
- `Main.qml` is the shell only: ApplicationWindow, toolbar, sidebar, StackView, and shared helper functions (`plexImageUrl`, `posterUrl`, `sp`, `dp`).
- Never commit changes unless asked explicitly.
