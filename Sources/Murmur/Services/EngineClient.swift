import Foundation

// Client for the optional Python sidecar (murmur-engine, a FastAPI server running
// faster-whisper). When the user selects the Python engine in Settings, the
// dictation pipeline routes audio here instead of the native whisper.cpp path.
//
// The Swift app never requires Python. This is purely an opt in "advanced engine"
// that talks to a local process over HTTP. See the python/ directory in the repo.

struct EngineClient {
    var baseURL: URL   // typically http://127.0.0.1:8756

    struct EngineError: Error, LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    /// Returns true if the Python sidecar is up and reachable.
    func health() async -> Bool {
        var req = URLRequest(url: baseURL.appendingPathComponent("health"))
        req.timeoutInterval = 2
        guard let (_, resp) = try? await URLSession.shared.data(for: req),
              let http = resp as? HTTPURLResponse else { return false }
        return http.statusCode == 200
    }

    /// Returns true only if the sidecar can actually transcribe (model loaded).
    /// This is stricter than health: a running but unusable engine returns 503,
    /// which lets the pipeline fall back to native instead of failing mid dictation.
    func ready() async -> Bool {
        var req = URLRequest(url: baseURL.appendingPathComponent("ready"))
        // Model load can be slow on first call, so give it more room than health.
        req.timeoutInterval = 30
        guard let (_, resp) = try? await URLSession.shared.data(for: req),
              let http = resp as? HTTPURLResponse else { return false }
        return http.statusCode == 200
    }

    /// Sends 16 kHz mono Float32 samples to the sidecar and gets back a transcript.
    /// Samples are sent as raw little endian Float32 bytes for efficiency.
    func transcribe(samples: [Float], language: String) async throws -> String {
        var comps = URLComponents(url: baseURL.appendingPathComponent("transcribe"),
                                  resolvingAgainstBaseURL: false)!
        comps.queryItems = [
            URLQueryItem(name: "language", value: language),
            URLQueryItem(name: "sample_rate", value: "16000")
        ]
        var req = URLRequest(url: comps.url!)
        req.httpMethod = "POST"
        req.setValue("application/octet-stream", forHTTPHeaderField: "Content-Type")
        req.timeoutInterval = 60
        req.httpBody = samples.withUnsafeBytes { Data($0) }

        let (data, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse, http.statusCode == 200 else {
            throw EngineError(message: "Python engine returned an error. Is murmur-engine running?")
        }
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        return (json?["text"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }
}
