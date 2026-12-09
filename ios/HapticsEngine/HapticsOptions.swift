// HapticlabsIO/swift-haptics-engine v0.1.0, copied by scripts/vendor-hapticlabs-player.sh: change it there, not here.

import Foundation

/// What `HapticsOptions.audioDurationScale` stays within: how far `AVAudioPlayer.rate` stretches
/// audio
let audioDurationScales: ClosedRange<Double> = 0.5...2

/// How a playback plays the haptics: scaled, from where it seeks to.
struct HapticsOptions: Equatable, Sendable {
    /// Where the playback starts, in seconds of the playback, whose haptics and audio
    /// `durationScale` stretched
    var seek: TimeInterval
    /// What the intensity of each event is multiplied with, up to full scale
    var amplitudeScale: Double
    /// What's added to the sharpness of the haptics, from -1 to 1. It stays from 0 to 1
    var frequencyOffset: Double
    /// What the durations are multiplied with, which stretches the haptics in time
    var durationScale: Double

    static let fromTheStart = HapticsOptions(seek: 0, amplitudeScale: 1, frequencyOffset: 0, durationScale: 1)

    /// What the duration of the media's audio is multiplied with, keeping its pitch:
    /// `durationScale`, within `audioDurationScales`. Beyond them, the audio and the haptics drift
    /// apart
    var audioDurationScale: Double {
        clamped(durationScale, to: audioDurationScales)
    }
}

/// How a playback plays.
struct PlaybackOptions: Equatable, Sendable {
    var haptics: HapticsOptions
    /// What the volume of the media's audio is multiplied with, from 0 to 1
    var audioVolume: Float
}
