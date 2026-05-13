# Faun

Faun is a desktop client for Plex Media Server. It focuses on browsing Plex libraries, viewing media details, and playing video with a Plex Web-style interface.

## What You Can Do

- Sign in to Plex with the standard `plex.tv/link` device-code flow.
- Pick a Plex Media Server and browse its libraries.
- Browse home hubs, recently added media, Continue Watching, and library sections.
- Use library tabs for Recommended, Library, and Categories views, with filtering, media type selection, sorting, and a title index for quick jumps.
- Open typed detail pages for movies, shows, seasons, episodes, people, and artists.
- View show seasons, season episode lists, cast and crew, media details, and related person/artist media.
- Play videos in a full-window player with seek, skip, play/pause, mute, volume, previous/next, and keyboard controls.
- Use play queues: movies play as a single-item queue, while episodes queue their season siblings and auto-advance.
- Open the queue drawer during playback and jump to another queued item.
- Adjust UI scale from Settings.

## Getting Started

1. Launch Faun.
2. Sign in with the code shown in the app at `https://plex.tv/link`.
3. Select or confirm your Plex server in Settings.
4. Browse from Home or choose a library from the left sidebar.
5. Open an item detail page or press Play from a playable item.

Faun remembers your Plex token, selected server, server name, and UI scale between launches.

## Playback Controls

- `Space`: play or pause.
- `Left`: skip back 10 seconds.
- `Right`: skip forward 30 seconds.
- `Esc`: close playback.
- Previous/next buttons move through the active play queue when available.
- The queue button opens a right-side play queue drawer.
- Controls auto-hide while idle and reappear on mouse movement.

## Notes

- Faun direct-plays Plex media streams and relies on mpv for codec support.
- Person and artist pages use data available from the selected Plex Media Server. Some richer Plex Web biography fields may not be available from the local server API.
- Playlist editing, chapter navigation, and audio/subtitle track selection are planned future improvements.

## Build

See [doc/build.md](doc/build.md).

## Project Planning

Design and implementation notes live in [plan/DESIGN.md](plan/DESIGN.md), and upcoming work is tracked in [plan/ROADMAP.md](plan/ROADMAP.md).
