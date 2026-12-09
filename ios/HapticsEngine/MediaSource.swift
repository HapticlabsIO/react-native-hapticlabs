// HapticlabsIO/swift-haptics-engine v0.1.0, copied by scripts/vendor-hapticlabs-player.sh: change it there, not here.

import Foundation

/// A haptic or media file, in the app's resources or the filesystem.
enum FileLocation: Equatable, Sendable {
    /// A path relative to the app's resources directory
    case resource(String)
    /// An absolute path in the filesystem
    case fileSystem(String)
}

/// Media that a haptic file links to.
enum MediaSource: Equatable, Sendable {
    /// Media at an http(s) URL
    case url(String)
    case file(FileLocation)
}

/// Media that a haptic file links to, with the volume its audio plays at.
struct LinkedMedia: Equatable, Sendable {
    let source: MediaSource
    /// From 0 to `fullVolume`
    let volume: Float
}

/// - Parameter path: An absolute path in the filesystem, or a path in the app's resources
func fileLocation(of path: String) -> FileLocation {
    path.hasPrefix("/") ? .fileSystem(path) : .resource(normalized(path))
}

/// - Parameters:
///   - link: An http(s) URL, a file URL, an absolute path in the filesystem, or a path relative to
///     the directory of `location`
///   - location: The haptic file that links the media
/// - Returns: The media `link` points to, or nil if it's none of the above
func mediaSource(of link: String, relativeTo location: FileLocation) -> MediaSource? {
    switch scheme(of: link) {
    case "http", "https":
        return .url(link)
    case "file":
        guard let path = URL(string: link)?.path, !path.isEmpty else {
            return nil
        }
        return .file(.fileSystem(path))
    case nil where link.isEmpty:
        return nil
    case nil where link.hasPrefix("/"):
        return .file(.fileSystem(link))
    case nil:
        return .file(location.sibling(link))
    default:
        return nil
    }
}

/// Like `mediaSource(of:relativeTo:)`, and reads the volume from the `volumeParameter` of http(s)
/// URLs and file URLs. Paths play at `fullVolume`, as they may contain a "?".
func linkedMedia(of link: String, relativeTo location: FileLocation) -> LinkedMedia? {
    switch scheme(of: link) {
    case "http", "https", "file":
        let (linkWithoutVolume, volume) = splitVolume(of: link)
        return mediaSource(of: linkWithoutVolume, relativeTo: location).map { LinkedMedia(source: $0, volume: volume) }
    default:
        return mediaSource(of: link, relativeTo: location).map { LinkedMedia(source: $0, volume: fullVolume) }
    }
}

extension FileLocation {
    /// The path of the file, absolute in the filesystem or in the app's resources
    var path: String {
        switch self {
        case .resource(let path), .fileSystem(let path):
            return path
        }
    }

    /// - Returns: The location of `relativePath` from the directory of this location
    func sibling(_ relativePath: String) -> FileLocation {
        switch self {
        case .resource(let path):
            return .resource(normalized(directory(of: path) + relativePath))
        case .fileSystem(let path):
            return .fileSystem(normalized(directory(of: path) + relativePath))
        }
    }

    /// - Parameter resourcesDirectory: Where paths in the app's resources start
    /// - Returns: Where the file is read from
    func url(in resourcesDirectory: URL) -> URL {
        switch self {
        case .resource(let path):
            return resourcesDirectory.appendingPathComponent(path)
        case .fileSystem(let path):
            return URL(fileURLWithPath: path)
        }
    }
}

extension MediaSource {
    /// Where the media is, as an http(s) URL, an absolute path in the filesystem or a path in the
    /// app's resources, like the paths of haptic files
    var path: String {
        switch self {
        case .url(let url):
            return url
        case .file(let location):
            return location.path
        }
    }

    /// What renders of the media are cached by, telling apart both the kind and the location of
    /// media
    var cacheKey: String {
        switch self {
        case .url(let url):
            return "url:\(url)"
        case .file(.resource(let path)):
            return "resource:\(path)"
        case .file(.fileSystem(let path)):
            return "file:\(path)"
        }
    }
}

/// - Returns: `path` without "." components, and without ".." components along with the components
///   they lead out of, where there are any
func normalized(_ path: String) -> String {
    let isAbsolute = path.hasPrefix("/")
    var components: [Substring] = []
    for component in path.split(separator: "/") {
        switch component {
        case ".":
            continue
        case "..":
            if let last = components.last, last != ".." {
                components.removeLast()
            } else if !isAbsolute {
                // Leads out of the directory the path is relative to. The root's parent is the root
                components.append(component)
            }
        default:
            components.append(component)
        }
    }
    return (isAbsolute ? "/" : "") + components.joined(separator: "/")
}

/// - Returns: The directory of the file at `path`, ending in "/", or "" if `path` is just a name
private func directory(of path: String) -> String {
    path.lastIndex(of: "/").map { String(path[...$0]) } ?? ""
}

/// - Returns: The lowercase scheme of `link` if it's a URI with one, like "https" of
///   "https://example.com", or nil if it's a path
private func scheme(of link: String) -> String? {
    // A letter, followed by letters, digits, "+", "-" and "."
    guard let colon = link.firstIndex(of: ":"), let first = link.first, first.isASCII && first.isLetter else {
        return nil
    }
    let scheme = link[..<colon]
    let isScheme = scheme.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || "+-.".contains($0)) }
    return isScheme ? scheme.lowercased() : nil
}
