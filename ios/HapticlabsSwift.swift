import CoreMedia
import Foundation
import React

/// Forwards the module's iOS calls to `HapticlabsPlayer`, turning its callbacks into promises.
///
/// The module runs its methods on the main queue, which the player is called from.
@objc
public class HapticlabsImpl: NSObject {
  /// What aborts the playbacks in progress, by the ids the JS side gave them
  private var playbacks: [Int: @MainActor () -> Void] = [:]

  /// Plays an AHAP file, like `startPlayback`. With `loop`, the file and the video view play on
  /// repeat until aborted, each round lasting until both ended, unless the view isn't mounted.
  /// `hapticSupportLevel` and `accuratePulses` are Android's and ignored.
  @objc(play:format:path:hapticSupportLevel:seek:amplitudeScale:frequencyOffset:durationScale:accuratePulses:audioVolume:videoViewId:loop:resolve:reject:)
  public func play(
    playbackId: Double, format: String, path: String, hapticSupportLevel: Double, seek: Double,
    amplitudeScale: Double, frequencyOffset: Double, durationScale: Double, accuratePulses: Bool,
    audioVolume: Double, videoViewId: Double, loop: Bool, resolve: @escaping RCTPromiseResolveBlock,
    reject: @escaping RCTPromiseRejectBlock
  ) {
    guard format == "ahap" else {
      reject("unsupported_format", "\(format) files don't play on iOS", nil)
      return
    }
    let videoViewId = Int(videoViewId)
    MainActor.assumeIsolated {
      startPlayback(id: Int(playbackId), videoViewId: videoViewId, seek: seek, resolve: resolve) {
        onStart, completion in
        let player = HapticlabsPlayer.shared
        if loop, let videoView = HapticlabsVideoView.videoView(withId: videoViewId) {
          return player.playLooping(
            path: path, seek: seek, amplitudeScale: amplitudeScale, frequencyOffset: frequencyOffset,
            durationScale: durationScale, audioVolume: audioVolume, along: videoView,
            onStart: onStart, completion: completion)
        }
        return player.play(
          path: path, seek: seek, amplitudeScale: amplitudeScale, frequencyOffset: frequencyOffset,
          durationScale: durationScale, audioVolume: audioVolume,
          onStart: Self.playingAlong(videoViewId, onStart), completion: completion)
      }
    }
  }

  /// Plays the video view the JS side gave `videoViewId` by itself, from `seek` seconds, like
  /// `startPlayback`: on a clock that starts right away and ends with the video, or with `loop`
  /// starts again from the start until aborted.
  @objc(playVideo:videoViewId:seek:loop:resolve:reject:)
  public func playVideo(
    playbackId: Double, videoViewId: Double, seek: Double, loop: Bool,
    resolve: @escaping RCTPromiseResolveBlock, reject: @escaping RCTPromiseRejectBlock
  ) {
    let videoViewId = Int(videoViewId)
    MainActor.assumeIsolated {
      let duration = HapticlabsVideoView.videoView(withId: videoViewId)?.duration
      startPlayback(id: Int(playbackId), videoViewId: videoViewId, seek: seek, resolve: resolve) {
        onStart, completion in
        Self.playClock(
          seek: seek, duration: duration, loop: loop,
          onStart: Self.playingAlong(videoViewId, onStart), completion: completion)
      }
    }
  }

  /// - Returns: `onStart`, which also plays the video view the JS side gave `videoViewId` along
  ///   with the playback
  @MainActor
  private static func playingAlong(
    _ videoViewId: Int, _ onStart: @escaping @MainActor (PlaybackStart) -> Void
  ) -> @MainActor (PlaybackStart) -> Void {
    return { start in
      HapticlabsVideoView.videoView(withId: videoViewId)?.playAlong(start)
      onStart(start)
    }
  }

  /// Starts a playback with `play`, which takes the start and completion callbacks and returns
  /// what aborts it, and resolves once it completes or is aborted with `abortPlayback`, with where
  /// it was then, in seconds of its time. `play` plays the video view the JS side gave
  /// `videoViewId` along, if any, such as through `playingAlong`: once the playback ends, it goes
  /// back to its start, and once it's aborted, it stays where it is.
  @MainActor
  private func startPlayback(
    id: Int, videoViewId: Int, seek: Double, resolve: @escaping RCTPromiseResolveBlock,
    play: (
      _ onStart: @escaping @MainActor (PlaybackStart) -> Void,
      _ completion: @escaping @MainActor () -> Void
    ) -> @MainActor () -> Void
  ) {
    // Registered before playing, so that a playback that completes at once unregisters itself
    playbacks[id] = {}
    var start: PlaybackStart?
    var isAborted = false
    let abort = play({ playbackStart in
      start = playbackStart
    }) { [self] in
      let videoView = HapticlabsVideoView.videoView(withId: videoViewId)
      if isAborted {
        videoView?.pause()
      } else {
        videoView?.rewind()
      }
      playbacks[id] = nil
      resolve(start.map { Self.hostTimeNow() - $0.hostTime } ?? seek)
    }
    if playbacks[id] != nil {
      playbacks[id] = {
        isAborted = true
        abort()
      }
    }
  }

