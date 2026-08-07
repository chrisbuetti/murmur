import Foundation
import AVFoundation

// Transcription via whisper.cpp. For simplicity and portability, v1 shells out to
// the `whisper-cli` binary that scripts/setup.sh builds into the app's Resources.
// We write the captured samples to a temp WAV, invoke whisper-cli, and read back
// the plain text. A future version can link libwhisper directly for lower latency.

struct WhisperService {
    let modelURL: URL
    let binaryURL: URL
    var language: String = "auto"

    enum WhisperError: Error, LocalizedError {
        case binaryMissing
        case modelMissing
        case failed(String)

        var errorDescription: String? {
            switch self {
            case .binaryMissing: return "whisper-cli binary not found. Run scripts/setup.sh."
            case .modelMissing: return "Whisper model not found. Run scripts/setup.sh to download it."
            case .failed(let m): return "Transcription failed: \(m)"
            }
        }
    }

    func transcribe(_ samples: [Float]) throws -> String {
        guard FileManager.default.fileExists(atPath: binaryURL.path) else { throw WhisperError.binaryMissing }
        guard FileManager.default.fileExists(atPath: modelURL.path) else { throw WhisperError.modelMissing }

        let wavURL = try writeWav(samples)
        defer { try? FileManager.default.removeItem(at: wavURL) }

        let proc = Process()
        proc.executableURL = binaryURL
        var args = [
            "-m", modelURL.path,
            "-f", wavURL.path,
            "-nt",          // no timestamps
            "-np",          // no progress prints
            "--output-txt", // also writes wav.txt, but we read stdout
        ]
        if language != "auto" {
            args += ["-l", language]
        }
        proc.arguments = args

        let outPipe = Pipe()
        let errPipe = Pipe()
        proc.standardOutput = outPipe
        proc.standardError = errPipe

        try proc.run()
        proc.waitUntilExit()

        let outData = outPipe.fileHandleForReading.readDataToEndOfFile()
        let text = String(data: outData, encoding: .utf8) ?? ""
        if proc.terminationStatus != 0 {
            let err = String(data: errPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
            throw WhisperError.failed(err.isEmpty ? "exit \(proc.terminationStatus)" : err)
        }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Writes Float32 samples out as a 16 kHz mono 16 bit WAV file.
    private func writeWav(_ samples: [Float]) throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("murmur-\(UUID().uuidString).wav")
        let format = AVAudioFormat(commonFormat: .pcmFormatInt16,
                                   sampleRate: 16_000,
                                   channels: 1,
                                   interleaved: true)!
        let file = try AVAudioFile(forWriting: url, settings: format.settings)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count))!
        buffer.frameLength = AVAudioFrameCount(samples.count)
        if let dst = buffer.int16ChannelData?[0] {
            for i in 0..<samples.count {
                let clamped = max(-1.0, min(1.0, samples[i]))
                dst[i] = Int16(clamped * Float(Int16.max))
            }
        }
        try file.write(from: buffer)
        return url
    }
}
