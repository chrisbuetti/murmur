import SwiftUI

// Settings window, redesigned to match the Murmur spec: a custom segmented tab
// bar with a pill selection, grouped cards with hairline dividers, the dusty
// indigo accent, and rounded type. Five tabs: General, Engine, Cleanup,
// Vocabulary, Snippets. All functionality preserved.

struct SettingsView: View {
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var models: ModelManager

    @State private var tab: SettingsTab = .general

    var body: some View {
        HStack(spacing: 0) {
            SettingsSidebar(selection: $tab)
            Divider().overlay(Theme.Palette.hairline)
            // Content column: a page header, then the scrollable tab content.
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline) {
                    Text(tab.title)
                        .font(Theme.Font.display(24))
                        .foregroundStyle(Theme.Palette.ink)
                    Spacer()
                }
                .padding(.horizontal, Theme.Space.xxl)
                .padding(.top, Theme.Space.xxl)
                .padding(.bottom, Theme.Space.lg)

                ScrollView {
                    Group {
                        switch tab {
                        case .general: GeneralTab()
                        case .engine: EngineTab()
                        case .cleanup: CleanupTab()
                        case .vocabulary: VocabularyTab()
                        case .snippets: SnippetsTab()
                        }
                    }
                    .padding(.horizontal, Theme.Space.xxl)
                    .padding(.bottom, Theme.Space.xxl)
                    .frame(maxWidth: 720, alignment: .leading)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Theme.Palette.surface)
        }
        .frame(minWidth: 1040, idealWidth: 1160, maxWidth: .infinity, minHeight: 780, idealHeight: 880, maxHeight: .infinity)
        .background(Theme.Palette.windowTint)
    }
}

enum SettingsTab: String, CaseIterable, Identifiable {
    case general, engine, cleanup, vocabulary, snippets
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
    var icon: String {
        switch self {
        case .general: return "gearshape"
        case .engine: return "cpu"
        case .cleanup: return "wand.and.stars"
        case .vocabulary: return "character.book.closed"
        case .snippets: return "text.badge.plus"
        }
    }
}

// Left sidebar navigation, Wispr Flow style: the app wordmark up top (a small
// waveform bar glyph plus the name), a vertical stack of tab rows with a soft warm
// pill on the selected row, and a footer that shows the live listening status and
// the version line.
private struct SettingsSidebar: View {
    @Binding var selection: SettingsTab
    @EnvironmentObject var settings: AppSettings

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            // Wordmark: five little bars like an equalizer, then the name.
            HStack(spacing: 9) {
                HStack(alignment: .center, spacing: 2) {
                    ForEach([0.5, 0.85, 0.4, 1.0, 0.6], id: \.self) { h in
                        RoundedRectangle(cornerRadius: 1, style: .continuous)
                            .fill(Theme.Palette.indigo)
                            .frame(width: 2.5, height: 16 * h)
                    }
                }
                .frame(height: 18)
                Text("Murmur")
                    .font(.system(size: 16, weight: .semibold))
                    .tracking(-0.2)
                    .foregroundStyle(Theme.Palette.ink)
            }
            .padding(.horizontal, Theme.Space.md)
            .padding(.top, Theme.Space.xl)
            .padding(.bottom, Theme.Space.lg)

