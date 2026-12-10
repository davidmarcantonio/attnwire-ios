import CloudKit
import SwiftData
import HuggingNewsKit
import SwiftUI
import UIKit
import TipKit

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                AccountSection()
                FeedSection()
                ReadingSection()
                StoryPageSection()
                AppearanceSection()
                GesturesSection()
                SyncSection()
                AboutSection()
            }
            .navigationTitle("Settings")
            .toolbar { Button("Done", role: .confirm) { dismiss() } }
        }
    }
}

// MARK: - Account

struct AccountSection: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(\.openURL) private var openURL
    @State private var draft = ""
    @State private var reveal = false
    @State private var isChecking = false
    @FocusState private var fieldFocused: Bool

    var body: some View {
        Section {
            LabeledContent("Status") {
                switch env.keyStatus {
                case .anonymous: Text("No key, last 3 days only")
                // Plain Text with an inline symbol: a Label as LabeledContent's value made the row ~360 pt tall.
                case .valid: Text("\(Image(systemName: "checkmark.seal.fill")) Key active — 21 days").foregroundStyle(.green)
                case .invalid: Text("\(Image(systemName: "exclamationmark.triangle.fill")) Key invalid").foregroundStyle(.red)
                }
            }
            .accessibilityElement(children: .combine)

            if let error = env.keyError {
                Text("\(Image(systemName: "exclamationmark.triangle.fill")) \(error)")
                    .font(.footnote).foregroundStyle(.red)
            }

            if let key = env.keyStore.read() {
                LabeledContent("API Key") {
                    Text(reveal ? key : "••••••" + String(key.suffix(4)))
                        .font(.body.monospaced())
                        .textSelection(.enabled)
                        .lineLimit(1).truncationMode(.middle)
                }
                Toggle("Show Key", isOn: $reveal)
                if env.keyStatus == .invalid {
                    SecureField("Paste a new key", text: $draft)
                        .focused($fieldFocused)
                        .textContentType(.password).autocorrectionDisabled().textInputAutocapitalization(.never)
                    saveButton
                }
                Button("Remove Key", role: .destructive) { env.removeKey(); if env.keyError == nil { draft = "" } }
            } else {
                SecureField("Paste your API key", text: $draft)
                    .focused($fieldFocused)
                    .textContentType(.password).autocorrectionDisabled().textInputAutocapitalization(.never)
                saveButton
                Button("Get My Key", systemImage: "key") { openURL(AppLinks.keyPage) }
            }
        } header: {
            Text("HuggingNews Account")
        } footer: {
            Text("Without a key you get the last 3 days. With one: 21 days, older pages and every tweet. Tap Get My Key, sign in if asked, tap Add new key, then paste it above. It's stored in your iCloud Keychain.")
        }
    }

    private var saveButton: some View {
        Button {
            isChecking = true
            fieldFocused = false
            Task { await env.setKey(draft); isChecking = false; if env.keyStatus == .valid { draft = "" } }
        } label: {
            HStack(spacing: 8) {
                Text("Save Key")
                if isChecking { ProgressView() }
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .disabled(draft.trimmingCharacters(in: .whitespaces).isEmpty || isChecking)
    }
}

// MARK: - Feed

struct FeedSection: View {
    @Environment(Preferences.self) private var prefs

    var body: some View {
        @Bindable var prefs = prefs
        Section("Feed") {
            Picker("Open To", selection: $prefs.values.defaultTab) {
                ForEach(AppSection.allCases.filter { $0 != .search }, id: \.self) { Text($0.title).tag($0) }
            }
            NavigationLink {
                TagPicker(title: "Favorite Topics", selection: $prefs.values.favoriteTags,
                          footer: "Favorites appear in the iPad sidebar, as shortcuts above the iPhone feed and first in the topic filter. They sync to your other devices when iCloud Sync is on.")
            } label: {
                LabeledContent("Favorite Topics", value: summary(prefs.values.favoriteTags))
            }
            NavigationLink {
                TagPicker(title: "Muted Topics", selection: $prefs.values.mutedTags,
                          footer: "Stories in muted topics are hidden from the feed.")
            } label: {
                LabeledContent("Muted Topics", value: summary(prefs.values.mutedTags))
            }
            Picker("Row Size", selection: $prefs.values.density) {
                ForEach(PreferencesValues.Density.allCases, id: \.self) { Text($0.label).tag($0) }
            }
            Toggle("Show Tickers", isOn: $prefs.values.showTickers)
            Picker("Mark as Read", selection: $prefs.values.markRead) {
                ForEach(PreferencesValues.MarkRead.allCases, id: \.self) { Text($0.label).tag($0) }
            }
        }
    }

    private func summary(_ tags: [String]) -> String { tags.isEmpty ? "None" : "\(tags.count)" }
}

// MARK: - Reading

struct ReadingSection: View {
    @Environment(Preferences.self) private var prefs

    var body: some View {
        @Bindable var prefs = prefs
        Section("Reading") {
            Picker("Font", selection: $prefs.values.font) {
                ForEach(PreferencesValues.ReadingFont.allCases, id: \.self) { Text($0.label).fontDesign($0.design).tag($0) }
            }
            Picker("Line Spacing", selection: $prefs.values.lineSpacing) {
                ForEach(PreferencesValues.LineSpacing.allCases, id: \.self) { Text($0.label).tag($0) }
            }
            Picker("Text Width", selection: $prefs.values.textWidth) {
                ForEach(PreferencesValues.TextWidth.allCases, id: \.self) { Text($0.label).tag($0) }
            }
        }
        Section {
            Toggle("Open Articles in Reader", isOn: $prefs.values.openInReader)
        } footer: {
            Text("Applies to the next article you open.")
        }
        Section {
            Picker("Open Links", selection: $prefs.values.openLinksIn) {
                ForEach(PreferencesValues.OpenLinksIn.allCases, id: \.self) { Text($0.label).tag($0) }
            }
            Toggle("Open X Links in the X App", isOn: $prefs.values.openXInApp)
        } footer: {
            Text("In-app uses your Safari content blockers but not Safari extensions or Safari's sign-ins. Choose Safari for those.")
        }
    }
}

// MARK: - Story page

struct StoryPageSection: View {
    @Environment(Preferences.self) private var prefs

    var body: some View {
        Section {
            NavigationLink {
                StorySectionOrderView()
            } label: {
                LabeledContent("Section Order", value: prefs.values.storySections.map(\.title).joined(separator: ", "))
            }
            // A new default replaces the per-story choices, so the setting does what it says on every story.
            Picker("Timeline", selection: Binding(get: { prefs.values.timelineDisplay },
                                                  set: { prefs.values.timelineDisplay = $0; prefs.values.timelineFolds = [] })) {
                ForEach(PreferencesValues.TimelineDisplay.allCases, id: \.self) { Text($0.label).tag($0) }
            }
            Picker("Tweets", selection: Binding(get: { prefs.values.tweetsDisplay },
                                                set: { prefs.values.tweetsDisplay = $0; prefs.values.tweetChoices = [] })) {
                ForEach(PreferencesValues.TweetsDisplay.allCases, id: \.self) { Text($0.label).tag($0) }
            }
        } header: {
            Text("Story Page")
        } footer: {
            Text("Sets how timelines and tweets start. Collapse When Long folds timelines with more than \(PreferencesValues.TimelineDisplay.automaticLimit) versions. Key Tweets shows the tweets HuggingNews picks for each story, with Show All below them. Tapping a section's heading opens or folds it for that story only.")
        }
        // Changing any story page setting is what the Set Up the Story Page tip asks for.
        .onChange(of: prefs.values.storySections) { AppTips.StoryPageSettings().invalidate(reason: .actionPerformed) }
        .onChange(of: prefs.values.timelineDisplay) { AppTips.StoryPageSettings().invalidate(reason: .actionPerformed) }
        .onChange(of: prefs.values.tweetsDisplay) { AppTips.StoryPageSettings().invalidate(reason: .actionPerformed) }
    }
}

/// Drag to reorder the sections under a story's summary. VoiceOver users get Move Up and Move Down actions.
struct StorySectionOrderView: View {
    @Environment(Preferences.self) private var prefs
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var sections: [PreferencesValues.StorySection] { prefs.values.storySections }

    var body: some View {
        List {
            Section {
                ForEach(sections, id: \.self) { section in
                    Label(section.title, systemImage: section.systemImage)
                        .frame(minHeight: 44)
                        .accessibilityValue("Position \((sections.firstIndex(of: section) ?? 0) + 1) of \(sections.count)")
                        .accessibilityActions {
                            if section != sections.first { Button("Move Up") { move(section, by: -1) } }
                            if section != sections.last { Button("Move Down") { move(section, by: 1) } }
                        }
                }
                .onMove { from, to in prefs.values.storySections.move(fromOffsets: from, toOffset: to) }
            } footer: {
                Text("The headline and summary stay at the top. Sections below them appear in this order.")
            }
            Section {
                Button("Reset to Default") { update { prefs.values.storySectionOrder = [] } }
                    .disabled(sections == PreferencesValues.StorySection.allCases)
            }
        }
        .environment(\.editMode, .constant(.active))
        .navigationTitle("Section Order")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func move(_ section: PreferencesValues.StorySection, by delta: Int) {
        guard let i = sections.firstIndex(of: section), sections.indices.contains(i + delta) else { return }
        update { prefs.values.storySections.swapAt(i, i + delta) }
    }

    private func update(_ change: () -> Void) {
        if reduceMotion { change() } else { withAnimation { change() } }
    }
}

// MARK: - Appearance

struct AppearanceSection: View {
    @Environment(Preferences.self) private var prefs
    @State private var iconError: String?

    var body: some View {
        @Bindable var prefs = prefs
        Section {
            Picker("Theme", selection: $prefs.values.theme) {
                ForEach(PreferencesValues.Theme.allCases, id: \.self) { Text($0.label).tag($0) }
            }
            Picker("Accent", selection: $prefs.values.accent) {
                ForEach(PreferencesValues.Accent.allCases, id: \.self) { accent in
                    Label { Text(accent.label) } icon: { accent.swatch }
                        .tag(accent)
                }
            }
            Picker("App Icon", selection: Binding(get: { prefs.values.appIcon }, set: setIcon)) {
                ForEach(PreferencesValues.AppIcon.allCases, id: \.self) { icon in
                    Label { Text(icon.label) } icon: { IconSwatch(icon: icon) }.tag(icon)
                }
            }
            .pickerStyle(.navigationLink)
        } header: {
            Text("Appearance")
        } footer: {
            if let iconError { Text(iconError) }
        }
    }

    private func setIcon(_ icon: PreferencesValues.AppIcon) {
        prefs.values.appIcon = icon
        guard UIApplication.shared.supportsAlternateIcons else { return }
        Task {
            do { try await UIApplication.shared.setAlternateIconName(icon.alternateName); iconError = nil }
            catch { iconError = "Couldn't change the icon: \(error.localizedDescription)" }
        }
    }
}

/// Small preview of an app icon, rendered from the real icon in its default and dark looks.
struct IconSwatch: View {
    let icon: PreferencesValues.AppIcon
    var body: some View {
        Image(icon.previewName)
            .resizable()
            .frame(width: 30, height: 30)
            .accessibilityHidden(true)
    }
}

// MARK: - Gestures

struct GesturesSection: View {
    @Environment(Preferences.self) private var prefs
    var body: some View {
        @Bindable var prefs = prefs
        Section("Gestures") {
            Picker("Swipe Right", selection: $prefs.values.leadingSwipe) {
                ForEach(PreferencesValues.SwipeAction.allCases, id: \.self) { Text($0.label).tag($0) }
            }
            Picker("Swipe Left", selection: $prefs.values.trailingSwipe) {
                ForEach(PreferencesValues.SwipeAction.allCases, id: \.self) { Text($0.label).tag($0) }
            }
            Toggle("Haptics", isOn: $prefs.values.haptics)
        }
    }
}

// MARK: - Sync & storage

struct SyncSection: View {
    @Environment(AppEnvironment.self) private var env
    @State private var accountStatus = "Checking…"
    @State private var cleared = false

    var body: some View {
        Section {
            Toggle("iCloud Sync", isOn: Binding(get: { env.iCloudSync }, set: { env.setICloudSync($0) }))
            LabeledContent("iCloud", value: accountStatus)
        } header: {
            Text("Sync")
        } footer: {
            Text("Syncs saved stories, read marks, favorite topics and settings. Set per device; when off, everything stays on this device. Takes effect next launch.")
        }
        .task { accountStatus = await Self.iCloudStatus(enabled: env.iCloudSync, preview: env.isPreview) }

        Section {
            Button(cleared ? "Cache Cleared" : "Clear Cache") {
                Task { await env.clearCache(); cleared = true }
            }
            .disabled(cleared)
        } footer: {
            Text("Saved stories are kept.")
        }
    }

    static func iCloudStatus(enabled: Bool, preview: Bool) async -> String {
        guard enabled else { return "Off" }
        guard !preview else { return "On" }
        let status = try? await CKContainer(identifier: ModelContainer.cloudKitContainerID).accountStatus()
        switch status {
        case .available: return "On"
        case .noAccount: return "Not signed in to iCloud"
        case .restricted: return "Restricted"
        case .temporarilyUnavailable: return "Temporarily unavailable"
        default: return "Unknown"
        }
    }
}

// MARK: - About

struct AboutSection: View {
    var body: some View {
        Section {
            LabeledContent("Version", value: Bundle.main.versionString)
            Link(destination: AppLinks.support) { Label("Help and Feedback", systemImage: "questionmark.circle") }
            Link(destination: AppLinks.appPrivacy) { Label("Privacy Policy", systemImage: "hand.raised") }
            Link(destination: AppLinks.site) { Label("Stories from HuggingNews", systemImage: "newspaper") }
            Link(destination: AppLinks.privacy) { Label("HuggingNews Privacy Policy", systemImage: "hand.raised") }
        } header: {
            Text("About")
        } footer: {
            Text("No tracking. Your data stays in your iCloud.\nAttnwire is an independent reader and isn't affiliated with HuggingNews.")
        }
    }
}

extension Bundle {
    var versionString: String {
        let v = infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        let b = infoDictionary?["CFBundleVersion"] as? String ?? "?"
        return "\(v) (\(b))"
    }
}

#Preview {
    let env = AppEnvironment.preview()
    SettingsView().environment(env).environment(env.prefs).modelContainer(env.container)
}
