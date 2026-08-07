import Foundation
import AVFoundation
import AppKit
import Combine
import ApplicationServices

// Tracks and requests the two permissions Murmur needs: Microphone (to hear you)
// and Accessibility (to type into other apps). Drives the onboarding UI, which
// polls status so the checkmarks update live as the user grants access in System
// Settings.

@MainActor
final class PermissionsManager: ObservableObject {
    enum Status { case granted, denied, notDetermined }

    @Published var microphone: Status = .notDetermined
    @Published var accessibility: Status = .notDetermined

    private var pollTimer: Timer?

    init() {
        refresh()
    }

    var allGranted: Bool {
        microphone == .granted && accessibility == .granted
    }

    func refresh() {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized: microphone = .granted
        case .notDetermined: microphone = .notDetermined
        default: microphone = .denied
        }
        accessibility = AXIsProcessTrusted() ? .granted : .denied
    }

    /// Triggers the macOS mic permission prompt.
    func requestMicrophone() {
        AVCaptureDevice.requestAccess(for: .audio) { _ in
            Task { @MainActor in self.refresh() }
        }
    }

    /// Prompts for accessibility and opens the relevant System Settings pane.
    func requestAccessibility() {
        let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true]
        _ = AXIsProcessTrustedWithOptions(opts as CFDictionary)
        openAccessibilitySettings()
    }

    func openMicrophoneSettings() {
        open("x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone")
    }

    func openAccessibilitySettings() {
        open("x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")
    }

    private func open(_ urlString: String) {
        if let url = URL(string: urlString) { NSWorkspace.shared.open(url) }
    }

    /// While onboarding is visible, poll so the UI reflects grants made in
    /// System Settings without the user restarting the app.
    func startPolling() {
        pollTimer?.invalidate()
        pollTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        }
    }

    func stopPolling() {
        pollTimer?.invalidate()
        pollTimer = nil
    }
}
