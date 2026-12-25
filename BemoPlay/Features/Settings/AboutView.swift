import SwiftUI

struct AboutView: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        BemoBackground {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack {
                        Spacer()
                        VStack(spacing: 10) {
                            Image("BemoLogo")
                                .resizable()
                                .scaledToFill()
                                .frame(width: 92, height: 92)
                                .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                                        .strokeBorder(BemoPalette.cardBorder, lineWidth: 1)
                                )
                            Text(app.t("app.name"))
                                .font(BemoFont.title(24))
                                .foregroundStyle(BemoPalette.textPrimary)
                            Text(app.t("about.tagline"))
                                .font(BemoFont.caption(12))
                                .foregroundStyle(BemoPalette.textSecondary)
                        }
                        Spacer()
                    }
                    .padding(.top, 12)

                    BemoGlowCard(padding: 16) {
                        Text(app.t("about.body"))
                            .font(BemoFont.body(13))
                            .foregroundStyle(BemoPalette.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    infoCard(title: app.t("about.developed_by"), value: app.t("about.developer_name"))
                    infoCard(title: app.t("settings.version"), value: app.appVersion)
                    infoCard(title: app.t("about.licence"), value: app.t("about.licence.value"))
                    infoCard(title: app.t("about.formats"), value: app.t("about.formats.value"))

                    BemoGlowCard(padding: 16) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(app.t("about.privacy"))
                                .font(BemoFont.heading(14))
                                .foregroundStyle(BemoPalette.textPrimary)
                            Text(app.t("about.privacy.body"))
                                .font(BemoFont.body(12))
                                .foregroundStyle(BemoPalette.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    Text(app.t("misc.developer_line"))
                        .font(BemoFont.caption(11))
                        .foregroundStyle(BemoPalette.textTertiary)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 6)

                    Button {
                        dismiss()
                    } label: {
                        Text(app.t("common.close"))
                            .font(BemoFont.label(13))
                            .foregroundStyle(BemoPalette.textPrimary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(Capsule().fill(BemoPalette.cardElevated))
                    }
                    .buttonStyle(.plain)
                }
                .padding(18)
            }
            .scrollIndicators(.hidden)
        }
        .captureForUITest("08-about")
    }

    private func infoCard(title: String, value: String) -> some View {
        HStack {
            Text(title)
                .font(BemoFont.body(13))
                .foregroundStyle(BemoPalette.textSecondary)
            Spacer()
            Text(value)
                .font(BemoFont.label(13))
                .foregroundStyle(BemoPalette.textPrimary)
                .multilineTextAlignment(.trailing)
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(BemoPalette.card)
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(BemoPalette.cardBorder, lineWidth: 1))
        )
    }
}

struct SleepTimerView: View {
    @EnvironmentObject private var app: AppModel
    @State private var customMinutes: Double = 20

    private let presets = [5, 10, 15, 30, 45, 60]

    var body: some View {
        BemoBackground {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(app.t("sleep.title"))
                        .font(BemoFont.title(20))
                        .foregroundStyle(BemoPalette.textPrimary)

                    if app.player.isSleepTimerActive {
                        BemoGlowCard(padding: 14) {
                            HStack {
                                Image(systemName: "moon.zzz.fill")
                                    .foregroundStyle(BemoPalette.accentSoft)
                                Text(activeLabel)
                                    .font(BemoFont.label(13))
                                    .foregroundStyle(BemoPalette.textPrimary)
                                Spacer()
                                Button(app.t("common.cancel")) {
                                    app.player.cancelSleepTimer()
                                    app.showToast(app.t("sleep.cancelled"))
                                }
                                .font(BemoFont.label(12))
                                .foregroundStyle(BemoPalette.danger)
                            }
                        }
                    }

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                        ForEach(presets, id: \.self) { minutes in
                            Button {
                                app.player.startSleepTimer(minutes: minutes)
                                app.showToast(app.tf("sleep.minutes_format", minutes))
                            } label: {
                                Text(app.tf("sleep.minutes_format", minutes))
                                    .font(BemoFont.label(13))
                                    .foregroundStyle(BemoPalette.textPrimary)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 14)
                                    .background(
                                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                                            .fill(BemoPalette.card)
                                            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(BemoPalette.cardBorder, lineWidth: 1))
                                    )
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("sleep.minutes.\(minutes)")
                        }
                    }

                    Button {
                        app.player.startSleepTimerEndOfTrack()
                        app.showToast(app.t("sleep.end_of_track"))
                    } label: {
                        Text(app.t("sleep.end_of_track"))
                            .font(BemoFont.label(13))
                            .foregroundStyle(BemoPalette.textPrimary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .fill(BemoPalette.card)
                                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(BemoPalette.cardBorder, lineWidth: 1))
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("sleep.endOfTrack")

                    VStack(alignment: .leading, spacing: 8) {
                        Text(app.t("sleep.custom"))
                            .font(BemoFont.caption(12))
                            .foregroundStyle(BemoPalette.textSecondary)
                        Slider(value: $customMinutes, in: 1...180, step: 1)
                            .tint(BemoPalette.neonViolet)
                        HStack {
                            Text(app.tf("sleep.minutes_format", Int(customMinutes)))
                                .font(BemoFont.mono(12))
                                .foregroundStyle(BemoPalette.textPrimary)
                            Spacer()
                            GradientPillButton(title: app.t("sleep.set"), compact: true) {
                                app.player.startSleepTimer(minutes: Int(customMinutes))
                                app.showToast(app.tf("sleep.minutes_format", Int(customMinutes)))
                            }
                        }
                    }
                    .padding(14)
                    .background(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(BemoPalette.card)
                            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(BemoPalette.cardBorder, lineWidth: 1))
                    )
                }
                .padding(18)
            }
            .scrollIndicators(.hidden)
        }
        .captureForUITest("09-sleep")
    }

    private var activeLabel: String {
        if let end = app.player.sleepTimerEndDate {
            return app.tf("sleep.active", Formatters.time(max(0, end.timeIntervalSinceNow)))
        }
        return app.t("sleep.end_of_track")
    }
}
