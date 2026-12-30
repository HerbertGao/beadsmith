import SwiftUI

struct ProfileView: View {
    @EnvironmentObject private var prefs: AppPreferences

    var body: some View {
        List {
            Section(l10n(.sectionPreferences, prefs: prefs)) {
                Picker(l10n(.theme, prefs: prefs), selection: $prefs.themeMode) {
                    Text(l10n(.themeSystem, prefs: prefs)).tag(AppThemeMode.system)
                    Text(l10n(.themeLight, prefs: prefs)).tag(AppThemeMode.light)
                    Text(l10n(.themeDark, prefs: prefs)).tag(AppThemeMode.dark)
                }
                Picker(l10n(.language, prefs: prefs), selection: $prefs.languageMode) {
                    Text(l10n(.langSystem, prefs: prefs)).tag(AppLanguageMode.system)
                    Text(l10n(.langZh, prefs: prefs)).tag(AppLanguageMode.zhHans)
                    Text(l10n(.langEn, prefs: prefs)).tag(AppLanguageMode.english)
                }
            }

            Section(l10n(.sectionAbout, prefs: prefs)) {
                NavigationLink {
                    AboutDetailView()
                } label: {
                    Label(l10n(.about, prefs: prefs), systemImage: "info.circle")
                }
                NavigationLink {
                    PrivacyPolicyView()
                } label: {
                    Label(l10n(.privacyPolicy, prefs: prefs), systemImage: "hand.raised")
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .beadScreenBackground()
        .navigationTitle(l10n(.tabProfile, prefs: prefs))
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct AboutDetailView: View {
    @EnvironmentObject private var prefs: AppPreferences

    private var versionString: String {
        let bundle = Bundle.main
        let marketing = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0.0"
        let build = bundle.object(forInfoDictionaryKey: kCFBundleVersionKey as String) as? String ?? "1"
        return "\(marketing) (\(build))"
    }

    var body: some View {
        List {
            LabeledContent(l10n(.version, prefs: prefs), value: versionString)
                .monospacedDigit()
            LabeledContent(l10n(.developer, prefs: prefs), value: "HerbertGao")
            VStack(alignment: .leading, spacing: 8) {
                Text(l10n(.paletteAttribution, prefs: prefs))
                    .font(.footnote)
                    .foregroundStyle(BeadColors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, 4)
        }
        .navigationTitle(l10n(.about, prefs: prefs))
        .navigationBarTitleDisplayMode(.inline)
        .scrollContentBackground(.hidden)
        .beadScreenBackground()
    }
}

struct PrivacyPolicyView: View {
    @EnvironmentObject private var prefs: AppPreferences

    var body: some View {
        ScrollView {
            privacyMarkdown
                .font(.body)
                .foregroundStyle(BeadColors.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(20)
        }
        .beadScreenBackground()
        .navigationTitle(l10n(.privacyPolicy, prefs: prefs))
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private var privacyMarkdown: some View {
        let raw = PrivacyContent.body(languageMode: prefs.languageMode)
        if let attributed = try? AttributedString(
            markdown: raw,
            options: AttributedString.MarkdownParsingOptions(interpretedSyntax: .full)
        ) {
            Text(attributed)
        } else {
            Text(raw)
        }
    }
}