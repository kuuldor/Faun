# Faun

Faun is a desktop client for Plex Media Server. It focuses on browsing Plex libraries, viewing media details, and playing video with a Plex Web-style interface.

## What You Can Do

- Sign in to Plex with the standard `plex.tv/link` device-code flow.
- Pick a Plex Media Server and browse its libraries.
- Browse home hubs, recently added media, Continue Watching, and library sections.
- Use library tabs for Recommended, Library, and Categories views; music libraries use Playlists as the third tab. Library views include filtering, media type selection, ascending/descending sorting, and a title index for quick jumps.
- Open typed detail pages for movies, shows, seasons, episodes, tracks, albums, playlists, photos, people, and artists.
- View show seasons, season episode lists, music releases, playlist track lists, photo album contents, cast and crew, media details, and related person/artist media.
- Play videos, music, and photos in a full-window player with seek, skip, play/pause, mute, volume, previous/next, repeat, shuffle, fullscreen, minimize, playback settings, chapters, watched-state controls, and keyboard controls.
- Use play queues: movies play as a single-item queue, episodes queue their season siblings, albums/playlists/artists/photo albums queue their playable contents, and playback auto-advances.
- Edit the queue drawer during playback: click an item to jump to it, drag the handle vertically to reorder, swipe the handle horizontally to reveal `DELETE`, or clear the full queue.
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
- `K`: play or pause.
- `Left`: skip back 10 seconds.
- `Right`: skip forward 30 seconds.
- `Up` / `Down`: adjust volume.
- `M`: mute or restore volume.
- `F`: toggle fullscreen.
- `A`: cycle audio tracks.
- `S`: cycle subtitles.
- `C`: next chapter.
- `[` / `]`: decrease or increase playback speed.
- `Esc`: close playback.
- Previous/next buttons move through the active play queue when available.
- The queue button opens a right-side play queue drawer. Queue rows can be reordered by dragging the handle vertically. Swipe the handle left to reveal `DELETE`; clicking it removes the row with a collapse animation.
- The settings button opens playback options for quality, audio, subtitles, subtitle appearance, and speed.
- The chapters button opens a chapter rail when chapter data is available.
- The minimize button collapses playback into the bottom bar without stopping playback.
- Controls auto-hide while idle and reappear on mouse movement.

## Notes

- Faun direct-plays Plex media streams and relies on mpv for codec support.
- Person and artist pages use data available from the selected Plex Media Server. Artist pages prefer the PMS metadata tree endpoint and fall back to children/leaves endpoints when needed.
- Faun edits the active local play queue only; it does not currently modify saved Plex playlists.

## Build

See [doc/build.md](doc/build.md).

## Project Planning

Design and implementation notes live in [plan/DESIGN.md](plan/DESIGN.md), and upcoming work is tracked in [plan/ROADMAP.md](plan/ROADMAP.md).
