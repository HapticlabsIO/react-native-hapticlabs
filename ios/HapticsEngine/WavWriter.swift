// HapticlabsIO/swift-haptics-engine v0.1.0, copied by scripts/vendor-hapticlabs-player.sh: change it there, not here.

import Foundation

/// Writes interleaved 16-bit little-endian PCM to a WAV file.
///
/// Keeps only the first two channels, as audio players play mono or stereo. Call `close()` once
/// all PCM is written, which completes the file.
final class WavWriter {
    private static let headerSize = 44
    private static let pcmFormatChunkSize: UInt32 = 16
    private static let pcmFormat: UInt16 = 1
    private static let bytesPerSample = 2
    private static let maxChannelCount = 2

    private let sampleRate: Int
    private let pcmChannelCount: Int
    private let channelCount: Int
    private let output: FileHandle
    private var dataSize = 0

    /// - Parameter pcmChannelCount: The number of channels of the PCM passed to `write(_:)`
    init(file: URL, sampleRate: Int, pcmChannelCount: Int) throws {
        self.sampleRate = sampleRate
        self.pcmChannelCount = pcmChannelCount
        channelCount = min(pcmChannelCount, Self.maxChannelCount)
        // The header is filled in on close, once the data size is known
        guard FileManager.default.createFile(atPath: file.path, contents: Data(count: Self.headerSize)) else {
            throw CocoaError(.fileWriteUnknown, userInfo: [NSFilePathErrorKey: file.path])
        }
        output = try FileHandle(forWritingTo: file)
        try output.seekToEnd()
    }

    /// Appends whole frames of interleaved 16-bit PCM.
    func write(_ pcm: Data) throws {
        let data = pcmChannelCount == channelCount ? pcm : firstChannels(of: pcm)
        try output.write(contentsOf: data)
        dataSize += data.count
    }

    func close() throws {
        try output.seek(toOffset: 0)
        try output.write(contentsOf: header())
        try output.close()
    }

    private func firstChannels(of pcm: Data) -> Data {
        let pcmFrameSize = pcmChannelCount * Self.bytesPerSample
        let keptFrameSize = channelCount * Self.bytesPerSample
        let frameCount = pcm.count / pcmFrameSize
        var kept = Data(capacity: frameCount * keptFrameSize)
        for frame in 0..<frameCount {
            let frameStart = pcm.startIndex + frame * pcmFrameSize
            kept.append(pcm[frameStart..<frameStart + keptFrameSize])
        }
        return kept
    }

    private func header() -> Data {
        let blockAlign = channelCount * Self.bytesPerSample
        var header = Data(capacity: Self.headerSize)
        header.append(ascii: "RIFF")
        header.append(littleEndian: UInt32(Self.headerSize - 8 + dataSize))
        header.append(ascii: "WAVE")
        header.append(ascii: "fmt ")
        header.append(littleEndian: Self.pcmFormatChunkSize)
        header.append(littleEndian: Self.pcmFormat)
        header.append(littleEndian: UInt16(channelCount))
        header.append(littleEndian: UInt32(sampleRate))
        header.append(littleEndian: UInt32(sampleRate * blockAlign))
        header.append(littleEndian: UInt16(blockAlign))
        header.append(littleEndian: UInt16(Self.bytesPerSample * 8))
        header.append(ascii: "data")
        header.append(littleEndian: UInt32(dataSize))
        return header
    }
}

private extension Data {
    mutating func append(ascii: String) {
        append(contentsOf: ascii.utf8)
    }

    mutating func append<T: FixedWidthInteger>(littleEndian value: T) {
        Swift.withUnsafeBytes(of: value.littleEndian) { append(contentsOf: $0) }
    }
}
