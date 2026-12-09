// HapticlabsIO/swift-haptics-engine v0.1.0, copied by scripts/vendor-hapticlabs-player.sh: change it there, not here.

import Foundation

/// A haptic file that a `HapticFormat` decodes.
public struct HapticSource: Sendable {
    /// The content of the file
    public let bytes: Data
    /// The path of the file, absolute in the filesystem or in the app's resources, for logs
    public let path: String
    let location: FileLocation
    let resourcesDirectory: URL

    init(bytes: Data, location: FileLocation, resourcesDirectory: URL) {
        self.bytes = bytes
        path = location.path
        self.location = location
        self.resourcesDirectory = resourcesDirectory
    }

    /// A source for decoding a file read by other means, such as in the tests of a format.
    ///
    /// - Parameters:
    ///   - bytes: The content of the file
    ///   - path: The path of the file, absolute in the filesystem or in the app's resources, which
    ///     `readSibling(_:)` reads next to
    ///   - resourcesDirectory: Where paths in the app's resources start
    public init(bytes: Data, path: String, resourcesDirectory: URL) {
        self.init(bytes: bytes, location: fileLocation(of: path), resourcesDirectory: resourcesDirectory)
    }

    /// Reads a file that the haptic file refers to.
    ///
    /// - Parameter relativePath: The path of the file, relative to the directory of the haptic
    ///   file, in the app's resources or the filesystem like the haptic file
    /// - Throws: If the file can't be read
    public func readSibling(_ relativePath: String) throws -> Data {
        try Data(contentsOf: location.sibling(relativePath).url(in: resourcesDirectory))
    }
}

/// A format of haptic files, which a `HapticPlayer` plays files of.
///
/// Files are preloaded by their format's name, so all players of a format share what they
/// preload.
public protocol HapticFormat: Sendable {
    /// What the format is called in logs, such as ".ahap"
    var name: String { get }

    /// Decodes a haptic file into what plays. Called off the main actor.
    ///
    /// - Throws: If the file can't be decoded
    func decode(_ source: HapticSource) throws -> HapticContent
}

/// Media whose audio plays along with haptics.
public struct MediaClip: Equatable, Sendable {
    /// Where the media is: an http(s) URL, a file URL, an absolute path in the filesystem, or a
    /// path relative to the directory of the haptic file. An http(s) URL or a file URL may set a
    /// volume in its `hl_volume` query parameter, which `volume` multiplies
    public var link: String
    /// When the media starts, in seconds since the start of the haptics
    public var start: TimeInterval
    /// How long the media plays before it's cut off, in seconds. Nil to play all of it
    public var duration: TimeInterval?
    /// The volume of the media's audio, from 0 for silence to 1 for the audio as it is
    public var volume: Double

    /// - Parameters:
    ///   - start: 0 or more, else 0
    ///   - duration: 0 or more, else 0
    ///   - volume: From 0 to 1, else the closer of the two
    public init(link: String, start: TimeInterval = 0, duration: TimeInterval? = nil, volume: Double = 1) {
        self.link = link
        self.start = start.isFinite ? max(start, 0) : 0
        self.duration = duration.map { $0.isFinite ? max($0, 0) : 0 }
        self.volume = volume.isFinite ? clamped(volume, to: 0...1) : 1
    }
}

/// What a haptic file plays.
public struct HapticContent: Equatable, Sendable {
    /// The haptics, as patterns that play together
    public var patterns: [HapticPattern]
    /// The media whose audio plays along, each from its start
    public var media: [MediaClip]

    public init(patterns: [HapticPattern] = [], media: [MediaClip] = []) {
        self.patterns = patterns
        self.media = media
    }

    /// How long the haptics play, in seconds, as far as the patterns tell: until the last event
    /// ends. Core Haptics plays the release of a continuous event after that
    public var hapticsDuration: TimeInterval {
        patterns.map(\.duration).max() ?? 0
    }
}
