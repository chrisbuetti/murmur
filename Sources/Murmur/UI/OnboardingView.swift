import SwiftUI

// First launch onboarding. A simple stepped wizard so a non technical user goes
// from "just installed" to "ready to dictate" without ever opening a terminal:
//   1. Welcome
//   2. Grant microphone
//   3. Grant accessibility
//   4. Choose and download a Whisper model (with progress)
//   5. Done
//
// The window polls permission status so checkmarks update live while the user is
// in System Settings.

struct OnboardingView: View {
    @EnvironmentObject var permissions: PermissionsManager
    @EnvironmentObject var models: ModelManager
    @EnvironmentObject var settings: AppSettings

    var onFinish: () -> Void

    @State private var step = 0
    @State private var pickedModel: WhisperModel = .small
    @State private var micAttempted = false
    @State private var accessibilityAttempted = false

    private let lastStep = 4

    var body: some View {
        VStack(spacing: 0) {
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(32)

            Divider()
            footer
                .padding(16)
        }
        .frame(width: 560, height: 460)
        .onAppear { permissions.startPolling() }
        .onDisappear { permissions.stopPolling() }
    }

    // MARK: Steps

    @ViewBuilder
    private var content: some View {
        switch step {
        case 0: welcome
        case 1: microphoneStep
        case 2: accessibilityStep
        case 3: modelStep
        default: doneStep
        }
    }

    private var welcome: some View {
        VStack(spacing: 16) {
            Image(systemName: "mic.circle.fill")
                .font(.system(size: 64))
                .foregroundStyle(.tint)
            Text("Welcome to Murmur")
                .font(.largeTitle.bold())
            Text("Free, local voice to text. Hold a key, talk, and your words appear in whatever app you are using. Everything runs on your Mac.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .frame(maxWidth: 400)
            Text("Let us get you set up. It takes about a minute.")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
    }

    private var microphoneStep: some View {
        PermissionStep(
            icon: "mic.fill",
            title: "Microphone access",
            description: "Murmur listens only while you hold the dictation hotkey. Audio is transcribed on your Mac and then discarded.",
            status: permissions.microphone,
            primaryTitle: "Allow microphone",
            primaryAction: {
                micAttempted = true
                permissions.requestMicrophone()
            },
            settingsAction: {
                micAttempted = true
                permissions.openMicrophoneSettings()
            }
        )
    }

    private var accessibilityStep: some View {
        PermissionStep(
            icon: "keyboard",
            title: "Accessibility access",
            description: "This lets Murmur type the transcribed text into the app you are focused on. Toggle Murmur on in the list that opens. If it still shows as not granted here, that is fine: it takes effect when you continue. You can move on.",
            status: permissions.accessibility,
            primaryTitle: "Open Accessibility settings",
            primaryAction: {
                accessibilityAttempted = true
                permissions.requestAccessibility()
            },
            settingsAction: {
                accessibilityAttempted = true
                permissions.openAccessibilitySettings()
            }
        )
    }

    private var modelStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label("Choose a transcription model", systemImage: "cpu")
                .font(.title2.bold())
            Text("Bigger models are more accurate but slower and larger. Small is a good starting point. You can add or change models later in Settings.")
                .foregroundStyle(.secondary)

            Picker("Model", selection: $pickedModel) {
                ForEach(WhisperModel.allCases) { Text($0.label).tag($0) }
            }
            .pickerStyle(.radioGroup)

            let state = models.downloads[pickedModel]
            if models.isInstalled(pickedModel) {
                Label("Installed and ready", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            } else if let state, state.isDownloading {
                VStack(alignment: .leading, spacing: 6) {
                    ProgressView(value: state.progress)
                    Text("Downloading… \(Int(state.progress * 100))%")
                        .font(.caption).foregroundStyle(.secondary)
                }
            } else {
                Button("Download \(pickedModel.rawValue)") {
                    models.download(pickedModel)
                }
                .buttonStyle(.borderedProminent)
                if let err = state?.error {
                    Text(err).font(.caption).foregroundStyle(.red)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var doneStep: some View {
        VStack(spacing: 16) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 64))
                .foregroundStyle(.green)
            Text("You are ready")
                .font(.largeTitle.bold())
            Text("Hold the right Option key, speak, then release. Your words will be typed into whatever app you are using. Find Murmur in your menu bar to change settings any time.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .frame(maxWidth: 420)
        }
    }

    // MARK: Footer

    private var footer: some View {
        HStack {
            if step > 0 && step < lastStep {
                Button("Back") { step -= 1 }
            }
            Spacer()
            StepDots(current: step, total: lastStep + 1)
            Spacer()
            Button(primaryLabel) { advance() }
                .buttonStyle(.borderedProminent)
                .disabled(!canAdvance)
                .keyboardShortcut(.defaultAction)
        }
    }

    private var primaryLabel: String {
        switch step {
        case 0: return "Get started"
        case lastStep: return "Start using Murmur"
        default: return "Continue"
        }
    }

    // Gate progress on the requirement for each step. Permission steps can also
    // advance once the user has opened System Settings to grant them, because a
    // freshly granted accessibility permission is not always reflected in the
    // running process until the next launch. We do not want to trap the user.
    private var canAdvance: Bool {
        switch step {
        case 1: return permissions.microphone == .granted || micAttempted
        case 2: return permissions.accessibility == .granted || accessibilityAttempted
        case 3: return models.isInstalled(pickedModel)
        default: return true
        }
    }

    private func advance() {
        if step == 3 {
            settings.model = pickedModel   // remember what they downloaded
        }
        if step >= lastStep {
            onFinish()
        } else {
            step += 1
        }
    }
}

// A reusable permission step with a live status badge.
private struct PermissionStep: View {
    let icon: String
    let title: String
    let description: String
    let status: PermissionsManager.Status
    let primaryTitle: String
    let primaryAction: () -> Void
    let settingsAction: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label(title, systemImage: icon)
                .font(.title2.bold())
            Text(description)
                .foregroundStyle(.secondary)

            HStack(spacing: 8) {
                switch status {
                case .granted:
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                    Text("Granted").foregroundStyle(.green)
                case .denied:
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.orange)
                    Text("Not granted yet")
                case .notDetermined:
                    Image(systemName: "circle.dashed")
                    Text("Waiting for permission")
                }
            }
            .font(.callout)

            HStack {
                Button(primaryTitle, action: primaryAction)
                    .buttonStyle(.borderedProminent)
                Button("Open System Settings", action: settingsAction)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct StepDots: View {
    let current: Int
    let total: Int
    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<total, id: \.self) { i in
                Circle()
                    .fill(i == current ? Color.accentColor : Color.secondary.opacity(0.3))
                    .frame(width: 7, height: 7)
            }
        }
    }
}
