// HapticlabsIO/swift-haptics-engine v0.1.0, copied by scripts/vendor-hapticlabs-player.sh: change it there, not here.

#if canImport(AVFoundation) && canImport(CoreHaptics)
import AVFoundation
import CryptoKit
import UniformTypeIdentifiers

/// A haptic file loaded to play.
struct LoadedHaptics: Sendable {
    let content: HapticContent
    /// How `patterns` play the haptics
    let hapticsOptions: HapticsOptions
    /// The content's patterns as `hapticsOptions` play them
    let patterns: [HapticPattern]
    /// How long the haptics play unscaled, in seconds, as Core Haptics plays the content's
    /// patterns
    let hapticsDuration: TimeInterval
    /// The audio of the media that could be read, in the order of the content's media
    let audio: [LoadedAudio]

    /// What haptic files that can't be loaded play: nothing
    static let empty = LoadedHaptics(content: HapticContent(), hapticsOptions: .fromTheStart, patterns: [], hapticsDuration: 0, audio: [])

    /// - Returns: How long a playback playing the haptics with `options` lasts, in seconds: until
    ///   both the haptics and the audio end, like the duration of `HapticLoader.metadata(of:)`,
    ///   with the audio as extracted and stretched, minus where the playback starts
    func duration(playing options: HapticsOptions) -> TimeInterval {
        let audioEnd = audio.map { $0.end(playing: options) }.max() ?? 0
        return max(0, max(hapticsDuration * options.durationScale, audioEnd) - options.seek)
    }

    /// - Returns: The indices in `audio` of what a playback playing the haptics with `options`
    ///   plays: the audio that ends after where it starts
    func playedAudio(playing options: HapticsOptions) -> [Int] {
        audio.indices.filter { audio[$0].end(playing: options) > options.seek }
    }

    /// - Returns: The events by which Core Haptics plays what it can of the audio a playback with
    ///   `options` plays, by their indices in `audio`
    func coreHapticsAudio(playing options: PlaybackOptions) -> [Int: CoreHapticsAudioEvent] {
        var events: [Int: CoreHapticsAudioEvent] = [:]
        for index in playedAudio(playing: options.haptics) {
            events[index] = audio[index].coreHapticsEvent(playing: options)
        }
        return events
    }
}

/// Why media can't be played.
enum MediaError: Error {
    case noAudioTrack
    case unreadableAudioTrack
}

/// Turns haptic files into haptic patterns and audio, ready to play, and reads their metadata.
///
/// Audio extracted from media is rendered through `renderCache`, so each is extracted once. To
/// extract it, media at URLs is downloaded to a temporary file, which is deleted afterwards.
final class HapticLoader: Sendable {
    /// The version of how audio is extracted. Increase it whenever that changes, so that caches of
    /// older versions are dropped.
    static let renderVersion = 1

    /// How long servers of media may take to respond, in seconds
    private static let networkTimeout: TimeInterval = 5

    private let renderCache: RenderCache
    private let resourcesDirectory: URL
    private let urlSession: URLSession

    /// - Parameter resourcesDirectory: Where paths of haptic files and media in the app's
    ///   resources start
    init(renderCache: RenderCache, resourcesDirectory: URL) {
        self.renderCache = renderCache
        self.resourcesDirectory = resourcesDirectory
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = Self.networkTimeout
        urlSession = URLSession(configuration: configuration)
    }

    /// - Parameters:
    ///   - path: Path of the haptic file, absolute in the filesystem or in the app's resources
    ///   - format: The format of the file
    ///   - hapticsOptions: How the haptic patterns of the result play the haptics
    /// - Throws: If the file can't be read or decoded
    func load(_ path: String, of format: HapticFormat, playing hapticsOptions: HapticsOptions = .fromTheStart) async throws -> LoadedHaptics {
        let (content, media) = try contentAndMedia(at: path, of: format)
        var audio: [LoadedAudio] = []
        for (clip, linkedMedia) in media {
            if let extracted = await extractedAudio(of: linkedMedia.source) {
                audio.append(LoadedAudio(clip: clip, file: extracted.file, linkVolume: linkedMedia.volume, fileDuration: extracted.duration))
            }
        }
        return LoadedHaptics(
            content: content,
            hapticsOptions: hapticsOptions,
            patterns: content.patterns.map { $0.playing(hapticsOptions) },
            hapticsDuration: hapticsDuration(of: content),
            audio: audio
        )
    }

