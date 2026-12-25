import SwiftUI
import UniformTypeIdentifiers

struct BackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data

    init(data: Data) { self.data = data }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

struct SettingsView: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var exportDocument: BackupDocument?
    @State private var showExporter = false
    @State private var showImporter = false
    @State private var showAbout = false

    var body: some View {
        BemoBackground {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    appearanceSection
                    playbackSection
                    librarySection
                    backupSection
                    aboutRow
                }
                .padding(18)
            }
            .scrollIndicators(.hidden)
        }
        .captureForUITest("05-settings")
        .fileExporter(
            isPresented: $showExporter,
            document: exportDocument,
            contentType: .json,
            defaultFilename: "bemo-play-backup"
        ) { _ in }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.json]) { result in
            switch result {
            case .success(let url):
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                do {
                    let data = try Data(contentsOf: url)
                    try app.restore(from: data)
                    app.showToast(app.t("common.done"))
                } catch {
                    app.showToast(app.t("error.restore_failed"))
                }
            case .failure:
                app.showToast(app.t("error.restore_failed"))
            }
        }
        .sheet(isPresented: $showAbout) {
            AboutView()
                .environmentObject(app)
        }
        .sheet(isPresented: $app.showEqualizer) {
            EqualizerView()
                .environmentObject(app)
        }
        .sheet(isPresented: $app.showBookmarks) {
            BookmarksView()
                .environmentObject(app)
        }
        .sheet(isPresented: $app.showDuplicates) {
            DuplicatesView()
                .environmentObject(app)
        }
    }

    private var header: some View {
        HStack {
            Text(app.t("settings.title"))
                .font(BemoFont.title(24))
                .foregroundStyle(BemoPalette.textPrimary)
            Spacer()
            CircleIconButton(systemImage: "xmark", accessibility: app.t("common.close")) {
                dismiss()
            }
            .accessibilityIdentifier("settings.close")
        }
    }

    private var appearanceSection: some View {
        BemoGlowCard(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                Text(app.t("settings.appearance"))
                    .font(BemoFont.heading(15))
                    .foregroundStyle(BemoPalette.textPrimary)
                Text(app.t("settings.language"))
                    .font(BemoFont.caption(12))
                    .foregroundStyle(BemoPalette.textSecondary)
                HStack(spacing: 10) {
                    languageButton(code: "ar", title: app.t("settings.language.arabic"))
                    languageButton(code: "en", title: app.t("settings.language.english"))
                }

                Text(app.t("settings.theme"))
                    .font(BemoFont.caption(12))
                    .foregroundStyle(BemoPalette.textSecondary)
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(BemoPaletteStyle.all) { style in
                            BemoChip(
                                title: app.t(style.titleKey),
                                selected: app.settings.themeStyle == style.id
                            ) {
                                withAnimation(.easeInOut(duration: 0.2)) {
                                    app.setThemeStyle(style.id)
                                }
                            }
                            .accessibilityIdentifier("settings.theme.\(style.id)")
                        }
                    }
                    .padding(.vertical, 2)
                }
                .scrollIndicators(.hidden)
            }
        }
    }

    private func languageButton(code: String, title: String) -> some View {
        Button {
            app.setLanguage(code)
        } label: {
            Text(title)
                .font(BemoFont.label(13))
                .foregroundStyle(app.settings.language == code ? BemoPalette.selectedChipText : BemoPalette.textPrimary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(app.settings.language == code ? AnyShapeStyle(BemoPalette.selectedChipFill) : AnyShapeStyle(BemoPalette.cardElevated))
                )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("settings.language.\(code)")
    }

    private var playbackSection: some View {
        BemoGlowCard(padding: 16) {
            VStack(alignment: .leading, spacing: 14) {
                Text(app.t("settings.playback"))
                    .font(BemoFont.heading(15))
                    .foregroundStyle(BemoPalette.textPrimary)

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(app.t("settings.crossfade"))
                            .font(BemoFont.label(13))
                            .foregroundStyle(BemoPalette.textPrimary)
                        Spacer()
                        Text(app.settings.crossfadeSeconds <= 0
                             ? app.t("settings.crossfade.off")
                             : "\(Int(app.settings.crossfadeSeconds))s")
                            .font(BemoFont.mono(12))
                            .foregroundStyle(BemoPalette.accentSoft)
                    }
                    Slider(value: $app.settings.crossfadeSeconds, in: 0...12, step: 1)
                        .tint(BemoPalette.neonViolet)
                        .accessibilityIdentifier("settings.crossfade")
                }

                Toggle(isOn: $app.settings.gaplessEnabled) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(app.t("settings.gapless"))
                            .font(BemoFont.label(13))
                            .foregroundStyle(BemoPalette.textPrimary)
                        Text(app.t("settings.gapless.body"))
                            .font(BemoFont.caption(11))
                            .foregroundStyle(BemoPalette.textSecondary)
                    }
                }
                .tint(BemoPalette.neonViolet)
                .accessibilityIdentifier("settings.gapless")

                Toggle(isOn: $app.settings.equalizerEnabled) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(app.t("settings.equalizer.enabled"))
                            .font(BemoFont.label(13))
                            .foregroundStyle(BemoPalette.textPrimary)
                        Text(app.t("settings.equalizer.body"))
                            .font(BemoFont.caption(11))
                            .foregroundStyle(BemoPalette.textSecondary)
                    }
                }
                .tint(BemoPalette.neonViolet)
                .accessibilityIdentifier("settings.equalizer")

                if app.settings.equalizerEnabled {
                    Button {
                        app.showEqualizer = true
                    } label: {
                        HStack {
                            Image(systemName: "slider.vertical.3")
                            Text(app.t("eq.title"))
                            Spacer()
                            Image(systemName: "chevron.forward")
                                .font(.system(size: 11, weight: .bold))
                        }
                        .font(BemoFont.label(13))
                        .foregroundStyle(BemoPalette.accentSoft)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(BemoPalette.cardElevated))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var librarySection: some View {
        BemoGlowCard(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                Text(app.t("settings.library"))
                    .font(BemoFont.heading(15))
                    .foregroundStyle(BemoPalette.textPrimary)
                row(title: app.t("settings.track_count"), value: "\(app.library.tracks.count)")
                row(title: app.t("settings.storage"), value: Formatters.fileSize(app.library.totalSize))
                HStack(spacing: 10) {
                    GradientPillButton(title: app.t("library.import"), systemImage: "plus", compact: true) {
                        app.showImporter = true
                    }
                    Button {
                        app.rescan()
                    } label: {
                        Text(app.t("library.rescan"))
                            .font(BemoFont.label(12))
                            .foregroundStyle(BemoPalette.textSecondary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .background(Capsule().fill(BemoPalette.cardElevated))
                    }
                    .buttonStyle(.plain)
                }
                actionRow(
                    title: app.t("bookmarks.title"),
                    systemImage: "bookmark",
                    identifier: "settings.bookmarks"
                ) { app.showBookmarks = true }
                actionRow(
                    title: app.t("duplicates.title"),
                    systemImage: "square.on.square",
                    identifier: "settings.duplicates"
                ) { app.showDuplicates = true }
            }
        }
    }

    private var backupSection: some View {
        BemoGlowCard(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                Text(app.t("settings.backup"))
                    .font(BemoFont.heading(15))
                    .foregroundStyle(BemoPalette.textPrimary)
                Text(app.t("settings.backup.body"))
                    .font(BemoFont.caption(11))
                    .foregroundStyle(BemoPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 10) {
                    Button {
                        if let data = app.makeBackup() {
                            exportDocument = BackupDocument(data: data)
                            showExporter = true
                        } else {
                            app.showToast(app.t("error.export_failed"))
                        }
                    } label: {
                        Label(app.t("settings.backup.export"), systemImage: "square.and.arrow.up")
                            .font(BemoFont.label(12))
                            .foregroundStyle(BemoPalette.textPrimary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .background(Capsule().fill(BemoPalette.cardElevated))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("settings.backup.export")

                    Button {
                        showImporter = true
                    } label: {
                        Label(app.t("settings.backup.import"), systemImage: "square.and.arrow.down")
                            .font(BemoFont.label(12))
                            .foregroundStyle(BemoPalette.textPrimary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .background(Capsule().fill(BemoPalette.cardElevated))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("settings.backup.import")
                }
            }
        }
    }

    private var aboutRow: some View {
        Button {
            showAbout = true
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "info.circle")
                    .foregroundStyle(BemoPalette.accentSoft)
                Text(app.t("settings.about.row"))
                    .font(BemoFont.label(13))
                    .foregroundStyle(BemoPalette.textPrimary)
                Spacer()
                Text(app.appVersion)
                    .font(BemoFont.mono(11))
                    .foregroundStyle(BemoPalette.textTertiary)
                Image(systemName: "chevron.forward")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(BemoPalette.textTertiary)
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(BemoPalette.card)
                    .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(BemoPalette.cardBorder, lineWidth: 1))
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("settings.about")
    }

    private func actionRow(
        title: String,
        systemImage: String,
        identifier: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: systemImage)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(BemoPalette.accentSoft)
                    .frame(width: 30, height: 30)
                    .background(Circle().fill(BemoPalette.cardElevated))
                Text(title)
                    .font(BemoFont.label(13))
                    .foregroundStyle(BemoPalette.textPrimary)
                Spacer()
                Image(systemName: "chevron.forward")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(BemoPalette.textTertiary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(BemoPalette.cardElevated.opacity(0.8))
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }

    private func row(title: String, value: String) -> some View {
        HStack {
            Text(title)
                .font(BemoFont.body(13))
                .foregroundStyle(BemoPalette.textSecondary)
            Spacer()
            Text(value)
                .font(BemoFont.mono(12))
                .foregroundStyle(BemoPalette.textPrimary)
        }
    }
}
