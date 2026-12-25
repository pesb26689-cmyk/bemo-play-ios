# Bemo Play for iPhone

<p align="center">
  <strong>بيمو بلاي · Bemo Play</strong><br/>
  مشغّل موسيقى محلي أولًا لنظام iOS · A local-first music player for iOS
</p>

Native Swift + SwiftUI port of the Android app [bemo-play](https://github.com/pesb26689-cmyk/bemo-play),
built by **Belal Mohamed**. Same identity: obsidian dark canvas, the Bemo Play cyan → indigo →
violet → magenta spectrum, Arabic first with full RTL, English alongside. No ads, no account,
no server, and no network code at all.

## What is in this build

| Area | Implemented |
| --- | --- |
| Library | Import from the Files app, AirDrop / "Open in", whole folders; recursive scan of the app's music folder; MP3, M4A, M4B, AAC, FLAC, WAV, AIFF, CAF; tags read from the file, file-name fallback (`Artist - Title`, `01 - Title`); embedded artwork extracted to a cache |
| Library views | Songs, albums, artists, genres, playlists, folders, favourites, sort by title/artist/album/date/duration, search, duplicate finder |
| Playback | AVAudioEngine with two player nodes, gapless preload of the next track, configurable crossfade (0–12 s), seek, queue with play-next/append, shuffle, repeat off/all/one, playback speed 0.5×–2× with the pitch kept, background audio, lock screen + Control Center, headphone-unplug pause, interruption handling, sleep timer (minutes or end of track) |
| Equalizer | Ten bands (31 Hz to 16 kHz, the same layout as the Android app), presets, ±12 dB |
| Lyrics | Embedded lyrics, `.lrc` sidecar next to the file, in-app editor that saves an `.lrc`; synced highlighting with auto-scroll |
| Identity | Dark obsidian + neon spectrum, four palette styles (Bemo, Ocean, Sunset, Mint), glass cards, artwork-driven player glow, Arabic RTL and English with an in-app language switch, Bemo Play icon |
| Data | Favourites, playlists, listening statistics, recently played, saved positions (bookmarks), song information edits, settings, JSON backup export/import |

### Deliberately not in this build

These are in the Android app but not here yet, and the app does not pretend otherwise:

- Self-hosted streaming (Navidrome/Subsonic, Jellyfin) and their offline downloads
- OGG/Vorbis playback (AVFoundation cannot decode it), writing tags into the audio
  file itself (edits stay in the app's library), custom artist images,
  `folder.jpg` covers, online lyrics search (LRCLIB), MusicBrainz and ListenBrainz
- Multi-select and batch editing, recap share cards, the DJ deck, M3U playlists
- Home-screen widgets, CarPlay, iCloud sync, iPad-specific layout, interface scale
  and compact mode

`docs/parity-with-android.md` lists every Android function with its status here and
the evidence for it.

## Build

```bash
xcodebuild build \
  -project BemoPlay.xcodeproj \
  -scheme BemoPlay \
  -destination 'platform=iOS Simulator,name=iPhone 16'
```

The Xcode project is generated from the file tree, so adding a file never means editing the
project by hand:

```bash
python3 Tools/gen_xcodeproj.py
```

## Tests

- `BemoPlayTests` — unit tests: LRC parsing, file-name parsing, queue/shuffle/repeat logic,
  real-file library scanning (WAV files written at test time, duration and sample rate read back
  from the file), import, delete, playlists, statistics, settings persistence, colour extraction,
  and a check that every Arabic key exists in English and vice versa.
- `BemoPlayUITests` — drives the built app in the iOS simulator: seeds real audio files, walks the
  Arabic and English interfaces, switches language at runtime, plays a track and asserts the
  elapsed time advances while playing and freezes while paused, then saves screenshots of every
  screen.

GitHub Actions runs all of it on a `macos-15` runner (`.github/workflows/ios.yml`) and uploads the
screenshots and the built `.app` as artifacts.

## Distribution reality

There is no Apple developer account behind this project, so:

- The build is verified for the **iOS Simulator** on CI. It has **not** been run on a physical
  iPhone, and nothing has been signed for one.
- Installing on a real iPhone needs a Mac with Xcode and a free personal team (the app then stops
  working after 7 days unless reinstalled) or a sideloading tool such as AltStore.
- There is no App Store or TestFlight route without the paid Apple developer program.

## Licence

GPL-3.0. Bemo Play for Android is GPL-3.0 and this is a port of it, so the same licence applies
and the source ships with every build.
