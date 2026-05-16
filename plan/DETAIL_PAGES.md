# Unsupported Item Types — Implementation Plan

**Status: Implemented** — All 10 steps completed. Later follow-up work expanded playback, photo albums, playlists, and artist release handling.

## Overview

Several Plex media types result in "Unsupported item" when clicked from search results, library sections, or poster cards. This plan covers implementing detail pages and routing for all currently unsupported types.

## Gap Analysis

The routing chain is:  
`DetailRouterPage` → `normalizeMediaObject` (C++, sets `item_kind`/`item_subtype`) → `replaceDetailPage` (QML, routes to page).

### Current Supported Combinations

| `item_kind` | `item_subtype` | Detail Page |
|---|---|---|
| `playable` | `movie` | MovieDetailPage |
| `playable` | `episode` | EpisodeDetailPage |
| `collection` | `show` | ShowDetailPage |
| `collection` | `season` | SeasonDetailPage |
| `person` | * | PersonDetailPage |

### Unsupported Types

| Type | `item_kind` | `item_subtype` | Current Result | Fix |
|---|---|---|---|---|
| Track | `playable` | `track` | "Unsupported item" | TrackDetailPage |
| Album | `collection` | `album` | "Unsupported item" | AlbumDetailPage |
| Clip | `unknown` → `playable` | `unknown` → `clip` | "Unsupported item" | reuse MovieDetailPage |
| Collection | `unknown` → `collection` | `unknown` → `collection` | "Unsupported item" | CollectionDetailPage |
| Photo | `unknown` → `photo` | `unknown` → `photo` | "Unsupported item" | PhotoDetailPage |
| Playlist | `unknown` → `playlist` | `unknown` → `playlist` | "Unsupported item" | PlaylistDetailPage |

### Follow-Up Behavior Now Implemented

- Poster-card play buttons start playback directly while normal card/title clicks still navigate to detail pages.
- Collection-like poster play expands the collection into a local play queue for shows, seasons, albums, artists, playlists, photo albums, and generic collections.
- Photo album detail pages flatten nested photo containers and show/play all playable contents, including videos.
- Playlist detail pages load `/playlists/{id}/items` and show compact list rows with album artwork.
- Artist detail pages prefer `/library/metadata/{id}/tree`, falling back to children/leaves endpoints, and group release shelves as Albums, Singles & EPs, and Compilations.
- Artist cover play queues playable leaves from the artist tree or fallback all-leaves endpoint.

---

## Step 1 — Update `normalizeMediaObject` (PlexClient.cpp)

File: `src/PlexClient.cpp`, function `normalizeMediaObject` (line ~264).

Currently recognizes: `movie`, `episode`, `track`, `show`, `season`, `album`, `artist`, `person`, `role`, `director`. Everything else gets `item_kind = "unknown"`.

Add recognition for the missing types:

```
clip       → item_kind = "playable"
collection → item_kind = "collection"
photo      → item_kind = "photo"
playlist   → item_kind = "playlist"
```

Approximately 10 lines.

---

## Step 2 — TrackDetailPage (new file)

File: `qml/pages/TrackDetailPage.qml`

**Pattern:** EpisodeDetailPage (playable item with parent context), ~80 lines.

**Layout:**
```
Artist name              ← clickable (grandparent_title → grandparent_rating_key)
[Poster] Title
         Album • Duration • Rating   ← subtitle line, album as linked text
         [Genre tags]
         [▶ Play] [✓]
         Summary
Cast & Crew              ← artist/composer credits if available
Media Info               ← audio codec, bitrate, channels
```

**Data from `itemDetailJson`:**
`title`, `grandparent_title`/`grandparentTitle`, `grandparent_rating_key`, `parent_title`/`parentTitle`, `parent_rating_key`, `year`, `duration_ms`, `contentRating`, `rating`, `Genre[]`, `Director[]`/`Role[]`, `thumb`, `art`, `summary`, `studio`, `Media[]`

**Components used:**
- `DetailHeader` with `showPlayableControls: true`, `linkedSubtitleText` = album name, `linkedSubtitleKey` = `parent_rating_key`
- `CastCrewRail`
- `MediaInfoTags`

**Signals:** `navigateTo`, `personSelected`

---

## Step 3 — AlbumDetailPage (new file)

File: `qml/pages/AlbumDetailPage.qml`

**Pattern:** SeasonDetailPage (collection with child items list), ~200 lines.

**Layout:**
```
Artist name              ← clickable
[Album Art]  Album Title
             Year • N tracks • Rating
             [Genre tags]
             Summary

Tracks ──────────────────────────────────────────
  1 [thumb] Track Title         4:32    ★ 8.5
  2 [thumb] Track Title         3:15    ★ 7.2
  ...
```

**Data from `itemDetailJson`:**
`title`, `thumb`, `art`, `parent_title`/`parentTitle`, `grandparent_title`/`grandparentTitle`, `parent_rating_key`, `grandparent_rating_key`, `year`, `leafCount`, `rating`, `Genre[]`, `summary`

**On load:** calls `appState.showItemDetail(key)` + `appState.browseChildren(key)`.