            ForEach(SettingsTab.allCases) { t in
                Button {
                    selection = t
                } label: {
                    HStack(spacing: 11) {
                        Image(systemName: t.icon)
                            .font(.system(size: 14, weight: .medium))
                            .frame(width: 20)
                        Text(t.title)
                            .font(.system(size: 13, weight: selection == t ? .semibold : .regular))
                        Spacer(minLength: 0)
                    }
                    .foregroundStyle(selection == t ? Theme.Palette.indigo : Theme.Palette.inkSoft)
                    .padding(.horizontal, Theme.Space.md)
                    .padding(.vertical, 9)
                    .background(
                        RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous)
                            .fill(selection == t ? Theme.Palette.selectedPill : .clear)
                    )
                }
                .buttonStyle(.plain)
            }

            Spacer()

            // Footer: live listening status + version line.
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(Theme.Palette.success)
                        .frame(width: 6, height: 6)
                    Text("Listening for \(settings.pushToTalkKey.label)")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.Palette.inkMuted)
                        .lineLimit(1)
                }
                Text("v0.4.2 · MIT · source")
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundStyle(Theme.Palette.inkFaint)
            }
            .padding(.horizontal, Theme.Space.md)
            .padding(.vertical, Theme.Space.lg)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .top) {
                Rectangle().fill(Theme.Palette.hairline).frame(height: 0.5)
            }
        }
        .padding(.horizontal, Theme.Space.sm)
        .frame(width: 240)
        .frame(maxHeight: .infinity)
        .background(Theme.Palette.sidebar)
    }
}


// MARK: Building blocks

struct SettingsSection<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            Text(title.uppercased())
                .font(Theme.Font.label(11))
                .tracking(0.6)
                .foregroundStyle(Theme.Palette.inkFaint)
            VStack(alignment: .leading, spacing: Theme.Space.md) {
                content
            }
            .padding(Theme.Space.lg)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous)
                    .fill(Theme.Palette.surfaceRaised)
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous)
                            .strokeBorder(Theme.Palette.hairline)
                    )
            )
        }
    }
}

private struct Hint: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text)
            .font(Theme.Font.body(12))
            .foregroundStyle(Theme.Palette.inkMuted)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// A toggle with an explicit text label on the left and the switch on the right.
// Rendering the label as its own Text (rather than inside Toggle's label closure)
// avoids a macOS quirk where custom styled toggle labels can render invisible
// outside of a Form.
private struct LabeledToggle: View {
    let label: String
    @Binding var isOn: Bool
    init(_ label: String, isOn: Binding<Bool>) {
        self.label = label
        self._isOn = isOn
    }
    var body: some View {
        HStack {
            Text(label)
                .font(Theme.Font.body(13))
                .foregroundStyle(Theme.Palette.ink)
            Spacer()
            Toggle("", isOn: $isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .tint(Theme.Palette.indigo)
        }
    }
}

// A dropdown for choosing the push to talk key. Built on Menu (not Picker) so it
// renders reliably outside of a Form. Uses the default menu style and an explicit
// width, because .borderlessButton style plus fixedSize rendered blank on some
// macOS versions.
private struct KeyDropdown: View {
    @Binding var selection: PushToTalkKey

    var body: some View {
        Menu {
            ForEach(PushToTalkKey.allCases) { key in
                Button {
                    selection = key
                } label: {
                    if key == selection {
                        Label(key.label, systemImage: "checkmark")
                    } else {
                        Text(key.label)
                    }
                }
            }
        } label: {
            HStack(spacing: 6) {
                Text(selection.label)
                    .font(Theme.Font.body(13))
                    .foregroundStyle(Theme.Palette.ink)
                    .lineLimit(1)
                Spacer(minLength: 4)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Theme.Palette.inkMuted)
            }
            .padding(.horizontal, Theme.Space.md)
            .padding(.vertical, 6)
            .frame(width: 190)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous)
                    .fill(Theme.Palette.card)
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous)
                            .strokeBorder(Theme.Palette.hairline)
                    )
            )
        }
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .frame(width: 190)
    }
}

// MARK: General

private struct GeneralTab: View {
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var pipeline: DictationPipeline
    @State private var testText = ""

