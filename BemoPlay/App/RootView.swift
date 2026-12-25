import SwiftUI
import UniformTypeIdentifiers

struct RootView: View {
    @EnvironmentObject private var app: AppModel

    var body: some View {
        ZStack(alignment: .bottom) {
            BemoBackground {
                VStack(spacing: 0) {
                    screen
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .padding(.bottom, 128)
            }

            VStack(spacing: 10) {
                if app.player.currentTrack != nil {
                    MiniPlayerBar()
                        .padding(.horizontal, 14)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
                BemoNavBar()
                    .padding(.horizontal, 14)
            }
            .padding(.bottom, 10)
        }
        .overlay(alignment: .top) { toastView }
        .sheet(isPresented: $app.showNowPlaying) {
            PlayerView()
                .environmentObject(app)
        }
        .sheet(isPresented: $app.showSettings) {
            SettingsView()
                .environmentObject(app)
        }
        // Lyrics opened from a song menu in the library. When the player is on screen the
        // player presents them itself, because a sheet cannot present from behind another.
        .sheet(isPresented: Binding(
            get: { app.showLyrics && !app.showNowPlaying },
            set: { app.showLyrics = $0 }
        )) {
            LyricsView()
                .environmentObject(app)
        }
        // The player presents the editor itself while it is open, because a sheet
        // cannot present from behind another sheet.
        .sheet(item: Binding(
            get: { app.showNowPlaying ? nil : app.editingTrack },
            set: { app.editingTrack = $0 }
        )) { track in
            EditSongSheet(track: track)
                .environmentObject(app)
        }
        .sheet(isPresented: $app.showStats) {
            StatsView()
                .environmentObject(app)
        }
        .fileImporter(
            isPresented: $app.showImporter,
            allowedContentTypes: [.audio, .folder],
            allowsMultipleSelection: true
        ) { result in
            switch result {
            case .success(let urls):
                app.importFiles(urls)
            case .failure:
                break
            }
        }
    }

    @ViewBuilder private var screen: some View {
        switch app.tab {
        case .home:
            HomeView()
        case .search:
            SearchView()
        case .library:
            LibraryView()
        }
    }

    @ViewBuilder private var toastView: some View {
        if let toast = app.toast {
            Text(toast)
                .font(BemoFont.label(13))
                .foregroundStyle(BemoPalette.textPrimary)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(
                    Capsule().fill(BemoPalette.cardElevated)
                        .overlay(Capsule().strokeBorder(BemoPalette.cardBorder, lineWidth: 1))
                )
                .padding(.top, 8)
                .transition(.move(edge: .top).combined(with: .opacity))
                .animation(.easeOut(duration: 0.2), value: toast)
        }
    }
}

struct BemoNavBar: View {
    @EnvironmentObject private var app: AppModel

    var body: some View {
        HStack(spacing: 0) {
            ForEach(AppTab.allCases) { tab in
                Button {
                    withAnimation(.easeInOut(duration: 0.18)) { app.tab = tab }
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: tab.systemImage)
                            .font(.system(size: 17, weight: .semibold))
                        Text(app.t(tab.titleKey))
                            .font(BemoFont.caption(10))
                    }
                    .foregroundStyle(app.tab == tab ? BemoPalette.textPrimary : BemoPalette.textTertiary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .fill(app.tab == tab ? AnyShapeStyle(BemoGradient.accentButton.opacity(0.35)) : AnyShapeStyle(Color.clear))
                    )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("nav.\(tab.rawValue)")
            }
        }
        .padding(6)
        .background(
            RoundedRectangle(cornerRadius: BemoRadius.navBar, style: .continuous)
                .fill(BemoPalette.cardGlass)
                .overlay(
                    RoundedRectangle(cornerRadius: BemoRadius.navBar, style: .continuous)
                        .strokeBorder(BemoGradient.glassBorder, lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.45), radius: 18, y: 8)
        )
    }
}
