import SwiftUI

// The recording HUD: a floating glass capsule that appears near the bottom center
// of the screen while dictating. It cross fades between three states:
//   idle/appearing : a small "Murmur" pill
//   listening      : a live waveform reacting to the mic, "Listening"
//   transcribing   : the waveform collapses into a shimmer, "Transcribing"
//
// Matches the redesign spec: dusk indigo gradient, soft glass, rounded type.

struct RecordingHUD: View {
    let state: PipelineState
    let level: Float

    var body: some View {
        HStack(spacing: Theme.Space.md) {
            switch state {
            case .recording:
                statusDot(color: Theme.Palette.warning, pulsing: true)
                Waveform(level: level)
                    .frame(width: 130, height: 22)
                Text("Listening")
                    .font(Theme.Font.label(13))
                    .foregroundStyle(.white)
            case .transcribing:
                TranscribingShimmer()
                    .frame(width: 130, height: 22)
                Text("Transcribing")
                    .font(Theme.Font.label(13))
                    .foregroundStyle(.white.opacity(0.9))
            default:
                Image(systemName: "mic.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.9))
                Text("Murmur")
                    .font(Theme.Font.label(13))
                    .foregroundStyle(.white.opacity(0.9))
            }
        }
        .padding(.horizontal, Theme.Space.lg)
        .padding(.vertical, Theme.Space.md)
        .background(
            Capsule(style: .continuous)
                .fill(Theme.hudGradient)
                .overlay(
                    Capsule(style: .continuous)
                        .fill(.white.opacity(0.06))
                )
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(.white.opacity(0.18), lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.28), radius: 22, x: 0, y: 12)
        )
        .animation(.easeInOut(duration: 0.2), value: hudCaseID)
    }

    // A stable identifier so animations trigger only on real state transitions.
    private var hudCaseID: Int {
        switch state {
        case .idle: return 0
        case .recording: return 1
        case .transcribing: return 2
        case .error: return 3
        }
    }

    private func statusDot(color: Color, pulsing: Bool) -> some View {
        Circle()
            .fill(color)
            .frame(width: 8, height: 8)
            .modifier(PulseModifier(active: pulsing))
    }
}

// MARK: Live waveform

private struct Waveform: View {
    let level: Float
    private let barCount = 22

    // A gentle per bar phase so the bars do not all move identically.
    @State private var phase: Double = 0

    var body: some View {
        TimelineView(.animation(minimumInterval: 0.05)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            HStack(spacing: 3) {
                ForEach(0..<barCount, id: \.self) { i in
                    Capsule()
                        .fill(.white.opacity(0.9))
                        .frame(width: 3, height: barHeight(i, t: t))
                }
            }
        }
    }

    private func barHeight(_ i: Int, t: Double) -> CGFloat {
        let base: CGFloat = 4
        let maxH: CGFloat = 22
        // Combine live level with a soft traveling sine so it feels alive even at
        // steady volume.
        let wobble = (sin(t * 6 + Double(i) * 0.7) + 1) / 2  // 0...1
        let amp = CGFloat(level) * 0.75 + 0.1
        let h = base + maxH * amp * CGFloat(0.35 + 0.65 * wobble)
        return min(maxH, max(base, h))
    }
}

// MARK: Transcribing shimmer

private struct TranscribingShimmer: View {
    @State private var x: CGFloat = -1

    var body: some View {
        GeometryReader { geo in
            RoundedRectangle(cornerRadius: 3)
                .fill(.white.opacity(0.25))
                .frame(height: 6)
                .frame(maxHeight: .infinity)
                .overlay(
                    RoundedRectangle(cornerRadius: 3)
                        .fill(
                            LinearGradient(
                                colors: [.clear, .white.opacity(0.9), .clear],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: geo.size.width * 0.4, height: 6)
                        .offset(x: x * geo.size.width)
                        .frame(maxHeight: .infinity)
                )
                .clipShape(RoundedRectangle(cornerRadius: 3))
                .onAppear {
                    withAnimation(.linear(duration: 1.1).repeatForever(autoreverses: false)) {
                        x = 1
                    }
                }
        }
    }
}

// MARK: Pulse

private struct PulseModifier: ViewModifier {
    let active: Bool
    @State private var on = false

    func body(content: Content) -> some View {
        content
            .opacity(active ? (on ? 1 : 0.35) : 1)
            .onAppear {
                guard active else { return }
                withAnimation(.easeInOut(duration: 0.7).repeatForever(autoreverses: true)) {
                    on = true
                }
            }
    }
}