    var body: some View {
        VStack(spacing: Theme.Space.xl) {
            SettingsSection(title: "Push to talk key") {
                HStack {
                    Text("Hold this key to dictate")
                        .font(Theme.Font.body(13))
                        .foregroundStyle(Theme.Palette.ink)
                    Spacer()
                    KeyDropdown(selection: $settings.pushToTalkKey)
                }
                Hint("Hold the key, speak, then release. Murmur transcribes what you said and types it into the app you are using. Modifier keys work best because they rarely clash with normal typing.")
            }
            SettingsSection(title: "Try it") {
                Hint("Click into the box below, hold your push to talk key, say something, then release. Your words should appear here.")
                ClickToRecordButton(pipeline: pipeline)
                Hint("No key needed. Click to start, click again to stop. Handy over screen sharing or remote desktop, where the push to talk key does not forward to this Mac.")
                TextEditor(text: $testText)
                    .font(Theme.Font.body(13))
                    .frame(height: 70)
                    .padding(6)
                    .background(
                        RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous)
                            .fill(Theme.Palette.card)
                            .overlay(
                                RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous)
                                    .strokeBorder(Theme.Palette.hairline)
                            )
                    )
                    // The click to record button drives the pipeline but the
                    // transcript is auto typed into whatever app has focus, which
                    // is usually not this box. Mirror the latest transcript here so
                    // the TRY IT preview actually shows the result.
                    .onChange(of: pipeline.lastTranscript) { newValue in
                        guard !newValue.isEmpty else { return }
                        if testText.isEmpty {
                            testText = newValue
                        } else {
                            testText += (testText.hasSuffix(" ") ? "" : " ") + newValue
                        }
                    }
                HStack {
                    if testText.isEmpty {
                        Text("Nothing yet. Try dictating.")
                            .font(Theme.Font.body(11))
                            .foregroundStyle(Theme.Palette.inkFaint)
                    } else {
                        Text("\(testText.count) characters")
                            .font(Theme.Font.body(11))
                            .foregroundStyle(Theme.Palette.inkFaint)
                    }
                    Spacer()
                    Button("Clear") { testText = "" }
                        .buttonStyle(SecondaryButtonStyle())
                }
            }
            SettingsSection(title: "Feedback") {
                LabeledToggle(
                    "Always show the on screen indicator",
                    isOn: $settings.alwaysShowIndicator
                )
                Hint("Keeps a small pill near the bottom of the screen so you always know Murmur is ready. It comes alive with a waveform while you dictate. Turn off to only show it while recording.")
                LabeledToggle(
                    "Play start and stop sounds",
                    isOn: $settings.playSounds
                )
            }
            SettingsSection(title: "Permissions") {
                Hint("Murmur needs Microphone and Accessibility access. Grant both in System Settings, Privacy and Security.")
            }
        }
    }
}

// A mouse only way to trigger dictation, for remote desktop and screen sharing
// where the push to talk key never reaches this Mac. Click starts recording,
// click again stops and transcribes. It drives the exact same pipeline the
// hotkey does, so the result is identical.
private struct ClickToRecordButton: View {
    @ObservedObject var pipeline: DictationPipeline

    private var isRecording: Bool { pipeline.state == .recording }
    private var isBusy: Bool { pipeline.state == .transcribing }

    private var title: String {
        switch pipeline.state {
        case .recording: return "Stop and transcribe"
        case .transcribing: return "Transcribing..."
        default: return "Click to record"
        }
    }

    private var icon: String {
        switch pipeline.state {
        case .recording: return "stop.fill"
        case .transcribing: return "hourglass"
        default: return "mic.fill"
        }
    }

    var body: some View {
        Button {
            if isRecording {
                pipeline.end()
            } else if !isBusy {
                pipeline.begin()
            }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .semibold))
                Text(title)
                    .font(Theme.Font.body(13))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, Theme.Space.lg)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous)
                    .fill(isRecording ? Color.red : Theme.Palette.indigo)
                    .opacity(isBusy ? 0.6 : 1)
            )
        }
        .buttonStyle(.plain)
        .disabled(isBusy)
    }
}

// MARK: Engine

private struct EngineTab: View {
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var models: ModelManager
    @AppStorage("usesPythonEngine") private var usesPythonEngine = false

