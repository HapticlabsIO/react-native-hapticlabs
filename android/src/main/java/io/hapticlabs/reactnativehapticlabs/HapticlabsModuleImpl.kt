package io.hapticlabs.reactnativehapticlabs

import android.content.ContextWrapper
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import com.facebook.react.bridge.Arguments
import com.facebook.react.bridge.Promise
import com.facebook.react.bridge.UiThreadUtil
import com.facebook.react.bridge.WritableMap
import io.hapticlabs.ahapplayer.AhapPlayer
import io.hapticlabs.engine.HapticMetadata
import io.hapticlabs.engine.HapticPlayer
import io.hapticlabs.engine.PlaybackStart
import io.hapticlabs.hapticlabsplayer.HapticlabsPlayer
import io.hapticlabs.xmlplayer.XmlPlayer
import kotlin.math.roundToLong
import kotlin.time.DurationUnit

/**
 * Forwards the module's calls to the players: `AhapPlayer` and `XmlPlayer` of the haptics engine,
 * on the main thread, which they're called from, and `HapticlabsPlayer` for the deprecated formats.
 */
class HapticlabsModuleImpl(private val reactContext: ContextWrapper) {
  private val hapticlabsPlayer: HapticlabsPlayer = HapticlabsPlayer(reactContext)

  // The engine's players, made on the main thread when first used
  private val ahapPlayer by lazy { AhapPlayer.getInstance(reactContext) }
  private val xmlPlayer by lazy { XmlPlayer.getInstance(reactContext) }

  /** What aborts the playbacks in progress, by the ids the JS side gave them */
  private val playbacks = HashMap<Int, () -> Unit>()

  private val mainHandler = Handler(Looper.getMainLooper())

  fun getConstants(): Map<String, Any> {
    val constants = HashMap<String, Any>()
    constants["hapticSupportLevel"] = hapticlabsPlayer.hapticsCapabilities.hapticSupportLevel
    constants["areOnOffHapticsSupported"] = hapticlabsPlayer.hapticsCapabilities.supportsOnOff
    constants["areAmplitudeControlHapticsSupported"] = hapticlabsPlayer.hapticsCapabilities.supportsAmplitudeControl
    constants["areAudioCoupledHapticsSupported"] = hapticlabsPlayer.hapticsCapabilities.supportsAudioCoupled
    constants["areEnvelopeHapticsSupported"] = hapticlabsPlayer.hapticsCapabilities.supportsEnvelopeEffects
    constants["areVendorHapticsSupported"] = hapticlabsPlayer.hapticsCapabilities.supportsVendorHaptics
    hapticlabsPlayer.hapticsCapabilities.vendorHapticsVersion?.let {
      constants["vendorHapticsVersion"] = it
    }
    constants["isVideoEnabled"] = Video.isEnabled

    if (!hapticlabsPlayer.hapticsCapabilities.resonantFrequency.isNaN()) {
      constants["resonanceFrequency"] = hapticlabsPlayer.hapticsCapabilities.resonantFrequency
    }
    if (!hapticlabsPlayer.hapticsCapabilities.qFactor.isNaN()) {
      constants["qFactor"] = hapticlabsPlayer.hapticsCapabilities.qFactor
    }

    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.BAKLAVA) {
      hapticlabsPlayer.hapticsCapabilities.frequencyResponse?.let {
        constants["minFrequency"] = it.minFrequencyHz
        constants["maxFrequency"] = it.maxFrequencyHz
        constants["maxAcceleration"] = it.maxOutputAccelerationGs

        // Serialize the frequency response
        val frequencyResponseMap = it.frequenciesOutputAcceleration
        val frequencyResponseKeys = Array(frequencyResponseMap.size()){
            index -> frequencyResponseMap.keyAt(index)
        }
        val frequencyResponseValues = Array<Float>(frequencyResponseMap.size()) {
            index -> frequencyResponseMap.valueAt(index)
        }

        constants["frequencyResponseKeys"] = frequencyResponseKeys
        constants["frequencyResponseValues"] = frequencyResponseValues
      }

      hapticlabsPlayer.hapticsCapabilities.envelopeEffectInfo?.let {
        constants["envelopeControlPointMinDurationMillis"] = it.minControlPointDurationMillis
        constants["envelopeControlPointMaxDurationMillis"] = it.maxControlPointDurationMillis
        constants["envelopeMaxDurationMillis"] = it.maxDurationMillis
        constants["envelopeMaxControlPointCount"] = it.maxSize
      }
    }

