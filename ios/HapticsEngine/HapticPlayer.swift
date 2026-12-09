// HapticlabsIO/swift-haptics-engine v0.1.0, copied by scripts/vendor-hapticlabs-player.sh: change it there, not here.

#if canImport(AVFoundation) && canImport(CoreHaptics)
import AVFoundation
import CoreHaptics
import Foundation

/// Plays haptic files of a format on iOS, with the media they link.
///
/// The haptics play with Core Haptics, which mixes the patterns of a file, and those of files
/// playing together, whichever player of the app plays them. Media, such as a video's audio, plays
/// along with the haptics, from where `play` seeks to, see `MediaClip`. `play` scales the haptics,
/// and stretches the media's audio along with them.
///
/// Media audio is extracted into WAV files, which are kept on disk across app restarts. Call
/// `clearCache()` to delete them.
///
/// Players of formats inherit from this class, such as `HapticlabsPlayer` for .ahap files. Call
/// them from the main actor. All of the app's players share one engine, so files are loaded once
/// for the whole app.
@MainActor
open class HapticPlayer: NSObject {
    /// The format of the files the player plays
    public let format: HapticFormat

    /// - Parameter format: The format of the files the player plays. Players of the same format
    ///   share the files they preload
    public nonisolated init(format: HapticFormat) {
        self.format = format
        super.init()
    }

    /// Whether the device plays haptics. Where it doesn't, such as on an iPad, the media's audio
    /// plays alone
    public var supportsHaptics: Bool {
        HapticEngine.shared.supportsHaptics
    }

    /// Whether the haptics of all the app's players are silent. Playbacks go on meanwhile, and
    /// what plays along, such as the media's audio, plays on
    public var isHapticsMuted: Bool {
        get { HapticEngine.shared.isHapticsMuted }
        set { HapticEngine.shared.isHapticsMuted = newValue }
    }

    /// Whether the media audio of all the app's players is silent. Playbacks go on meanwhile, and
    /// the haptics play on
    public var isAudioMuted: Bool {
        get { HapticEngine.shared.isAudioMuted }
        set { HapticEngine.shared.isAudioMuted = newValue }
    }

    /// Preloads a haptic file for low-latency playback.
    ///
    /// Loads it in the background, extracting its media's audio first unless that's on disk
    /// already. Keeps what it loaded in memory until `unload(path:)` or `unloadAll()`, along with
    /// Core Haptics players made for it, so that `play` with the default `seek`, scales and
    /// `audioVolume` starts without making them. Starts the engine they play on, which stops
    /// again after a while idle.
    ///
    /// Core Haptics holds about 4 MB of media audio at once, across the app. Whenever a preload or
    /// a playback needs room for its audio, the players kept the longest are released first. Their
    /// file stays preloaded, and plays as if not preloaded the next time, after which its players
    /// are kept again.
    ///
    /// - Parameters:
    ///   - path: The path to the haptic file. Can be an absolute path in the filesystem or a path
    ///     in the app's resources
    ///   - completion: Called once the load is done, from then on `play` starts right away unless
    ///     the file was unloaded meanwhile. Right away if it's preloaded already
    public func preload(path: String, completion: @escaping @MainActor () -> Void = {}) {
        HapticEngine.shared.preload(LoadKey(format: format, path: path), completion: completion)
    }

