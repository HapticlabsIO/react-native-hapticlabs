// HapticlabsIO/swift-haptics-engine v0.1.0, copied by scripts/vendor-hapticlabs-player.sh: change it there, not here.

#if canImport(UIKit) && canImport(AVFoundation)
import AVFoundation
// Under a condition, so that apps can compile these sources into the module of the engine's
// sources, such as React Native and Flutter plugins do
#if canImport(HapticsEngine)
import HapticsEngine
#endif
import UIKit

/// Shows a video, muted and letterboxed to fit (see `resizeMode`), still at its start until
/// `playAlong(_:)` plays it along with a playback of a haptic file, from where that playback is. A
/// `PlayAlongGroup` plays it along with the playbacks that show video, and
/// `HapticPlayer.playLooping` with a file on repeat.
///
/// With `loop` it plays on repeat by itself instead, such as for a background, and ignores
/// playbacks.
@MainActor
public final class HapticVideoView: UIView, PlaysAlong {
    /// How far ahead `playAlong(_:)` schedules the video to play, so that the player can seek to
    /// where the playback is by then
    private static let startLead: TimeInterval = 0.05

    private enum LoadState {
        case loading
        case loaded
        case failed
    }

    private let player = AVPlayer()
    private let playerLayer: AVPlayerLayer
    private var statusObservation: NSKeyValueObservation?
    private var loadState = LoadState.loading
    private var playingAlong: PlaybackStart?
    private var endObservation: Task<Void, Never>?

    /// The video, at a file or http(s) URL. Nil shows nothing
    public var source: URL? {
        didSet {
            if source != oldValue {
                load()
            }
        }
    }

    /// How the video fills the view
    public var resizeMode = ResizeMode.contain {
        didSet {
            playerLayer.videoGravity = resizeMode.videoGravity
        }
    }

    /// Whether the video plays on repeat by itself, once loaded and while the view is in a window,
    /// ignoring the playbacks it's asked to `playAlong(_:)` with. Turning it off sends the video
    /// back to the start, or on along with the playback it was asked to play along with last, if
    /// that plays still.
    public var loop = false {
        didSet {
            guard loop != oldValue else {
                return
            }
            updatePlayback()
            if !loop && playingAlong == nil {
                restAtStart()
            }
        }
    }

    /// Whether a looping video stays where it is. Has no effect on a video that plays along
    public var paused = false {
        didSet {
            if paused != oldValue {
                updatePlayback()
            }
        }
    }

    /// How long the video at `source` lasts, in seconds, once it's loaded. Nil before, and for
    /// live streams
    public var duration: TimeInterval? {
        guard loadState == .loaded, let seconds = player.currentItem?.duration.seconds, seconds.isFinite else {
            return nil
        }
        return seconds
    }

    /// Called once the video at `source` is loaded and shows its first frame
    public var onLoad: (@MainActor () -> Void)?

    /// Called once the video at `source` failed to load
    public var onError: (@MainActor (Error) -> Void)?

    public override init(frame: CGRect) {
        playerLayer = AVPlayerLayer(player: player)
        super.init(frame: frame)
        player.isMuted = true
        // Lets playAlong(_:) set when the video plays, which a player that waits to minimize
        // stalling refuses
        player.automaticallyWaitsToMinimizeStalling = false
        player.actionAtItemEnd = .pause
        playerLayer.videoGravity = resizeMode.videoGravity
        layer.addSublayer(playerLayer)
    }

    deinit {
        endObservation?.cancel()
    }

    public required init?(coder: NSCoder) {
        nil
    }

    public override func layoutSubviews() {
        super.layoutSubviews()
        // Without animating, so that the video keeps up with the view
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        playerLayer.frame = bounds
        CATransaction.commit()
    }

    public override func didMoveToWindow() {
        super.didMoveToWindow()
        // A video that plays along joins playbacks through its group, which knows about windows
        if loop {
            updatePlayback()
        }
    }

    /// Plays the video from where the playback that started at `start` is, at its media's rate,
    /// once it's loaded.
    public func playAlong(_ start: PlaybackStart) {
        playingAlong = start
        updatePlayback()
    }

    public func rewind() {
        playingAlong = nil
        if !loop {
            restAtStart()
        }
    }

    /// Stops playing along and stays where it is, until `playAlong(_:)` plays it along again, such
    /// as with a playback that resumes from there. A looping video loops on: `paused` holds that.
    public func pause() {
        playingAlong = nil
        if !loop {
            player.pause()
        }
    }

    private func restAtStart() {
        player.pause()
        player.seek(to: .zero, toleranceBefore: .zero, toleranceAfter: .zero)
    }

    private func load() {
        statusObservation = nil
        endObservation?.cancel()
        endObservation = nil
        loadState = .loading
        guard let source else {
            player.replaceCurrentItem(with: nil)
            return
        }
        let item = AVPlayerItem(url: source)
        endObservation = Task { @MainActor [weak self] in
            for await _ in NotificationCenter.default.notifications(named: .AVPlayerItemDidPlayToEndTime, object: item) {
                self?.itemPlayedToEnd()
            }
        }
        statusObservation = item.observe(\.status) { [weak self] _, _ in
            Task { @MainActor in
                self?.currentItemStatusChanged()
            }
        }
        player.replaceCurrentItem(with: item)
    }

    private func currentItemStatusChanged() {
        guard let item = player.currentItem, loadState == .loading else {
            return
        }
        switch item.status {
        case .readyToPlay:
            loadState = .loaded
            onLoad?()
            updatePlayback()
        case .failed:
            loadState = .failed
            onError?(item.error ?? CocoaError(.fileReadUnknown))
        default:
            break
        }
    }

    /// Has the loaded video do what it should: loop, unless `paused` or out of a window, or play in
    /// time with the playback it plays along with.
    private func updatePlayback() {
        // Stopping at the end is what a video that plays along does, and looping seeks back itself
        player.actionAtItemEnd = loop ? .none : .pause
        guard loadState == .loaded else {
            return
        }
        if loop {
            if paused || window == nil {
                player.pause()
            } else {
                player.play()
            }
        } else if playingAlong != nil {
            follow()
        }
    }

    private func itemPlayedToEnd() {
        guard loop else {
            return
        }
        player.seek(to: .zero, toleranceBefore: .zero, toleranceAfter: .zero)
        updatePlayback()
    }

    /// Plays the video in time with the playback it plays along with.
    ///
    /// The player's clock is set so that the video is where the playback is: frames it can't
    /// show in time are skipped rather than delaying the rest.
    private func follow() {
        guard let playingAlong, loadState == .loaded else {
            return
        }
        let now = CMClockGetTime(CMClockGetHostTimeClock())
        let startHostTime = CMTimeAdd(now, CMTime(seconds: Self.startLead, preferredTimescale: now.timescale))
        let startPosition = max(0, playingAlong.mediaPosition(atHostTime: startHostTime.seconds))
        player.setRate(
            Float(playingAlong.mediaRate),
            time: CMTime(seconds: startPosition, preferredTimescale: now.timescale),
            atHostTime: startHostTime
        )
    }
}

private extension ResizeMode {
    var videoGravity: AVLayerVideoGravity {
        switch self {
        case .contain:
            return .resizeAspect
        case .cover:
            return .resizeAspectFill
        }
    }
}
#endif
