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

    /// Writes Float32 samples out as a 16 kHz mono 16 bit PCM WAV file.
    ///
    /// This builds the RIFF/WAVE container and PCM payload by hand instead of
    /// going through AVAudioFile + ExtAudioFile. The Core Audio converter path
    /// trapped with an internal assertion on macOS 26 when handed a packed
    /// Int16 buffer, so we avoid it entirely. whisper-cli only needs a plain
    /// 16 kHz mono signed 16 bit little endian WAV.
    private func writeWav(_ samples: [Float]) throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("murmur-\(UUID().uuidString).wav")

        let sampleRate: UInt32 = 16_000
        let channels: UInt16 = 1
        let bitsPerSample: UInt16 = 16
        let bytesPerSample = Int(bitsPerSample / 8)
        let frameCount = samples.count

        let dataByteCount = frameCount * Int(channels) * bytesPerSample
        let byteRate = sampleRate * UInt32(channels) * UInt32(bytesPerSample)
        let blockAlign = channels * UInt16(bytesPerSample)

        var data = Data(capacity: 44 + dataByteCount)

        func appendLE<T: FixedWidthInteger>(_ value: T) {
            var v = value.littleEndian
            withUnsafeBytes(of: &v) { data.append(contentsOf: $0) }
        }

        // RIFF header
        data.append(contentsOf: Array("RIFF".utf8))
        appendLE(UInt32(36 + dataByteCount))
        data.append(contentsOf: Array("WAVE".utf8))

        // fmt chunk
        data.append(contentsOf: Array("fmt ".utf8))
        appendLE(UInt32(16))            // PCM fmt chunk size
        appendLE(UInt16(1))             // audio format = PCM
        appendLE(channels)
        appendLE(sampleRate)
        appendLE(byteRate)
        appendLE(blockAlign)
        appendLE(bitsPerSample)

        // data chunk
        data.append(contentsOf: Array("data".utf8))
        appendLE(UInt32(dataByteCount))

        // PCM payload: clamp float [-1, 1] to Int16
        data.reserveCapacity(data.count + dataByteCount)
        let scale = Float(Int16.max)
        for sample in samples {
            let clamped = max(-1.0, min(1.0, sample))
            let intSample = Int16(clamped * scale)
            appendLE(intSample)
        }

        try data.write(to: url)
        return url
    }
}
