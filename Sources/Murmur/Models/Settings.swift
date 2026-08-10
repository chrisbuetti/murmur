import Foundation
import Combine

// User configurable settings, persisted to UserDefaults. This is the single
// source of truth the Settings UI binds to and the pipeline reads from.

enum CleanupMode: String, CaseIterable, Codable, Identifiable {
    case off          // type the raw whisper output verbatim
    case rules        // fast local regex cleanup only (no LLM)
    case localLLM     // Ollama running on this machine
    case cloudAPI     // optional OpenAI or Anthropic key

    var id: String { rawValue }
    var label: String {
        switch self {
        case .off: return "Off (raw transcript)"
        case .rules: return "Rules only (fast, offline)"
        case .localLLM: return "Local LLM (Ollama)"
        case .cloudAPI: return "Cloud API (bring your own key)"
        }
    }
}

enum TonePreset: String, CaseIterable, Codable, Identifiable {
    case raw
    case casual
    case formal

    var id: String { rawValue }
    var label: String {
        switch self {
        case .raw: return "Raw"
        case .casual: return "Casual"
        case .formal: return "Formal"
        }
    }
}

enum WhisperModel: String, CaseIterable, Codable, Identifiable {
    case tiny, base, small, medium, largeV3 = "large-v3"

    var id: String { rawValue }
    var filename: String { "ggml-\(rawValue).bin" }
    var label: String {
        switch self {
        case .tiny: return "Tiny (fastest, ~75MB)"
        case .base: return "Base (~145MB)"
        case .small: return "Small (balanced, ~500MB)"
        case .medium: return "Medium (~1.5GB)"
        case .largeV3: return "Large v3 (best, ~3GB)"
        }
    }

    /// Short display name for redesigned rows ("Tiny", "Large v3").
    var shortName: String {
        switch self {
        case .tiny: return "Tiny"
        case .base: return "Base"
        case .small: return "Small"
        case .medium: return "Medium"
        case .largeV3: return "Large v3"
        }
    }

    /// A size and speed hint shown on the right of a row.
    var sizeHint: String {
        switch self {
        case .tiny: return "fastest · ~75 MB"
        case .base: return "~145 MB"
        case .small: return "balanced · ~500 MB"
        case .medium: return "~1.5 GB"
        case .largeV3: return "best · ~3 GB"
        }
    }

    /// Approximate on disk size in MB, for download progress display.
    var approxMB: Int {
        switch self {
        case .tiny: return 75
        case .base: return 145
        case .small: return 500
        case .medium: return 1500
        case .largeV3: return 3000
        }
    }

    /// Minimum acceptable download size in bytes. Used to reject truncated files,
    /// captive portal HTML, 404 bodies, and other junk that would otherwise be
    /// saved as a valid looking model and then fail at transcription time. Set to
    /// roughly half the expected size to allow for format variation while still
    /// catching anything obviously wrong.
    var minBytes: Int64 {
        Int64(Double(approxMB) * 1_000_000 * 0.5)
    }
}

struct Snippet: Codable, Identifiable, Equatable {
    var id = UUID()
    var trigger: String   // spoken shortcut, for example "my address"
    var expansion: String // what it expands into
}

final class AppSettings: ObservableObject {
    @Published var pushToTalkKey: PushToTalkKey { didSet { save() } }
    @Published var model: WhisperModel { didSet { save() } }
    @Published var language: String { didSet { save() } }   // "auto" or ISO code
    @Published var cleanupMode: CleanupMode { didSet { save() } }
    @Published var tone: TonePreset { didSet { save() } }
    @Published var ollamaModel: String { didSet { save() } }
    @Published var cloudProvider: String { didSet { save() } } // "openai" | "anthropic"
    @Published var vocabulary: [String] { didSet { save() } }
    @Published var snippets: [Snippet] { didSet { save() } }
    @Published var playSounds: Bool { didSet { save() } }
    @Published var alwaysShowIndicator: Bool { didSet { save() } }

    // Cloud API keys live in the Keychain, not UserDefaults. See KeychainStore.

    private let defaults = UserDefaults.standard

    init() {
        let d = UserDefaults.standard
        pushToTalkKey = PushToTalkKey(rawValue: d.string(forKey: "pushToTalkKey") ?? "rightOption") ?? .rightOption
        model = WhisperModel(rawValue: d.string(forKey: "model") ?? "small") ?? .small
        language = d.string(forKey: "language") ?? "auto"
        cleanupMode = CleanupMode(rawValue: d.string(forKey: "cleanupMode") ?? "rules") ?? .rules
        tone = TonePreset(rawValue: d.string(forKey: "tone") ?? "casual") ?? .casual
        ollamaModel = d.string(forKey: "ollamaModel") ?? "llama3.2:3b"
        cloudProvider = d.string(forKey: "cloudProvider") ?? "openai"
        vocabulary = (d.array(forKey: "vocabulary") as? [String]) ?? []
        playSounds = d.object(forKey: "playSounds") as? Bool ?? true
        // Default off: the pill only appears while recording or transcribing, so
        // it is not sitting on screen when idle. Users who want an always visible
        // ready indicator can turn it on in Settings.
        alwaysShowIndicator = d.object(forKey: "alwaysShowIndicator") as? Bool ?? false
        if let data = d.data(forKey: "snippets"),
           let decoded = try? JSONDecoder().decode([Snippet].self, from: data) {
            snippets = decoded
        } else {
            snippets = []
        }
    }

    private func save() {
        defaults.set(pushToTalkKey.rawValue, forKey: "pushToTalkKey")
        defaults.set(model.rawValue, forKey: "model")
        defaults.set(language, forKey: "language")
        defaults.set(cleanupMode.rawValue, forKey: "cleanupMode")
        defaults.set(tone.rawValue, forKey: "tone")
        defaults.set(ollamaModel, forKey: "ollamaModel")
        defaults.set(cloudProvider, forKey: "cloudProvider")
        defaults.set(vocabulary, forKey: "vocabulary")
        defaults.set(playSounds, forKey: "playSounds")
        defaults.set(alwaysShowIndicator, forKey: "alwaysShowIndicator")
        if let data = try? JSONEncoder().encode(snippets) {
            defaults.set(data, forKey: "snippets")
        }
    }
}
