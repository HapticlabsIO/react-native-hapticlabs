// HapticlabsIO/swift-haptics-engine v0.1.0, copied by scripts/vendor-hapticlabs-player.sh: change it there, not here.

#if canImport(AVFoundation) && canImport(CoreHaptics)
import AVFoundation
import CoreHaptics

/// Haptic patterns, prepared for Core Haptics.
struct PreparedPatterns {
    let patterns: [HapticPattern]
    /// `patterns` for Core Haptics, or none if it rejects one
    let coreHapticsPatterns: [CHHapticPattern]

    init(_ patterns: [HapticPattern]) {
        self.patterns = patterns
        do {
            coreHapticsPatterns = try patterns.map { try $0.coreHapticsPattern() }
        } catch {
            logger.error("Failed to create the haptic patterns: \(String(describing: error), privacy: .public)")
            coreHapticsPatterns = []
        }
    }

    /// - Returns: `coreHapticsPatterns`, the first of which plays `audio` along, or a pattern of
    ///   `audio` alone if there are none, so that no other player plays it
    /// - Throws: If Core Haptics rejects the pattern with the audio
    func coreHapticsPatterns(playingAlong audio: [CoreHapticsAudioEvent]) throws -> [CHHapticPattern] {
        let first = coreHapticsPatterns.isEmpty ? HapticPattern(events: []) : patterns[0]
        return try [first.coreHapticsPattern(playingAlong: audio)] + coreHapticsPatterns.dropFirst()
    }
}

/// A loaded haptic file with what plays it.
@MainActor
final class PlayableHaptics {
    let loaded: LoadedHaptics
    /// The haptics as `loaded.hapticsOptions` play them
    let hapticPatterns: PreparedPatterns
    /// Players prepared to play each of `loaded.audio`, by its index, which playbacks take and
    /// give back. One per audio to begin with, so that the first playback starts right away
    private var idleAudioPlayers: [Int: [AVAudioPlayer]] = [:]

    /// Prepares `loaded` to play, leaving out what can't be prepared.
    init(_ loaded: LoadedHaptics) {
        self.loaded = loaded
        hapticPatterns = PreparedPatterns(loaded.patterns)
        for index in loaded.audio.indices {
            if let player = makeAudioPlayer(for: index) {
                idleAudioPlayers[index] = [player]
            }
        }
    }

    /// - Returns: A player prepared to play `loaded.audio[index]`, which no other playback plays
    ///   on, or nil if its audio can't be played
    func takeAudioPlayer(for index: Int) -> AVAudioPlayer? {
        idleAudioPlayers[index]?.popLast() ?? makeAudioPlayer(for: index)
    }

    /// Takes back a player from `takeAudioPlayer(for:)` once its playback is done with it.
    func giveBack(_ player: AVAudioPlayer, for index: Int) {
        player.stop()
        player.currentTime = 0
        player.prepareToPlay()
        idleAudioPlayers[index, default: []].append(player)
    }

    private func makeAudioPlayer(for index: Int) -> AVAudioPlayer? {
        let audio = loaded.audio[index]
        do {
            let player = try AVAudioPlayer(contentsOf: audio.file)
            // Before preparing, so that playbacks can stretch the audio
            player.enableRate = true
            player.prepareToPlay()
            return player
        } catch {
            logger.error("Failed to prepare the audio \(audio.file.path, privacy: .public): \(String(describing: error), privacy: .public)")
            return nil
        }
    }
}

/// Core Haptics players of the haptic patterns of a playback, with the media audio that the first
/// of them plays along.
struct CoreHapticsPlayers {
    let players: [CHHapticPatternPlayer]
    /// The engine they're made on
    let engine: CHHapticEngine
    /// How the patterns they play play the haptics
    let hapticsOptions: HapticsOptions
    /// The media audio that the first of them plays along, by its index in `LoadedHaptics.audio`
    let audio: [Int: CoreHapticsAudioEvent]

    /// - Returns: Whether they play the haptics as `hapticsOptions` play them, along with `audio`
    func play(_ hapticsOptions: HapticsOptions, along audio: [Int: CoreHapticsAudioEvent]) -> Bool {
        self.hapticsOptions == hapticsOptions && self.audio == audio
    }

    /// Stops them where they are.
    func stop() {
        for player in players {
            try? player.stop(atTime: CHHapticTimeImmediate)
        }
    }
}

/// A playback of a haptic file, which completes once: when it ends or is aborted.
@MainActor
final class Playback {
    private let onStart: @MainActor (PlaybackStart) -> Void
    private var completion: (@MainActor () -> Void)?
    /// The Core Haptics players of the haptics, and of the media audio Core Haptics plays, until
    /// the playback completes and gives them back with `giveBack`
    private var hapticPlayers: CoreHapticsPlayers?
    private var giveBack: (@MainActor (CoreHapticsPlayers) -> Void)?
    private var playable: PlayableHaptics?
    /// The audio players taken from `playable`, with the volume each plays at unless muted
    private var audio: [(player: AVAudioPlayer, index: Int, volume: Float)] = []
    private var timers: [OnTimeTimer] = []

