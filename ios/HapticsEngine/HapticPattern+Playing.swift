// HapticlabsIO/swift-haptics-engine v0.1.0, copied by scripts/vendor-hapticlabs-player.sh: change it there, not here.

import Foundation

extension HapticPattern {
    /// - Returns: The pattern as a playback with `options` plays it: scaled, from where the playback
    ///   starts, with times from there
    func playing(_ options: HapticsOptions) -> HapticPattern {
        scaled(by: options).from(options.seek)
    }

    /// Scales the pattern.
    ///
    /// Core Haptics multiplies an event's intensity with the intensity control, and adds the
    /// sharpness control to a continuous event's sharpness. So intensities scale down through the
    /// events, which is exact, and up through both the events and the control, each up to full
    /// scale: exact wherever one of the two is at full scale, as in Hapticlabs Studio's exports,
    /// and louder than scaled where both are below it. The sharpness offset goes into the control,
    /// so that it applies where a curve rather than the events holds the sharpness, and into the
    /// transients, which the control doesn't reach.
    private func scaled(by options: HapticsOptions) -> HapticPattern {
        let amplitudeScale = options.amplitudeScale
        let frequencyOffset = options.frequencyOffset
        let durationScale = options.durationScale

        func controlValue(_ value: Double, of parameter: ControlParameter) -> Double {
            switch parameter {
            case .hapticIntensity:
                return amplitudeScale > 1 ? min(value * amplitudeScale, 1) : value
            case .hapticSharpness:
                return clamped(value + frequencyOffset, to: parameter.range)
            case .hapticAttackTime, .hapticDecayTime, .hapticReleaseTime:
                return value
            }
        }

        let events = self.events.map { event in
            var scaled = event
            scaled.time = event.time * durationScale
            scaled.duration = min(event.duration * durationScale, maxContinuousEventDuration)
            scaled.intensity = min(event.intensity * amplitudeScale, 1)
            if event.kind == .transient {
                scaled.sharpness = clamped(event.sharpness + frequencyOffset, to: 0...1)
            }
            return scaled
        }
        let curves = parameterCurves.map { curve in
            ParameterCurve(
                parameter: curve.parameter,
                time: curve.time * durationScale,
                controlPoints: curve.controlPoints.map {
                    ControlPoint(time: $0.time * durationScale, value: controlValue($0.value, of: curve.parameter))
                }
            )
        }
        var parameters = dynamicParameters.map {
            DynamicParameter(parameter: $0.parameter, time: $0.time * durationScale, value: controlValue($0.value, of: $0.parameter))
        }
        // Until something sets the sharpness control, it's at its default, which the offset applies
        // to as well
        if frequencyOffset != 0 && !sets(.hapticSharpness, at: 0) {
            let neutralValue = ControlParameter.hapticSharpness.neutralValue
            parameters.append(DynamicParameter(parameter: .hapticSharpness, time: 0, value: controlValue(neutralValue, of: .hapticSharpness)))
        }
        return HapticPattern(events: events, parameterCurves: curves, dynamicParameters: parameters)
    }

    /// - Returns: Whether a curve or dynamic parameter sets `parameter` from `time` on
    private func sets(_ parameter: ControlParameter, at time: TimeInterval) -> Bool {
        parameterCurves.contains { $0.parameter == parameter && $0.time == time }
            || dynamicParameters.contains { $0.parameter == parameter && $0.time == time }
    }

    /// - Returns: The part of the pattern from `seek` on, with times from there. Transients only
    ///   play if they start there or later. A continuous event that is sought into plays on from
    ///   there without its attack. Each control is where the pattern left it there
    private func from(_ seek: TimeInterval) -> HapticPattern {
        guard seek > 0 else {
            return self
        }
        let events = self.events.compactMap { event -> HapticEvent? in
            var sought = event
            switch event.kind {
            case .transient:
                guard event.time >= seek else {
                    return nil
                }
            case .continuous:
                guard event.end > seek else {
                    return nil
                }
                if event.time < seek {
                    sought.duration = event.end - seek
                    sought.attackTime = 0
                }
            }
            sought.time = max(event.time - seek, 0)
            return sought
        }

        var curves: [ParameterCurve] = []
        var parameters: [DynamicParameter] = []
        for parameter in ControlParameter.allCases {
            let changes = controlChanges(of: parameter)
            // Later changes override earlier ones from where they start, so where the playback
            // starts, the control is where the latest change before then leaves it
            if let latest = changes.last(where: { $0.time <= seek }) {
                let valueAtSeek = latest.value(at: seek)
                let remainingPoints = latest.points.filter { $0.time > seek }.map { ControlPoint(time: $0.time - seek, value: $0.value) }
                if remainingPoints.isEmpty {
                    parameters.append(DynamicParameter(parameter: parameter, time: 0, value: valueAtSeek))
                } else {
                    curves.append(ParameterCurve(
                        parameter: parameter,
                        time: 0,
                        controlPoints: [ControlPoint(time: 0, value: valueAtSeek)] + remainingPoints
                    ))
                }
            }
            for change in changes where change.time > seek {
                if change.isCurve {
                    curves.append(ParameterCurve(
                        parameter: parameter,
                        time: change.time - seek,
                        controlPoints: change.points.map { ControlPoint(time: $0.time - change.time, value: $0.value) }
                    ))
                } else {
                    parameters.append(DynamicParameter(parameter: parameter, time: change.time - seek, value: change.points[0].value))
                }
            }
        }
        return HapticPattern(events: events, parameterCurves: curves, dynamicParameters: parameters)
    }

    /// - Returns: The curves and dynamic parameters of `parameter`, in the order they take effect,
    ///   with times since the start of the pattern
    private func controlChanges(of parameter: ControlParameter) -> [ControlChange] {
        let curveChanges = parameterCurves.filter { $0.parameter == parameter && !$0.controlPoints.isEmpty }.map { curve in
            ControlChange(
                time: curve.time,
                points: stablySorted(curve.controlPoints.map { ControlPoint(time: curve.time + $0.time, value: $0.value) }, by: \.time),
                isCurve: true
            )
        }
        let parameterChanges = dynamicParameters.filter { $0.parameter == parameter }.map {
            ControlChange(time: $0.time, points: [ControlPoint(time: $0.time, value: $0.value)], isCurve: false)
        }
        return stablySorted(curveChanges + parameterChanges, by: \.time)
    }
}

/// A curve or dynamic parameter of a control, with times since the start of the pattern.
private struct ControlChange {
    /// When it takes effect
    var time: TimeInterval
    /// In order of their times. One for a dynamic parameter
    var points: [ControlPoint]
    var isCurve: Bool

    /// - Parameter time: Not before the change
    /// - Returns: The control's value at `time`: the first point's before it, the last point's
    ///   after it, and on the line between the points around it. After a jump at `time`
    func value(at time: TimeInterval) -> Double {
        guard let next = points.firstIndex(where: { $0.time > time }) else {
            return points[points.count - 1].value
        }
        guard next > 0 else {
            return points[0].value
        }
        let before = points[next - 1]
        let after = points[next]
        let fraction = (time - before.time) / (after.time - before.time)
        return before.value + (after.value - before.value) * fraction
    }
}

/// - Returns: `elements` sorted by `key`, keeping the order of elements with equal keys, which
///   `sorted` doesn't promise
private func stablySorted<Element, Key: Comparable>(_ elements: [Element], by key: KeyPath<Element, Key>) -> [Element] {
    elements.enumerated()
        .sorted { ($0.element[keyPath: key], $0.offset) < ($1.element[keyPath: key], $1.offset) }
        .map(\.element)
}
