// HapticlabsIO/swift-hapticlabs-player v0.3.0, copied by scripts/vendor-hapticlabs-player.sh: change it there, not here.

#if canImport(AVFoundation) && canImport(CoreHaptics)
import Foundation
#if canImport(HapticsEngine)
import HapticsEngine
#endif
#if canImport(UIKit)
import UIKit
#endif

/// Plays .ahap files on iOS: Core Haptics patterns, together with the .ahap files their description
/// lists and the audio files they name, as Hapticlabs Studio exports them. Also plays iOS's
/// predefined haptics.
///
/// Get it with `HapticlabsPlayer.shared` and call it from the main actor. It's a `HapticPlayer` of
/// the haptics engine, which plays, seeks, scales and caches for it, and inherits all of its
/// functions: `play`, `preload`, `unload`, `unloadAll`, `clearCache`, `getMetadata`,
/// `supportsHaptics`, `isHapticsMuted` and `isAudioMuted`.
@MainActor
public final class HapticlabsPlayer: HapticPlayer {
    /// The app's player. There's one, so that .ahap files are loaded once for the whole app
    public static let shared = HapticlabsPlayer()

    /// Creates a player. All players share the app's engine and the files it preloads, so prefer
    /// `shared`.
    @objc public nonisolated init() {
        super.init(format: AhapFormat())
    }

    #if os(iOS)
    /// Plays one of iOS's predefined haptics.
    ///
    /// - Parameter name: The effect to play: `"light"`, `"medium"`, `"heavy"`, `"rigid"` or
    ///   `"soft"` for an impact, `"error"`, `"warning"` or `"success"` for a notification, or
    ///   `"selection"`. Other names play nothing
    @objc public func playPredefinedIOSVibration(_ name: String) {
        switch name {
        case "light":
            impact(.light)
        case "medium":
            impact(.medium)
        case "heavy":
            impact(.heavy)
        case "rigid":
            impact(.rigid)
        case "soft":
            impact(.soft)
        case "error":
            UINotificationFeedbackGenerator().notificationOccurred(.error)
        case "warning":
            UINotificationFeedbackGenerator().notificationOccurred(.warning)
        case "success":
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        case "selection":
            let generator = UISelectionFeedbackGenerator()
            generator.prepare()
            generator.selectionChanged()
        default:
            playerLogger.warning("No predefined vibration is named \(name, privacy: .public)")
        }
    }

    private func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle) {
        let generator = UIImpactFeedbackGenerator(style: style)
        generator.prepare()
        generator.impactOccurred()
    }
    #endif

    // MARK: - The API of version 0.2, kept for the apps that call it

    /// Plays an .ahap file, like `play(path:completion:)`.
    ///
    /// - Parameters:
    ///   - ahapPath: The path to the .ahap file, absolute in the filesystem or in the app's
    ///     resources, with or without its extension
    ///   - onCompletion: Called when the playback is complete
    ///   - onFailure: Not called: a file that can't be read plays nothing, completes right away
    ///     and is logged
    @available(*, deprecated, message: "Use play(path:completion:), which also seeks and scales the haptics")
    @objc public func playAHAP(
        ahapPath: String,
        onCompletion: @escaping () -> Void = {},
        onFailure: @escaping (String) -> Void = { _ in }
    ) {
        let path = (ahapPath as NSString).pathExtension.isEmpty ? ahapPath + ".ahap" : ahapPath
        // Assigned, as Xcode 16's Swift rejects an unused function despite @discardableResult
        _ = play(path: path) { onCompletion() }
    }

    /// Mutes or unmutes the haptics of all the app's players.
    @available(*, deprecated, message: "Set isHapticsMuted")
    @objc public func setHapticsMute(mute: Bool) {
        isHapticsMuted = mute
    }

    /// Mutes or unmutes the audio of all the app's players.
    @available(*, deprecated, message: "Set isAudioMuted")
    @objc public func setAudioMute(mute: Bool) {
        isAudioMuted = mute
    }

    /// - Returns: Whether the haptics are muted
    @available(*, deprecated, message: "Read isHapticsMuted")
    @objc public func isHapticsMuted() -> Bool {
        super.isHapticsMuted
    }

    /// - Returns: Whether the audio is muted
    @available(*, deprecated, message: "Read isAudioMuted")
    @objc public func isAudioMuted() -> Bool {
        super.isAudioMuted
    }
}
#endif
