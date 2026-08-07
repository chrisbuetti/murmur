import SwiftUI
import AppKit
import Combine

// Manages the floating window that shows the RecordingHUD above all other apps.
// The window is borderless, transparent, non activating, and ignores mouse events
// so it never steals focus from the app you are dictating into. It appears when
// recording or transcribing and fades out when idle.

@MainActor
final class HUDController {
    private var panel: NSPanel?
    private let pipeline: DictationPipeline
    private var cancellable: AnyCancellable?
    private var hideWorkItem: DispatchWorkItem?

    init(pipeline: DictationPipeline) {
        self.pipeline = pipeline
        observe()
    }

    private func observe() {
        cancellable = pipeline.$state
            .receive(on: RunLoop.main)
            .sink { [weak self] state in self?.reflect(state) }
    }

    private func reflect(_ state: PipelineState) {
        switch state {
        case .recording, .transcribing:
            show()
        case .idle, .error:
            scheduleHide()
        }
    }

    private func show() {
        hideWorkItem?.cancel()
        let panel = panel ?? makePanel()
        self.panel = panel
        position(panel)
        panel.orderFrontRegardless()
    }

    private func scheduleHide() {
        let work = DispatchWorkItem { [weak self] in
            self?.panel?.orderOut(nil)
        }
        hideWorkItem = work
        // Brief delay so the transcribing state is visible before it disappears.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: work)
    }

    private func makePanel() -> NSPanel {
        let content = HUDHost(pipeline: pipeline)
        let hosting = NSHostingView(rootView: content)
        hosting.frame = NSRect(x: 0, y: 0, width: 340, height: 64)

        let panel = NSPanel(
            contentRect: hosting.frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.level = .statusBar
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.contentView = hosting
        return panel
    }

    private func position(_ panel: NSPanel) {
        guard let screen = NSScreen.main else { return }
        let visible = screen.visibleFrame
        let size = panel.frame.size
        let x = visible.midX - size.width / 2
        // Sit a comfortable margin above the bottom of the screen.
        let y = visible.minY + 120
        panel.setFrameOrigin(NSPoint(x: x, y: y))
    }
}

// Wraps the HUD so it observes live pipeline state and audio level.
private struct HUDHost: View {
    @ObservedObject var pipeline: DictationPipeline

    var body: some View {
        RecordingHUD(state: pipeline.state, level: pipeline.audioLevel)
            .frame(width: 340, height: 64)
    }
}