    /// Plays a haptic file.
    ///
    /// Plays right away if it's preloaded. Otherwise, loads it in the background first, like
    /// `preload(path:)`, without keeping it in memory. Seeking or scaling a preloaded file turns
    /// its haptics into patterns in the background first.
    ///
    /// The scales and the offset change the haptics. `durationScale` also stretches the media's
    /// audio, keeping its pitch, by 0.5 to 2: beyond that, the audio and the haptics drift apart.
    /// The media otherwise plays as it is.
    ///
    /// - Parameters:
    ///   - path: The path to the haptic file. Can be an absolute path in the filesystem or a path
    ///     in the app's resources
    ///   - seek: Where to start playing, in seconds after the start, in the playback's time, where
    ///     `durationScale` stretched the haptics and the audio. Haptics and audio that started
    ///     before then play from there on, except transients, which can't start part-way through.
    ///     0 or more
    ///   - amplitudeScale: What to multiply the intensity of each event of the haptics with, up to
    ///     full scale. 0 or more
    ///   - frequencyOffset: What to add to the sharpness of the haptics, from -1 to 1. It stays
    ///     from 0 to 1
    ///   - durationScale: What to multiply the durations of the haptics with, such as 2 to play
    ///     them half as fast. More than 0. Transients stay transients. Stretches the media's audio
    ///     too, by 0.5 to 2
    ///   - audioVolume: The volume of the media's audio, from 0 for silence to 1 for the volume the
    ///     file and its links set
    ///   - onStart: Called when the playback starts, unless it's aborted before. Start what plays
    ///     along with it here, such as the media's video, to keep it in sync
    ///   - completion: Called when the playback is complete or aborted
    /// - Returns: A closure that aborts the playback
    /// - Precondition: The parameters are within their ranges
    @discardableResult
    public func play(
        path: String,
        seek: TimeInterval = 0,
        amplitudeScale: Double = 1,
        frequencyOffset: Double = 0,
        durationScale: Double = 1,
        audioVolume: Double = 1,
        onStart: @escaping @MainActor (PlaybackStart) -> Void = { _ in },
        completion: @escaping @MainActor () -> Void
    ) -> @MainActor () -> Void {
        precondition(seek.isFinite && seek >= 0, "seek must be 0 or more: \(seek)")
        precondition(amplitudeScale.isFinite && amplitudeScale >= 0, "amplitudeScale must be 0 or more: \(amplitudeScale)")
        precondition((-1...1).contains(frequencyOffset), "frequencyOffset must be from -1 to 1: \(frequencyOffset)")
        precondition(durationScale.isFinite && durationScale > 0, "durationScale must be more than 0: \(durationScale)")
        precondition((0...1).contains(audioVolume), "audioVolume must be from 0 to 1: \(audioVolume)")
        let options = PlaybackOptions(
            haptics: HapticsOptions(seek: seek, amplitudeScale: amplitudeScale, frequencyOffset: frequencyOffset, durationScale: durationScale),
            audioVolume: Float(audioVolume)
        )
        return HapticEngine.shared.play(LoadKey(format: format, path: path), with: options, onStart: onStart, completion: completion)
    }

    /// Unloads a haptic file previously loaded with `preload(path:)`. Its cached files stay on
    /// disk.
    ///
    /// - Parameter path: The path the file was preloaded with
    public func unload(path: String) {
        HapticEngine.shared.unload(LoadKey(format: format, path: path))
    }

    /// Unloads all files of the player's format previously loaded with `preload(path:)`. Their
    /// cached files stay on disk. The files of the app's players of other formats stay loaded.
    public func unloadAll() {
        HapticEngine.shared.unloadAll(of: format)
    }

    /// Deletes the audio extracted from media from disk, in the background: that of all the app's
    /// players, which share the cache.
    ///
    /// First unloads the files preloaded with it and cancels preloads in progress. These files
    /// extract their media's audio again when they play or preload next.
    public func clearCache() {
        HapticEngine.shared.clearCache()
    }

    /// Gets what a haptic file plays, in the background.
    ///
    /// Reads the file and the metadata of its media, which streams a little of media at URLs.
    ///
    /// - Parameters:
    ///   - path: The path to the haptic file. Can be an absolute path in the filesystem or a path
    ///     in the app's resources
    ///   - completion: Called with the metadata, or with nil if the file can't be read
    public func getMetadata(path: String, completion: @escaping @MainActor (HapticMetadata?) -> Void) {
        HapticEngine.shared.getMetadata(LoadKey(format: format, path: path), completion: completion)
    }
}

/// What a haptic file is loaded by: its path and its format.
struct LoadKey: Hashable, Sendable {
    let format: HapticFormat
    let path: String

    static func == (lhs: LoadKey, rhs: LoadKey) -> Bool {
        lhs.format.name == rhs.format.name && lhs.path == rhs.path
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(format.name)
        hasher.combine(path)
    }
}

