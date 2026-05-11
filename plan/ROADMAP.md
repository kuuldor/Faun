# Faun — Roadmap

## Legend

- [x] Done
- [ ] Not started
- [~] Partial / stub

## Phase 1: Foundation & Features

### Build & architecture
- [x] CMake build system with Qt6 (Quick, Qml, OpenGL, Network)
- [x] `AppContext` QObject with `Q_PROPERTY` + `Q_INVOKABLE`
- [x] `PlexClient` HTTP client via `QNetworkAccessManager` (7 endpoints)
- [x] `Models.h` with JSON-serializable structs + `Q_GADGET`

### Authentication
- [x] Plex device login flow (`requestPin`, `checkPin`, 5s polling timer)
- [x] Standard 4-char PIN flow (no `strong=true`)
- [x] "Open plex.tv/link" button in left panel
- [x] Token, server URL, and server name persisted via `QSettings`
- [x] `trySavedAuth()` auto-connect on restart
- [x] Rate limit handling (stops polling on 429, disables repeat clicks)

### Server management
- [x] Server discovery (`fetchResources` → `MediaServer` list with name/uri)
- [x] Settings page: server list, manual URL entry, token display, re-auth
- [x] Server name displayed in left panel

### UI — Plex Web-style layout
- [x] Top toolbar: hamburger, logo, history-aware back button, search, settings, login status
- [x] Collapsible left panel: Home + library sections from Plex API
- [x] Right content area with StackView (replace-based navigation)
- [x] Dark theme color palette
- [x] Modular QML structure with shell, pages, and reusable components
- [x] Persisted UI scale setting with Settings slider

### Home page
- [x] Hero banner with backdrop art, dynamic title, year, duration, episode info
- [x] Hub rails: horizontal scrollable poster cards
- [x] Dynamic hero item from first non-empty hub

### Library browsing
- [x] Library sections populated from PMS `/library/sections`
- [x] Section detail page: grid of all items in a library section
- [x] Section data cached per key in `m_sectionCache`
- [x] Hub detail page: grid from selected hub

### Item detail page
- [x] Typed detail routing replaces the earlier single shared detail page
- [x] Normalized item taxonomy: playable, collection, person
- [x] Backdrop art background with gradient overlay
- [x] Poster + metadata (title, year, duration, rating, genre pills)
- [x] Director info
- [x] Cast & Crew rail with large round photo avatars, names, roles
- [x] Media Info section (video/audio codecs, channels, subtitles)
- [x] Play text button + icon buttons (Watched, More)
- [x] Summary text (capped at scaled 600px max width)
- [x] "More Like This" related items rail

### TV show navigation
- [x] Dedicated show detail page fetches season children
- [x] Seasons grid with poster cards (hover effects, clickable titles)
- [x] Season detail page: poster, episode count, summary, episode list
- [x] Episode list with numbered thumbnails, titles, durations, watched status
- [x] Show name on season page is a clickable link back to show detail
- [x] Episode click navigates to a dedicated episode detail page
- [x] `PlexClient::fetchChildren` fetches `/library/metadata/{key}/children`
- [x] Children response merges `Directory` and `Metadata` containers before filtering
- [x] `AppContext::browseChildren` with per-key cache
- [x] Three-level hierarchy: Show → Season → Episode navigation

### Poster cards
- [x] Plex image proxy (`plexImageUrl` + `posterUrl` helpers)
- [x] `grandparentThumb` for TV show poster art
- [x] Hover effects: scale 1.05×, play button overlay, border highlight
- [x] Shared `posterCardDelegate` component
- [x] Rounded corners via `clip: true`
- [x] Clickable item titles with hover underline (all 3 poster card variants)

### Navigation
- [x] History-aware replace-based navigation (no push animation)
- [x] `historyDepth` reactive counter for back button state
- [x] Global cross-library navigation history
- [x] Immediate transitions (`StackView.Immediate`)
- [x] Settings page uses replace (no push animation), full history tracking
- [x] Status button (✓) no longer opens settings — only gear button does
- [x] Back button refetches item detail data via cached keys
- [x] Detail router resolves typed pages without adding extra history entries

## Phase 2: libmpv integration

- [ ] Add libmpv to CMake (`find_package` / `pkg-config`)
- [ ] Initialize mpv instance with OpenGL render context from `VideoSurfaceRenderer`
- [ ] Implement `AppContext` playback methods: `loadUrl()`, `play()`, `pause()`, `seek()`
- [ ] Connect `VideoSurfaceRenderer::render()` to `mpv_render_context_render()`
- [ ] Frame-ready callback → `QMetaObject::invokeMethod`
- [ ] Handle resize events — update FBO and mpv viewport

## Phase 3: Playback & queue

- [ ] Add QML transport controls (play/pause, seek bar, volume)
- [ ] Now-playing metadata display
- [ ] Play queue management (add, remove, reorder, auto-advance)
- [ ] Plex timeline reporting (play, pause, stop, progress)

## Phase 4: Polish & cross-platform

- [ ] Search functionality (results as you type)
- [ ] Library filters (All, Unwatched, Genre, sort options)
- [ ] Watched/unwatched status indicators
- [ ] Mark as watched / unwatched via Plex API
- [ ] Handle network errors gracefully with user-visible feedback
- [ ] Test on Linux, macOS, Windows
