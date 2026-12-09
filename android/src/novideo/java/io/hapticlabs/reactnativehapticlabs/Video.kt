package io.hapticlabs.reactnativehapticlabs

import com.facebook.react.uimanager.ViewManager
import io.hapticlabs.engine.HapticPlayer
import io.hapticlabs.engine.PlaybackStart

/**
 * Stands in for the package's video views in apps that don't include them, which they do with
 * `Hapticlabs_video=true` (see `src/video`), so there are none to play along.
 */
@Suppress("UNUSED_PARAMETER")
internal object Video {
  const val isEnabled = false

  fun createViewManagers(): List<ViewManager<*, *>> = emptyList()

  fun playAlong(videoViewId: Int, start: PlaybackStart) {}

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
  ): (() -> Unit)? = null

  fun durationMillis(videoViewId: Int): Long? = null

  fun pause(videoViewId: Int) {}

  fun rewind(videoViewId: Int) {}
}
