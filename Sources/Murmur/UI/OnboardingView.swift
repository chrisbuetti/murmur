import SwiftUI

// First launch onboarding, redesigned to match the Murmur spec: a soft, airy
// wizard with the dusty indigo accent, rounded type, badge status chips, and a
// gated primary button. Five steps: welcome, microphone, accessibility, model
// download, done.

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
                .padding(Theme.Space.xxl)

            footer
                .padding(Theme.Space.lg)
                .background(Theme.Palette.surface)
                .overlay(Rectangle().fill(Theme.Palette.hairline).frame(height: 1), alignment: .top)
        }
        .frame(width: 560, height: 460)
        .background(Theme.Palette.surfaceRaised)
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
        VStack(spacing: Theme.Space.lg) {
            IconBadge(system: "mic.fill", size: 84)
            Text("Welcome to Murmur")
                .font(Theme.Font.display(28))
                .foregroundStyle(Theme.Palette.ink)
            Text("Free, local voice to text. Hold a key, talk, and your words appear in whatever app you are using. Everything runs on your Mac.")
                .font(Theme.Font.body(14))
                .multilineTextAlignment(.center)
                .foregroundStyle(Theme.Palette.inkMuted)
                .frame(maxWidth: 400)
            Text("Let us get you set up. It takes about a minute.")
                .font(Theme.Font.body(13))
                .foregroundStyle(Theme.Palette.inkFaint)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var microphoneStep: some View {
        PermissionStep(
            icon: "mic.fill",
            title: "Microphone access",
            description: "Murmur listens only while you hold the dictation hotkey. Audio is transcribed on your Mac and then discarded.",
            status: permissions.microphone,
            attempted: micAttempted,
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
            description: "This lets Murmur type the transcribed text into the app you are focused on. Toggle Murmur on in the list that opens. If it still shows as not granted here, that is fine: it takes effect when you continue.",
            status: permissions.accessibility,
            attempted: accessibilityAttempted,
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
        VStack(alignment: .leading, spacing: Theme.Space.lg) {
            HStack(spacing: Theme.Space.md) {
                IconBadge(system: "cpu", size: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Choose a transcription model")
                        .font(Theme.Font.title(18))
                        .foregroundStyle(Theme.Palette.ink)
                    Text("Small is a good starting point. You can change it later in Settings.")
                        .font(Theme.Font.body(12))
                        .foregroundStyle(Theme.Palette.inkMuted)
                }
            }

            VStack(spacing: 0) {
                ForEach(Array(WhisperModel.allCases.enumerated()), id: \.element) { idx, model in
                    ModelPickRow(model: model, selected: pickedModel == model) {
                        pickedModel = model
                    }
                    if idx < WhisperModel.allCases.count - 1 {
                        Divider().overlay(Theme.Palette.hairlineSoft)
                    }
                }
            }
            .background(Theme.Palette.card)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous))

            downloadArea
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var downloadArea: some View {
        let state = models.downloads[pickedModel]
        if models.isInstalled(pickedModel) {
            StatusChip(kind: .granted, text: "Installed and ready")
        } else if let state, state.isDownloading {
            VStack(alignment: .leading, spacing: 6) {
                ProgressView(value: state.progress)
                    .tint(Theme.Palette.indigo)
                Text("Downloading… \(Int(state.progress * 100))%")
                    .font(Theme.Font.body(12))
                    .foregroundStyle(Theme.Palette.inkMuted)
            }
        } else {
            HStack {
                PrimaryButton("Download \(pickedModel.rawValue)") {
                    models.download(pickedModel)
                }
                if let err = state?.error {
                    Text(err).font(Theme.Font.body(11)).foregroundStyle(Theme.Palette.warning)
                }
            }
        }
    }

    private var doneStep: some View {
        VStack(spacing: Theme.Space.lg) {
            ZStack {
                Circle().fill(Theme.Palette.successTint).frame(width: 84, height: 84)
                Image(systemName: "checkmark")
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.Palette.success)
            }
            Text("You are ready")
                .font(Theme.Font.display(28))
                .foregroundStyle(Theme.Palette.ink)
            Text("Hold the \(settings.pushToTalkKey.label) key, speak, then release. Your words will be typed into whatever app you are using. Find Murmur in your menu bar to change settings any time.")
                .font(Theme.Font.body(14))
                .multilineTextAlignment(.center)
                .foregroundStyle(Theme.Palette.inkMuted)
                .frame(maxWidth: 420)
            HStack(spacing: 6) {
                KeyCap(settings.pushToTalkKey.glyph)
                Text("hold to dictate")
                    .font(Theme.Font.body(12))
                    .foregroundStyle(Theme.Palette.inkFaint)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: Footer

    private var footer: some View {
        HStack {
            if step > 0 && step < lastStep {
                Button("Back") { step -= 1 }
                    .buttonStyle(.plain)
                    .font(Theme.Font.label(13))
                    .foregroundStyle(Theme.Palette.inkMuted)
            }
            Spacer()
            StepDots(current: step, total: lastStep + 1)
            Spacer()
            PrimaryButton(primaryLabel) { advance() }
                .disabled(!canAdvance)
                .opacity(canAdvance ? 1 : 0.5)
        }
    }

    private var primaryLabel: String {
        switch step {
        case 0: return "Get started"
        case lastStep: return "Start using Murmur"
        default: return "Continue"
        }
    }

    private var canAdvance: Bool {
        switch step {
        case 1: return permissions.microphone == .granted || micAttempted
        case 2: return permissions.accessibility == .granted || accessibilityAttempted
        case 3: return models.isInstalled(pickedModel)
        default: return true
        }
    }

    private func advance() {
        if step == 3 { settings.model = pickedModel }
        if step >= lastStep { onFinish() } else { step += 1 }
    }
}

// MARK: Reusable pieces

private struct IconBadge: View {
    let system: String
    let size: CGFloat
    var body: some View {
        ZStack {
            Circle().fill(Theme.Palette.indigoTint)
            Image(systemName: system)
                .font(.system(size: size * 0.42, weight: .semibold))
                .foregroundStyle(Theme.Palette.indigo)
        }
        .frame(width: size, height: size)
    }
}

private struct PermissionStep: View {
    let icon: String
    let title: String
    let description: String
    let status: PermissionsManager.Status
    let attempted: Bool
    let primaryTitle: String
    let primaryAction: () -> Void
    let settingsAction: () -> Void

    var body: some View {
        VStack(spacing: Theme.Space.lg) {
            IconBadge(system: icon, size: 64)
            Text(title)
                .font(Theme.Font.title(20))
                .foregroundStyle(Theme.Palette.ink)
            Text(description)
                .font(Theme.Font.body(13))
                .multilineTextAlignment(.center)
                .foregroundStyle(Theme.Palette.inkMuted)
                .frame(maxWidth: 420)

            statusChip

            HStack(spacing: Theme.Space.sm) {
                PrimaryButton(primaryTitle, action: primaryAction)
                Button("Open System Settings", action: settingsAction)
                    .buttonStyle(SecondaryButtonStyle())
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var statusChip: some View {
        Group {
            switch status {
            case .granted:
                StatusChip(kind: .granted, text: "Granted")
            case .denied, .notDetermined:
                if attempted {
                    // Settings was opened but the grant is not detected yet. Tell
                    // the truth: guide them to flip the toggle. We still allow
                    // Continue (ad hoc builds may not see a fresh grant until
                    // relaunch), but we do not pretend it is already done.
                    StatusChip(kind: .waiting, text: "Toggle Murmur on in the list")
                } else if status == .denied {
                    StatusChip(kind: .warning, text: "Not granted yet")
                } else {
                    StatusChip(kind: .waiting, text: "Waiting for permission")
                }
            }
        }
    }
}

private struct ModelPickRow: View {
    let model: WhisperModel
    let selected: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack {
                Image(systemName: selected ? "largecircle.fill.circle" : "circle")
                    .foregroundStyle(selected ? Theme.Palette.indigo : Theme.Palette.inkFaint)
                Text(model.shortName)
                    .font(Theme.Font.body(13))
                    .foregroundStyle(Theme.Palette.ink)
                Spacer()
                Text(model.sizeHint)
                    .font(Theme.Font.body(12))
                    .foregroundStyle(Theme.Palette.inkFaint)
            }
            .padding(.horizontal, Theme.Space.md)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

enum ChipKind { case granted, warning, waiting }

struct StatusChip: View {
    let kind: ChipKind
    let text: String

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .semibold))
            Text(text).font(Theme.Font.label(12))
        }
        .foregroundStyle(fg)
        .padding(.horizontal, Theme.Space.md)
        .padding(.vertical, 6)
        .background(Capsule().fill(bg))
    }

    private var symbol: String {
        switch kind {
        case .granted: return "checkmark.circle.fill"
        case .warning: return "exclamationmark.circle.fill"
        case .waiting: return "circle.dashed"
        }
    }
    private var fg: Color {
        switch kind {
        case .granted: return Theme.Palette.success
        case .warning: return Theme.Palette.warning
        case .waiting: return Theme.Palette.inkMuted
        }
    }
    private var bg: Color {
        switch kind {
        case .granted: return Theme.Palette.successTint
        case .warning: return Theme.Palette.warningTint
        case .waiting: return Theme.Palette.card
        }
    }
}

private struct KeyCap: View {
    let label: String
    init(_ label: String) { self.label = label }
    var body: some View {
        Text(label)
            .font(Theme.Font.mono(12))
            .foregroundStyle(Theme.Palette.inkSoft)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(Theme.Palette.card)
                    .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Theme.Palette.hairline))
            )
    }
}

private struct StepDots: View {
    let current: Int
    let total: Int
    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<total, id: \.self) { i in
                Circle()
                    .fill(i == current ? Theme.Palette.indigo : Theme.Palette.hairline)
                    .frame(width: 7, height: 7)
            }
        }
    }
}

// MARK: Buttons

struct PrimaryButton: View {
    let title: String
    let action: () -> Void
    init(_ title: String, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }
    var body: some View {
        Button(action: action) {
            Text(title)
                .font(Theme.Font.label(13))
                .foregroundStyle(.white)
                .padding(.horizontal, Theme.Space.lg)
                .padding(.vertical, Theme.Space.sm)
                .background(
                    RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous)
                        .fill(Theme.Palette.indigo)
                )
        }
        .buttonStyle(.plain)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.Font.label(13))
            .foregroundStyle(Theme.Palette.inkSoft)
            .padding(.horizontal, Theme.Space.lg)
            .padding(.vertical, Theme.Space.sm)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous)
                    .fill(Theme.Palette.card)
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous)
                            .strokeBorder(Theme.Palette.hairline)
                    )
            )
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}
