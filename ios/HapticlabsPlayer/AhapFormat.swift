// HapticlabsIO/swift-hapticlabs-player v0.3.0, copied by scripts/vendor-hapticlabs-player.sh: change it there, not here.

import Foundation
#if canImport(HapticsEngine)
import HapticsEngine
#endif

/// Apple's AHAP format, of Core Haptics patterns, for the haptics engine.
///
/// A file plays along with the .ahap files its description lists in `AHAP_FILES`, as Hapticlabs
/// Studio exports haptics that take several patterns, and with the audio files its `AudioCustom`
/// events name. What a file holds that doesn't play is logged as a warning.
public struct AhapFormat: HapticFormat {
    public let name = ".ahap"

    public init() {}

    public func decode(_ source: HapticSource) throws -> HapticContent {
        let decoded = try decodedAhap(of: source)
        #if canImport(os)
        for warning in decoded.warnings {
            playerLogger.warning("\(warning, privacy: .public) in \(source.path, privacy: .public)")
        }
        #endif
        return decoded.content
    }
}

/// What an .ahap file plays, with what it holds that doesn't.
struct DecodedAhapContent: Equatable {
    var content: HapticContent
    var warnings: [String]
}

/// - Returns: What the .ahap file of `source` plays, along with the files its description lists
/// - Throws: If the file or one of those isn't an .ahap file, or can't be read
func decodedAhap(of source: HapticSource) throws -> DecodedAhapContent {
    let file = try parseAhap(source.bytes)
    let supportingFiles = try file.supportingFiles.map { try parseAhap(source.readSibling($0)) }
    return decodedAhapContent(of: [file] + supportingFiles)
}

/// - Parameter files: The .ahap files that play together, each a pattern of its own, as Core
///   Haptics mixes the events of all patterns
/// - Returns: Their patterns, leaving out those without events, which play nothing, and their
///   media
func decodedAhapContent(of files: [DecodedAhap]) -> DecodedAhapContent {
    var warnings: [String] = []
    for warning in files.flatMap(\.warnings) where !warnings.contains(warning) {
        warnings.append(warning)
    }
    return DecodedAhapContent(
        content: HapticContent(
            patterns: files.map(\.pattern).filter { !$0.events.isEmpty },
            media: files.flatMap(\.media)
        ),
        warnings: warnings
    )
}
