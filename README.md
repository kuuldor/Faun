# Faun

A cross-platform C++ + Qt6 client for Plex Media Server, using libmpv for playback.

## Architecture

- `src/main.cpp` — application entry point
- `src/AppContext.h/.cpp` — QML-visible application state (auth, hubs, servers)
- `src/PlexClient.h/.cpp` — Plex HTTP client via `QNetworkAccessManager`
- `src/Models.h` — shared data structures (`MediaServer`, `HubInfo`, `MediaItem`)
- `src/VideoSurface.h/.cpp` — `QQuickFramebufferObject` video surface (libmpv target)
- `qml/Main.qml` — QML UI (PlexWeb-style layout with StackView navigation)

## MVP scope

- Device login flow to obtain and store `X-Plex-Token`
- Server discovery and selection
- Library browsing (hubs, grids, details)
- Play queue creation and playback controls
- Timeline reporting during playback

## Plex login

- Device login flow via `https://plex.tv/link`

## UI

- PlexWeb-style layout: hub rails, hero banners, rich artwork
- Dark theme
- StackView navigation (Home, Hub detail, Settings)
- Side rail with labeled navigation buttons
- Server selection with manual URL entry
- Cross-platform support for Linux, macOS, and Windows

## Build

See [doc/build.md](doc/build.md).
