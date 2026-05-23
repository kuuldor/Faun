# Faun — Roadmap

## Legend

- [x] Done
- [ ] Not started
- [~] Partial / stub

## Phase 1: Foundation & Features

### Build & architecture
- [x] CMake build system with Qt6 (Quick, Qml, OpenGL, Network)
- [x] `AppContext` QObject with `Q_PROPERTY` + `Q_INVOKABLE`
- [x] `PlexClient` HTTP client via `QNetworkAccessManager`
- [x] `Models.h` with JSON-serializable structs + `Q_GADGET`
- [x] Local Plex Media Server OpenAPI reference in `doc/openapi.json`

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
- [x] Right content area with StackView push/pop navigation
- [x] Dark theme color palette
- [x] Modular QML structure with shell, pages, and reusable components
- [x] Persisted UI scale setting with Settings slider

### Home page
- [x] Hero banner with backdrop art, dynamic title, year, duration, episode info
- [x] Hub rails: horizontal scrollable poster cards
- [x] Dynamic hero item from first non-empty hub
- [x] Continue Watching combines Continue Watching and On Deck, de-duped and sorted by last viewed time
- [x] Hide hub "See all" when Plex reports the rail already contains every item

### Library browsing
- [x] Library sections populated from PMS `/library/sections`
- [x] Section detail page with Recommended, Library, and Categories tabs; music libraries replace Categories with Playlists
- [x] Library toolbar with status filter, media type, ascending/descending sort toggle, item count, and metadata filter menus
- [x] Media type choices use PMS section metadata and hide search-only entries
- [x] Title quick index with compacting, count-weighted label selection, and sort-title based jumps
- [x] Section data cached per key in `m_sectionCache`
- [x] Hub detail page: grid from selected hub
- [x] Dedicated Playlists tab in music libraries with list rows, metadata, and hover play button
- [x] Folder list view with icon, metadata, folder navigation, and hover play button that queues folder contents

### Item detail page
- [x] Typed detail routing replaces the earlier single shared detail page
- [x] Normalized item taxonomy: playable, collection, person, photo, playlist
- [x] Backdrop art background with gradient overlay
- [x] Poster + metadata (title, year, duration, rating, genre pills)
- [x] Director info
- [x] Cast & Crew rail with large round photo avatars, names, roles
- [x] Cast & Crew avatar clicks open person detail pages
- [x] Media Info section (video/audio codecs, channels, subtitles)
- [x] Play text button + icon buttons (Watched, More)
- [x] Summary text (capped at scaled 600px max width)
- [x] "More Like This" related items rail

### Person and artist pages
- [x] Preserve cast/crew `id`, `tagKey`, and `filter` for PMS person lookup
- [x] Fetch PMS `/library/people/{personId}` and `/library/people/{personId}/media`
- [x] Artist pages use metadata tree first, with children/leaves fallback, for biography and release shelves
- [x] Artist pages group releases into albums, singles/EPs, and compilations when available
- [x] Person/artist pages show portrait, role/type, available facts, related media/release shelves
- [x] Long biography text is constrained with `More >` / `Less <`
- [x] Person search results navigate to person detail via `tagKey` and `key` field
- [x] Related media for search-result persons fetched from search `key` URL
- [~] Rich Plex Web actor biography fields are not available from documented PMS person endpoints; Plex cloud metadata fetch currently requires unavailable auth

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

### Music detail pages
- [x] Track detail page: artist link, album link, Play button, Cast & Crew, Media Info
- [x] Album detail page: album art, artist link, track listing with media info tags, ▶ Play button to queue entire album
- [x] Album track rows: compact layout with codec/channels pills aligned right
- [x] Clicking a track plays the album starting from that track
- [x] Track and album poster card title order: item name first, artist second
- [x] Artist cover play queues all playable artist leaves, including artists with singles/EPs or tracks but no albums
- [x] Track artwork prefers album cover, then track thumb, then artist fallback
- [x] Music library Playlists tab loads audio playlists outside the media type dropdown

### Other detail pages
- [x] Clip detail — routed to MovieDetailPage (same metadata structure)
- [x] Collection detail page: poster, metadata, child items grid
- [x] Photo detail page: full-size image, title, year, metadata
- [x] Playlist detail page: title, item count, playlist-specific item endpoint, compact list rows with album art
- [x] Photo albums flatten nested photo containers for detail display and playback queues

### Poster cards
- [x] Plex image proxy (`plexImageUrl` + `posterUrl` helpers)
- [x] QML artwork network disk cache for Plex transcode images
- [x] `grandparentThumb` for TV show poster art
- [x] Hover effects: scale 1.05×, play button overlay, border highlight
- [x] Shared `posterCardDelegate` component
- [x] Rounded corners via `clip: true`
- [x] Clickable item titles with hover underline (all 3 poster card variants)
- [x] Home TV episode cards show show name plus smaller dimmer episode title
- [x] `personSelected` signal for actor/director/artist navigation from search
- [x] Music item title order: track/album name first, artist second
- [x] `subtitle` property to override auto-computed metadata line
- [x] Invalid rating_key ("0") guard prevents broken detail routing
- [x] Hover play button has inactive outline state and active filled state
- [x] Poster-card play starts collection playback for shows, seasons, albums, artists, playlists, and photo albums

