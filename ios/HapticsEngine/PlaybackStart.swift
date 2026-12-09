// HapticlabsIO/swift-haptics-engine v0.1.0, copied by scripts/vendor-hapticlabs-player.sh: change it there, not here.

import Foundation

/// When a playback started, so that what plays along with it, such as the video of its media, can
/// follow it. See `HapticPlayer.play`.
public struct PlaybackStart: Equatable, Sendable {
    /// The time of the host time clock (`CMClockGetHostTimeClock()`), in seconds, at which the start
    /// of the playback played, or would have, had it not been sought past
    public let hostTime: TimeInterval
    /// How fast the media plays, more than 0: 1 unless `durationScale` stretched its audio
    public let mediaRate: Double

    public init(hostTime: TimeInterval, mediaRate: Double) {
        self.hostTime = hostTime
        self.mediaRate = mediaRate
    }

    /// - Returns: Where in the media the playback is at `time` of the host time clock, in seconds
    public func mediaPosition(atHostTime time: TimeInterval) -> TimeInterval {
        (time - hostTime) * mediaRate
    }
}
