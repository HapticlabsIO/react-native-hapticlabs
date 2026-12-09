package io.hapticlabs.reactnativehapticlabs

import com.facebook.react.bridge.Promise
import com.facebook.react.bridge.ReactApplicationContext
import com.facebook.react.bridge.ReactContextBaseJavaModule
import com.facebook.react.bridge.ReactMethod

class HapticlabsModule(private val reactContext: ReactApplicationContext) :
  ReactContextBaseJavaModule(reactContext) {
  private val implementation: HapticlabsModuleImpl = HapticlabsModuleImpl(reactContext)

  override fun getConstants(): Map<String, Any> {
    return implementation.getConstants()
  }

  override fun getName(): String {
    return implementation.getName()
  }

  @ReactMethod
  fun play(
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

  @ReactMethod
  fun playVideo(
    playbackId: Double,
    videoViewId: Double,
    seek: Double,
    loop: Boolean,
    promise: Promise
  ) {
    implementation.playVideo(playbackId, videoViewId, seek, loop, promise)
  }

  @ReactMethod
  fun abortPlayback(playbackId: Double) {
    implementation.abortPlayback(playbackId)
  }

  @ReactMethod
  fun preload(format: String, path: String, hapticSupportLevel: Double, promise: Promise) {
    implementation.preload(format, path, hapticSupportLevel, promise)
  }

  @ReactMethod
  fun unload(format: String, path: String, hapticSupportLevel: Double) {
    implementation.unload(format, path, hapticSupportLevel)
  }

  @ReactMethod
  fun unloadAll(format: String) {
    implementation.unloadAll(format)
  }

  @ReactMethod
  fun clearCache() {
    implementation.clearCache()
  }

  @ReactMethod
  fun getMetadata(format: String, path: String, promise: Promise) {
    implementation.getMetadata(format, path, promise)
  }

  @ReactMethod
  fun playAndroidHaptics(directoryPath: String, promise: Promise) {
    implementation.playAndroidHaptics(directoryPath, promise)
  }

  @ReactMethod
  fun preloadAndroidHaptics(directoryPath: String) {
    implementation.preloadAndroidHaptics(directoryPath)
  }

  @ReactMethod
  fun preloadOGG(oggPath: String) {
    implementation.preloadOGG(oggPath)
  }

  @ReactMethod
  fun unloadAndroidHaptics(directoryPath: String) {
    implementation.unloadAndroidHaptics(directoryPath)
  }

  @ReactMethod
  fun unloadOGG(oggPath: String) {
    implementation.unloadOGG(oggPath)
  }

  @ReactMethod
  fun unloadAllAndroidHaptics() {
    implementation.unloadAllAndroidHaptics()
  }

  @ReactMethod
  fun playHLA(path: String, promise: Promise) {
    implementation.playHLA(path, promise)
  }

  @ReactMethod
  fun playOGG(path: String, promise: Promise) {
    implementation.playOGG(path, promise)
  }

  @ReactMethod
  fun playHAC(path: String, promise: Promise) {
    implementation.playHAC(path, promise)
  }

  @ReactMethod
  fun playPredefinedHaptics(name: String) {
    implementation.playPredefinedAndroidVibration(name)
  }

  companion object {
    const val NAME = "Hapticlabs"
  }
}
