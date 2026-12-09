// HapticlabsIO/swift-hapticlabs-player v0.3.0, copied by scripts/vendor-hapticlabs-player.sh: change it there, not here.

import Foundation
#if canImport(HapticsEngine)
import HapticsEngine
#endif

// The keys and values of the AHAP format, see
// https://developer.apple.com/documentation/corehaptics/representing-haptic-patterns-in-ahap-files
private enum Key {
    static let pattern = "Pattern"
    static let metadata = "Metadata"
    static let description = "Description"
    static let event = "Event"
    static let parameter = "Parameter"
    static let parameterCurve = "ParameterCurve"
    static let time = "Time"
    static let eventType = "EventType"
    static let eventDuration = "EventDuration"
    static let eventParameters = "EventParameters"
    static let eventWaveformPath = "EventWaveformPath"
    static let eventWaveformLoopEnabled = "EventWaveformLoopEnabled"
    static let eventWaveformUseVolumeEnvelope = "EventWaveformUseVolumeEnvelope"
    static let parameterID = "ParameterID"
    static let parameterValue = "ParameterValue"
    static let controlPoints = "ParameterCurveControlPoints"
}

private enum EventType {
    static let hapticTransient = "HapticTransient"
    static let hapticContinuous = "HapticContinuous"
    static let audioCustom = "AudioCustom"
}

/// The key of the line of a description that lists the .ahap files to play along, as Hapticlabs
/// Studio writes it: `AHAP_FILES=[pattern_2.ahap,pattern_3.ahap]`
private let supportingFilesKey = "AHAP_FILES"

/// The parameters of events that play. Core Haptics clamps values to their range, from 0 to 1, and
/// plays the default for parameters an event doesn't have.
private enum EventParameter: String, CaseIterable {
    case hapticIntensity = "HapticIntensity"
    case hapticSharpness = "HapticSharpness"
    case attackTime = "AttackTime"
    case decayTime = "DecayTime"
    case releaseTime = "ReleaseTime"
    /// 1 for an envelope that holds until the event ends, 0 for one that falls right after rising
    case sustained = "Sustained"
    case audioVolume = "AudioVolume"

    var defaultValue: Double {
        switch self {
        case .hapticIntensity, .sustained, .audioVolume:
            return 1
        case .hapticSharpness:
            return 0.5
        case .attackTime, .decayTime, .releaseTime:
            return 0
        }
    }
}

/// The parameters that `Parameter` and `ParameterCurve` entries change, which apply to all events
/// of the file.
private enum ControlID: String, CaseIterable {
    case hapticIntensity = "HapticIntensityControl"
    case hapticSharpness = "HapticSharpnessControl"
    case hapticAttackTime = "HapticAttackTimeControl"
    case hapticDecayTime = "HapticDecayTimeControl"
    case hapticReleaseTime = "HapticReleaseTimeControl"
    /// Multiplies the volume of audio events that start after it
    case audioVolume = "AudioVolumeControl"

    /// The engine's control, for the haptic ones
    var hapticControl: ControlParameter? {
        switch self {
        case .hapticIntensity:
            return .hapticIntensity
        case .hapticSharpness:
            return .hapticSharpness
        case .hapticAttackTime:
            return .hapticAttackTime
        case .hapticDecayTime:
            return .hapticDecayTime
        case .hapticReleaseTime:
            return .hapticReleaseTime
        case .audioVolume:
            return nil
        }
    }

    var range: ClosedRange<Double> {
        hapticControl?.range ?? 0...1
    }
}

/// What an .ahap file holds: one Core Haptics pattern, the audio it plays, and what Hapticlabs
/// Studio's exports say in their description.
struct DecodedAhap: Equatable {
    var pattern: HapticPattern
    /// The `AudioCustom` events as media, with paths relative to the file, each at its volume times
    /// the volume control where it starts
    var media: [MediaClip]
    /// The .ahap files that play along with this one, as the description's `AHAP_FILES` lists them:
    /// paths relative to this file's directory
    var supportingFiles: [String]
    /// What the file holds that doesn't play, for the log
    var warnings: [String]
}

