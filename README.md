# Faun

A cross-platform C++ + Qt6 client for Plex Media Server, using libmpv for playback.

## Features

### Authentication
- Plex device login via `https://plex.tv/link` (standard 4-char PIN)
- Token, server URL, server name, and UI scale persisted across restarts
- Auto-reconnect on launch

### Browsing
- Home page with dynamic hero banner and hub rails
- Continue Watching merges Plex Continue Watching and On Deck items, sorted by last viewed time
- Home hub "See all" buttons are hidden when Plex has already returned the full hub
- Library sections populated from Plex server
- Section and hub detail grids with poster art
- Item detail page with backdrop art, Cast & Crew, Media Info, and related items
- TV show support: seasons grid on show page, season detail with episode list
- Person/artist pages fetch local PMS person details and related media
- Clickable item titles with hover underline (all poster card variants)
- Typed detail pages for playable, collection, and person-style items

### Playback
- libmpv integration via `QQuickFramebufferObject` + OpenGL FBO
- `gpu-api=vulkan` for hardware-accelerated video processing (auto-fallback to OpenGL)
- Direct-play via Part stream URL (no transcode required — mpv handles all codecs)
- Full-window playback overlay with Plex Web-style two-toolbar layout
- Bottom toolbar: seek slider, video info (title, year/SxEx, timestamp), centered play/pause + skip buttons, right menu + volume slider/mute
- Top toolbar: minimize button (▼), fullscreen placeholder (⛶)
- Auto-hide controls after 3s idle, reappear on mouse movement
- Keyboard shortcuts: Space (play/pause), Left/Right (skip 10s/30s), Esc (close)
- 10-second Plex timeline reporting

### UI
- Plex Web-style layout: top toolbar, collapsible left panel, dark theme
- Poster card hover effects (scale, play button overlay)
- Cast/crew avatars use circular photos with two-initial fallback
- History-aware navigation with back button
- Server selection with manual URL entry
- Settings slider for live UI scaling
- QML artwork requests use a disk-backed `QNetworkDiskCache`

## Architecture

| File | Role |
|------|------|
| `src/main.cpp` | Application entry point |
| `src/AppContext.h/.cpp` | QObject — QML-visible state (auth, hubs, servers, items) |
| `src/PlexClient.h/.cpp` | Plex HTTP client via `QNetworkAccessManager` |
| `src/Models.h` | Shared data structures (`MediaServer`, `HubInfo`, `MediaItem`) |
| `src/VideoSurface.h/.cpp` | `QQuickFramebufferObject` + mpv render context for video playback |
| `qml/Main.qml` | Application shell, navigation, playback overlay, shared helpers |
| `qml/components/` | Reusable QML controls |
| `qml/pages/` | StackView pages and typed detail pages |

## Plex API Reference

The local Plex Media Server OpenAPI spec is stored at [`doc/openapi.json`](doc/openapi.json). Use it as the first reference for PMS endpoint work.

Current limitation: PMS `/library/people/{personId}` returns tag-level person data and related media, but not the rich Plex Web cloud biography fields for actors. Faun does not call Plex cloud metadata endpoints because they currently require authentication beyond the token flow used here.

## Build

See [doc/build.md](doc/build.md).

```bash
cmake -B build -DCMAKE_BUILD_TYPE=Debug
cmake --build build
./build/faun-app
```
