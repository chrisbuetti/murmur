import Foundation
import Combine

// Downloads and manages Whisper models from the app UI so users never touch the
// terminal. Models are the standard whisper.cpp ggml files, fetched from the
// official Hugging Face mirror and stored in Application Support. The Engine tab
// and the onboarding flow both drive this.

@MainActor
final class ModelManager: ObservableObject {

    struct DownloadState: Equatable {
        var progress: Double = 0     // 0...1
        var isDownloading = false
        var error: String?
    }

    @Published private(set) var installed: Set<WhisperModel> = []
    @Published private(set) var downloads: [WhisperModel: DownloadState] = [:]

    private var tasks: [WhisperModel: URLSessionDownloadTask] = [:]
    private var delegates: [WhisperModel: DownloadDelegate] = [:]

    // Official whisper.cpp ggml model host.
    private let baseURL = "https://huggingface.co/ggerganov/whisper.cpp/resolve/main"

    init() {
        try? FileManager.default.createDirectory(at: Self.modelsDirectory,
                                                 withIntermediateDirectories: true)
        refreshInstalled()
    }

    /// Where downloaded models live: ~/Library/Application Support/Murmur/models
    static var modelsDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("Murmur/models", isDirectory: true)
    }

    static func localURL(for model: WhisperModel) -> URL {
        modelsDirectory.appendingPathComponent(model.filename)
    }

    func isInstalled(_ model: WhisperModel) -> Bool {
        FileManager.default.fileExists(atPath: Self.localURL(for: model).path)
    }

    func refreshInstalled() {
        installed = Set(WhisperModel.allCases.filter { isInstalled($0) })
    }

    /// Download a model with live progress. Safe to call again; a no op if present.
    func download(_ model: WhisperModel) {
        guard !isInstalled(model) else { refreshInstalled(); return }
        guard downloads[model]?.isDownloading != true else { return }

        let remote = URL(string: "\(baseURL)/\(model.filename)")!
        downloads[model] = DownloadState(progress: 0, isDownloading: true, error: nil)

        let delegate = DownloadDelegate(
            onProgress: { [weak self] fraction in
                Task { @MainActor in
                    self?.downloads[model]?.progress = fraction
                }
            },
            onFinish: { [weak self] tempURL, error in
                Task { @MainActor in
                    self?.finish(model, tempURL: tempURL, error: error)
                }
            }
        )
        delegates[model] = delegate

        let session = URLSession(configuration: .default, delegate: delegate, delegateQueue: nil)
        let task = session.downloadTask(with: remote)
        tasks[model] = task
        task.resume()
    }

    func cancel(_ model: WhisperModel) {
        tasks[model]?.cancel()
        tasks[model] = nil
        delegates[model] = nil
        downloads[model] = nil
    }

    func remove(_ model: WhisperModel) {
        let url = Self.localURL(for: model)
        try? FileManager.default.removeItem(at: url)
        refreshInstalled()
    }

    private func finish(_ model: WhisperModel, tempURL: URL?, error: Error?) {
        tasks[model] = nil
        delegates[model] = nil

        if let error {
            downloads[model] = DownloadState(progress: 0, isDownloading: false,
                                             error: error.localizedDescription)
            return
        }
        guard let tempURL else {
            downloads[model] = DownloadState(progress: 0, isDownloading: false,
                                             error: "Download failed with no file.")
            return
        }
        let dest = Self.localURL(for: model)
        do {
            try? FileManager.default.removeItem(at: dest)
            try FileManager.default.moveItem(at: tempURL, to: dest)
            downloads[model] = DownloadState(progress: 1, isDownloading: false, error: nil)
            refreshInstalled()
        } catch {
            downloads[model] = DownloadState(progress: 0, isDownloading: false,
                                             error: "Could not save model: \(error.localizedDescription)")
        }
    }
}

// URLSession download delegate that reports byte progress and completion.
private final class DownloadDelegate: NSObject, URLSessionDownloadDelegate {
    let onProgress: (Double) -> Void
    let onFinish: (URL?, Error?) -> Void

    init(onProgress: @escaping (Double) -> Void, onFinish: @escaping (URL?, Error?) -> Void) {
        self.onProgress = onProgress
        self.onFinish = onFinish
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask,
                    didWriteData bytesWritten: Int64, totalBytesWritten: Int64,
                    totalBytesExpectedToWrite: Int64) {
        guard totalBytesExpectedToWrite > 0 else { return }
        onProgress(Double(totalBytesWritten) / Double(totalBytesExpectedToWrite))
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask,
                    didFinishDownloadingTo location: URL) {
        // The temp file is deleted when this delegate returns, so move it now by
        // copying to our own temp path and handing that off.
        let holding = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString + ".bin")
        try? FileManager.default.moveItem(at: location, to: holding)
        onFinish(holding, nil)
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        if let error { onFinish(nil, error) }
    }
}
