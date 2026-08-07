import SwiftUI

// The settings window. Tabbed layout matching the feature set: General, Engine,
// Cleanup, Vocabulary, Snippets. Binds directly to the shared Settings object.

struct SettingsView: View {
    @EnvironmentObject var settings: AppSettings

    var body: some View {
        TabView {
            GeneralTab().tabItem { Label("General", systemImage: "gearshape") }
            EngineTab().tabItem { Label("Engine", systemImage: "cpu") }
            CleanupTab().tabItem { Label("Cleanup", systemImage: "wand.and.stars") }
            VocabularyTab().tabItem { Label("Vocabulary", systemImage: "character.book.closed") }
            SnippetsTab().tabItem { Label("Snippets", systemImage: "text.badge.plus") }
        }
        .frame(width: 520, height: 420)
        .padding()
    }
}

// MARK: General

private struct GeneralTab: View {
    @EnvironmentObject var settings: AppSettings

    var body: some View {
        Form {
            Section("Hotkey") {
                Toggle("Use a modifier key (hold right Option)", isOn: $settings.hotkeyIsModifierOnly)
                if !settings.hotkeyIsModifierOnly {
                    HStack {
                        Text("Key code")
                        TextField("keyCode", value: $settings.hotkeyKeyCode, format: .number)
                            .frame(width: 80)
                    }
                    Text("Hold this key to record. Release to transcribe.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            Section("Feedback") {
                Toggle("Play start and stop sounds", isOn: $settings.playSounds)
            }
            Section("Permissions") {
                Text("Murmur needs Microphone and Accessibility permissions. Grant them in System Settings > Privacy & Security.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: Engine

private struct EngineTab: View {
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var models: ModelManager
    @AppStorage("usesPythonEngine") private var usesPythonEngine = false

    var body: some View {
        Form {
            Section("Transcription engine") {
                Picker("Engine", selection: $usesPythonEngine) {
                    Text("Native (whisper.cpp)").tag(false)
                    Text("Python sidecar (faster-whisper)").tag(true)
                }
                .pickerStyle(.radioGroup)
                if usesPythonEngine {
                    Text("Start the Python engine with: python -m murmur_engine. If it is not running, Murmur falls back to the native engine automatically.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }

            Section("Active model") {
                Picker("Whisper model", selection: $settings.model) {
                    ForEach(WhisperModel.allCases) { Text($0.label).tag($0) }
                }
                Picker("Language", selection: $settings.language) {
                    Text("Auto detect").tag("auto")
                    Text("English").tag("en")
                    Text("Spanish").tag("es")
                    Text("French").tag("fr")
                    Text("German").tag("de")
                }
                if !models.isInstalled(settings.model) {
                    Label("This model is not downloaded yet. Get it below.",
                          systemImage: "exclamationmark.triangle.fill")
                        .font(.caption).foregroundStyle(.orange)
                }
            }

            Section("Manage models") {
                ForEach(WhisperModel.allCases) { model in
                    ModelRow(model: model)
                }
            }
        }
        .formStyle(.grouped)
    }
}

// One row per model in the manage list: shows installed state, a download button
// with live progress, or a remove control.
private struct ModelRow: View {
    @EnvironmentObject var models: ModelManager
    let model: WhisperModel

    var body: some View {
        let state = models.downloads[model]
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(model.label)
                if let err = state?.error {
                    Text(err).font(.caption2).foregroundStyle(.red)
                }
            }
            Spacer()

            if models.isInstalled(model) {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                Button(role: .destructive) {
                    models.remove(model)
                } label: {
                    Image(systemName: "trash")
                }
                .buttonStyle(.borderless)
                .help("Remove this model")
            } else if let state, state.isDownloading {
                ProgressView(value: state.progress)
                    .frame(width: 90)
                Text("\(Int(state.progress * 100))%")
                    .font(.caption).monospacedDigit()
                    .foregroundStyle(.secondary)
                Button {
                    models.cancel(model)
                } label: {
                    Image(systemName: "xmark.circle")
                }
                .buttonStyle(.borderless)
            } else {
                Button("Download") { models.download(model) }
                    .buttonStyle(.bordered)
            }
        }
    }
}

// MARK: Cleanup

private struct CleanupTab: View {
    @EnvironmentObject var settings: AppSettings
    @State private var apiKey: String = ""

    var body: some View {
        Form {
            Section("Cleanup mode") {
                Picker("Mode", selection: $settings.cleanupMode) {
                    ForEach(CleanupMode.allCases) { Text($0.label).tag($0) }
                }
                Picker("Tone", selection: $settings.tone) {
                    ForEach(TonePreset.allCases) { Text($0.label).tag($0) }
                }
            }
            if settings.cleanupMode == .localLLM {
                Section("Local LLM (Ollama)") {
                    TextField("Ollama model", text: $settings.ollamaModel)
                    Text("Requires Ollama running locally. Pull a model first, for example: ollama pull llama3.2:3b")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            if settings.cleanupMode == .cloudAPI {
                Section("Cloud API (optional)") {
                    Picker("Provider", selection: $settings.cloudProvider) {
                        Text("OpenAI").tag("openai")
                        Text("Anthropic").tag("anthropic")
                    }
                    SecureField("API key", text: $apiKey)
                    Button("Save key to Keychain") {
                        KeychainStore.setAPIKey(apiKey, for: settings.cloudProvider)
                        apiKey = ""
                    }
                    Text("Your key is stored in the macOS Keychain, never on any server.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: Vocabulary

private struct VocabularyTab: View {
    @EnvironmentObject var settings: AppSettings
    @State private var newWord = ""

    var body: some View {
        VStack(alignment: .leading) {
            Text("Custom vocabulary")
                .font(.headline)
            Text("Names, jargon, and acronyms Murmur should spell correctly.")
                .font(.caption).foregroundStyle(.secondary)
            HStack {
                TextField("Add a word or phrase", text: $newWord)
                Button("Add") {
                    let w = newWord.trimmingCharacters(in: .whitespaces)
                    if !w.isEmpty { settings.vocabulary.append(w); newWord = "" }
                }
            }
            List {
                ForEach(settings.vocabulary, id: \.self) { word in
                    Text(word)
                }
                .onDelete { settings.vocabulary.remove(atOffsets: $0) }
            }
        }
        .padding(.vertical)
    }
}

// MARK: Snippets

private struct SnippetsTab: View {
    @EnvironmentObject var settings: AppSettings
    @State private var trigger = ""
    @State private var expansion = ""

    var body: some View {
        VStack(alignment: .leading) {
            Text("Snippets")
                .font(.headline)
            Text("Say the trigger phrase and Murmur expands it into the full text.")
                .font(.caption).foregroundStyle(.secondary)
            HStack {
                TextField("Trigger (spoken)", text: $trigger)
                TextField("Expands to", text: $expansion)
                Button("Add") {
                    let t = trigger.trimmingCharacters(in: .whitespaces)
                    if !t.isEmpty {
                        settings.snippets.append(Snippet(trigger: t, expansion: expansion))
                        trigger = ""; expansion = ""
                    }
                }
            }
            List {
                ForEach(settings.snippets) { snippet in
                    VStack(alignment: .leading) {
                        Text(snippet.trigger).bold()
                        Text(snippet.expansion).font(.caption).foregroundStyle(.secondary)
                    }
                }
                .onDelete { settings.snippets.remove(atOffsets: $0) }
            }
        }
        .padding(.vertical)
    }
}
