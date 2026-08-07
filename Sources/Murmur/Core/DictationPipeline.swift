import Foundation
import AppKit
import Combine

// The dictation pipeline. Owns the recorder and orchestrates the full flow:
//   hotkey down  -> start recording
//   hotkey up    -> stop, transcribe (native or python), clean up, expand
//                   snippets, type into the focused app
//
// Publishes state so the menu bar icon and settings window can reflect what is
// happening (idle, recording, transcribing).

enum PipelineState: Equatable {
    case idle
    case recording
    case transcribing
    case error(String)
}

@MainActor
final class DictationPipeline: ObservableObject {
    @Published private(set) var state: PipelineState = .idle
    @Published var lastTranscript: String = ""
    /// Live mic level 0...1 while recording, for the HUD waveform.
    @Published private(set) var audioLevel: Float = 0

    private let recorder = AudioRecorder()
    private let settings: AppSettings

    // Engine selection: native whisper.cpp vs the optional Python sidecar.
    // Stored in UserDefaults so Settings can toggle it.
    var usesPythonEngine: Bool {
        UserDefaults.standard.bool(forKey: "usesPythonEngine")
    }

    init(settings: AppSettings) {
        self.settings = settings
        recorder.onLevel = { [weak self] level in
            self?.audioLevel = level
        }
    }

    func begin() {
        guard state == .idle else { return }
        do {
            try recorder.start()
            state = .recording
            if settings.playSounds { NSSound(named: "Tink")?.play() }
        } catch {
            state = .error("Mic error: \(error.localizedDescription)")
        }
    }

    func end() {
        guard state == .recording else { return }
        let samples = recorder.stop()
        audioLevel = 0
        state = .transcribing
        if settings.playSounds { NSSound(named: "Pop")?.play() }

        Task { await process(samples) }
    }

    private func process(_ samples: [Float]) async {
        // Ignore accidental taps that captured almost nothing (< ~0.3s).
        guard samples.count > 4800 else {
            state = .idle
            return
        }

        do {
            let raw = try await transcribe(samples)

            let cleanup = CleanupService(
                mode: settings.cleanupMode,
                tone: settings.tone,
                ollamaModel: settings.ollamaModel,
                cloudProvider: settings.cloudProvider,
                vocabulary: settings.vocabulary
            )
            var text = await cleanup.clean(raw)
            text = SnippetExpander(snippets: settings.snippets).expand(text)

            lastTranscript = text
            AutoTyper.insert(text)
            state = .idle
        } catch {
            state = .error(error.localizedDescription)
            NSLog("Murmur pipeline error: \(error)")
            // Auto clear the error state after a moment.
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            if case .error = state { state = .idle }
        }
    }

    private func transcribe(_ samples: [Float]) async throws -> String {
        if usesPythonEngine {
            let client = EngineClient(baseURL: URL(string: "http://127.0.0.1:8756")!)
            if await client.health() {
                return try await client.transcribe(samples: samples, language: settings.language)
            }
            // Sidecar not running: fall through to native so the user is not stuck.
        }
        let service = try nativeWhisper()
        return try service.transcribe(samples)
    }

    private func nativeWhisper() throws -> WhisperService {
        let resources = Bundle.main.resourceURL ?? URL(fileURLWithPath: ".")
        let binary = resources.appendingPathComponent("whisper-cli")
        // Models are managed by the app (downloaded via the UI) and live in
        // Application Support, not the bundle.
        let model = ModelManager.localURL(for: settings.model)
        return WhisperService(modelURL: model, binaryURL: binary, language: settings.language)
    }
}