/// The app's engine, which loads and plays for all of its players.
@MainActor
final class HapticEngine {
    static let shared = HapticEngine()

    private static let cacheDirectoryName = "hapticlabsHapticsEngineCache"

    private let loader: HapticLoader
    /// Plays haptics without the app's audio session. Nil on devices without haptics
    private let hapticEngine: CHHapticEngine?
    /// Plays the media audio that Core Haptics can play, together with the haptics. Made once a
    /// playback has such audio, as it uses the app's audio session
    private var mediaAudioEngine: CHHapticEngine?

    private var preloaded: [LoadKey: PlayableHaptics] = [:]
    private var preloading: [LoadKey: Preload] = [:]
    /// Players of the preloaded files that aren't playing, made to play them with
    /// `keptPlayersOptions(of:)`, so that their playbacks start without making them
    private var keptPlayers = KeptPlayers<LoadKey, CoreHapticsPlayers>(holdsAudio: { !$0.audio.isEmpty })
    /// The playbacks that haven't completed, to mute
    private var playbacks: [Playback] = []
    /// The audio files, as a playback plays them together, that Core Haptics couldn't hold while
    /// it held no other audio. They play on `AVAudioPlayer`s, rather than releasing kept players in
    /// vain again
    private var audioCoreHapticsCantHold: Set<[URL]> = []

    /// The last of the loads and cache changes, which run one after another
    private var lastBackgroundTask: Task<Void, Never>?

    var supportsHaptics: Bool {
        hapticEngine != nil
    }

    var isHapticsMuted: Bool {
        get { hapticEngine?.isMutedForHaptics ?? false }
        set {
            hapticEngine?.isMutedForHaptics = newValue
            mediaAudioEngine?.isMutedForHaptics = newValue
        }
    }

    var isAudioMuted = false {
        didSet {
            mediaAudioEngine?.isMutedForAudio = isAudioMuted
            playbacks.forEach { $0.isAudioMuted = isAudioMuted }
        }
    }

    private init() {
        let fileManager = FileManager.default
        let cachesDirectory = fileManager.urls(for: .cachesDirectory, in: .userDomainMask).first ?? fileManager.temporaryDirectory
        loader = HapticLoader(
            renderCache: RenderCache(
                rootDirectory: cachesDirectory.appendingPathComponent(Self.cacheDirectoryName),
                version: HapticLoader.renderVersion
            ),
            resourcesDirectory: Bundle.main.resourceURL ?? Bundle.main.bundleURL
        )
        hapticEngine = makeHapticEngine()
        releaseKeptPlayers(onResetOf: hapticEngine)
        runInBackground { $0.dropStaleFiles() }
    }

    /// See `HapticPlayer.preload`
    func preload(_ key: LoadKey, completion: @escaping @MainActor () -> Void) {
        if preloaded[key] != nil {
            logger.warning("Tried to preload an already preloaded \(key.format.name, privacy: .public) file: \(key.path, privacy: .public). Call unload(path:) first.")
            completion()
            return
        }
        if let preload = preloading[key] {
            logger.warning("Tried to preload an already preloading \(key.format.name, privacy: .public) file: \(key.path, privacy: .public). Call unload(path:) first.")
            preload.completions.append(completion)
            return
        }

        let preload = Preload(completion: completion)
        preloading[key] = preload
        loadInBackground(key) { playable in
            // Otherwise unloaded while loading
            if self.preloading[key] === preload {
                self.preloading[key] = nil
                self.preloaded[key] = playable
                self.keepPlayers(of: playable, for: key)
            }
            preload.completions.forEach { $0() }
        }
    }

    /// See `HapticPlayer.play`
    func play(
        _ key: LoadKey,
        with options: PlaybackOptions,
        onStart: @escaping @MainActor (PlaybackStart) -> Void,
        completion: @escaping @MainActor () -> Void
    ) -> @MainActor () -> Void {
        var playback: Playback?
        playback = Playback(onStart: onStart, completion: { [weak self] in
            self?.playbacks.removeAll { $0 === playback }
            completion()
        }, isAudioMuted: isAudioMuted)
        guard let playback else {
            return {}
        }
        playbacks.append(playback)
        if let preloadedHaptics = preloaded[key] {
            start(playback, of: preloadedHaptics, preloadedFor: key, with: options)
        } else {
            loadInBackground(key, playing: options.haptics) { self.start(playback, of: $0, preloadedFor: nil, with: options) }
        }
        return playback.abort
    }