    var body: some View {
        VStack(spacing: Theme.Space.xl) {
            SettingsSection(title: "Transcription engine") {
                Picker("", selection: $usesPythonEngine) {
                    Text("Native (whisper.cpp)").tag(false)
                    Text("Python sidecar (faster-whisper)").tag(true)
                }
                .pickerStyle(.radioGroup)
                .labelsHidden()
                if usesPythonEngine {
                    Hint("Start the Python engine with: python -m murmur_engine. If it is not running, Murmur falls back to native automatically.")
                }
            }

            SettingsSection(title: "Active model") {
                HStack {
                    Text("Model").font(Theme.Font.body(13))
                    Spacer()
                    Picker("", selection: $settings.model) {
                        ForEach(WhisperModel.allCases) { Text($0.shortName).tag($0) }
                    }.labelsHidden().frame(width: 150)
                }
                HStack {
                    Text("Language").font(Theme.Font.body(13))
                    Spacer()
                    Picker("", selection: $settings.language) {
                        Text("Auto detect").tag("auto")
                        Text("English").tag("en")
                        Text("Spanish").tag("es")
                        Text("French").tag("fr")
                        Text("German").tag("de")
                    }.labelsHidden().frame(width: 150)
                }
                if !models.isInstalled(settings.model) {
                    StatusChip(kind: .warning, text: "Not downloaded yet. Get it below.")
                }
            }

            SettingsSection(title: "Manage models") {
                ForEach(Array(WhisperModel.allCases.enumerated()), id: \.element) { idx, model in
                    ModelManageRow(model: model)
                    if idx < WhisperModel.allCases.count - 1 {
                        Divider().overlay(Theme.Palette.hairlineSoft)
                    }
                }
            }
        }
    }
}

private struct ModelManageRow: View {
    @EnvironmentObject var models: ModelManager
    let model: WhisperModel

