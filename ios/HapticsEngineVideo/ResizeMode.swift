// HapticlabsIO/swift-haptics-engine v0.1.0, copied by scripts/vendor-hapticlabs-player.sh: change it there, not here.

/// How a video fills its view.
public enum ResizeMode: Sendable {
    /// The whole video shows, with bars where its aspect ratio differs from the view's
    case contain

    /// The video fills the view, cropped where its aspect ratio differs from the view's
    case cover
}