    /// See `HapticPlayer.unload`
    func unload(_ key: LoadKey) {
        let wasPreloading = preloading.removeValue(forKey: key) != nil
        keptPlayers.release { $0 == key }
        if preloaded.removeValue(forKey: key) == nil && !wasPreloading {
            logger.warning("Tried to unload a non-loaded \(key.format.name, privacy: .public) file: \(key.path, privacy: .public)")
        }
    }

    /// See `HapticPlayer.unloadAll`
    func unloadAll(of format: HapticFormat) {
        preloading = preloading.filter { $0.key.format.name != format.name }
        preloaded = preloaded.filter { $0.key.format.name != format.name }
        keptPlayers.release { $0.format.name == format.name }
    }

    /// See `HapticPlayer.clearCache`
    func clearCache() {
        // Audio is only ever extracted from media into the cache
        for (key, playable) in preloaded where !playable.loaded.audio.isEmpty {
            unload(key)
        }
        // They may load files that are about to be deleted
        preloading.removeAll()
        audioCoreHapticsCantHold.removeAll()
        runInBackground { $0.clearCache() }
    }

    /// See `HapticPlayer.getMetadata`
    func getMetadata(_ key: LoadKey, completion: @escaping @MainActor (HapticMetadata?) -> Void) {
        let loader = self.loader
        Task {
            // Not in line with loads, so that reading metadata doesn't wait for them
            let metadata = await Task.detached { () -> HapticMetadata? in
                do {
                    return try await loader.metadata(of: key.path, of: key.format)
                } catch {
                    logger.error("Failed to read the metadata of \(key.format.name, privacy: .public) file \(key.path, privacy: .public): \(String(describing: error), privacy: .public)")
                    return nil
                }
            }.value
            completion(metadata)
        }
    }

    /// Starts `playback` of `playable` with `options`. Unless `playable` was loaded for the
    /// haptics `options` play, turns its haptics into patterns in the background first, as that
    /// may take a while.
    ///
    /// - Parameter key: The key `playable` is preloaded for, whose kept players the playback
    ///   plays on if they play what it does. Nil if it isn't preloaded
    private func start(_ playback: Playback, of playable: PlayableHaptics, preloadedFor key: LoadKey?, with options: PlaybackOptions) {
        let play = { (patterns: PreparedPatterns) in
            playback.start(
                playable,
                options: options,
                players: { self.startedPlayers(of: patterns, playing: playable, preloadedFor: key, with: options) },
                giveBack: { self.giveBack($0, of: playable, preloadedFor: key) }
            )
        }
        if playable.loaded.hapticsOptions == options.haptics {
            play(playable.hapticPatterns)
            return
        }
        let patterns = playable.loaded.content.patterns
        Task {
            let playing = await Task.detached { patterns.map { $0.playing(options.haptics) } }.value
            play(PreparedPatterns(playing))
        }
    }

    /// - Returns: Players of `patterns`, which play `playable` with `options`, on a started engine:
    ///   those kept for `key` if they play what the playback does, otherwise new ones. Nil if the
    ///   haptics can't play
    private func startedPlayers(
        of patterns: PreparedPatterns,
        playing playable: PlayableHaptics,
        preloadedFor key: LoadKey?,
        with options: PlaybackOptions
    ) -> CoreHapticsPlayers? {
        let audio = playable.loaded.coreHapticsAudio(playing: options)
        let kept = key.flatMap { keptPlayers.take(for: $0, where: { $0.play(options.haptics, along: audio) }) }
        if let players = kept ?? makePlayers(of: patterns, playingAlong: audio, as: options.haptics), started(players.engine) {
            return players
        }
        // The media audio engine didn't start, so the haptics play without it, and the audio on
        // AVAudioPlayers
        guard !audio.isEmpty, let players = makePlayers(of: patterns, playingAlong: [:], as: options.haptics), started(players.engine) else {
            return nil
        }
        return players
    }

