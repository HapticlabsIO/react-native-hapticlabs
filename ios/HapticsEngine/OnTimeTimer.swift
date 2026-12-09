// HapticlabsIO/swift-haptics-engine v0.1.0, copied by scripts/vendor-hapticlabs-player.sh: change it there, not here.

import Dispatch
import Foundation

/// Runs an action on the main actor once a delay passed, on time, unless cancelled or released
/// before.
///
/// Unlike `Task.sleep` and `DispatchQueue.asyncAfter`, whose wake-ups the system may delay by a
/// share of the wait to save power: on an iPhone 8, a 10 s `Task.sleep` ended 0.5–0.6 s late. So
/// players and views that time things with playbacks wait with it.
public final class OnTimeTimer {
    private let source: DispatchSourceTimer

    /// - Parameter delay: In seconds. Runs `action` right away if it's 0 or less
    public init(after delay: TimeInterval, _ action: @escaping @MainActor () -> Void) {
        source = DispatchSource.makeTimerSource(flags: .strict, queue: .main)
        source.schedule(deadline: .now() + max(delay, 0), leeway: .nanoseconds(0))
        source.setEventHandler {
            MainActor.assumeIsolated(action)
        }
        source.resume()
    }

    /// Doesn't run the action, unless it ran already.
    public func cancel() {
        source.cancel()
    }

    deinit {
        source.cancel()
    }
}
