import Foundation

/// User settings, persisted in UserDefaults. Everything here is local.
@MainActor
final class SettingsStore: ObservableObject {
    nonisolated static let equalizerFrequencies: [Float] = [31, 62, 125, 250, 500, 1000, 2000, 4000, 8000, 16000]

    @Published var language: String {
        didSet { defaults.set(language, forKey: Keys.language) }
    }
    @Published var crossfadeSeconds: Double {
        didSet { defaults.set(crossfadeSeconds, forKey: Keys.crossfade) }
    }
    @Published var gaplessEnabled: Bool {
        didSet { defaults.set(gaplessEnabled, forKey: Keys.gapless) }
    }
    @Published var equalizerEnabled: Bool {
        didSet { defaults.set(equalizerEnabled, forKey: Keys.equalizerEnabled) }
    }
    @Published var equalizerPreset: String {
        didSet { defaults.set(equalizerPreset, forKey: Keys.equalizerPreset) }
    }
    @Published var equalizerGains: [Double] {
        didSet { defaults.set(equalizerGains, forKey: Keys.equalizerGains) }
    }
    @Published var sortOrder: LibrarySort {
        didSet { defaults.set(sortOrder.rawValue, forKey: Keys.sort) }
    }
    @Published var playbackSpeed: Double {
        didSet { defaults.set(playbackSpeed, forKey: Keys.playbackSpeed) }
    }
    @Published var themeStyle: String {
        didSet { defaults.set(themeStyle, forKey: Keys.themeStyle) }
    }

    private let defaults: UserDefaults

    private enum Keys {
        static let language = "bemo.language"
        static let crossfade = "bemo.crossfade"
        static let gapless = "bemo.gapless"
        static let equalizerEnabled = "bemo.eq.enabled"
        static let equalizerPreset = "bemo.eq.preset"
        static let equalizerGains = "bemo.eq.gains"
        static let sort = "bemo.library.sort"
        static let playbackSpeed = "bemo.player.speed"
        static let themeStyle = "bemo.theme.style"
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let storedLanguage = defaults.string(forKey: Keys.language)
        self.language = storedLanguage ?? "ar"
        self.crossfadeSeconds = defaults.object(forKey: Keys.crossfade) as? Double ?? 0
        self.gaplessEnabled = defaults.object(forKey: Keys.gapless) as? Bool ?? true
        self.equalizerEnabled = defaults.object(forKey: Keys.equalizerEnabled) as? Bool ?? false
        self.equalizerPreset = defaults.string(forKey: Keys.equalizerPreset) ?? "flat"
        self.equalizerGains = SettingsStore.normalizedGains(
            defaults.object(forKey: Keys.equalizerGains) as? [Double] ?? EqualizerPreset.flat.gains
        )
        self.sortOrder = LibrarySort(rawValue: defaults.string(forKey: Keys.sort) ?? "") ?? .title
        let storedSpeed = defaults.object(forKey: Keys.playbackSpeed) as? Double ?? 1.0
        self.playbackSpeed = min(max(storedSpeed, SettingsStore.minSpeed), SettingsStore.maxSpeed)
        self.themeStyle = BemoPaletteStyle.named(defaults.string(forKey: Keys.themeStyle) ?? BemoPaletteStyle.fallback.id).id
    }

    nonisolated static let minSpeed: Double = 0.5
    nonisolated static let maxSpeed: Double = 2.0

    /// Keeps stored gains aligned with the ten bands, so an older five band
    /// setting still loads instead of crashing on an index.
    nonisolated static func normalizedGains(_ gains: [Double]) -> [Double] {
        let count = equalizerFrequencies.count
        if gains.count == count { return gains }
        if gains.count > count { return Array(gains.prefix(count)) }
        return gains + Array(repeating: 0, count: count - gains.count)
    }

    func setSpeed(_ value: Double) {
        playbackSpeed = min(max(value, SettingsStore.minSpeed), SettingsStore.maxSpeed)
    }

    var isRightToLeft: Bool { language == "ar" }

    func setLanguage(_ code: String) {
        guard L10n.supportedLanguages.contains(code) else { return }
        language = code
    }

    func applyPreset(_ preset: EqualizerPreset) {
        equalizerPreset = preset.rawValue
        equalizerGains = preset.gains
    }
}

enum EqualizerPreset: String, CaseIterable, Identifiable {
    case flat, rock, pop, jazz, classical, bass, vocal

    var id: String { rawValue }
    var titleKey: String { "eq.preset.\(rawValue)" }

    /// Gains in dB for 31 Hz, 62 Hz, 125 Hz, 250 Hz, 500 Hz, 1 kHz, 2 kHz, 4 kHz, 8 kHz and 16 kHz.
    var gains: [Double] {
        switch self {
        case .flat: return [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
        case .rock: return [5, 4, 3, 1.5, -1, -0.5, 1.5, 3, 4, 4.5]
        case .pop: return [-1, 0, 1.5, 3, 4, 3, 1.5, 0, -1, -1.5]
        case .jazz: return [3.5, 3, 2, 1, 1.5, 2, 2.5, 3, 3, 3]
        case .classical: return [4, 3.5, 3, 2, 0, 0, 1, 2, 3, 3.5]
        case .bass: return [9, 8, 7, 5, 2, 0, -1, -2, -2, -1]
        case .vocal: return [-3, -2, 0, 2, 4, 5, 4, 2, 0, -1]
        }
    }
}