    /// - Returns: Players of `patterns`, which play the haptics as `hapticsOptions` play them, not
    ///   started yet: on the media audio engine along with `audio`, releasing kept players while
    ///   Core Haptics has no room for the audio, or else on the haptics-only engine, without the
    ///   audio. Nil if there are none
    private func makePlayers(
        of patterns: PreparedPatterns,
        playingAlong audio: [Int: CoreHapticsAudioEvent],
        as hapticsOptions: HapticsOptions
    ) -> CoreHapticsPlayers? {
        let audioEvents = audio.sorted { $0.key < $1.key }.map(\.value)
        let audioFiles = audioEvents.map(\.file)
        if !audio.isEmpty, !audioCoreHapticsCantHold.contains(audioFiles), let mediaAudioEngine = madeMediaAudioEngine() {
            do {
                let audioPatterns = try patterns.coreHapticsPatterns(playingAlong: audioEvents)
                let players = try keptPlayers.making { try makeAdvancedPlayers(of: audioPatterns, on: mediaAudioEngine) }
                return CoreHapticsPlayers(players: players, engine: mediaAudioEngine, hapticsOptions: hapticsOptions, audio: audio)
            } catch {
                // Making released all kept players that hold audio, so unless playbacks hold some,
                // it doesn't fit even alone
                if !playbacks.contains(where: \.holdsCoreHapticsAudio) {
                    audioCoreHapticsCantHold.insert(audioFiles)
                }
                logger.info("Core Haptics can't play the media audio, so another player plays it: \(String(describing: error), privacy: .public)")
            }
        }
        guard let hapticEngine, !patterns.coreHapticsPatterns.isEmpty else {
            return nil
        }
        do {
            let players = try makeAdvancedPlayers(of: patterns.coreHapticsPatterns, on: hapticEngine)
            return CoreHapticsPlayers(players: players, engine: hapticEngine, hapticsOptions: hapticsOptions, audio: [:])
        } catch {
            logger.error("Failed to play the haptics: \(String(describing: error), privacy: .public)")
            return nil
        }
    }

    /// Keeps players made for `key`'s preloaded `playable`, unless Core Haptics can't hold their
    /// audio, and starts the engine they play on.
    private func keepPlayers(of playable: PlayableHaptics, for key: LoadKey) {
        let options = Self.keptPlayersOptions(of: playable)
        let audio = playable.loaded.coreHapticsAudio(playing: options)
        guard let players = makePlayers(of: playable.hapticPatterns, playingAlong: audio, as: options.haptics) else {
            return
        }
        if players.audio == audio {
            keptPlayers.keep(players, for: key)
        }
        // Without waiting: starting takes up to some 150 ms, which the first playback then needn't
        // wait for. Auto-shutdown stops it once it idles
        players.engine.start { @Sendable error in
            if let error {
                logger.error("Failed to start the haptic engine: \(String(describing: error), privacy: .public)")
            }
        }
    }

    /// Keeps `players` of a completed playback of `playable` if `playable` is still preloaded for
    /// `key` and they play it like kept players do. Otherwise, or if players are kept for `key`
    /// already, releases them.
    private func giveBack(_ players: CoreHapticsPlayers, of playable: PlayableHaptics, preloadedFor key: LoadKey?) {
        guard let key, preloaded[key] === playable else {
            return
        }
        let options = Self.keptPlayersOptions(of: playable)
        if players.play(options.haptics, along: playable.loaded.coreHapticsAudio(playing: options)) {
            keptPlayers.keep(players, for: key)
        }
    }

    /// - Returns: How the kept players of the preloaded `playable` play it: as loaded, at the
    ///   full volume of its audio, as `play` does by default
    private static func keptPlayersOptions(of playable: PlayableHaptics) -> PlaybackOptions {
        PlaybackOptions(haptics: playable.loaded.hapticsOptions, audioVolume: 1)
    }

