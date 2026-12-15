import ActivityKit
import AppIntents
import Foundation

/// The Live Activity shown on the Lock Screen and in the Dynamic Island while the beat plays.
/// Compiled into both the app (which starts and updates it) and the widget extension (which draws it).
struct BeatActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var bpm: Int
        var beatsPerBar: Int
        var speedEmoji: String
        var speedName: String
        var kitEmoji: String
        var kitName: String
        var hat: String?
    }

    /// When this run started, for the "playing for" timer.
    var startedAt: Date
}

/// The Stop button in the Live Activity. A `LiveActivityIntent` always runs in the app's process,
/// so it can stop the real metronome.
struct StopBeatIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Stop the Beat"
    static var isDiscoverable = false

    func perform() async throws -> some IntentResult {
        if await !BeatRemote.stop() {
            // Nothing is playing, so this activity is left over from an earlier run (crash or
            // force quit). Just clear it away.
            for activity in Activity<BeatActivityAttributes>.activities {
                await activity.end(nil, dismissalPolicy: .immediate)
            }
        }
        return .result()
    }
}

/// Lets the Live Activity's buttons reach the app's `BeatModel` without the widget extension
/// knowing about it. The app installs the handler; in the extension it stays `nil`.
@MainActor
enum BeatRemote {
    /// Stops the beat; returns `false` if nothing was playing.
    static var onStop: (() -> Bool)?

    static func stop() -> Bool {
        onStop?() ?? false
    }
}
