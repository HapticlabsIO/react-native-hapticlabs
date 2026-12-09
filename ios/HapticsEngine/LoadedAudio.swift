// HapticlabsIO/swift-haptics-engine v0.1.0, copied by scripts/vendor-hapticlabs-player.sh: change it there, not here.

import Foundation

/// The audio of a media clip, extracted to play along with the haptics.
struct LoadedAudio: Equatable, Sendable {
    let clip: MediaClip
    /// The audio as a WAV file
    let file: URL
    /// What the clip's link sets the volume to, from 0 to `fullVolume`
    let linkVolume: Float
    /// How long the audio in `file` lasts, in seconds
    let fileDuration: TimeInterval

    /// - Returns: When the clip starts in a playback playing with `options`, in seconds of the
    ///   playback
    func start(playing options: HapticsOptions) -> TimeInterval {
        clip.start * options.durationScale
    }

    /// - Returns: When the clip ends in a playback playing with `options`, in seconds of the
    ///   playback: where its audio, stretched as far as `audioDurationScales` go, ends, or where
    ///   the clip cuts it off
    func end(playing options: HapticsOptions) -> TimeInterval {
        let cutoff = (clip.duration ?? .infinity) * options.durationScale
        return start(playing: options) + min(fileDuration * options.audioDurationScale, cutoff)
    }

    /// - Returns: The volume the audio plays at in a playback with `audioVolume`, from 0 to 1
    func volume(playing audioVolume: Float) -> Float {
        linkVolume * Float(clip.volume) * audioVolume
    }

    /// - Returns: The event that plays the audio in a Core Haptics pattern that starts with a
    ///   playback playing with `options`, or nil where Core Haptics can't play it so: where
    ///   `durationScale` stretches the audio and where the clip cuts it off, as its players play
    ///   the audio of a file as it is, and where the playback starts after the clip does, as they
    ///   play nothing of audio that started before them
    func coreHapticsEvent(playing options: PlaybackOptions) -> CoreHapticsAudioEvent? {
        let haptics = options.haptics
        let start = start(playing: haptics)
        guard haptics.durationScale == 1, start >= haptics.seek, (clip.duration ?? .infinity) >= fileDuration else {
            return nil
        }
        return CoreHapticsAudioEvent(file: file, time: start - haptics.seek, volume: volume(playing: options.audioVolume))
    }
}

/// An event of a Core Haptics pattern that plays all of the audio of a media clip.
struct CoreHapticsAudioEvent: Equatable, Sendable {
    /// The audio as a WAV file
    var file: URL
    /// Seconds since the start of the pattern
    var time: TimeInterval
    /// From 0 to 1
    var volume: Float
}
