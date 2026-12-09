package io.hapticlabs.reactnativehapticlabs

import android.net.Uri
import com.facebook.react.bridge.Arguments
import com.facebook.react.bridge.ReactContext
import com.facebook.react.bridge.WritableMap
import com.facebook.react.uimanager.SimpleViewManager
import com.facebook.react.uimanager.ThemedReactContext
import com.facebook.react.uimanager.UIManagerHelper
import com.facebook.react.uimanager.annotations.ReactProp
import com.facebook.react.uimanager.events.Event
import io.hapticlabs.engine.video.HapticVideoView

/**
 * Makes the native views of the JS `HapticVideoView`: the engine's `HapticVideoView`s, in
 * [videoViews] by their `videoViewId` while they're mounted. A legacy view manager, which the new
 * architecture renders through its interop layer, so that one implementation serves both
 * architectures.
 */
class HapticlabsVideoViewManager(
  private val videoViews: MutableMap<Int, HapticVideoView>
) : SimpleViewManager<HapticVideoView>() {
  override fun getName() = NAME

  override fun createViewInstance(context: ThemedReactContext): HapticVideoView {
    val view = HapticVideoView(context)
    view.loadListener = object : HapticVideoView.LoadListener {
      override fun onLoaded() = dispatch(context, view, LOAD_EVENT, Arguments.createMap())

      override fun onError(error: Exception) = dispatch(
        context,
        view,
        ERROR_EVENT,
        Arguments.createMap().apply { putString("message", error.message ?: error.toString()) }
      )
    }
    return view
  }

  override fun onDropViewInstance(view: HapticVideoView) {
    videoViews.values.remove(view)
    super.onDropViewInstance(view)
  }

  /** @param videoViewId The id by which the JS side plays the view along with its playbacks */
  @ReactProp(name = "videoViewId", defaultInt = -1)
  fun setVideoViewId(view: HapticVideoView, videoViewId: Int) {
    videoViews.values.remove(view)
    if (videoViewId >= 0) {
      videoViews[videoViewId] = view
    }
  }

  /**
   * @param source An http(s) URL, a file URI, an absolute path in the filesystem or a path in the
   * app's assets
   */
  @ReactProp(name = "source")
  fun setSource(view: HapticVideoView, source: String?) {
    view.source = source?.let(::videoSourceOf)
  }

  override fun getExportedCustomDirectEventTypeConstants(): Map<String, Any> = mapOf(
    LOAD_EVENT to mapOf("registrationName" to "onVideoLoad"),
    ERROR_EVENT to mapOf("registrationName" to "onVideoError")
  )

  private fun dispatch(context: ReactContext, view: HapticVideoView, name: String, data: WritableMap) {
    UIManagerHelper.getEventDispatcherForReactTag(context, view.id)
      ?.dispatchEvent(VideoEvent(UIManagerHelper.getSurfaceId(view), view.id, name, data))
  }

  private class VideoEvent(
    surfaceId: Int,
    viewId: Int,
    private val name: String,
    private val data: WritableMap
  ) : Event<VideoEvent>(surfaceId, viewId) {
    override fun getEventName() = name

    override fun getEventData() = data
  }

  companion object {
    const val NAME = "HapticlabsVideoView"
    private const val LOAD_EVENT = "topVideoLoad"
    private const val ERROR_EVENT = "topVideoError"

    /**
     * @return [source] as the engine's video view reads it, with paths in the app's assets as
     * `asset:` URIs, which Media3 reads from the assets
     */
    private fun videoSourceOf(source: String): String =
      if (source.startsWith("/") || source.contains("://")) {
        source
      } else {
        "asset:///" + Uri.encode(source, "/")
      }
  }
}
