package io.hapticlabs.reactnativehapticlabs

import com.facebook.react.bridge.Arguments
import com.facebook.react.bridge.Promise
import com.facebook.react.bridge.ReactApplicationContext
import com.facebook.react.bridge.WritableMap

class HapticlabsModule(private val reactContext: ReactApplicationContext) :
  NativeHapticlabsSpec(reactContext) {
  private val implementation: HapticlabsModuleImpl = HapticlabsModuleImpl(reactContext)

  override fun getAndroidConstants(): WritableMap {
    return Arguments.makeNativeMap(implementation.getConstants())
  }

  override fun getName(): String {
    return implementation.getName()
  }

  override fun play(
    playbackId: Double,
    format: String,
    path: String,
    hapticSupportLevel: Double,
    seek: Double,
    amplitudeScale: Double,
    frequencyOffset: Double,
    durationScale: Double,
    accuratePulses: Boolean,
    audioVolume: Double,
    videoViewId: Double,
    loop: Boolean,
    promise: Promise
  ) {
    implementation.play(
      playbackId,
      format,
      path,
      hapticSupportLevel,
      seek,
      amplitudeScale,
      frequencyOffset,
      durationScale,
      accuratePulses,
      audioVolume,
      videoViewId,
      loop,
      promise
    )
  }

  override fun playVideo(
    playbackId: Double,
    videoViewId: Double,
    seek: Double,
    loop: Boolean,
    promise: Promise
  ) {
    implementation.playVideo(playbackId, videoViewId, seek, loop, promise)
  }

  override fun abortPlayback(playbackId: Double) {
    implementation.abortPlayback(playbackId)
  }

  override fun preload(format: String, path: String, hapticSupportLevel: Double, promise: Promise) {
    implementation.preload(format, path, hapticSupportLevel, promise)
  }

  override fun unload(format: String, path: String, hapticSupportLevel: Double) {
    implementation.unload(format, path, hapticSupportLevel)
  }

  override fun unloadAll(format: String) {
    implementation.unloadAll(format)
  }

  override fun clearCache() {
    implementation.clearCache()
  }

  override fun getMetadata(format: String, path: String, promise: Promise) {
    implementation.getMetadata(format, path, promise)
  }

  override fun playAndroidHaptics(directoryPath: String, promise: Promise) {
    implementation.playAndroidHaptics(directoryPath, promise)
  }

  override fun preloadAndroidHaptics(directoryPath: String) {
    implementation.preloadAndroidHaptics(directoryPath)
  }

  override fun preloadOGG(oggPath: String) {
    implementation.preloadOGG(oggPath)
  }

  override fun unloadAndroidHaptics(directoryPath: String) {
    implementation.unloadAndroidHaptics(directoryPath)
  }

  override fun unloadOGG(oggPath: String) {
    implementation.unloadOGG(oggPath)
  }

  override fun unloadAllAndroidHaptics() {
    implementation.unloadAllAndroidHaptics()
  }

  override fun playHLA(path: String, promise: Promise) {
    implementation.playHLA(path, promise)
  }

  override fun playOGG(path: String, promise: Promise) {
    implementation.playOGG(path, promise)
  }

  override fun playHAC(path: String, promise: Promise) {
    implementation.playHAC(path, promise)
  }

  override fun playPredefinedHaptics(name: String) {
    implementation.playPredefinedAndroidVibration(name)
  }

  override fun isAudioMuted(promise: Promise) {
    // Not meaningful on Android
    promise.resolve(false)
  }

  override fun isHapticsMuted(promise: Promise) {
    // Not meaningful on Android
    promise.resolve(false)
  }

  override fun setAudioMute(mute: Boolean) {
    // Not meaningful on Android
  }

  override fun setHapticsMute(mute: Boolean) {
    // Not meaningful on Android
  }

  companion object {
    const val NAME = "Hapticlabs"
  }
}