  /// Plays nothing but time, for a video without haptics: starts right away from `seek`, and
  /// completes once `duration` passed, if it's known, or when aborted. With `loop`, it starts again
  /// from the start each time `duration` passed instead, until aborted.
  ///
  /// - Returns: What aborts it
  @MainActor
  private static func playClock(
    seek: TimeInterval, duration: TimeInterval?, loop: Bool,
    onStart: @escaping @MainActor (PlaybackStart) -> Void,
    completion: @escaping @MainActor () -> Void
  ) -> @MainActor () -> Void {
    var completion: (@MainActor () -> Void)? = completion
    let complete: @MainActor () -> Void = {
      let pending = completion
      completion = nil
      pending?()
    }
    var startHostTime = hostTimeNow() - seek
    onStart(PlaybackStart(hostTime: startHostTime, mediaRate: 1))
    var roundEnd: OnTimeTimer?
    /// Waits until the round that started at `startHostTime` ended
    func waitForRoundEnd(of duration: TimeInterval) {
      roundEnd = OnTimeTimer(after: startHostTime + duration - hostTimeNow()) {
        guard loop, duration > 0 else {
          roundEnd = nil
          complete()
          return
        }
        // From where the last round ended, so that the rounds don't drift
        startHostTime += duration
        onStart(PlaybackStart(hostTime: startHostTime, mediaRate: 1))
        waitForRoundEnd(of: duration)
      }
    }
    if let duration {
      waitForRoundEnd(of: duration)
    }
    return {
      roundEnd?.cancel()
      roundEnd = nil
      complete()
    }
  }

  /// - Returns: The time of the host time clock, which `PlaybackStart` counts in, in seconds
  private static func hostTimeNow() -> TimeInterval {
    CMClockGetTime(CMClockGetHostTimeClock()).seconds
  }

  @objc(abortPlayback:)
  public func abortPlayback(playbackId: Double) {
    MainActor.assumeIsolated {
      playbacks[Int(playbackId)]?()
    }
  }

  @objc(preload:path:hapticSupportLevel:resolve:reject:)
  public func preload(
    format: String, path: String, hapticSupportLevel: Double,
    resolve: @escaping RCTPromiseResolveBlock, reject: @escaping RCTPromiseRejectBlock
  ) {
    guard format == "ahap" else {
      reject("unsupported_format", "\(format) files don't play on iOS", nil)
      return
    }
    MainActor.assumeIsolated {
      HapticlabsPlayer.shared.preload(path: path) { resolve(nil) }
    }
  }

  @objc(unload:path:hapticSupportLevel:)
  public func unload(format: String, path: String, hapticSupportLevel: Double) {
    MainActor.assumeIsolated {
      HapticlabsPlayer.shared.unload(path: path)
    }
  }

  @objc(unloadAll:)
  public func unloadAll(format: String) {
    MainActor.assumeIsolated {
      HapticlabsPlayer.shared.unloadAll()
    }
  }

  @objc
  public func clearCache() {
    MainActor.assumeIsolated {
      HapticlabsPlayer.shared.clearCache()
    }
  }

  /// Resolves with what the file plays: its media paths, its duration in seconds, or -1 if it's
  /// infinite, and whether its media has audio or video. Nil if the file can't be read.
  @objc(getMetadata:path:resolve:reject:)
  public func getMetadata(
    format: String, path: String, resolve: @escaping RCTPromiseResolveBlock,
    reject: @escaping RCTPromiseRejectBlock
  ) {
    guard format == "ahap" else {
      reject("unsupported_format", "\(format) files don't play on iOS", nil)
      return
    }
    MainActor.assumeIsolated {
      HapticlabsPlayer.shared.getMetadata(path: path) { metadata in
        guard let metadata else {
          resolve(nil)
          return
        }
        resolve([
          "mediaPaths": metadata.mediaPaths,
          "duration": metadata.duration.isFinite ? metadata.duration : -1,
          "referencesAudio": metadata.referencesAudio,
          "referencesVideo": metadata.referencesVideo,
        ])
      }
    }
  }

  @objc(setHapticsMute:)
  public func setHapticsMute(mute: Bool) {
    MainActor.assumeIsolated {
      HapticlabsPlayer.shared.isHapticsMuted = mute
    }
  }

  @objc(setAudioMute:)
  public func setAudioMute(mute: Bool) {
    MainActor.assumeIsolated {
      HapticlabsPlayer.shared.isAudioMuted = mute
    }
  }

  @objc(isHapticsMuted:withRejecter:)
  public func isHapticsMuted(
    resolve: @escaping RCTPromiseResolveBlock, reject: @escaping RCTPromiseRejectBlock
  ) {
    resolve(MainActor.assumeIsolated { HapticlabsPlayer.shared.isHapticsMuted })
  }

  @objc(isAudioMuted:withRejecter:)
  public func isAudioMuted(
    resolve: @escaping RCTPromiseResolveBlock, reject: @escaping RCTPromiseRejectBlock
  ) {
    resolve(MainActor.assumeIsolated { HapticlabsPlayer.shared.isAudioMuted })
  }

  @objc(playPredefinedIOSVibration:)
  public func playPredefinedIOSVibration(_ name: String) {
    MainActor.assumeIsolated {
      HapticlabsPlayer.shared.playPredefinedIOSVibration(name)
    }
  }
}
