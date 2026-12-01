import Foundation
import HapticlabsPlayer
import React

/// Forwards the module's iOS calls to the HapticlabsPlayer pod, turning its callbacks into promises.
@objc
public class HapticlabsImpl: NSObject {
  private let player = HapticlabsPlayer()

  @objc(setHapticsMute:)
  public func setHapticsMute(mute: Bool) {
    player.setHapticsMute(mute: mute)
  }

  @objc(setAudioMute:)
  public func setAudioMute(mute: Bool) {
    player.setAudioMute(mute: mute)
  }

  @objc(isHapticsMuted:withRejecter:)
  public func isHapticsMuted(
    resolve: @escaping RCTPromiseResolveBlock, reject: @escaping RCTPromiseRejectBlock
  ) {
    resolve(player.isHapticsMuted())
  }

  @objc(isAudioMuted:withRejecter:)
  public func isAudioMuted(
    resolve: @escaping RCTPromiseResolveBlock, reject: @escaping RCTPromiseRejectBlock
  ) {
    resolve(player.isAudioMuted())
  }

  @objc(playAHAP:withResolver:withRejecter:)
  public func playAHAP(
    ahapPath: String, resolve: @escaping RCTPromiseResolveBlock,
    reject: @escaping RCTPromiseRejectBlock
  ) {
    player.playAHAP(
      ahapPath: ahapPath,
      onCompletion: { resolve(nil) },
      onFailure: { errorMessage in reject("Error", errorMessage, nil) })
  }

  @objc(playPredefinedIOSVibration:)
  public func playPredefinedIOSVibration(_ name: String) {
    Task { @MainActor in
      self.player.playPredefinedIOSVibration(name)
    }
  }
}
