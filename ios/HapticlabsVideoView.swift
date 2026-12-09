import React
import UIKit

/// The native view of the JS `HapticVideoView`: the engine's `HapticVideoView`, which the module
/// plays along with the playbacks of the view's haptic file, finding it by its `videoViewId`.
@objc(HapticlabsVideoView)
public class HapticlabsVideoView: UIView {
  /// The views by their `videoViewId`, which they leave once they're gone
  private static let views = NSMapTable<NSNumber, HapticlabsVideoView>.strongToWeakObjects()

  private let videoView = HapticVideoView(frame: .zero)

  /// The video: an http(s) URL, a file URL, an absolute path in the filesystem or a path in the
  /// app's resources
  @objc public var source: String? {
    didSet {
      videoView.source = source.flatMap(Self.url(of:))
    }
  }

  /// The id by which the JS side plays the view along with its playbacks, -1 for none
  @objc public var videoViewId: Int = -1 {
    didSet {
      if Self.views.object(forKey: NSNumber(value: oldValue)) === self {
        Self.views.removeObject(forKey: NSNumber(value: oldValue))
      }
      if videoViewId >= 0 {
        Self.views.setObject(self, forKey: NSNumber(value: videoViewId))
      }
    }
  }

  @objc public var onVideoLoad: RCTDirectEventBlock?

  /// Called with the `message` of why the video failed to load
  @objc public var onVideoError: RCTDirectEventBlock?

  public override init(frame: CGRect) {
    super.init(frame: frame)
    videoView.frame = bounds
    videoView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    addSubview(videoView)
    videoView.onLoad = { [weak self] in
      self?.onVideoLoad?([:])
    }
    videoView.onError = { [weak self] error in
      self?.onVideoError?(["message": error.localizedDescription])
    }
  }

  public required init?(coder: NSCoder) {
    nil
  }

  /// - Returns: The engine's video view of the view with `videoViewId`, if it exists
  static func videoView(withId videoViewId: Int) -> HapticVideoView? {
    views.object(forKey: NSNumber(value: videoViewId))?.videoView
  }

  private static func url(of source: String) -> URL? {
    if source.hasPrefix("/") {
      return URL(fileURLWithPath: source)
    }
    if source.contains("://") {
      return URL(string: source)
    }
    return Bundle.main.resourceURL?.appendingPathComponent(source)
  }
}
