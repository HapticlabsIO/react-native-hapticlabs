package io.hapticlabs.reactnativehapticlabs

import com.facebook.react.uimanager.ViewManager
import io.hapticlabs.engine.HapticPlayer
import io.hapticlabs.engine.PlaybackStart
import io.hapticlabs.engine.video.HapticVideoView
import io.hapticlabs.engine.video.playLooping

/**
 * The package's video views, in apps that include them with `Hapticlabs_video=true`. Call it from
 * the main thread.
 */
internal object Video {
  const val isEnabled = true

  /** The mounted video views, by the ids the JS side gave them */
  private val videoViews = HashMap<Int, HapticVideoView>()

  fun createViewManagers(): List<ViewManager<*, *>> =
    listOf(HapticlabsVideoViewManager(videoViews))

  /** Plays the video view [videoViewId], if it's mounted, along with the playback that started at [start] */
  fun playAlong(videoViewId: Int, start: PlaybackStart) {
    videoViews[videoViewId]?.playAlong(start)
  }

  /**
   * Plays a file with [player] on repeat, with the video view [videoViewId] playing along, if it's
   * mounted: each round lasts until both the playback and the video ended. See [HapticPlayer.play]
   * for the other parameters.
   *
   * @return What aborts the loop, which leaves the view where it is, or null if the view isn't
   * mounted
   */
  fun playLooping(
    videoViewId: Int,
    player: HapticPlayer,
    path: String,
    hapticSupportLevel: Int?,
    seekMillis: Long,
    amplitudeScale: Double,
    frequencyOffset: Double,
    durationScale: Double,
    accuratePulses: Boolean,
    audioVolume: Double,
    startCallback: (PlaybackStart) -> Unit,
    completionCallback: () -> Unit
  ): (() -> Unit)? {
    val videoView = videoViews[videoViewId] ?: return null
    return player.playLooping(
      path,
      videoView,
      hapticSupportLevel,
      seekMillis,
      amplitudeScale,
      frequencyOffset,
      durationScale,
      accuratePulses,
      audioVolume,
      startCallback,
      completionCallback
    )
  }

  /** @return How long the video of the video view [videoViewId] lasts, in milliseconds, if known */
  fun durationMillis(videoViewId: Int): Long? = videoViews[videoViewId]?.durationMillis

  /** Stops the video view [videoViewId], if it's mounted, where it is */
  fun pause(videoViewId: Int) {
    videoViews[videoViewId]?.pause()
  }

  /** Stops the video view [videoViewId], if it's mounted, at its start */
  fun rewind(videoViewId: Int) {
    videoViews[videoViewId]?.rewind()
  }
}
