// HapticlabsIO/swift-haptics-engine v0.1.0, copied by scripts/vendor-hapticlabs-player.sh: change it there, not here.

import Foundation

/// The query parameter of a media link that sets the volume its audio plays at.
let volumeParameter = "hl_volume"

/// The volume of media audio as it is, from 0 for silence to this.
let fullVolume: Float = 1

/// - Returns: `link` without its `volumeParameter`, which servers of media needn't see, and the
///   volume it set. That's the first parameter if there are several, clamped to 0...`fullVolume`,
///   or `fullVolume` if it's missing or not a number
func splitVolume(of link: String) -> (link: String, volume: Float) {
    let fragmentStart = link.firstIndex(of: "#") ?? link.endIndex
    guard let queryMark = link[..<fragmentStart].firstIndex(of: "?") else {
        return (link, fullVolume)
    }
    let parameters = link[link.index(after: queryMark)..<fragmentStart].split(separator: "&", omittingEmptySubsequences: false)
    let volumeParameters = parameters.filter { name(of: $0) == volumeParameter }
    guard let firstVolumeParameter = volumeParameters.first else {
        return (link, fullVolume)
    }
    let otherParameters = parameters.filter { name(of: $0) != volumeParameter }
    let query = otherParameters.isEmpty ? "" : "?" + otherParameters.joined(separator: "&")
    return (String(link[..<queryMark]) + query + String(link[fragmentStart...]), volume(of: firstVolumeParameter))
}

/// - Returns: The part of `parameter` before its "="
private func name(of parameter: Substring) -> Substring {
    parameter.prefix { $0 != "=" }
}

private func volume(of parameter: Substring) -> Float {
    guard let equalsSign = parameter.firstIndex(of: "="),
          let volume = Float(parameter[parameter.index(after: equalsSign)...]),
          volume.isFinite
    else {
        return fullVolume
    }
    return min(max(volume, 0), fullVolume)
}