### Navigation
- [x] StackView push/pop navigation with immediate transitions
- [x] Previous page instances preserve tab, filter, sort, folder, view mode, and scroll state
- [x] `historyDepth` mirrors `StackView.depth - 1` for back button state
- [x] Selecting a new library clears navigation history and makes that library the root
- [x] `DetailRouterPage` replaces only itself with the resolved typed detail page
- [x] Page-level back handling for section folder-up navigation
- [x] Status button (✓) no longer opens settings — only gear button does
- [x] Back button skips list-page refetches so preserved scroll positions survive
- [x] Detail router resolves typed pages without adding extra history entries
- [x] Back navigation preserves person detail pages

## Phase 2: libmpv integration

- [x] Add libmpv to CMake (`PkgConfig::MPV`)
- [x] `VideoSurface` (QQuickFramebufferObject) with QML properties: source, duration, position, playing, volume
- [x] `VideoSurface` exposes playback settings state: audio tracks, subtitle tracks, chapters, speed, loading/error status, and subtitle appearance
- [x] `VideoSurfaceRenderer` renders mpv frames via `mpv_render_context_render()` into OpenGL FBO
- [x] mpv update callback → `QMetaObject::invokeMethod(surface, "update")` → triggers `render()`
- [x] Q_INVOKABLE methods: mpvPlay, mpvPause, mpvStop, mpvSeek, mpvSetVolume, mpvSkipBack, mpvSkipForward
- [x] mpv property observation (duration, time-pos, pause, volume) via Q_INVOKABLE `onMpvEvents()`
- [x] mpv GPU processing: `gpu-api=opengl` with Qt Quick forced to the OpenGL scene graph
- [x] `setlocale(LC_NUMERIC, "C")` for mpv compatibility
- [x] Flip-Y: `mirrorVertically(false)` — mpv auto-flips for OpenGL render API
- [x] `preparePlayback(ratingKey)` builds a play queue, selects the requested item, and loads the current item stream into VideoSurface
- [x] `reportTimeline(state, timeMs, durationMs)` POST to `/:/timeline`

## Phase 3: Playback UI

- [x] `PlayerOverlay` — full-window overlay with Plex Web-style two-toolbar layout
- [x] Top bar: minimize-to-bottom-bar, fullscreen, gradient background
- [x] Bottom bar: seek slider, video info (title, queue position, timestamp), centered previous/next + play/pause + skip buttons, right menu + vertical volume slider/mute
- [x] Auto-hide controls after 3s idle, reappear on mouse move/click, and hide the fullscreen pointer with the controls
- [x] Keyboard shortcuts: Space/K (play/pause), Left/Right (skip 10s/30s), Up/Down (volume), M (mute), F (fullscreen), A/S (audio/subtitles), C (next chapter), `[`/`]` (speed), Esc (close)
- [x] 10-second timeline reporting timer (auto-stops on pause/close)
- [x] Hero banner Play button wired to `preparePlayback`
- [x] Detail page Play buttons wired to `preparePlayback`
- [x] Player can minimize to the bottom bar without stopping playback
- [x] Player closes on explicit close/back/home navigation, URL cleared for re-play
- [x] Play queue creation: standalone media as single-item queues, episodes as season queues, collections as flattened playable queues, playlists as playlist item queues, folders as folder content queues
- [x] Queue previous/next controls with disabled states
- [x] Right-side queue drawer with current item highlight and click-to-play entries
- [x] Auto-advance to next queue item at end of playback
- [x] Repeat-one restarts the current item at end of playback
- [x] Disabled placeholder controls remain visible but inert until implemented
- [x] Extend `VideoSurface` with mpv playback state: audio tracks, subtitle tracks, current `aid`, current `sid`, chapters, speed, loading, and error text
- [x] Add `VideoSurface` controls for audio track, subtitle track/off, chapter selection, chapter next/previous, and playback speed
- [x] Playback settings panel opened from the sliders/settings button, with Audio, Subtitles, Chapters, and Speed sections
- [x] Playback quality selector with resume-at-position reload
- [x] Audio track selector, including disabled/unavailable state when no alternate audio exists
- [x] Subtitle selector, including explicit Off option
- [x] Subtitle appearance controls for color, vertical position, and scale
- [x] Chapter navigation UI in playback settings panel
- [x] Separate chapter rail with Plex chapter thumbnails and timestamp-based seeking
- [x] Playback speed selector
- [x] Playback loading, buffering, and error states surfaced from mpv
- [x] Expanded keyboard shortcuts: fullscreen, mute, volume, audio/subtitle cycling, chapter next, and speed changes
- [x] Play queue editing (drag-handle reorder, swipe-to-delete, clear queue)

## Phase 4: Polish & cross-platform

- [x] Search functionality (Enter to search, hub-style results by type)
- [x] Search page with history navigation (back button restores results)
- [x] Person search results navigate to person detail page
- [x] Library filters (All, Unwatched, Genre, sort options)
- [x] Watched/unwatched status indicators
- [x] Mark as watched / unwatched via Plex API
- [ ] Handle network errors gracefully with user-visible feedback
- [ ] Add artwork retry/backoff for transient `QML Image: Connection closed`
- [ ] Move QML network cache wiring out of `main.cpp` if cache behavior grows
- [ ] Test on Linux, macOS, Windows