/// Why a file isn't an .ahap file.
struct NotAnAhapFile: Error, CustomStringConvertible {
    var description: String {
        "Not a JSON object with a \"\(Key.pattern)\" array"
    }
}

/// Reads an .ahap file. Like Core Haptics, it clamps values to their ranges and ignores what it
/// doesn't know. What it knows but doesn't play, such as synthesized audio, is listed in the
/// result's warnings.
///
/// - Parameter json: The content of the .ahap file
/// - Throws: `NotAnAhapFile`, or the error of the JSON, if `json` isn't a JSON object with a
///   `Pattern` array
func parseAhap(_ json: Data) throws -> DecodedAhap {
    guard let root = try JSONSerialization.jsonObject(with: json) as? [String: Any],
          let entries = root[Key.pattern] as? [Any]
    else {
        throw NotAnAhapFile()
    }
    var warnings = Warnings()
    var events: [HapticEvent] = []
    var audioEvents: [AudioEvent] = []
    var curves: [ParameterCurve] = []
    var parameters: [DynamicParameter] = []
    var volumeControlChanges: [ControlChange] = []
    var unknownEventTypes: [String] = []

    for entry in entries.compactMap({ $0 as? [String: Any] }) {
        if let event = entry[Key.event] as? [String: Any] {
            let eventType = event[Key.eventType] as? String ?? ""
            switch eventType {
            case EventType.hapticTransient, EventType.hapticContinuous:
                events.append(hapticEvent(of: event, isTransient: eventType == EventType.hapticTransient, warnings: &warnings))
            case EventType.audioCustom:
                if let audioEvent = audioEvent(of: event, warnings: &warnings) {
                    audioEvents.append(audioEvent)
                }
            default:
                unknownEventTypes.append(eventType)
            }
        } else if let parameter = entry[Key.parameter] as? [String: Any] {
            guard let control = controlID(of: parameter, warnings: &warnings), let value = finite(parameter[Key.parameterValue]) else {
                continue
            }
            let time = time(of: parameter)
            let clampedValue = value.clamped(to: control.range)
            if let hapticControl = control.hapticControl {
                parameters.append(DynamicParameter(parameter: hapticControl, time: time, value: clampedValue))
            } else {
                volumeControlChanges.append(ControlChange(time: time, points: [ControlPoint(time: time, value: clampedValue)]))
            }
        } else if let curve = entry[Key.parameterCurve] as? [String: Any] {
            guard let control = controlID(of: curve, warnings: &warnings) else {
                continue
            }
            let time = time(of: curve)
            let points = controlPoints(of: curve, in: control.range)
            guard !points.isEmpty else {
                continue
            }
            if let hapticControl = control.hapticControl {
                curves.append(ParameterCurve(parameter: hapticControl, time: time, controlPoints: points))
            } else {
                volumeControlChanges.append(ControlChange(time: time, points: points.map { ControlPoint(time: time + $0.time, value: $0.value) }))
            }
        }
    }
    for eventType in unknownEventTypes {
        warnings.add("Events of type \"\(eventType)\" don't play")
    }

    let volumeControl = stablySorted(volumeControlChanges, by: \.time)
    let media = audioEvents.map { event in
        MediaClip(
            link: event.waveformPath,
            start: event.time,
            duration: event.duration,
            volume: event.volume * value(of: volumeControl, after: event.time, default: EventParameter.audioVolume.defaultValue)
        )
    }
    let description = (root[Key.metadata] as? [String: Any])?[Key.description] as? String ?? ""
    return DecodedAhap(
        pattern: HapticPattern(events: events, parameterCurves: curves, dynamicParameters: parameters),
        media: media,
        supportingFiles: supportingFiles(of: description),
        warnings: warnings.messages
    )
}

