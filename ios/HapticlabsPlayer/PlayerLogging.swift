// HapticlabsIO/swift-hapticlabs-player v0.3.0, copied by scripts/vendor-hapticlabs-player.sh: change it there, not here.

#if canImport(os)
import os

/// What the player logs, under its subsystem in Console. Named apart from the engine's `logger`,
/// as the React Native and Unity packages compile the player's sources and the engine's into one
/// module
let playerLogger = Logger(subsystem: "io.hapticlabs.hapticlabsplayer", category: "HapticlabsPlayer")
#endif
