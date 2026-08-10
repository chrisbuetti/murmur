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
    // The app that was frontmost when recording began. We paste into THIS app,
    // not whatever is frontmost at paste time (which may be Murmur if its window
    // is open). Captured at begin() before Murmur can take focus.
    private var targetApp: NSRunningApplication?
    // Continuously updated to the most recent NON Murmur app to hold focus. This
    // survives the case where Murmur's own window is frontmost at key press time
    // (e.g. the Settings window is open), which would otherwise leave us with no
    // paste target.
    private var lastExternalApp: NSRunningApplication?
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
        // Track focus changes so we always know the last real (non Murmur) app.
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil, queue: .main
        ) { [weak self] note in
            guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
            if app.bundleIdentifier != Bundle.main.bundleIdentifier {
                self?.lastExternalApp = app
            }
        }
        // Seed it with whatever is frontmost right now.
        if let front = NSWorkspace.shared.frontmostApplication,
           front.bundleIdentifier != Bundle.main.bundleIdentifier {
            lastExternalApp = front
        }
    }

    func begin() {
        // Remember who had focus so we can paste back into them. Ignore Murmur
        // itself so opening our own window does not hijack the paste target.
        let front = NSWorkspace.shared.frontmostApplication
        if let front, front.bundleIdentifier != Bundle.main.bundleIdentifier {
            targetApp = front
        } else {
            // Murmur is frontmost (its own window). Paste into the last real app.
            targetApp = lastExternalApp
        }
        do {
            try recorder.start()
            state = .recording
            if settings.playSounds { NSSound(named: "Tink")?.play() }
        } catch {
            state = .error("Mic error: \(error.localizedDescription)")
        }
    }

    func end() {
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
            AutoTyper.insert(text, into: targetApp)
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
            if await client.ready() {
                do {
                    return try await client.transcribe(samples: samples, language: settings.language)
                } catch {
                    // The sidecar answered /health but failed the actual transcribe
                    // (missing faster-whisper, bad model, first load crash, etc.).
                    // A healthy liveness probe does not mean it can transcribe, so
                    // fall back to native rather than leaving the user stuck.
                    NSLog("Murmur: python engine transcribe failed, falling back to native: \(error)")
                }
            }
            // Sidecar not running or unusable: fall through to native.
        }
        return try await nativeTranscribe(samples)
    }

    /// Runs the native whisper.cpp transcription off the main actor. WhisperService
    /// shells out and blocks with waitUntilExit, so doing it on the main actor would
    /// freeze the HUD, menu bar, and Settings for the whole duration. We hop to a
    /// detached task and return the result back to the main actor caller.
    private func nativeTranscribe(_ samples: [Float]) async throws -> String {
        let service = try nativeWhisper()
        return try await Task.detached(priority: .userInitiated) {
            try service.transcribe(samples)
        }.value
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