    /// - Returns: How long the haptics of `content` play, releases included where Core Haptics
    ///   tells, and at least until their last event ends: Core Haptics reports 20 ms less than
    ///   that for a continuous event with a release time of 0
    private func hapticsDuration(of content: HapticContent) -> TimeInterval {
        max(coreHapticsDuration(of: content.patterns) ?? 0, content.hapticsDuration)
    }

    /// Reads the metadata of the media too, which streams a little of media at URLs.
    ///
    /// - Parameters:
    ///   - path: Path of the haptic file, absolute in the filesystem or in the app's resources
    ///   - format: The format of the file
    /// - Throws: If the file can't be read or decoded
    func metadata(of path: String, of format: HapticFormat) async throws -> HapticMetadata {
        let (content, media) = try contentAndMedia(at: path, of: format)
        var duration = hapticsDuration(of: content)
        var referencesAudio = false
        var referencesVideo = false
        // Also the metadata of files whose media can't be read
        for (clip, linkedMedia) in media {
            do {
                let asset = AVURLAsset(url: try await readableURL(of: linkedMedia.source))
                let (mediaDuration, tracks) = try await asset.load(.duration, .tracks)
                duration = max(duration, clip.start + min(mediaDuration.seconds, clip.duration ?? .infinity))
                referencesAudio = referencesAudio || tracks.contains { $0.mediaType == .audio }
                referencesVideo = referencesVideo || tracks.contains { $0.mediaType == .video }
            } catch {
                logger.error("Failed to read the metadata of \(linkedMedia.source.path, privacy: .public): \(String(describing: error), privacy: .public)")
            }
        }
        return HapticMetadata(
            mediaPaths: media.map { $0.linkedMedia.source.path },
            duration: duration,
            referencesAudio: referencesAudio,
            referencesVideo: referencesVideo
        )
    }

    /// Deletes cached files of other render versions and of renders that were killed.
    func dropStaleFiles() {
        renderCache.dropStaleFiles()
    }

    /// Deletes all cached files.
    func clearCache() {
        renderCache.clear()
    }

    /// - Returns: What the haptic file at `path` plays, and the media of its clips with supported
    ///   links, in the order they start
    /// - Throws: If the file can't be read or decoded
    private func contentAndMedia(at path: String, of format: HapticFormat) throws -> (content: HapticContent, media: [(clip: MediaClip, linkedMedia: LinkedMedia)]) {
        let location = fileLocation(of: path)
        let source = HapticSource(bytes: try Data(contentsOf: location.url(in: resourcesDirectory)), location: location, resourcesDirectory: resourcesDirectory)
        let content = try format.decode(source)
        let media = content.media.compactMap { clip -> (clip: MediaClip, linkedMedia: LinkedMedia)? in
            guard let linkedMedia = linkedMedia(of: clip.link.trimmingCharacters(in: .whitespacesAndNewlines), relativeTo: location) else {
                logger.warning("Ignoring media link in \(path, privacy: .public) that is neither an http(s) URL, a file URL nor a path: \(clip.link, privacy: .public)")
                return nil
            }
            return (clip, linkedMedia)
        }
        return (content, media.sorted { $0.clip.start < $1.clip.start })
    }

    /// - Returns: The audio of `media` as a WAV file, and its duration, or nil if it can't be
    ///   extracted. The haptics play without it then
    private func extractedAudio(of media: MediaSource) async -> (file: URL, duration: TimeInterval)? {
        do {
            let audioFile = try await renderCache.file(named: "\(sha256Hex(of: media.cacheKey)).wav") { wavFile in
                try await withLocalFile(of: media) { try await extractAudio(of: $0, to: wavFile) }
            }
            return (audioFile, try await AVURLAsset(url: audioFile).load(.duration).seconds)
        } catch {
            logger.error("Failed to extract the audio of \(media.path, privacy: .public): \(String(describing: error), privacy: .public)")
            return nil
        }
    }

