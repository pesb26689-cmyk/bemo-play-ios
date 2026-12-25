import SwiftUI
import UIKit

/// Launch-time hooks the UI tests use to seed real audio files and to save
/// screenshots of each screen outside the simulator's app container.
enum UITestSupport {
    static var isSeeding: Bool {
        ProcessInfo.processInfo.environment["BEMO_UITEST_SEED"] == "1"
    }

    static var capturesScreenshots: Bool {
        ProcessInfo.processInfo.environment["BEMO_UITEST_SCREENSHOTS"] == "1"
    }

    static var screenshotsDirectory: URL {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return documents.appendingPathComponent("Screenshots", isDirectory: true)
    }

    static func capture(_ name: String) {
        guard capturesScreenshots else { return }
        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let window = scene.windows.first(where: { $0.isKeyWindow }) ?? scene.windows.first else { return }
        let renderer = UIGraphicsImageRenderer(bounds: window.bounds)
        let image = renderer.image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }
        guard let data = image.pngData() else { return }
        let language = ProcessInfo.processInfo.environment["BEMO_UITEST_LANGUAGE"] ?? "xx"
        try? FileManager.default.createDirectory(at: screenshotsDirectory, withIntermediateDirectories: true)
        try? data.write(to: screenshotsDirectory.appendingPathComponent("\(language)-\(name).png"))
    }
}

extension View {
    /// Saves a screenshot of this screen after it settles, when the UI test run
    /// asked for screenshots.
    func captureForUITest(_ name: String) -> some View {
        onAppear {
            guard UITestSupport.capturesScreenshots else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                UITestSupport.capture(name)
            }
        }
    }
}