    /// Releases all kept players once `engine` resets, as Core Haptics then needs new ones.
    private func releaseKeptPlayers(onResetOf engine: CHHapticEngine?) {
        // Sendable, so that it doesn't inherit the main actor: Core Haptics calls it on another queue
        engine?.resetHandler = { @Sendable [weak self] in
            Task { @MainActor in
                self?.keptPlayers.release { _ in true }
            }
        }
    }

    /// - Returns: `mediaAudioEngine`, which it makes unless it's made, or nil on devices without
    ///   haptics or if it can't be made
    private func madeMediaAudioEngine() -> CHHapticEngine? {
        if mediaAudioEngine == nil && hapticEngine != nil {
            mediaAudioEngine = makeMediaAudioEngine()
            mediaAudioEngine?.isMutedForHaptics = isHapticsMuted
            mediaAudioEngine?.isMutedForAudio = isAudioMuted
            releaseKeptPlayers(onResetOf: mediaAudioEngine)
        }
        return mediaAudioEngine
    }

    /// Loads the haptic file of `key` in the background, like `runInBackground(_:then:)`, and
    /// passes it to `onLoaded`. Files that fail to load play nothing.
    ///
    /// - Parameter hapticsOptions: How the haptic patterns of the loaded file play the haptics
    private func loadInBackground(
        _ key: LoadKey,
        playing hapticsOptions: HapticsOptions = .fromTheStart,
        onLoaded: @escaping @MainActor (PlayableHaptics) -> Void
    ) {
        runInBackground({ loader -> LoadedHaptics in
            do {
                return try await loader.load(key.path, of: key.format, playing: hapticsOptions)
            } catch {
                logger.error("Failed to load \(key.format.name, privacy: .public) file \(key.path, privacy: .public): \(String(describing: error), privacy: .public)")
                return LoadedHaptics.empty
            }
        }, then: { onLoaded(PlayableHaptics($0)) })
    }

    /// Runs `task` off the main actor after the tasks run before it, and passes its result to
    /// `onDone` on the main actor. So that the cache isn't cleared while files are rendered into
    /// it, tasks run one after another.
    private func runInBackground<Result: Sendable>(
        _ task: @escaping @Sendable (HapticLoader) async -> Result,
        then onDone: @escaping @MainActor (Result) -> Void = { _ in }
    ) {
        let loader = self.loader
        let previousTask = lastBackgroundTask
        lastBackgroundTask = Task {
            await previousTask?.value
            onDone(await Task.detached { await task(loader) }.value)
        }
    }
}

/// A load started by `HapticEngine.preload(_:completion:)`, with the completions waiting for it.
@MainActor
private final class Preload {
    var completions: [@MainActor () -> Void]

    init(completion: @escaping @MainActor () -> Void) {
        completions = [completion]
    }
}

/// - Returns: An engine for media audio along with haptics, on the app's audio session, like
///   `AVAudioPlayer`, so that the session's category applies to all media audio, such as
///   `.playback` to play on silent. Nil if it can't be made
private func makeMediaAudioEngine() -> CHHapticEngine? {
    do {
        #if os(macOS)
        let mediaAudioEngine = try CHHapticEngine()
        #else
        let mediaAudioEngine = try CHHapticEngine(audioSession: .sharedInstance())
        #endif
        // Each playback starts it again
        mediaAudioEngine.isAutoShutdownEnabled = true
        return mediaAudioEngine
    } catch {
        logger.error("Failed to create the engine for media audio: \(String(describing: error), privacy: .public)")
        return nil
    }
}

/// - Returns: An engine for haptics only, or nil if the device has no haptics
private func makeHapticEngine() -> CHHapticEngine? {
    guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else {
        return nil
    }
    do {
        let hapticEngine = try CHHapticEngine()
        // Without the app's audio session, which the media audio engine uses
        hapticEngine.playsHapticsOnly = true
        // Each playback starts it again
        hapticEngine.isAutoShutdownEnabled = true
        return hapticEngine
    } catch {
        logger.error("Failed to create the haptic engine: \(String(describing: error), privacy: .public)")
        return nil
    }
}
#endif
