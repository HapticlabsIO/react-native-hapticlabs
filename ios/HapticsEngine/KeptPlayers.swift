// HapticlabsIO/swift-haptics-engine v0.1.0, copied by scripts/vendor-hapticlabs-player.sh: change it there, not here.

/// Players kept made for later playbacks, by key, oldest first: in the order they were kept.
///
/// Core Haptics holds only so much audio at once, across all the players of the app: about 4 MB
/// on an iPhone 8. Releasing a player frees its audio right away. So while there's no room for the
/// players that `making(_:)` makes, it releases kept players that hold audio, the oldest first.
struct KeptPlayers<Key: Hashable, Players> {
    private var kept: [(key: Key, players: Players)] = []
    private let holdsAudio: (Players) -> Bool

    /// - Parameter holdsAudio: Whether players hold audio, which releasing them makes room for
    init(holdsAudio: @escaping (Players) -> Bool) {
        self.holdsAudio = holdsAudio
    }

    /// Keeps `players` for `key`, as the newest, unless players are kept for `key` already.
    ///
    /// - Returns: Whether it keeps them
    @discardableResult
    mutating func keep(_ players: Players, for key: Key) -> Bool {
        guard !kept.contains(where: { $0.key == key }) else {
            return false
        }
        kept.append((key, players))
        return true
    }

    /// - Returns: The players kept for `key`, which it no longer keeps, if `isWanted` accepts them.
    ///   Otherwise nil, and they stay kept as they were
    mutating func take(for key: Key, where isWanted: (Players) -> Bool) -> Players? {
        guard let index = kept.firstIndex(where: { $0.key == key }), isWanted(kept[index].players) else {
            return nil
        }
        return kept.remove(at: index).players
    }

    /// Releases the players kept for the keys that `isReleased` accepts.
    mutating func release(where isReleased: (Key) -> Bool) {
        kept.removeAll { isReleased($0.key) }
    }

    /// - Returns: What `make` returns. While it throws, releases the oldest kept players that hold
    ///   audio and tries again
    /// - Throws: What `make` threw once no kept players hold audio
    mutating func making<Result>(_ make: () throws -> Result) rethrows -> Result {
        while true {
            do {
                return try make()
            } catch {
                guard let oldest = kept.firstIndex(where: { holdsAudio($0.players) }) else {
                    throw error
                }
                kept.remove(at: oldest)
            }
        }
    }
}
