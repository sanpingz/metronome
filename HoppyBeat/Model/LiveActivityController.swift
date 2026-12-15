import ActivityKit
import UIKit

/// Starts, updates and ends the Lock Screen / Dynamic Island activity for a metronome run.
@MainActor
final class LiveActivityController {
    private typealias BeatActivity = Activity<BeatActivityAttributes>

    private var activity: BeatActivity?
    private var pending: BeatActivityAttributes.ContentState?
    private var flush: Task<Void, Never>?

    init() {
        // Left over from a run that ended without cleanup (crash, force quit, Xcode stop).
        Self.endAll()
        NotificationCenter.default.addObserver(forName: UIApplication.willTerminateNotification,
                                               object: nil, queue: .main) { _ in
            // Force-quitting while the beat plays stops the sound, so the activity must go too.
            // Termination doesn't wait for async work; hold on briefly so the end is delivered.
            let done = DispatchSemaphore(value: 0)
            Task.detached {
                for activity in BeatActivity.activities {
                    await activity.end(nil, dismissalPolicy: .immediate)
                }
                done.signal()
            }
            _ = done.wait(timeout: .now() + 1)
        }
    }

    /// Must be called while the app is in the foreground (ActivityKit refuses otherwise).
    func start(_ state: BeatActivityAttributes.ContentState) {
        end()
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        do {
            activity = try BeatActivity.request(
                attributes: BeatActivityAttributes(startedAt: .now),
                content: ActivityContent(state: state, staleDate: nil))
        } catch {
            print("Live Activity failed to start: \(error)")
        }
    }

    /// Coalesces rapid changes (holding the tempo buttons fires ~12 per second) into one update.
    func update(_ state: BeatActivityAttributes.ContentState) {
        guard activity != nil else { return }
        pending = state
        guard flush == nil else { return }
        flush = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(250))
            guard let self, !Task.isCancelled else { return }
            self.flush = nil
            guard let state = self.pending, let activity = self.activity else { return }
            self.pending = nil
            await activity.update(ActivityContent(state: state, staleDate: nil))
        }
    }

    func end() {
        flush?.cancel()
        flush = nil
        pending = nil
        guard let activity else { return }
        self.activity = nil
        Task { await activity.end(nil, dismissalPolicy: .immediate) }
    }

    private static func endAll() {
        for activity in BeatActivity.activities {
            Task { await activity.end(nil, dismissalPolicy: .immediate) }
        }
    }
}
