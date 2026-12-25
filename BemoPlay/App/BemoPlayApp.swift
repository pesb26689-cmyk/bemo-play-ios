import SwiftUI

@main
struct BemoPlayApp: App {
    @StateObject private var app = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(app)
                .environment(\.layoutDirection, app.isRightToLeft ? .rightToLeft : .leftToRight)
                .preferredColorScheme(.dark)
                .tint(BemoPalette.accentSoft)
                .task { await app.bootstrap() }
                .onOpenURL { url in
                    guard url.isFileURL else { return }
                    Task { _ = await app.library.addTrackFromInbox(url) }
                }
        }
    }
}
