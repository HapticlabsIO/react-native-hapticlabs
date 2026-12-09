// HapticlabsIO/swift-haptics-engine v0.1.0, copied by scripts/vendor-hapticlabs-player.sh: change it there, not here.

#if canImport(CoreHaptics)
import CoreHaptics
import Foundation

extension HapticPattern {
    /// - Parameter audio: Media audio to play along with the haptics
    /// - Returns: The pattern for Core Haptics, with its values within their ranges
    /// - Throws: If Core Haptics rejects it
    func coreHapticsPattern(playingAlong audio: [CoreHapticsAudioEvent] = []) throws -> CHHapticPattern {
        let audioEntries = audio.map { [CHHapticPattern.Key.event.rawValue: $0.ahapEvent] }
        return try CHHapticPattern(dictionary: [.version: 1.0, .pattern: patternEntries + audioEntries])
    }

    /// The pattern as the entries of an AHAP file's `Pattern`, which is how Core Haptics takes
    /// events, dynamic parameters and parameter curves together
    private var patternEntries: [[String: Any]] {
        events.map { [CHHapticPattern.Key.event.rawValue: $0.ahapEvent] }
            + dynamicParameters.map { [CHHapticPattern.Key.parameter.rawValue: $0.ahapParameter] }
            + parameterCurves.map { [CHHapticPattern.Key.parameterCurve.rawValue: $0.ahapCurve] }
    }
}

/// - Returns: How long Core Haptics plays `patterns` for, in seconds, releases included, where it
///   tells (iOS 16 and macOS 13). Nil where it doesn't, or if it rejects a pattern
func coreHapticsDuration(of patterns: [HapticPattern]) -> TimeInterval? {
    guard #available(iOS 16, macOS 13, *) else {
        return nil
    }
    do {
        return try patterns.map { try $0.coreHapticsPattern().duration }.max() ?? 0
    } catch {
        return nil
    }
}

private extension HapticEvent {
    var ahapEvent: [String: Any] {
        var parameters: [(CHHapticEvent.ParameterID, Double)] = [
            (.hapticIntensity, clamped(intensity, to: 0...1)),
            (.hapticSharpness, clamped(sharpness, to: 0...1)),
        ]
        var event: [String: Any] = [
            CHHapticPattern.Key.time.rawValue: max(time, 0),
        ]
        switch kind {
        case .transient:
            event[CHHapticPattern.Key.eventType.rawValue] = CHHapticEvent.EventType.hapticTransient.rawValue
        case .continuous:
            event[CHHapticPattern.Key.eventType.rawValue] = CHHapticEvent.EventType.hapticContinuous.rawValue
            event[CHHapticPattern.Key.eventDuration.rawValue] = clamped(duration, to: 0...maxContinuousEventDuration)
            parameters += [
                (.attackTime, clamped(attackTime, to: 0...1)),
                (.decayTime, clamped(decayTime, to: 0...1)),
                (.releaseTime, clamped(releaseTime, to: 0...1)),
                (.sustained, isSustained ? 1 : 0),
            ]
        }
        event[CHHapticPattern.Key.eventParameters.rawValue] = parameters.map {
            [CHHapticPattern.Key.parameterID.rawValue: $0.0.rawValue, CHHapticPattern.Key.parameterValue.rawValue: $0.1]
        }
        return event
    }
}

private extension CoreHapticsAudioEvent {
    /// By the file's path, as the dictionaries of patterns take audio. Unlike registered audio,
    /// such audio plays all of the file, whatever duration the event has
    var ahapEvent: [String: Any] {
        [
            CHHapticPattern.Key.eventType.rawValue: CHHapticEvent.EventType.audioCustom.rawValue,
            CHHapticPattern.Key.time.rawValue: time,
            CHHapticPattern.Key.eventWaveformPath.rawValue: file.path,
            CHHapticPattern.Key.eventParameters.rawValue: [
                [
                    CHHapticPattern.Key.parameterID.rawValue: CHHapticEvent.ParameterID.audioVolume.rawValue,
                    CHHapticPattern.Key.parameterValue.rawValue: volume,
                ],
            ],
        ]
    }
}

private extension ControlParameter {
    var coreHapticsID: CHHapticDynamicParameter.ID {
        switch self {
        case .hapticIntensity:
            return .hapticIntensityControl
        case .hapticSharpness:
            return .hapticSharpnessControl
        case .hapticAttackTime:
            return .hapticAttackTimeControl
        case .hapticDecayTime:
            return .hapticDecayTimeControl
        case .hapticReleaseTime:
            return .hapticReleaseTimeControl
        }
    }
}

private extension DynamicParameter {
    var ahapParameter: [String: Any] {
        [
            CHHapticPattern.Key.parameterID.rawValue: parameter.coreHapticsID.rawValue,
            CHHapticPattern.Key.parameterValue.rawValue: clamped(value, to: parameter.range),
            CHHapticPattern.Key.time.rawValue: max(time, 0),
        ]
    }
}

private extension ParameterCurve {
    var ahapCurve: [String: Any] {
        [
            CHHapticPattern.Key.parameterID.rawValue: parameter.coreHapticsID.rawValue,
            CHHapticPattern.Key.time.rawValue: max(time, 0),
            CHHapticPattern.Key.parameterCurveControlPoints.rawValue: controlPoints.map {
                [
                    CHHapticPattern.Key.time.rawValue: max($0.time, 0),
                    CHHapticPattern.Key.parameterValue.rawValue: clamped($0.value, to: parameter.range),
                ]
            },
        ]
    }
}
#endif
