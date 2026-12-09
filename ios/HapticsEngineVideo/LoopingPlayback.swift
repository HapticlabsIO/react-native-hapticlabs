// HapticlabsIO/swift-haptics-engine v0.1.0, copied by scripts/vendor-hapticlabs-player.sh: change it there, not here.

// Under a condition, so that apps can compile these sources into the module of the engine's
// sources, such as React Native and Flutter plugins do
#if canImport(HapticsEngine)
import HapticsEngine
#endif
import Foundation

#if canImport(AVFoundation) && canImport(CoreHaptics)
import CoreMedia

public extension HapticPlayer {
    /// Plays a haptic file on repeat, with `member` playing along, such as a `HapticVideoView` that
    /// shows the video of the file's media. Each round plays the file like `play(path:seek:...)`,
    /// and lasts until both its playback and `member` ended, as far as `member` knows its
    /// `duration` by then. The next round then plays both from the start. Preload the file, or each
    /// round loads it before it starts.
    ///
    /// - Parameters:
    ///   - seek: Where the first round starts, as `play(path:seek:...)` takes it. The others start
    ///     from the start
    ///   - member: What plays along with each round. Aborting leaves it as it is, so stop it in
    ///     `completion`, such as with `HapticVideoView.pause()`
    ///   - onStart: Called when each round starts
    ///   - completion: Called once the loop is aborted
    ///   - The others: See `play(path:seek:...)`
    /// - Returns: A closure that aborts the loop
    /// - Precondition: The parameters are within the ranges of `play(path:seek:...)`
    @discardableResult
    func playLooping(
        path: String,
        seek: TimeInterval = 0,
        amplitudeScale: Double = 1,
        frequencyOffset: Double = 0,
        durationScale: Double = 1,
        audioVolume: Double = 1,
        along member: PlaysAlong,
        onStart: @escaping @MainActor (PlaybackStart) -> Void = { _ in },
        completion: @escaping @MainActor () -> Void
    ) -> @MainActor () -> Void {
        let loop = LoopingPlayback(
            member: member,
            now: { CMClockGetTime(CMClockGetHostTimeClock()).seconds },
            playRound: { [self] seek, onStart, completion in
                play(
                    path: path, seek: seek, amplitudeScale: amplitudeScale, frequencyOffset: frequencyOffset,
                    durationScale: durationScale, audioVolume: audioVolume, onStart: onStart, completion: completion
                )
            },
            onStart: onStart,
            completion: completion
        )
        loop.play(from: seek)
        return loop.abort
    }
}
#endif

/// Plays rounds of a playback on repeat with a member playing along, see
/// `HapticPlayer.playLooping`. It's alive while it plays, held by the round it plays or waits for.
@MainActor
final class LoopingPlayback {
    /// Plays a round from `seek`, and returns what aborts it, like `HapticPlayer.play`
    typealias PlayRound = @MainActor (
        _ seek: TimeInterval,
        _ onStart: @escaping @MainActor (PlaybackStart) -> Void,
        _ completion: @escaping @MainActor () -> Void
    ) -> @MainActor () -> Void

    /// How long a round lasts at least, in seconds, so that rounds in which nothing plays, such as
    /// of a file that can't be read along with a member of unknown duration, don't keep the main
    /// actor busy
    static let minimumRoundDuration: TimeInterval = 0.1

    private let member: PlaysAlong
    /// The time of the clock of `PlaybackStart.hostTime` now, in seconds
    private let now: @MainActor () -> TimeInterval
    private let playRound: PlayRound
    private let onStart: @MainActor (PlaybackStart) -> Void
    /// Nil once aborted
    private var completion: (@MainActor () -> Void)?
    /// Aborts the playback of the round while it plays
    private var abortRound: (@MainActor () -> Void)?
    /// Waits for the member to end once the playback of the round did
    private var roundEnd: OnTimeTimer?

    init(
        member: PlaysAlong,
        now: @escaping @MainActor () -> TimeInterval,
        playRound: @escaping PlayRound,
        onStart: @escaping @MainActor (PlaybackStart) -> Void,
        completion: @escaping @MainActor () -> Void
    ) {
        self.member = member
        self.now = now
        self.playRound = playRound
        self.onStart = onStart
        self.completion = completion
    }

    /// Plays a round from `seek`.
    func play(from seek: TimeInterval) {
        var start: PlaybackStart?
        var isRoundComplete = false
        let abort = playRound(seek, { [self] playbackStart in
            start = playbackStart
            member.playAlong(playbackStart)
            onStart(playbackStart)
        }, { [self] in
            isRoundComplete = true
            abortRound = nil
            // Unless the loop was aborted, which aborts the round
            if completion != nil {
                playNextRound(after: start)
            }
        })
        // Unless the round completed at once
        if !isRoundComplete {
            abortRound = abort
        }
    }

    /// Stops playing and completes, unless it did already.
    func abort() {
        guard let completion else {
            return
        }
        self.completion = nil
        roundEnd?.cancel()
        roundEnd = nil
        abortRound?()
        abortRound = nil
        completion()
    }

    /// Plays the next round from the start once the member ended too.
    ///
    /// - Parameter start: When the round's playback started, nil if it didn't
    private func playNextRound(after start: PlaybackStart?) {
        var end = (start?.hostTime ?? now()) + Self.minimumRoundDuration
        if let start, let duration = member.duration {
            end = max(end, start.hostTime + duration / start.mediaRate)
        }
        let delay = end - now()
        guard delay > 0 else {
            play(from: 0)
            return
        }
        roundEnd = OnTimeTimer(after: delay) { [self] in
            roundEnd = nil
            play(from: 0)
        }
    }
}
