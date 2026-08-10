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

    private(set) var isRecording = false

    // The tap callback fires on a real-time audio thread while stop() reads from
    // the caller thread. Guard all access to the sample buffer behind a serial
    // queue so an in-flight callback cannot mutate the array while we snapshot it.
    private var samples: [Float] = []
    private let bufferQueue = DispatchQueue(label: "com.murmur.audiorecorder.buffer")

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

    enum RecorderError: Error, LocalizedError {
        case noInput
        var errorDescription: String? {
            switch self {
            case .noInput: return "No microphone input available. Check your mic and its permission."
            }
        }
    }

    func start() throws {
        guard !isRecording else { return }
        bufferQueue.sync { samples.removeAll(keepingCapacity: true) }

        let input = engine.inputNode
        let inputFormat = input.inputFormat(forBus: 0)

        // Guard against an invalid input format (0 channels or 0 sample rate),
        // which happens right after a permission grant or when no mic is ready.
        // Calling installTap with such a format throws an uncatchable Objective-C
        // exception that would crash the app, so we bail cleanly instead.
        guard inputFormat.channelCount > 0, inputFormat.sampleRate > 0 else {
            throw RecorderError.noInput
        }

        converter = AVAudioConverter(from: inputFormat, to: targetFormat)

        // Defensively remove any existing tap before installing. Installing a tap
        // when one already exists (e.g. after a prior incomplete stop) throws.
        input.removeTap(onBus: 0)

        // Pass nil so the tap uses the input node's native format. This is more
        // robust than forcing a format the node may not support.
        input.installTap(onBus: 0, bufferSize: 4096, format: nil) { [weak self] buffer, _ in
            self?.append(buffer)
        }

        engine.prepare()
        do {
            try engine.start()
        } catch {
            input.removeTap(onBus: 0)
            throw error
        }
        isRecording = true
    }

    /// Stops recording and returns the captured 16 kHz mono samples.
    func stop() -> [Float] {
        guard isRecording else { return bufferQueue.sync { samples } }
        isRecording = false
        // Remove the tap and stop the engine first so no new callbacks are
        // scheduled, then drain the queue so any callback already in flight has
        // finished writing before we snapshot.
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        return bufferQueue.sync { samples }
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
        let chunk = Array(UnsafeBufferPointer(start: ch, count: count))
        bufferQueue.async { [weak self] in
            self?.samples.append(contentsOf: chunk)
        }

        // Compute an RMS level for the HUD waveform.
        if let onLevel, count > 0 {
            var sumSquares: Float = 0
            for i in 0..<count { sumSquares += chunk[i] * chunk[i] }
            let rms = (sumSquares / Float(count)).squareRoot()
            // Map RMS to a lively 0...1 range (voice rarely hits 1.0 raw).
            let level = min(1, rms * 8)
            DispatchQueue.main.async { onLevel(level) }
        }
    }
}
