# Bemo Play iOS next to Bemo Play Android

A function-by-function audit of the iOS app against the Android app
(`pesb26689-cmyk/bemo-play`), done on 25 December 2026 from both source trees.
"Proven" means a passing test in this repository's CI run on the iOS simulator,
with a screenshot in the run's artifacts.

Legend: **Yes** = implemented and covered by a test · **Partial** = present but
smaller than the Android version · **No** = not implemented.

## Playback

| Function (Android) | iOS | Evidence |
| --- | --- | --- |
| Play, pause, seek | Yes | `Audio/PlaybackEngine.swift`; `testEnglishJourney` moves the slider and checks the clock |
| Gapless between tracks | Yes | Two player nodes, `upcomingTrackForTransition` |
| Crossfade 0–12 s | Yes | `startCrossfade`, slider in Settings |
| Smart (beat matched) crossfade | No | Android `DualPlayerEngine` only |
| Queue: play next, append, view | Yes | `QueueView`, `addToQueueNext`, `appendToQueue` |
| Queue reorder by drag | No | — |
| Shuffle, repeat off/all/one | Yes | `PlaybackQueue`, `testEnglishJourney` |
| Playback speed 0.5–2× with pitch kept | Yes (new) | `PlaybackEngine.setRate`; `testParityFeaturesJourney` |
| Sleep timer, minutes or end of track | Yes | `SleepTimerView`, `startSleepTimer` |
| ReplayGain / volume normalising | No | — |
| Equalizer, 10 bands + presets | Yes (new: was 5 bands) | `SettingsStore.equalizerFrequencies`; `EqualizerSettingsTests` |
| Decoders: MP3, AAC, M4A, ALAC, FLAC, WAV, AIFF, CAF | Yes | `MetadataReader`, `AVAudioFile` |
| Decoders: OGG / Vorbis / Opus | No | AVFoundation cannot decode them; Android uses FFmpeg |
| Background audio, lock screen, Control Center | Yes | `NowPlayingCenter`, `UIBackgroundModes: audio` |
| Headphone unplug pauses | Yes | `observeAudioSession` |
| Resume after headphones are plugged back in | No | Android has a setting for it |
| Media notification with transport controls | Yes | iOS uses the system Now Playing panel |

## Library

| Function (Android) | iOS | Evidence |
| --- | --- | --- |
| Import and scan local audio | Yes | `LibraryStore.scan`, `MetadataReader` |
| Songs, Albums, Artists, Genres, Playlists, Liked | Yes | `LibraryTab` |
| Folders tab | Yes (new) | `Library/FolderTree.swift`, `FolderBrowserView`; `testParityFeaturesJourney` |
| Sort by title/artist/album/date/duration | Yes | `LibrarySort` |
| Search songs, albums, artists | Yes | `SearchView` |
| Duplicate finder (same rule as Android) | Yes (new) | `Library/DuplicateFinder.swift`, `DuplicatesView`; `DuplicateFinderTests` |
| Multi-select and batch edit | No | — |
| Edit song information (title, artist, album, album artist, genre) | Partial (new) | `EditSongSheet`, `LibraryStore.saveOverride`: the edit is stored in the app's library and re-applied on every scan; the audio file itself is not rewritten (`TrackOverrideTests`) |
| Custom artist images | No | — |
| Embedded artwork + dominant colour | Yes | `MetadataReader`, `ColorPalette` |
| `folder.jpg` artwork | No | iOS reads embedded artwork only |
| Quick fill missing metadata | No | — |
| Configurable file-name parsing | No | Fixed `Artist - Title` / `NN - Title` rules |
| Excluded directories | No | Not meaningful inside the iOS sandbox |
| M3U playlist import/export | No | — |

## Lyrics

| Function (Android) | iOS | Evidence |
| --- | --- | --- |
| Embedded lyrics | Yes | `LyricsStore` |
| `.lrc` sidecar, synced highlight, auto-scroll | Yes | `LRCParser`, `LyricsView`; `testEnglishJourney` |
| In-app lyrics editor that saves `.lrc` | Yes | `LyricsEditorSheet` |
| Online lyrics search (LRCLIB) | No | The iOS app has no network code at all |
| Lyrics appearance settings | No | — |

## Insights

| Function (Android) | iOS | Evidence |
| --- | --- | --- |
| Statistics: time, plays, top songs and artists | Yes | `StatsView`, `StatsStore` |
| Recently played | Yes | `HomeView` |
| Daily Mix built from listening history | Yes (new) | `Library/DailyMix.swift`, played from the home banner; `DailyMixTests` |
| Recap / period share cards | No | — |
| DJ deck / mashup | No | — |

## Self-hosted servers

| Function (Android) | iOS | Evidence |
| --- | --- | --- |
| Navidrome / Subsonic account, browse, stream | No | Android `data/navidrome` |
| Jellyfin account, browse, stream | No | Android `data/jellyfin` |
| Offline downloads from those servers | No | Android `data/offline` |

## Online services

| Function (Android) | iOS | Evidence |
| --- | --- | --- |
| ListenBrainz scrobbling | No | Android `data/listenbrainz` |
| MusicBrainz metadata lookup | No | Android `data/musicbrainz` |

## Data

| Function (Android) | iOS | Evidence |
| --- | --- | --- |
| Backup and restore | Partial | `AppModel.makeBackup` writes JSON (favourites, playlists, statistics, lyrics, settings, and now bookmarks and speed); no module picker, no encryption |
| Home-screen widgets (three sizes) | No | Possible with WidgetKit, not built |
| In-app update check | No | No store presence to update from |

## Look and feel

| Function (Android) | iOS | Evidence |
| --- | --- | --- |
| Bemo dark identity, Arabic first with RTL, English | Yes | `BemoTheme`, `L10n`, `testArabicRightToLeftJourney` |
| Palette styles | Partial (new) | `BemoPaletteStyle`: four styles change the neon spectrum, accents and Daily Mix banner, picked in Settings; nav-bar corner radius, interface scale and compact mode are still missing |
| Haptics | No | — |
| Keep the screen awake | No | — |
| About screen | Yes | `AboutView` |
| Licences / third-party notices screens | No | — |

## What iOS itself does not allow

- **Reading the device's folders on its own.** Apps are sandboxed; music arrives
  through the Files app, AirDrop or "Open in". Android has all-files access and
  an excluded-directories setting instead.
- **CarPlay.** Needs Apple's CarPlay entitlement, which comes with the paid
  developer program.
- **Store or TestFlight distribution.** Same paid program; there is no account
  behind this project, so the build is proven on the simulator only.
- **Background folder rescanning.** iOS suspends apps; the Android app can watch
  folders with a background worker.
- **OGG / Vorbis / Opus decoding.** AVFoundation does not include those codecs.
- **Exclusive audio output / PCM widening.** No iOS equivalent.
