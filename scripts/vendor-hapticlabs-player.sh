#!/bin/sh
# Copies the Swift sources of the given HapticlabsIO/swift-hapticlabs-player version into
# ios/HapticlabsPlayer/, and those of the HapticlabsIO/swift-haptics-engine version its podspec
# depends on into ios/HapticsEngine/ and ios/HapticsEngineVideo/. CocoaPods trunk is read-only,
# so the package can't depend on their pods, and React Native's spm_dependency only links in apps
# built with dynamic frameworks.
#
# HAPTICLABS_PLAYER_DIR and HAPTICS_ENGINE_DIR name checkouts to copy from instead of the
# releases, for changes not released yet.
set -eu
version="${1:?usage: $0 <HapticlabsPlayer version, e.g. 0.3.0>}"
ios_dir="$(cd "$(dirname "$0")/../ios" && pwd)"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# Puts the sources and podspecs of a version of a repository into $work/<repository>: those of
# the checkout in the given directory, if there is one, otherwise of the tag of the version
fetch() { # repository version checkout
  mkdir -p "$work/$1"
  if [ -n "$3" ]; then
    cp -R "$3/Sources" "$work/$1/Sources"
    cp "$3"/*.podspec "$work/$1/"
  else
    curl -fsSL "https://github.com/HapticlabsIO/$1/archive/refs/tags/v$2.tar.gz" | tar -xz -C "$work/$1" --strip-components=1
  fi
}

# Copies the Swift sources of a target of a fetched repository into ios/<target>, each with a
# header naming its origin
vendor() { # repository version target
  rm -rf "$ios_dir/$3"
  mkdir -p "$ios_dir/$3"
  for source in "$work/$1/Sources/$3"/*.swift; do
    {
      printf '// HapticlabsIO/%s v%s, copied by scripts/vendor-hapticlabs-player.sh: change it there, not here.\n\n' "$1" "$2"
      cat "$source"
    } > "$ios_dir/$3/$(basename "$source")"
  done
}

fetch swift-hapticlabs-player "$version" "${HAPTICLABS_PLAYER_DIR:-}"
engine_version=$(sed -n "s/.*s\.dependency 'HapticsEngine', '~> \([0-9.]*\)'.*/\1/p" "$work/swift-hapticlabs-player/HapticlabsPlayer.podspec")
if [ -z "$engine_version" ]; then
  echo "HapticlabsPlayer.podspec doesn't name the HapticsEngine version it depends on" >&2
  exit 1
fi
fetch swift-haptics-engine "$engine_version" "${HAPTICS_ENGINE_DIR:-}"
vendor swift-hapticlabs-player "$version" HapticlabsPlayer
vendor swift-haptics-engine "$engine_version" HapticsEngine
vendor swift-haptics-engine "$engine_version" HapticsEngineVideo
echo "Copied HapticlabsPlayer $version and HapticsEngine $engine_version into $ios_dir"
