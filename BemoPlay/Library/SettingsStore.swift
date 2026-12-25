import Foundation

/// User settings, persisted in UserDefaults. Everything here is local.
@MainActor
final class SettingsStore: ObservableObject {
    static let equalizerFrequencies: [Float] = [60, 230, 910, 3600, 14000]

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

    private let defaults: UserDefaults

    private enum Keys {
        static let language = "bemo.language"
        static let crossfade = "bemo.crossfade"
        static let gapless = "bemo.gapless"
        static let equalizerEnabled = "bemo.eq.enabled"
        static let equalizerPreset = "bemo.eq.preset"
        static let equalizerGains = "bemo.eq.gains"
        static let sort = "bemo.library.sort"
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let storedLanguage = defaults.string(forKey: Keys.language)
        self.language = storedLanguage ?? "ar"
        self.crossfadeSeconds = defaults.object(forKey: Keys.crossfade) as? Double ?? 0
        self.gaplessEnabled = defaults.object(forKey: Keys.gapless) as? Bool ?? true
        self.equalizerEnabled = defaults.object(forKey: Keys.equalizerEnabled) as? Bool ?? false
        self.equalizerPreset = defaults.string(forKey: Keys.equalizerPreset) ?? "flat"
        self.equalizerGains = defaults.object(forKey: Keys.equalizerGains) as? [Double]
            ?? EqualizerPreset.flat.gains
        self.sortOrder = LibrarySort(rawValue: defaults.string(forKey: Keys.sort) ?? "") ?? .title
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

    /// Gains in dB for 60 Hz, 230 Hz, 910 Hz, 3.6 kHz and 14 kHz.
    var gains: [Double] {
        switch self {
        case .flat: return [0, 0, 0, 0, 0]
        case .rock: return [5, 2.5, -1, 2, 5]
        case .pop: return [-1, 2, 4, 2, -1]
        case .jazz: return [3, 1.5, 1, 2, 3]
        case .classical: return [4, 2, 0, 2, 4]
        case .bass: return [8, 5, 0, -1, 0]
        case .vocal: return [-2, 0, 4, 5, 2]
        }
    }
}
