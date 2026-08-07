import Foundation
import AVFoundation

// Captures microphone audio into a 16 kHz mono Float32 buffer, which is exactly
// what whisper.cpp expects. Recording starts on hotkey down and stops on hotkey
// up. We keep the samples in memory and hand them to the transcription service.

final class AudioRecorder {
    private let engine = AVAudioEngine()
    private var converter: AVAudioConverter?
    private let targetFormat = AVAudioFormat(
        commonFormat: .pcmFormatFloat32,
        sampleRate: 16_000,
        channels: 1,
        interleaved: false
    )!

    private(set) var samples: [Float] = []
    private(set) var isRecording = false

    /// Called on the main queue with a normalized 0...1 audio level, roughly ten
    /// times a second, so the recording HUD waveform can react to the voice.
    var onLevel: ((Float) -> Void)?

    /// Ask for mic permission up front so the first dictation is not delayed.
    static func requestPermission(_ completion: @escaping (Bool) -> Void) {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized:
            completion(true)
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .audio) { granted in
                DispatchQueue.main.async { completion(granted) }
            }
        default:
            completion(false)
        }
    }

    func start() throws {
        guard !isRecording else { return }
        samples.removeAll(keepingCapacity: true)

        let input = engine.inputNode
        let inputFormat = input.outputFormat(forBus: 0)
        converter = AVAudioConverter(from: inputFormat, to: targetFormat)

        input.installTap(onBus: 0, bufferSize: 4096, format: inputFormat) { [weak self] buffer, _ in
            self?.append(buffer)
        }

        engine.prepare()
        try engine.start()
        isRecording = true
    }

    /// Stops recording and returns the captured 16 kHz mono samples.
    func stop() -> [Float] {
        guard isRecording else { return samples }
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        isRecording = false
        return samples
    }

    private func append(_ buffer: AVAudioPCMBuffer) {
        guard let converter else { return }
        let ratio = targetFormat.sampleRate / buffer.format.sampleRate
        let capacity = AVAudioFrameCount(Double(buffer.frameLength) * ratio) + 1024
        guard let out = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: capacity) else { return }

        var fed = false
        var error: NSError?
        converter.convert(to: out, error: &error) { _, status in
            if fed {
                status.pointee = .noDataNow
                return nil
            }
            fed = true
            status.pointee = .haveData
            return buffer
        }
        if let error {
            NSLog("Murmur audio convert error: \(error)")
            return
        }
        guard let ch = out.floatChannelData?[0] else { return }
        let count = Int(out.frameLength)
        samples.append(contentsOf: UnsafeBufferPointer(start: ch, count: count))

        // Compute an RMS level for the HUD waveform.
        if let onLevel, count > 0 {
            var sumSquares: Float = 0
            for i in 0..<count { sumSquares += ch[i] * ch[i] }
            let rms = (sumSquares / Float(count)).squareRoot()
            // Map RMS to a lively 0...1 range (voice rarely hits 1.0 raw).
            let level = min(1, rms * 8)
            DispatchQueue.main.async { onLevel(level) }
        }
    }
}
