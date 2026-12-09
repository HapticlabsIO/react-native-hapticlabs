// HapticlabsIO/swift-haptics-engine v0.1.0, copied by scripts/vendor-hapticlabs-player.sh: change it there, not here.

import Foundation

/// The longest a Core Haptics continuous event lasts, in seconds. Longer events end there
public let maxContinuousEventDuration: TimeInterval = 30

/// A haptic event of a Core Haptics pattern: a brief impulse, or a vibration shaped by an envelope.
public struct HapticEvent: Equatable, Sendable {
    public enum Kind: Sendable {
        /// A brief impulse, like a tap
        case transient
        /// A vibration lasting `duration`. Its intensity rises over the attack time, then holds
        /// until the event ends if the event is sustained, or falls over the decay time, and falls
        /// over the release time once the event ends
        case continuous
    }

    public var kind: Kind
    /// Seconds since the start of the pattern
    public var time: TimeInterval
    /// How long a continuous event lasts, in seconds. 0 for a transient
    public var duration: TimeInterval
    /// How strong the event plays, from 0 to 1, where 1 is full scale
    public var intensity: Double
    /// Where in the range of the device's actuator the event plays, from 0 at the lowest frequency
    /// to 1 at the highest, like Core Haptics' sharpness
    public var sharpness: Double
    /// How long the envelope of a continuous event takes to rise, as Core Haptics' adjuster from
    /// 0, no time, to 1
    public var attackTime: Double
    /// How long the envelope of a continuous event that isn't sustained takes to fall after rising,
    /// as an adjuster from 0 to 1
    public var decayTime: Double
    /// How long the envelope of a continuous event takes to fall once the event ends, as an
    /// adjuster from 0 to 1
    public var releaseTime: Double
    /// Whether the envelope of a continuous event holds until the event ends, rather than falling
    /// right after rising
    public var isSustained: Bool

    public init(
        kind: Kind,
        time: TimeInterval,
        duration: TimeInterval = 0,
        intensity: Double = 1,
        sharpness: Double = 0.5,
        attackTime: Double = 0,
        decayTime: Double = 0,
        releaseTime: Double = 0,
        isSustained: Bool = true
    ) {
        self.kind = kind
        self.time = time
        self.duration = duration
        self.intensity = intensity
        self.sharpness = sharpness
        self.attackTime = attackTime
        self.decayTime = decayTime
        self.releaseTime = releaseTime
        self.isSustained = isSustained
    }

    /// When the event ends, in seconds since the start of the pattern: a transient at its time, a
    /// continuous event after its duration, before its release
    public var end: TimeInterval {
        time + duration
    }
}

/// A parameter that changes how all events of a pattern play, as a `DynamicParameter` sets it and
/// a `ParameterCurve` ramps it. Until one does, it's at its `neutralValue`.
public enum ControlParameter: CaseIterable, Sendable {
    /// Multiplies the intensity of the events, from 0 to 1
    case hapticIntensity
    /// Adds to the sharpness of continuous events, from -1 to 1
    case hapticSharpness
    /// Adds to the attack time of continuous events, from -1 to 1
    case hapticAttackTime
    /// Adds to the decay time of continuous events, from -1 to 1
    case hapticDecayTime
    /// Adds to the release time of continuous events, from -1 to 1
    case hapticReleaseTime

    /// The value that leaves events as they are
    public var neutralValue: Double {
        self == .hapticIntensity ? 1 : 0
    }

    public var range: ClosedRange<Double> {
        self == .hapticIntensity ? 0...1 : -1...1
    }
}

/// A point of a `ParameterCurve`.
public struct ControlPoint: Equatable, Sendable {
    /// Seconds since the start of the curve
    public var time: TimeInterval
    public var value: Double

    public init(time: TimeInterval, value: Double) {
        self.time = time
        self.value = value
    }
}

/// A control parameter changing linearly from control point to control point, from the first
/// point's value at the start of the curve to the last's, which it holds. Two points at the same
/// time make a jump.
public struct ParameterCurve: Equatable, Sendable {
    public var parameter: ControlParameter
    /// Seconds since the start of the pattern
    public var time: TimeInterval
    /// In order of their times, with times since the start of the curve
    public var controlPoints: [ControlPoint]

    public init(parameter: ControlParameter, time: TimeInterval, controlPoints: [ControlPoint]) {
        self.parameter = parameter
        self.time = time
        self.controlPoints = controlPoints
    }
}

/// A control parameter set to a value from a time on.
public struct DynamicParameter: Equatable, Sendable {
    public var parameter: ControlParameter
    /// Seconds since the start of the pattern
    public var time: TimeInterval
    public var value: Double

    public init(parameter: ControlParameter, time: TimeInterval, value: Double) {
        self.parameter = parameter
        self.time = time
        self.value = value
    }
}

/// A Core Haptics pattern: events that play together, and the parameters that change how all of
/// them play. Core Haptics mixes the patterns of a playback, and those of the playbacks that play
/// together.
public struct HapticPattern: Equatable, Sendable {
    public var events: [HapticEvent]
    public var parameterCurves: [ParameterCurve]
    public var dynamicParameters: [DynamicParameter]

    public init(events: [HapticEvent], parameterCurves: [ParameterCurve] = [], dynamicParameters: [DynamicParameter] = []) {
        self.events = events
        self.parameterCurves = parameterCurves
        self.dynamicParameters = dynamicParameters
    }

    /// How long the pattern plays, in seconds, as far as its events tell: until the last of them
    /// ends. Core Haptics plays the release of a continuous event after that
    public var duration: TimeInterval {
        events.map(\.end).max() ?? 0
    }
}

/// - Returns: `value` within `range`
func clamped(_ value: Double, to range: ClosedRange<Double>) -> Double {
    min(max(value, range.lowerBound), range.upperBound)
}
