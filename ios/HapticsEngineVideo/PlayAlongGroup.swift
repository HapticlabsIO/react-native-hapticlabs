// HapticlabsIO/swift-haptics-engine v0.1.0, copied by scripts/vendor-hapticlabs-player.sh: change it there, not here.

// Under a condition, so that apps can compile these sources into the module of the engine's
// sources, such as React Native and Flutter plugins do
#if canImport(HapticsEngine)
import HapticsEngine
#endif
import Foundation

/// Something that plays along with playbacks of haptic files, such as a `HapticVideoView`.
@MainActor
public protocol PlaysAlong: AnyObject {
    /// How long it plays, in seconds of its media, such as the length of a video, once that's
    /// known. Nil while it isn't, and by default.
    var duration: TimeInterval? { get }

    /// Plays from where the playback that started at `start` is, and on along with it, in place of
    /// what it played along with before.
    func playAlong(_ start: PlaybackStart)

    /// Stops playing along and goes back to the start.
    func rewind()
}

public extension PlaysAlong {
    var duration: TimeInterval? {
        nil
    }
}

/// Plays its members along with the latest playback passed to `playAlong(_:)`, such as the views
/// that show the video of the playbacks that show one. A member added while that playback plays
/// joins it from where it is.
@MainActor
public final class PlayAlongGroup {
    /// A playback that the members play along with
    private final class Playing {
        let start: PlaybackStart

        init(start: PlaybackStart) {
            self.start = start
        }
    }

    private var members: [PlaysAlong] = []
    private var playing: Playing?

    public init() {}

    /// Adds `member`, which the group keeps until `remove(_:)`.
    public func add(_ member: PlaysAlong) {
        guard !members.contains(where: { $0 === member }) else {
            return
        }
        members.append(member)
        if let playing {
            member.playAlong(playing.start)
        }
    }

    public func remove(_ member: PlaysAlong) {
        members.removeAll { $0 === member }
    }

    /// Plays the members along with the playback that started at `start`, such as from
    /// `HapticPlayer.play`'s `onStart`.
    ///
    /// - Returns: What rewinds the members once that playback ended, unless a later one started
    ///   meanwhile
    public func playAlong(_ start: PlaybackStart) -> @MainActor () -> Void {
        let playing = Playing(start: start)
        self.playing = playing
        members.forEach { $0.playAlong(start) }
        return { [weak self] in
            guard let self, self.playing === playing else {
                return
            }
            self.playing = nil
            self.members.forEach { $0.rewind() }
        }
    }
}
