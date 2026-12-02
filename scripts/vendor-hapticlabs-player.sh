#!/bin/sh
# Copies HapticlabsPlayer.swift of the given HapticlabsIO/swift-hapticlabs-player version into ios/.
# CocoaPods trunk is read-only, so the package can't depend on the HapticlabsPlayer pod for new versions.
set -eu
version="${1:?usage: $0 <HapticlabsPlayer version, e.g. 0.2.2>}"
player_source=$(curl -fsSL "https://raw.githubusercontent.com/HapticlabsIO/swift-hapticlabs-player/v$version/Sources/HapticlabsPlayer/HapticlabsPlayer.swift")
printf '// HapticlabsIO/swift-hapticlabs-player v%s, copied by scripts/vendor-hapticlabs-player.sh: change it there, not here.\n\n%s\n' \
  "$version" "$player_source" > "$(dirname "$0")/../ios/HapticlabsPlayer.swift"
