import SwiftUI
import AppKit
import Combine

// Manages the floating window that shows the RecordingHUD above all other apps.
// The window is borderless, transparent, non activating, and ignores mouse events
// so it never steals focus from the app you are dictating into.
//
// If the user keeps "Always show indicator" on (the default), the pill stays
// visible at all times in a compact idle state and grows into the waveform while
// recording, like Wispr Flow. If they turn it off, the pill only appears while
// recording or transcribing and fades out afterward.

@MainActor
final class HUDController {
    private var panel: NSPanel?
    private let pipeline: DictationPipeline
    private let settings: AppSettings
    private var cancellables = Set<AnyCancellable>()
    private var hideWorkItem: DispatchWorkItem?

    init(pipeline: DictationPipeline, settings: AppSettings) {
        self.pipeline = pipeline
        self.settings = settings
        observe()
        // Show the resting indicator right away if the user wants it always on.
        if settings.alwaysShowIndicator { show() }
    }

    private func observe() {
        pipeline.$state
            .receive(on: RunLoop.main)
            .sink { [weak self] state in self?.reflect(state) }
            .store(in: &cancellables)

        // React live when the user flips the always show toggle in Settings.
        settings.$alwaysShowIndicator
            .receive(on: RunLoop.main)
            .sink { [weak self] always in
                guard let self else { return }
                if always {
                    self.show()
                } else if self.pipeline.state == .idle {
                    self.panel?.orderOut(nil)
                }
            }
            .store(in: &cancellables)
    }

    private func reflect(_ state: PipelineState) {
        switch state {
        case .recording, .transcribing:
            show()
        case .idle, .error:
            if settings.alwaysShowIndicator {
                show()   // keep the resting pill visible
            } else {
                scheduleHide()
            }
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
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: work)
    }

    private func makePanel() -> NSPanel {
        let content = HUDHost(pipeline: pipeline)
        let hosting = NSHostingView(rootView: content)
        hosting.frame = NSRect(x: 0, y: 0, width: 340, height: 56)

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
        let y = visible.minY + 90
        panel.setFrameOrigin(NSPoint(x: x, y: y))
    }
}

// Wraps the HUD so it observes live pipeline state and audio level. The content is
// centered so the pill can grow and shrink between idle and recording without
// jumping around.
private struct HUDHost: View {
    @ObservedObject var pipeline: DictationPipeline

    var body: some View {
        RecordingHUD(state: pipeline.state, level: pipeline.audioLevel)
            .frame(width: 340, height: 56)
    }
}