**Track children:** filters `childrenJson` for `item_kind === "playable" && item_subtype === "track"`.

**Track list:** numbered rows showing `index`/`trackNumber`, `thumb`, `title`, `duration_ms` (via `helpers.formatDuration`), `rating`. Click navigates to track detail.

**Signals:** `navigateTo`

---

## Step 4 — Clip → reuse MovieDetailPage

**No new file.** Clips (trailers, extras) have the same metadata shape as movies.

Routing in `replaceDetailPage`:
```
playable + clip → movieDetailPage
```

Approximately 2 lines in Main.qml.

---

## Step 5 — CollectionDetailPage (new file)

File: `qml/pages/CollectionDetailPage.qml`

**Pattern:** ShowDetailPage (collection with child items), ~100 lines.

**Layout:**
```
[Poster] Collection Title
         N items • Rating
         [Genre tags]
         Summary

Items ───────────────────────────────────────────
  [poster] [poster] [poster] [poster] ...
```

**Data from `itemDetailJson`:**
`title`, `thumb`, `art`, `summary`, `leafCount`, `rating`, `Genre[]`

**On load:** calls `appState.showItemDetail(key)` + `appState.browseChildren(key)`.

**Items grid:** `GridView` of `PosterCard` delegates (like HubDetailPage). Click → `navigateTo("itemdetail", key)`.

**Signals:** `navigateTo`

---

## Step 6 — PhotoDetailPage (new file)

File: `qml/pages/PhotoDetailPage.qml`

**Pattern:** Simple detail page, ~50 lines.

**Layout:**
```
[Full Photo Image]
Title
Year • Rating
Summary
```

**Data from `itemDetailJson`:**
`title`, `thumb`/`art`, `year`, `summary`, `rating`

Not playable — no Play button. Minimal: full-size image + metadata text.

**Signals:** none (no child navigation needed).

---

## Step 7 — PlaylistDetailPage (new file)

File: `qml/pages/PlaylistDetailPage.qml`

**Pattern:** HubDetailPage (grid of items), ~70 lines.

**Original planned layout:**
```
Playlist Title
N items

  [poster] [poster] [poster] ...
```

**Implemented layout:** compact list rows because playlist entries are usually tracks from different albums:
```
Playlist Title
N items

  1 [album art] Track Title      Artist • Album • Duration
  2 [album art] Track Title      Artist • Album • Duration
```

**Data from `itemDetailJson`:**
`title`, `summary`, `leafCount`

**On load:** calls `appState.showItemDetail(key)` + `appState.browsePlaylistItems(key)`.

**Items list:** row delegates. Click → `preparePlaybackFromItems(key, childItems)` so the full playlist is queued from the selected item.

**Signals:** `navigateTo`

---

## Step 8 — Update `replaceDetailPage` (Main.qml)

File: `qml/Main.qml`, function `replaceDetailPage` (line ~301).

Add these branches before the `else` fallback:

```
playable + track       → trackDetailPage
collection + album     → albumDetailPage
playable + clip        → movieDetailPage      (reuse)
collection + collection → collectionDetailPage
photo + *              → photoDetailPage
playlist + *           → playlistDetailPage
```

Approximately 12 lines.

---

## Step 9 — Component declarations (Main.qml)

File: `qml/Main.qml`, after existing Component blocks (line ~851).

Add 5 new `Component` blocks:

```
Component { id: trackDetailPage;       TrackDetailPage { ... } }
Component { id: albumDetailPage;       AlbumDetailPage { ... } }
Component { id: collectionDetailPage;  CollectionDetailPage { ... } }
Component { id: photoDetailPage;       PhotoDetailPage { ... } }
Component { id: playlistDetailPage;    PlaylistDetailPage { ... } }
```

Following the existing pattern: pass `appState`, `helpers`, `navigateTo`, `personSelected` as appropriate. Approximately 60 lines.

---

## Step 10 — Register in CMakeLists.txt

File: `CMakeLists.txt`, `QML_FILES` list in `qt_add_qml_module` (line ~20-46).

Add:
```
qml/pages/TrackDetailPage.qml
qml/pages/AlbumDetailPage.qml
qml/pages/CollectionDetailPage.qml
qml/pages/PhotoDetailPage.qml
qml/pages/PlaylistDetailPage.qml
```

5 lines.

---

## Summary

| Step | File(s) | Lines |
|---|---|---|
| 1 | `PlexClient.cpp` | +10 |
| 2 | `TrackDetailPage.qml` (new) | +80 |
| 3 | `AlbumDetailPage.qml` (new) | +200 |
| 4 | `Main.qml` (routing only) | +2 |
| 5 | `CollectionDetailPage.qml` (new) | +100 |
| 6 | `PhotoDetailPage.qml` (new) | +50 |
| 7 | `PlaylistDetailPage.qml` (new) | +70 |
| 8 | `Main.qml` (routing) | +12 |
| 9 | `Main.qml` (components) | +60 |
| 10 | `CMakeLists.txt` | +5 |
| **Total** | | **~590 lines** |