    var body: some View {
        let state = models.downloads[model]
        HStack {
            VStack(alignment: .leading, spacing: 1) {
                Text(model.shortName).font(Theme.Font.body(13)).foregroundStyle(Theme.Palette.ink)
                Text(model.sizeHint).font(Theme.Font.body(11)).foregroundStyle(Theme.Palette.inkFaint)
                if let err = state?.error {
                    Text(err).font(Theme.Font.body(10)).foregroundStyle(Theme.Palette.warning)
                }
            }
            Spacer()
            if models.isInstalled(model) {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.Palette.success)
                Button {
                    models.remove(model)
                } label: {
                    Image(systemName: "trash").foregroundStyle(Theme.Palette.inkFaint)
                }.buttonStyle(.plain).help("Remove this model")
            } else if let state, state.isDownloading {
                ProgressView(value: state.progress).frame(width: 80).tint(Theme.Palette.indigo)
                Text("\(Int(state.progress * 100))%")
                    .font(Theme.Font.mono(11)).foregroundStyle(Theme.Palette.inkMuted)
                Button {
                    models.cancel(model)
                } label: {
                    Image(systemName: "xmark.circle").foregroundStyle(Theme.Palette.inkFaint)
                }.buttonStyle(.plain)
            } else {
                Button("Download") { models.download(model) }
                    .buttonStyle(SecondaryButtonStyle())
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: Cleanup

private struct CleanupTab: View {
    @EnvironmentObject var settings: AppSettings
    @State private var apiKey: String = ""

    var body: some View {
        VStack(spacing: Theme.Space.xl) {
            SettingsSection(title: "Cleanup mode") {
                HStack {
                    Text("Mode").font(Theme.Font.body(13))
                    Spacer()
                    Picker("", selection: $settings.cleanupMode) {
                        ForEach(CleanupMode.allCases) { Text($0.label).tag($0) }
                    }.labelsHidden().frame(width: 200)
                }
                HStack {
                    Text("Tone").font(Theme.Font.body(13))
                    Spacer()
                    Picker("", selection: $settings.tone) {
                        ForEach(TonePreset.allCases) { Text($0.label).tag($0) }
                    }.labelsHidden().frame(width: 150)
                }
            }

            if settings.cleanupMode == .localLLM {
                SettingsSection(title: "Local LLM (Ollama)") {
                    HStack {
                        Text("Model").font(Theme.Font.body(13))
                        Spacer()
                        TextField("llama3.2:3b", text: $settings.ollamaModel).frame(width: 180)
                    }
                    Hint("Requires Ollama running locally. Pull a model first: ollama pull llama3.2:3b")
                }
            }

            if settings.cleanupMode == .cloudAPI {
                SettingsSection(title: "Cloud API") {
                    Picker("", selection: $settings.cloudProvider) {
                        Text("OpenAI").tag("openai")
                        Text("Anthropic").tag("anthropic")
                    }.pickerStyle(.segmented).labelsHidden()
                    SecureField("API key", text: $apiKey)
                    PrimaryButton("Save key to Keychain") {
                        KeychainStore.setAPIKey(apiKey, for: settings.cloudProvider)
                        apiKey = ""
                    }
                    Hint("Your key is stored in the macOS Keychain, never on any server.")
                }
            }
        }
    }
}

// MARK: Vocabulary

private struct VocabularyTab: View {
    @EnvironmentObject var settings: AppSettings
    @State private var newWord = ""

    var body: some View {
        SettingsSection(title: "Custom vocabulary") {
            Hint("Names, jargon, and acronyms Murmur should spell correctly.")
            HStack {
                TextField("Add a word or phrase", text: $newWord)
                PrimaryButton("Add") {
                    let w = newWord.trimmingCharacters(in: .whitespaces)
                    if !w.isEmpty { settings.vocabulary.append(w); newWord = "" }
                }
            }
            ForEach(Array(settings.vocabulary.enumerated()), id: \.offset) { idx, word in
                HStack {
                    Text(word).font(Theme.Font.body(13)).foregroundStyle(Theme.Palette.ink)
                    Spacer()
                    Button {
                        settings.vocabulary.remove(at: idx)
                    } label: {
                        Image(systemName: "xmark").font(.system(size: 10, weight: .bold))
                            .foregroundStyle(Theme.Palette.inkFaint)
                    }.buttonStyle(.plain)
                }
                .padding(.vertical, 5)
                if idx < settings.vocabulary.count - 1 {
                    Divider().overlay(Theme.Palette.hairlineSoft)
                }
            }
        }
    }
}

// MARK: Snippets

private struct SnippetsTab: View {
    @EnvironmentObject var settings: AppSettings
    @State private var trigger = ""
    @State private var expansion = ""

    var body: some View {
        SettingsSection(title: "Snippets") {
            Hint("Say the trigger phrase and Murmur expands it into the full text.")
            HStack {
                TextField("Trigger (spoken)", text: $trigger)
                TextField("Expands to", text: $expansion)
                PrimaryButton("Add") {
                    let t = trigger.trimmingCharacters(in: .whitespaces)
                    if !t.isEmpty {
                        settings.snippets.append(Snippet(trigger: t, expansion: expansion))
                        trigger = ""; expansion = ""
                    }
                }
            }
            ForEach(Array(settings.snippets.enumerated()), id: \.element.id) { idx, snippet in
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(snippet.trigger).font(Theme.Font.label(13)).foregroundStyle(Theme.Palette.ink)
                        Text(snippet.expansion).font(Theme.Font.body(11)).foregroundStyle(Theme.Palette.inkMuted)
                    }
                    Spacer()
                    Button {
                        settings.snippets.remove(at: idx)
                    } label: {
                        Image(systemName: "xmark").font(.system(size: 10, weight: .bold))
                            .foregroundStyle(Theme.Palette.inkFaint)
                    }.buttonStyle(.plain)
                }
                .padding(.vertical, 5)
                if idx < settings.snippets.count - 1 {
                    Divider().overlay(Theme.Palette.hairlineSoft)
                }
            }
        }
    }
}
