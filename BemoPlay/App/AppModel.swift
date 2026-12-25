import Combine
import Foundation
import SwiftUI

/// One place that owns the stores, the player and the small pieces of UI state
/// (current tab, full-screen player, toasts).
@MainActor
final class AppModel: ObservableObject {
    var settings: SettingsStore
    let library: LibraryStore
    let playlists: PlaylistStore
    let stats: StatsStore
    let lyrics: LyricsStore
    let bookmarks: BookmarksStore
    let player: PlaybackEngine

    @Published var tab: AppTab = .home
    @Published var showNowPlaying = false
    @Published var showSettings = false
    @Published var showImporter = false
    @Published var showQueue = false
    @Published var showLyrics = false
    @Published var showEqualizer = false
    @Published var showSleepTimer = false
    @Published var showStats = false
    @Published var showBookmarks = false
    @Published var showDuplicates = false
    @Published var editingTrack: Track?
    @Published var toast: String?
    @Published var isImporting = false

    private var cancellables: Set<AnyCancellable> = []
    private var toastWorkItem: DispatchWorkItem?

    init() {
        let settings = SettingsStore()
        self.settings = settings
        self.library = LibraryStore()
        self.playlists = PlaylistStore()
        self.stats = StatsStore()
        self.lyrics = LyricsStore()
        self.bookmarks = BookmarksStore()
        self.player = PlaybackEngine()

        player.library = library
        player.stats = stats
        player.settings = settings
        player.volume = 1.0

        if let override = ProcessInfo.processInfo.environment["BEMO_UITEST_LANGUAGE"],
           L10n.supportedLanguages.contains(override) {
            settings.language = override
        }

        forward(settings)
        forward(library)
        forward(player)
        forward(playlists)
        forward(stats)
        forward(lyrics)
        forward(bookmarks)

        BemoPalette.apply(BemoPaletteStyle.named(settings.themeStyle))
        settings.$themeStyle.sink { style in
            BemoPalette.apply(BemoPaletteStyle.named(style))
        }.store(in: &cancellables)
        applyEqualizerSettings()
        settings.$equalizerEnabled.sink { [weak self] _ in self?.applyEqualizerSettings() }.store(in: &cancellables)
        settings.$equalizerGains.sink { [weak self] _ in self?.applyEqualizerSettings() }.store(in: &cancellables)
        settings.$playbackSpeed.sink { [weak self] speed in
            self?.player.setRate(Float(speed))
        }.store(in: &cancellables)
        player.setRate(Float(settings.playbackSpeed))
    }