/// - Returns: The paths `description` lists in a line such as `AHAP_FILES=[a.ahap,b.ahap]`
func supportingFiles(of description: String) -> [String] {
    guard let list = descriptionValue(of: description, key: supportingFilesKey), list.hasPrefix("["), list.hasSuffix("]") else {
        return []
    }
    return list.dropFirst().dropLast().split(separator: ",")
        .map { $0.trimmingCharacters(in: .whitespaces) }
        .filter { !$0.isEmpty }
}

/// An `AudioCustom` event: an audio file playing along.
private struct AudioEvent {
    var time: TimeInterval
    /// The `EventWaveformPath`
    var waveformPath: String
    /// In seconds, after which the audio is cut off. Nil to play all of it
    var duration: TimeInterval?
    /// From 0 to 1
    var volume: Double
}

/// A curve or dynamic parameter of a control, as the points it goes through, at their times in the
/// pattern.
private struct ControlChange {
    /// When it takes effect
    var time: TimeInterval
    /// In order of their times. One for a dynamic parameter
    var points: [ControlPoint]
}

/// Warnings in the order they came up, each once.
private struct Warnings {
    private(set) var messages: [String] = []

    mutating func add(_ message: String) {
        if !messages.contains(message) {
            messages.append(message)
        }
    }
}

/// - Parameter isTransient: Whether the event is a `HapticTransient` rather than a `HapticContinuous`
private func hapticEvent(of event: [String: Any], isTransient: Bool, warnings: inout Warnings) -> HapticEvent {
    let parameters = eventParameters(of: event, warnings: &warnings)
    return HapticEvent(
        kind: isTransient ? .transient : .continuous,
        time: time(of: event),
        duration: isTransient ? 0 : min(duration(of: event) ?? 0, maxContinuousEventDuration),
        intensity: parameters[.hapticIntensity],
        sharpness: parameters[.hapticSharpness],
        attackTime: parameters[.attackTime],
        decayTime: parameters[.decayTime],
        releaseTime: parameters[.releaseTime],
        isSustained: parameters[.sustained] != 0
    )
}

/// - Returns: The audio event, or nil if it names no audio file
private func audioEvent(of event: [String: Any], warnings: inout Warnings) -> AudioEvent? {
    guard let waveformPath = event[Key.eventWaveformPath] as? String, !waveformPath.isEmpty else {
        warnings.add("An audio event without an \(Key.eventWaveformPath) doesn't play")
        return nil
    }
    for key in [Key.eventWaveformLoopEnabled, Key.eventWaveformUseVolumeEnvelope] where bool(event[key]) {
        warnings.add("\(key) doesn't apply: audio plays once, without an envelope")
    }
    return AudioEvent(
        time: time(of: event),
        waveformPath: waveformPath,
        duration: duration(of: event),
        volume: eventParameters(of: event, warnings: &warnings)[.audioVolume]
    )
}

/// The values of the parameters of an event that play, clamped to their ranges, and the defaults
/// of the others.
private struct EventParameters {
    var values: [EventParameter: Double] = [:]

    subscript(parameter: EventParameter) -> Double {
        values[parameter] ?? parameter.defaultValue
    }
}

/// - Parameter warnings: Gets a warning for each parameter that doesn't play
private func eventParameters(of event: [String: Any], warnings: inout Warnings) -> EventParameters {
    var parameters = EventParameters()
    for entry in (event[Key.eventParameters] as? [Any] ?? []).compactMap({ $0 as? [String: Any] }) {
        let id = entry[Key.parameterID] as? String ?? ""
        guard let parameter = EventParameter(rawValue: id) else {
            warnings.add("The event parameter \"\(id)\" doesn't play")
            continue
        }
        if let value = finite(entry[Key.parameterValue]) {
            parameters.values[parameter] = value.clamped(to: 0...1)
        }
    }
    return parameters
}

