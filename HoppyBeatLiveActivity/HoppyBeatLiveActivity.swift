import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

@main
struct HoppyBeatWidgets: WidgetBundle {
    var body: some Widget {
        HoppyBeatLiveActivity()
    }
}

/// Hoppy on the Lock Screen and in the Dynamic Island while the beat plays in the background.
/// Live Activities can't animate in time with the music, so this shows what's playing and
/// offers a Stop button; the beat itself is in your ears.
struct HoppyBeatLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: BeatActivityAttributes.self) { context in
            LockScreenBeatView(state: context.state, startedAt: context.attributes.startedAt)
                .activityBackgroundTint(Pond.water)
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            let state = context.state
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    FrogView(size: 52, hat: state.hat)
                        .padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    BPMLabel(bpm: state.bpm, size: 30)
                        .padding(.trailing, 4)
                }
                DynamicIslandExpandedRegion(.center) {
                    VStack(spacing: 2) {
                        Text("\(state.speedEmoji) \(state.speedName)")
                            .font(.kid(20))
                            .foregroundStyle(.white)
                        Text("\(state.kitEmoji) \(state.kitName)")
                            .font(.kid(14, .bold))
                            .foregroundStyle(.white.opacity(0.7))
                    }
                    .lineLimit(1)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack(spacing: 12) {
                        LilyPads(count: state.beatsPerBar, size: 12)
                        Spacer(minLength: 0)
                        PlayingTimer(since: context.attributes.startedAt)
                            .foregroundStyle(.white.opacity(0.7))
                        StopButton()
                    }
                    .padding(.horizontal, 4)
                    .padding(.top, 4)
                }
            } compactLeading: {
                FrogView(size: 24, hat: state.hat)
            } compactTrailing: {
                Text("\(state.bpm)")
                    .font(.kid(15))
                    .monospacedDigit()
                    .foregroundStyle(Pond.frog)
                    .contentTransition(.numericText(value: Double(state.bpm)))
            } minimal: {
                FrogView(size: 22, hat: state.hat)
            }
            .keylineTint(Pond.frog)
        }
    }
}

private enum Pond {
    static let water = Color(hex: 0x0E4A5E)
    static let frog = Color(hex: 0x8FE36A)
    static let pad = Color(hex: 0x5DBB4A)
    static let flower = Color(hex: 0xFF8FB1)
    static let stop = Color(hex: 0xFF6B6B)
}

private struct LockScreenBeatView: View {
    let state: BeatActivityAttributes.ContentState
    let startedAt: Date

    var body: some View {
        HStack(spacing: 14) {
            FrogView(size: 64, hat: state.hat)
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("\(state.speedEmoji) \(state.speedName)")
                        .font(.kid(20))
                    BPMLabel(bpm: state.bpm, size: 20)
                }
                HStack(spacing: 10) {
                    LilyPads(count: state.beatsPerBar, size: 11)
                    Text("\(state.kitEmoji) \(state.kitName)")
                        .font(.kid(14, .bold))
                        .foregroundStyle(.white.opacity(0.75))
                }
                PlayingTimer(since: startedAt)
                    .foregroundStyle(.white.opacity(0.6))
            }
            .lineLimit(1)
            .foregroundStyle(.white)
            Spacer(minLength: 0)
            StopButton()
        }
        .padding(16)
    }
}

private struct BPMLabel: View {
    let bpm: Int
    let size: CGFloat

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 3) {
            Text("\(bpm)")
                .font(.kid(size))
                .monospacedDigit()
                .foregroundStyle(Pond.frog)
                .contentTransition(.numericText(value: Double(bpm)))
            Text("BPM")
                .font(.kid(size * 0.45, .bold))
                .foregroundStyle(.white.opacity(0.6))
        }
    }
}

/// One pad per beat in the bar; beat 1 is the pink flower pad, like on the pond.
private struct LilyPads: View {
    let count: Int
    let size: CGFloat

    var body: some View {
        HStack(spacing: size * 0.4) {
            ForEach(0..<max(1, count), id: \.self) { i in
                Circle()
                    .fill(i == 0 ? Pond.flower : Pond.pad)
                    .frame(width: size, height: size)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("\(count) beats")
    }
}

/// Counts up on its own; the system redraws it without any updates from the app.
private struct PlayingTimer: View {
    let since: Date

    var body: some View {
        Label {
            Text(timerInterval: since...Date.distantFuture, countsDown: false)
                .monospacedDigit()
                .frame(maxWidth: 56, alignment: .leading)
        } icon: {
            Image(systemName: "timer")
        }
        .font(.kid(13, .bold))
        .labelStyle(.titleAndIcon)
    }
}

private struct StopButton: View {
    var body: some View {
        Button(intent: StopBeatIntent()) {
            Image(systemName: "stop.fill")
                .font(.system(size: 18, weight: .heavy))
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .background(Circle().fill(Pond.stop))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Stop the beat")
    }
}