    private func forward<T: ObservableObject>(_ object: T) {
        object.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)
    }

    private func applyEqualizerSettings() {
        player.applyEqualizer(enabled: settings.equalizerEnabled, gains: settings.equalizerGains)
    }

    // MARK: - Localisation helpers

    func t(_ key: String) -> String {
        L10n.t(key, language: settings.language)
    }

    /// "1 song" / "3 songs", in the current language.
    func trackCount(_ count: Int) -> String {
        Formatters.trackCount(count, language: settings.language)
    }

    func tf(_ key: String, _ arguments: CVarArg...) -> String {
        String(format: t(key), locale: Locale(identifier: settings.language), arguments: arguments)
    }

    var isRightToLeft: Bool { settings.isRightToLeft }

    /// Switches the palette style. Views read BemoPalette while they build, so the
    /// change is announced through the model.
    func setThemeStyle(_ id: String) {
        settings.themeStyle = BemoPaletteStyle.named(id).id
        BemoPalette.apply(BemoPaletteStyle.named(id))
        objectWillChange.send()
    }

    func setLanguage(_ code: String) {
        withAnimation(.easeInOut(duration: 0.2)) {
            settings.setLanguage(code)
        }
    }

    // MARK: - Lifecycle

    func bootstrap() async {
        if UITestSupport.isSeeding {
            try? TestAudioFactory.seedDefaultLibrary(in: library.root)
        }
        await library.scan()
        if let first = library.tracks.first {
            player.setQueue(library.tracks.map { $0.id }, startAt: 0, autoplay: false)
            _ = first
        }
    }

    func importFiles(_ urls: [URL]) {
        guard !urls.isEmpty else { return }
        isImporting = true
        Task {
            let summary = await library.importFiles(urls)
            isImporting = false
            if summary.added > 0 {
                showToast(tf("import.success", summary.added))
            } else if summary.failed > 0 {
                showToast(tf("import.failed", summary.failed))
            } else if summary.unsupported > 0 {
                showToast(t("import.unsupported"))
            }
        }
    }

    func rescan() {
        Task { await library.scan() }
    }

    func showToast(_ message: String) {
        toastWorkItem?.cancel()
        toast = message
        let work = DispatchWorkItem { [weak self] in self?.toast = nil }
        toastWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.4, execute: work)
    }

    // MARK: - Playback helpers

    func play(track: Track) {
        // Playing a song from the library always queues the whole library, so next and
        // previous have somewhere to go.
        let ids = library.tracks.map { $0.id }
        let index = ids.firstIndex(of: track.id) ?? 0
        player.setQueue(ids, startAt: index, autoplay: false)
        player.play(trackID: track.id)
        showNowPlaying = true
    }

    func play(tracks: [Track], startAt index: Int = 0, shuffled: Bool = false) {
        guard !tracks.isEmpty else { return }
        let ids = tracks.map { $0.id }
        player.setShuffled(shuffled)
        player.setQueue(ids, startAt: index, autoplay: true)
        showNowPlaying = true
    }

    func shuffleAll() {
        let ids = library.tracks.map { $0.id }
        guard !ids.isEmpty else { return }
        player.setShuffled(true)
        player.setQueue(ids, startAt: 0, autoplay: true)
        showNowPlaying = true
    }

    // MARK: - Daily mix

    func dailyMix() -> DailyMix.Result {
        DailyMix.build(
            library: library.tracks,
            stats: stats.stats,
            seed: DailyMix.daySeed()
        )
    }

    /// Plays the Daily Mix: the queue the Android app builds from listening history.
    func playDailyMix() {
        let mix = dailyMix()
        guard !mix.tracks.isEmpty else { return }
        play(tracks: mix.tracks, startAt: 0)
    }

    /// Saves an edit to a track's information and, when that track is the one
    /// playing, updates what the player shows.
    func saveTrackInfo(_ override: TrackOverride, for track: Track) async {
        await library.saveOverride(override, for: track)
        if player.currentTrack?.id == track.id { player.refreshCurrentTrack() }
    }

    func beginEditing(_ track: Track) {
        editingTrack = track
    }

    func toggleFavorite(_ track: Track) {
        library.toggleFavorite(track)
    }

    // MARK: - Bookmarks

    /// Saves the position that is playing right now, labelled with its time.
    @discardableResult
    func saveBookmarkNow() -> AudioBookmark? {
        guard let track = player.currentTrack else { return nil }
        let position = player.currentTime
        guard position > 0 else { return nil }
        let bookmark = bookmarks.add(
            trackID: track.id,
            label: Formatters.time(position),
            position: position
        )
        showToast("\(t("bookmarks.saved")) · \(bookmark.label)")
        return bookmark
    }

    func playBookmark(_ bookmark: AudioBookmark) {
        if player.currentTrack?.id == bookmark.trackID {
            player.seek(to: bookmark.position)
            if !player.isPlaying { player.resume() }
        } else {
            player.play(trackID: bookmark.trackID)
            player.seek(to: bookmark.position)
        }
        showNowPlaying = true
    }

    // MARK: - Backup

    struct BackupBundle: Codable {
        var version: Int = 1
        var exportedAt: Date = Date()
        var language: String
        var crossfadeSeconds: Double
        var gaplessEnabled: Bool
        var equalizerEnabled: Bool
        var equalizerPreset: String
        var equalizerGains: [Double]
        var favorites: [String]
        var playlists: [Playlist]
        var stats: PlaybackStats
        var lyrics: [String: String]
        // Added after the first release: optional so older backups still restore.
        var bookmarks: [AudioBookmark]?
        var playbackSpeed: Double?
    }

    func makeBackup() -> Data? {
        var lyricsText: [String: String] = [:]
        for track in library.tracks where lyrics.cache[track.id] != nil {
            if let value = lyrics.cache[track.id], !value.isEmpty {
                lyricsText[track.id] = value.isSynced ? LRCParser.serialise(value) : value.rawText
            }
        }
        let bundle = BackupBundle(
            language: settings.language,
            crossfadeSeconds: settings.crossfadeSeconds,
            gaplessEnabled: settings.gaplessEnabled,
            equalizerEnabled: settings.equalizerEnabled,
            equalizerPreset: settings.equalizerPreset,
            equalizerGains: settings.equalizerGains,
            favorites: Array(library.favorites),
            playlists: playlists.playlists,
            stats: stats.stats,
            lyrics: lyricsText,
            bookmarks: bookmarks.bookmarks,
            playbackSpeed: settings.playbackSpeed
        )
        return try? JSONEncoder.bemo.encode(bundle)
    }

    func restore(from data: Data) throws {
        let bundle = try JSONDecoder.bemo.decode(BackupBundle.self, from: data)
        settings.language = bundle.language
        settings.crossfadeSeconds = bundle.crossfadeSeconds
        settings.gaplessEnabled = bundle.gaplessEnabled
        settings.equalizerEnabled = bundle.equalizerEnabled
        settings.equalizerPreset = bundle.equalizerPreset
        settings.equalizerGains = bundle.equalizerGains
        library.favorites = Set(bundle.favorites)
        playlists.replaceAll(bundle.playlists)
        stats.replaceAll(bundle.stats)
        if let speed = bundle.playbackSpeed { settings.playbackSpeed = speed }
        if let restored = bundle.bookmarks { bookmarks.replaceAll(restored) }
        for (trackID, text) in bundle.lyrics {
            if let track = library.track(id: trackID) {
                try? lyrics.save(text: text, for: track)
            }
        }
    }

    var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }
}