/// - Returns: The control that a `Parameter` or `ParameterCurve` entry changes, or nil if it
///   doesn't apply
private func controlID(of entry: [String: Any], warnings: inout Warnings) -> ControlID? {
    let id = entry[Key.parameterID] as? String ?? ""
    guard let control = ControlID(rawValue: id) else {
        warnings.add("The parameter \"\(id)\" doesn't apply")
        return nil
    }
    return control
}

/// - Returns: The control points of a `ParameterCurve` entry, with times since the start of the
///   curve, in order of their times. Stable, so that points at the same time keep jumping from the
///   first to the second
private func controlPoints(of curve: [String: Any], in range: ClosedRange<Double>) -> [ControlPoint] {
    let points = (curve[Key.controlPoints] as? [Any] ?? []).compactMap { entry -> ControlPoint? in
        guard let point = entry as? [String: Any], let value = finite(point[Key.parameterValue]) else {
            return nil
        }
        return ControlPoint(time: time(of: point), value: value.clamped(to: range))
    }
    return stablySorted(points, by: \.time)
}

/// - Returns: The value of a control right after `time`: that of the latest of `changes` that took
///   effect by then, interpolated between its points, and after a jump at `time`. `neutralValue`
///   before the first change
private func value(of changes: [ControlChange], after time: TimeInterval, default neutralValue: Double) -> Double {
    guard let latest = changes.last(where: { $0.time <= time }) else {
        return neutralValue
    }
    let points = latest.points
    guard let next = points.firstIndex(where: { $0.time > time }) else {
        return points[points.count - 1].value
    }
    guard next > 0 else {
        return points[0].value
    }
    let before = points[next - 1]
    let after = points[next]
    return before.value + (after.value - before.value) * (time - before.time) / (after.time - before.time)
}

/// - Returns: The value of the first line of `description` that sets `key`, as in `KEY=value`, or
///   nil if no line does
private func descriptionValue(of description: String, key: String) -> String? {
    description.split(whereSeparator: \.isNewline)
        .map { $0.trimmingCharacters(in: .whitespaces) }
        .first { $0.hasPrefix("\(key)=") }
        .map { String($0.dropFirst(key.count + 1)) }
}

/// - Returns: The `Time` of `entry` in seconds, 0 if it has none
private func time(of entry: [String: Any]) -> TimeInterval {
    max(finite(entry[Key.time]) ?? 0, 0)
}

/// - Returns: The `EventDuration` of `event` in seconds, or nil if it has none
private func duration(of event: [String: Any]) -> TimeInterval? {
    finite(event[Key.eventDuration]).map { max($0, 0) }
}

/// - Returns: `value` as a number, or nil if it's none or not finite
private func finite(_ value: Any?) -> Double? {
    let number: Double?
    switch value {
    case let number as NSNumber:
        return number.doubleValue.isFinite ? number.doubleValue : nil
    case let double as Double:
        number = double
    case let int as Int:
        number = Double(int)
    default:
        number = nil
    }
    return number.flatMap { $0.isFinite ? $0 : nil }
}

private func bool(_ value: Any?) -> Bool {
    (value as? Bool) ?? ((value as? NSNumber)?.boolValue ?? false)
}

private extension Double {
    /// - Returns: The value, or the nearest bound of the range if it's outside
    func clamped(to range: ClosedRange<Double>) -> Double {
        Swift.min(Swift.max(self, range.lowerBound), range.upperBound)
    }
}

/// - Returns: `elements` sorted by `key`, keeping the order of elements with equal keys, which
///   `sorted` doesn't promise
private func stablySorted<Element, SortKey: Comparable>(_ elements: [Element], by key: KeyPath<Element, SortKey>) -> [Element] {
    elements.enumerated()
        .sorted { ($0.element[keyPath: key], $0.offset) < ($1.element[keyPath: key], $1.offset) }
        .map(\.element)
}
