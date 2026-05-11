# Faun

A cross-platform C++ + Qt6 client for Plex Media Server, using libmpv for playback.

## Features

### Authentication
- Plex device login via `https://plex.tv/link` (standard 4-char PIN)
- Token, server URL, server name, and UI scale persisted across restarts
- Auto-reconnect on launch

### Browsing
- Home page with dynamic hero banner and hub rails
- Library sections populated from Plex server
- Section and hub detail grids with poster art
- Item detail page with backdrop art, Cast & Crew, Media Info, and related items
- TV show support: seasons grid on show page, season detail with episode list
- Clickable item titles with hover underline (all poster card variants)
- Typed detail pages for playable, collection, and person-style items

### UI
- Plex Web-style layout: top toolbar, collapsible left panel, dark theme
- Poster card hover effects (scale, play button overlay)
- History-aware navigation with back button
- Server selection with manual URL entry
- Settings slider for live UI scaling

## Architecture

| File | Role |
|------|------|
| `src/main.cpp` | Application entry point |
| `src/AppContext.h/.cpp` | QObject — QML-visible state (auth, hubs, servers, items) |
| `src/PlexClient.h/.cpp` | Plex HTTP client via `QNetworkAccessManager` |
| `src/Models.h` | Shared data structures (`MediaServer`, `HubInfo`, `MediaItem`) |
| `src/VideoSurface.h/.cpp` | `QQuickFramebufferObject` video surface (stub) |
| `qml/Main.qml` | Application shell, navigation, shared helpers |
| `qml/components/` | Reusable QML controls |
| `qml/pages/` | StackView pages and typed detail pages |

## Build

See [doc/build.md](doc/build.md).

```bash
cmake -B build -DCMAKE_BUILD_TYPE=Debug
cmake --build build
./build/faun-app
```