    /// Whether Core Haptics plays some of the media's audio, which counts towards what it holds
    var holdsCoreHapticsAudio: Bool {
        !(hapticPlayers?.audio.isEmpty ?? true)
    }

    /// Whether the media's audio that `AVAudioPlayer`s play is silent. The engine that plays media
    /// audio mutes the rest
    var isAudioMuted: Bool {
        didSet {
            for (player, _, volume) in audio {
                player.volume = isAudioMuted ? 0 : volume
            }
        }
    }

    init(onStart: @escaping @MainActor (PlaybackStart) -> Void, completion: @escaping @MainActor () -> Void, isAudioMuted: Bool) {
        self.onStart = onStart
        self.completion = completion
        self.isAudioMuted = isAudioMuted
    }

    /// Plays `playable` with `options`, unless the playback is aborted, and completes after its
    /// duration.
    ///
    /// The haptics play on Core Haptics players, the first of which may play media audio along,
    /// on one clock with the haptics. `AVAudioPlayer`s play the rest of the audio, and all of it if
    /// the players can't start.
    ///
    /// - Parameters:
    ///   - makePlayers: Returns the players of the haptics as `options` play them, on a started
    ///     engine, or nil if the haptics can't play. Not called if the playback is aborted already
    ///   - giveBack: Takes back the players that started, once the playback completes
    func start(
        _ playable: PlayableHaptics,
        options: PlaybackOptions,
        players makePlayers: () -> CoreHapticsPlayers?,
        giveBack: @escaping @MainActor (CoreHapticsPlayers) -> Void
    ) {
        guard completion != nil else {
            return
        }
        self.playable = playable
        if let players = makePlayers() {
            do {
                for player in players.players {
                    // Not at a time ahead: Core Haptics drops what a player would start less than
                    // about 50 ms ahead, haptics and audio alike, while it plays all of what it
                    // starts immediately
                    try player.start(atTime: CHHapticTimeImmediate)
                }
                hapticPlayers = players
                self.giveBack = giveBack
            } catch {
                logger.error("Failed to play the haptics: \(String(describing: error), privacy: .public)")
                players.stop()
            }
        }
        let start = CMClockGetTime(CMClockGetHostTimeClock()).seconds

        let seek = options.haptics.seek
        let coreHapticsAudio = hapticPlayers?.audio ?? [:]
        let audioDurationScale = options.haptics.audioDurationScale
        for index in playable.loaded.playedAudio(playing: options.haptics) where coreHapticsAudio[index] == nil {
            let loadedAudio = playable.loaded.audio[index]
            guard let player = playable.takeAudioPlayer(for: index) else {
                continue
            }
            let clipStart = loadedAudio.start(playing: options.haptics)
            let clipEnd = loadedAudio.end(playing: options.haptics)
            let volume = loadedAudio.volume(playing: options.audioVolume)
            player.rate = Float(1 / audioDurationScale)
            player.volume = isAudioMuted ? 0 : volume
            audio.append((player, index, volume))
            player.currentTime = max(seek - clipStart, 0) / audioDurationScale
            player.play(atTime: player.deviceCurrentTime + max(clipStart - seek, 0))
            // Where the clip is cut off before its audio ends
            if clipEnd < clipStart + loadedAudio.fileDuration * audioDurationScale {
                timers.append(OnTimeTimer(after: clipEnd - seek) { player.stop() })
            }
        }
        onStart(PlaybackStart(hostTime: start - seek, mediaRate: 1 / audioDurationScale))
        let duration = playable.loaded.duration(playing: options.haptics)
        timers.append(OnTimeTimer(after: duration) { self.complete() })
    }

    /// Stops playing and completes.
    func abort() {
        hapticPlayers?.stop()
        complete()
    }

    private func complete() {
        timers.forEach { $0.cancel() }
        timers = []
        if let hapticPlayers {
            giveBack?(hapticPlayers)
        }
        hapticPlayers = nil
        giveBack = nil
        for (player, index, _) in audio {
            playable?.giveBack(player, for: index)
        }
        audio = []
        let completion = self.completion
        self.completion = nil
        completion?()
    }
}

/// - Returns: Whether `hapticEngine` runs, which it starts unless it does
func started(_ hapticEngine: CHHapticEngine) -> Bool {
    do {
        try hapticEngine.start()
        return true
    } catch {
        logger.error("Failed to start the haptic engine: \(String(describing: error), privacy: .public)")
        return false
    }
}

/// - Returns: Players of `patterns`, not started yet. The engine needn't run
/// - Throws: If Core Haptics can't play them, such as their audio if it doesn't fit in what Core
///   Haptics holds
func makeAdvancedPlayers(of patterns: [CHHapticPattern], on hapticEngine: CHHapticEngine) throws -> [CHHapticPatternPlayer] {
    // Advanced players, as the curves of Hapticlabs Studio's exports jump where what they play
    // meets, and on newer iPhones (iPhone 16, iOS 26.5) the standard player then stops applying
    // the curve to the events that start later, playing them louder or lower than they should
    try patterns.map { try hapticEngine.makeAdvancedPlayer(with: $0) }
}
#endif
