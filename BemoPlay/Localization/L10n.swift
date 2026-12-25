import Foundation

/// Tiny localisation layer with an in-app language override.
///
/// SwiftUI's `LocalizedStringKey` follows the system language, but Bemo Play needs a
/// language switch inside Settings that also flips the layout direction immediately,
/// so the app resolves strings through the selected `.lproj` bundle instead.
enum L10n {
    static let supportedLanguages = ["ar", "en"]

    private static var cache: [String: Bundle] = [:]
    private static let lock = NSLock()

    static func bundle(for language: String) -> Bundle {
        lock.lock()
        defer { lock.unlock() }
        if let cached = cache[language] { return cached }
        guard
            let path = Bundle.main.path(forResource: language, ofType: "lproj"),
            let bundle = Bundle(path: path)
        else {
            cache[language] = .main
            return .main
        }
        cache[language] = bundle
        return bundle
    }

    static func t(_ key: String, language: String) -> String {
        let value = bundle(for: language).localizedString(forKey: key, value: nil, table: nil)
        return value
    }

    static func format(_ key: String, language: String, _ arguments: CVarArg...) -> String {
        String(format: t(key, language: language), locale: Locale(identifier: language), arguments: arguments)
    }

    static var isRightToLeft: (String) -> Bool {
        { language in language == "ar" }
    }
}
