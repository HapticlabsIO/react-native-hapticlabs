// HapticlabsIO/swift-haptics-engine v0.1.0, copied by scripts/vendor-hapticlabs-player.sh: change it there, not here.

import Foundation

/// What a haptic file plays.
public struct HapticMetadata: Equatable, Sendable {
    /// The media the haptic file links, in the order they start, each as an http(s) URL, an
    /// absolute path in the filesystem or a path in the app's resources. Empty if it links none
    public let mediaPaths: [String]
    /// How long the haptic file plays in seconds: until both its haptics and its media end
    public let duration: TimeInterval
    /// Whether any of the media has audio. False without media, or if it can't be read
    public let referencesAudio: Bool
    /// Whether any of the media has video. False without media, or if it can't be read
    public let referencesVideo: Bool

    public init(mediaPaths: [String], duration: TimeInterval, referencesAudio: Bool, referencesVideo: Bool) {
        self.mediaPaths = mediaPaths
        self.duration = duration
        self.referencesAudio = referencesAudio
        self.referencesVideo = referencesVideo
    }

    /// The first of `mediaPaths`, or nil if there is none
    public var mediaPath: String? {
        mediaPaths.first
    }
}