    /// Runs `body` with the file of `media`, downloading media at URLs to a temporary file first.
    private func withLocalFile<T>(of media: MediaSource, _ body: (URL) async throws -> T) async throws -> T {
        switch media {
        case .file(let location):
            return try await body(location.url(in: resourcesDirectory))
        case .url(let link):
            let url = try remoteURL(of: link)
            let (downloadedFile, response) = try await urlSession.download(from: url)
            var mediaFile = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            // AVFoundation tells formats of files by their extension
            let pathExtension = url.pathExtension.isEmpty
                ? response.mimeType.flatMap { UTType(mimeType: $0)?.preferredFilenameExtension }
                : url.pathExtension
            if let pathExtension {
                mediaFile.appendPathExtension(pathExtension)
            }
            try FileManager.default.moveItem(at: downloadedFile, to: mediaFile)
            defer { try? FileManager.default.removeItem(at: mediaFile) }
            try checkSuccess(of: response)
            return try await body(mediaFile)
        }
    }

    /// Decodes the first audio track of the media in `mediaFile` into a WAV file.
    ///
    /// - Throws: If the media can't be read, or has no audio track
    private func extractAudio(of mediaFile: URL, to wavFile: URL) async throws {
        let asset = AVURLAsset(url: mediaFile)
        guard let track = try await asset.loadTracks(withMediaType: .audio).first else {
            throw MediaError.noAudioTrack
        }
        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsBigEndianKey: false,
            AVLinearPCMIsNonInterleaved: false,
        ])
        reader.add(output)
        guard reader.startReading() else {
            throw reader.error ?? MediaError.unreadableAudioTrack
        }

        var wavWriter: WavWriter?
        while let sampleBuffer = output.copyNextSampleBuffer() {
            guard let format = sampleBuffer.formatDescription?.audioStreamBasicDescription,
                  let pcm = try sampleBuffer.dataBuffer?.dataBytes()
            else {
                continue
            }
            // Decoders may change the sample rate or channel count, for instance for HE-AAC, so the
            // format is only known once the audio is decoded
            let writer = try wavWriter ?? WavWriter(
                file: wavFile,
                sampleRate: Int(format.mSampleRate),
                pcmChannelCount: Int(format.mChannelsPerFrame)
            )
            try writer.write(pcm)
            wavWriter = writer
        }
        guard reader.status == .completed, let wavWriter else {
            throw reader.error ?? MediaError.unreadableAudioTrack
        }
        try wavWriter.close()
    }

    /// - Returns: Where AVFoundation reads `media` from
    /// - Throws: If `media` is at a URL that can't be reached, which streaming may retry for a
    ///   while
    private func readableURL(of media: MediaSource) async throws -> URL {
        switch media {
        case .file(let location):
            return location.url(in: resourcesDirectory)
        case .url(let link):
            let url = try remoteURL(of: link)
            var request = URLRequest(url: url)
            request.httpMethod = "HEAD"
            // Streaming handles whatever the server responds
            _ = try await urlSession.data(for: request)
            return url
        }
    }
}

private func remoteURL(of link: String) throws -> URL {
    guard let url = URL(string: link) else {
        throw URLError(.badURL, userInfo: [NSURLErrorFailingURLStringErrorKey: link])
    }
    return url
}

/// - Throws: Unless `response` is a successful HTTP response
private func checkSuccess(of response: URLResponse) throws {
    guard let httpResponse = response as? HTTPURLResponse, (200..<300).contains(httpResponse.statusCode) else {
        throw URLError(.badServerResponse)
    }
}

private func sha256Hex(of string: String) -> String {
    SHA256.hash(data: Data(string.utf8)).map { String(format: "%02x", $0) }.joined()
}
#endif