    return constants
  }

  fun getName(): String {
    return NAME
  }

  /**
   * @param format `ahap` or `xml`
   * @throws IllegalArgumentException for another format
   */
  private fun playerOf(format: String): HapticPlayer = when (format) {
    "ahap" -> ahapPlayer
    "xml" -> xmlPlayer
    else -> throw IllegalArgumentException("Unknown format: $format")
  }

  /**
   * @param hapticSupportLevel 0 to 4, or -1 for the device's
   */
  private fun levelOrNull(hapticSupportLevel: Double): Int? =
    if (hapticSupportLevel < 0) null else hapticSupportLevel.toInt()

  /**
   * Runs [action] on the main thread, where the engine's players are called from, rejecting
   * [promise] if the players reject an argument.
   */
  private fun onMainThread(promise: Promise, action: () -> Unit) {
    UiThreadUtil.runOnUiThread {
      try {
        action()
      } catch (e: IllegalArgumentException) {
        promise.reject("invalid_argument", e.message, e)
      }
    }
  }

  /**
   * Plays a file with the engine's player of [format], like [startPlayback]. [seek] is in seconds.
   * With [loop], the file and the video view play on repeat until aborted, each round lasting
   * until both ended, unless the view isn't mounted.
   */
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
    val videoView = videoViewId.toInt()
    onMainThread(promise) {
      val player = playerOf(format)
      val level = levelOrNull(hapticSupportLevel)
      val seekMillis = (seek * 1000).roundToLong()
      startPlayback(playbackId.toInt(), videoView, seek, promise) { startCallback, completionCallback ->
        val looping = if (loop) {
          Video.playLooping(
            videoView,
            player,
            path,
            level,
            seekMillis,
            amplitudeScale,
            frequencyOffset,
            durationScale,
            accuratePulses,
            audioVolume,
            startCallback,
            completionCallback
          )
        } else {
          null
        }
        looping ?: player.play(
          path,
          level,
          seekMillis,
          amplitudeScale,
          frequencyOffset,
          durationScale,
          accuratePulses,
          audioVolume,
          playingAlong(videoView, startCallback),
          completionCallback
        )
      }
    }
  }

  /**
   * Plays the video view the JS side gave [videoViewId] by itself, from [seek] seconds, like
   * [startPlayback]: on a clock that starts right away and ends with the video, or with [loop]
   * starts again from the start until aborted.
   */
  fun playVideo(playbackId: Double, videoViewId: Double, seek: Double, loop: Boolean, promise: Promise) {
    val videoView = videoViewId.toInt()
    UiThreadUtil.runOnUiThread {
      startPlayback(playbackId.toInt(), videoView, seek, promise) { startCallback, completionCallback ->
        playClock(
          (seek * 1000).roundToLong(),
          Video.durationMillis(videoView),
          loop,
          playingAlong(videoView, startCallback),
          completionCallback
        )
      }
    }
  }

  /**
   * @return [startCallback], which also plays the video view the JS side gave [videoViewId] along
   * with the playback
   */
  private fun playingAlong(videoViewId: Int, startCallback: (PlaybackStart) -> Unit): (PlaybackStart) -> Unit = {
    Video.playAlong(videoViewId, it)
    startCallback(it)
  }

  /**
   * Starts a playback with [play], which takes the start and completion callbacks and returns
   * what aborts it, and resolves [promise] once it completes or is aborted with [abortPlayback],
   * with where it was then, in seconds of its time. [play] plays the video view the JS side gave
   * [videoViewId] along, if any, such as through [playingAlong]: once the playback ends, it goes
   * back to its start, and once it's aborted, it stays where it is. Call it from the main thread.
   */
  private fun startPlayback(
    id: Int,
    videoViewId: Int,
    seek: Double,
    promise: Promise,
    play: (startCallback: (PlaybackStart) -> Unit, completionCallback: () -> Unit) -> () -> Unit
  ) {
    // Registered before playing, so that a playback that completes at once unregisters itself
    playbacks[id] = {}
    var start: PlaybackStart? = null
    var isAborted = false
    val abort = play({ start = it }) {
      if (isAborted) Video.pause(videoViewId) else Video.rewind(videoViewId)
      playbacks.remove(id)
      promise.resolve(positionOf(start, seek))
    }
    if (playbacks.containsKey(id)) {
      playbacks[id] = {
        isAborted = true
        abort()
      }
    }
  }

  /**
   * Plays nothing but time, for a video without haptics: starts right away from [seekMillis], and
   * completes once [durationMillis] passed, if it's known, or when aborted. With [loop], it starts
   * again from the start each time [durationMillis] passed instead, until aborted.
   *
   * @return What aborts it
   */
  private fun playClock(
    seekMillis: Long,
    durationMillis: Long?,
    loop: Boolean,
    startCallback: (PlaybackStart) -> Unit,
    completionCallback: () -> Unit
  ): () -> Unit {
    // Identifies what the clock scheduled, so that aborting drops it
    val token = Any()
    var isComplete = false
    val complete = {
      if (!isComplete) {
        isComplete = true
        mainHandler.removeCallbacksAndMessages(token)
        completionCallback()
      }
    }
    var startUptimeMillis = SystemClock.uptimeMillis() - seekMillis
    startCallback(PlaybackStart(startUptimeMillis, 1.0))
    if (durationMillis != null) {
      val end = object : Runnable {
        override fun run() {
          if (!loop || durationMillis <= 0) {
            complete()
            return
          }
          // From where the last round ended, so that the rounds don't drift
          startUptimeMillis += durationMillis
          startCallback(PlaybackStart(startUptimeMillis, 1.0))
          mainHandler.postAtTime(this, token, startUptimeMillis + durationMillis)
        }
      }
      mainHandler.postAtTime(end, token, startUptimeMillis + durationMillis)
    }
    return complete
  }

  /**
   * @return Where a playback that started at [start] is now, in seconds of its time, or [seek] if
   * it hasn't started
   */
  private fun positionOf(start: PlaybackStart?, seek: Double): Double =
    start?.let { (SystemClock.uptimeMillis() - it.uptimeMillis) / 1000.0 } ?: seek

  fun abortPlayback(playbackId: Double) {
    val id = playbackId.toInt()
    UiThreadUtil.runOnUiThread { playbacks[id]?.invoke() }
  }

  fun preload(format: String, path: String, hapticSupportLevel: Double, promise: Promise) {
    onMainThread(promise) {
      playerOf(format).preload(path, levelOrNull(hapticSupportLevel)) { promise.resolve(null) }
    }
  }

  fun unload(format: String, path: String, hapticSupportLevel: Double) {
    UiThreadUtil.runOnUiThread { playerOf(format).unload(path, levelOrNull(hapticSupportLevel)) }
  }

  fun unloadAll(format: String) {
    UiThreadUtil.runOnUiThread { playerOf(format).unloadAll() }
  }

  fun clearCache() {
    // The engine's players share the cache
    UiThreadUtil.runOnUiThread { ahapPlayer.clearCache() }
  }

  fun getMetadata(format: String, path: String, promise: Promise) {
    onMainThread(promise) {
      playerOf(format).getMetadata(path) { metadata ->
        promise.resolve(metadata?.let { mapOf(it) })
      }
    }
  }

  /**
   * @return [metadata] as the JS side reads it: its duration in seconds, or -1 if it's infinite
   */
  private fun mapOf(metadata: HapticMetadata): WritableMap = Arguments.createMap().apply {
    putArray("mediaPaths", Arguments.fromList(metadata.mediaPaths))
    putDouble(
      "duration",
      if (metadata.duration.isInfinite()) -1.0 else metadata.duration.toDouble(DurationUnit.SECONDS)
    )
    putBoolean("referencesAudio", metadata.referencesAudio)
    putBoolean("referencesVideo", metadata.referencesVideo)
  }

  fun playAndroidHaptics(directoryPath: String, promise: Promise) {
    hapticlabsPlayer.play(directoryPath) { promise.resolve(null) }
  }

  fun preloadAndroidHaptics(directoryPath: String) {
    hapticlabsPlayer.preload(directoryPath)
  }

  fun preloadOGG(oggPath: String) {
    hapticlabsPlayer.preloadOGG(oggPath)
  }

  fun unloadAndroidHaptics(directoryPath: String) {
    hapticlabsPlayer.unload(directoryPath)
  }

  fun unloadOGG(oggPath: String) {
    hapticlabsPlayer.unloadOGG(oggPath)
  }

  fun unloadAllAndroidHaptics() {
    hapticlabsPlayer.unloadAll()
  }

  fun playHLA(path: String, promise: Promise) {
    hapticlabsPlayer.playHLA(path) { promise.resolve(null) }
  }

  fun playOGG(path: String, promise: Promise) {
    hapticlabsPlayer.playOGG(path) { promise.resolve(null) }
  }

  fun playHAC(path: String, promise: Promise) {
    hapticlabsPlayer.playHAC(path) { promise.resolve(null) }
  }

  fun playPredefinedAndroidVibration(name: String) {
    hapticlabsPlayer.playBuiltIn(name)
  }

  companion object {
    const val NAME = "Hapticlabs"
  }
}
