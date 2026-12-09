import NativeHapticlabs from './NativeHapticlabs';

/**
 * How well an Android device plays haptics:
 * - `0`: The device does not support haptics.
 * - `1`: The device supports on/off haptic feedback.
 * - `2`: The device supports amplitude control haptic feedback.
 * - `3`: The device supports fully customizable audio-coupled haptic feedback.
 * - `4`: The device supports parametric envelope-controlled haptic feedback.
 */
export type AndroidHapticSupportLevel = 0 | 1 | 2 | 3 | 4;

/**
 * How a file is loaded.
 */
export interface LoadOptions {
  /**
   * The playback method to load for, as a haptic support level, such as `3`
   * to always play OGGs. The device's level by default.
   *
   * *Note*: Only applies on Android.
   */
  hapticSupportLevel?: AndroidHapticSupportLevel;
}

/**
 * How a file plays. The scales and the offset change the haptics, and
 * `durationScale` stretches the audio of the file's media along with them.
 */
export interface PlaybackOptions extends LoadOptions {
  /**
   * Where to start playing, in seconds after the start, in the playback's
   * time, where `durationScale` stretched the haptics and the audio. Haptics
   * and audio that started before then play from there on, except transients,
   * which can't start part-way through. `0` or more, `0` by default.
   */
  seek?: number;
  /**
   * What to multiply the intensity of the haptics with, up to full scale. `0`
   * or more, `1` by default.
   */
  amplitudeScale?: number;
  /**
   * What to add to the sharpness of the haptics, from `-1` to `1`. It stays
   * from 0 to 1. `0` by default.
   */
  frequencyOffset?: number;
  /**
   * What to multiply the durations of the haptics with, such as `2` to play
   * them half as fast. More than `0`, `1` by default. Transients stay
   * transients. Stretches the media's audio too, by 0.5 to 2.
   */
  durationScale?: number;
  /**
   * Whether pulses play as the device's primitives on haptic support levels
   * 1, 2 and 4, which is crisper, but silences the other haptics around each
   * pulse for about a tenth of a second. `false` by default.
   *
   * *Note*: Only applies on Android.
   */
  accuratePulses?: boolean;
  /**
   * The volume of the media's audio, from `0` for silence to `1` for the
   * volume the file sets. `1` by default.
   */
  audioVolume?: number;
  /**
   * Aborts the playback when it's aborted, which completes the playback.
   */
  signal?: AbortSignal;
}

/**
 * The paths of the files that play on each platform.
 */
export interface PlatformPaths {
  /** The path to the AHAP file for iOS. */
  iosPath: string;
  /**
   * The path to the file for Android: an AHAP file, a vibration XML file, or
   * one of the deprecated formats, a HAC file, an HLA file, an OGG file or a
   * directory of HLA and OGG files. Relative to the assets directory or fully
   * qualified.
   */
  androidPath: string;
}

/** The formats the haptics engine's players play. */
export type EngineFormat = 'ahap' | 'xml';

/** The scalar playback options, with their defaults, as the native side takes them. */
interface NativePlaybackOptions {
  /** 0 to 4, or -1 for the device's */
  hapticSupportLevel: number;
  seek: number;
  amplitudeScale: number;
  frequencyOffset: number;
  durationScale: number;
  accuratePulses: boolean;
  audioVolume: number;
}

/** The ids of the playbacks started with `play`, so that they can be aborted. */
let nextPlaybackId = 1;

/**
 * The haptic support level a file plays with, as the native side takes it.
 *
 * @throws RangeError for a level other than 0 to 4
 */
export function nativeHapticSupportLevel({
  hapticSupportLevel,
}: LoadOptions): number {
  if (hapticSupportLevel === undefined) {
    return -1;
  }
  if (
    !Number.isInteger(hapticSupportLevel) ||
    hapticSupportLevel < 0 ||
    hapticSupportLevel > 4
  ) {
    throw new RangeError(
      `hapticSupportLevel must be 0 to 4: ${hapticSupportLevel}`
    );
  }
  return hapticSupportLevel;
}

/**
 * The scalar options of a playback, with their defaults, as the native side
 * takes them.
 *
 * @throws RangeError for options outside of their ranges
 */
export function nativePlaybackOptions(
  options: PlaybackOptions
): NativePlaybackOptions {
  const {
    seek = 0,
    amplitudeScale = 1,
    frequencyOffset = 0,
    durationScale = 1,
    accuratePulses = false,
    audioVolume = 1,
  } = options;
  const hapticSupportLevel = nativeHapticSupportLevel(options);
  if (!(seek >= 0 && Number.isFinite(seek))) {
    throw new RangeError(`seek must be 0 or more: ${seek}`);
  }
  if (!(amplitudeScale >= 0 && Number.isFinite(amplitudeScale))) {
    throw new RangeError(`amplitudeScale must be 0 or more: ${amplitudeScale}`);
  }
  if (!(frequencyOffset >= -1 && frequencyOffset <= 1)) {
    throw new RangeError(
      `frequencyOffset must be from -1 to 1: ${frequencyOffset}`
    );
  }
  if (!(durationScale > 0 && Number.isFinite(durationScale))) {
    throw new RangeError(`durationScale must be more than 0: ${durationScale}`);
  }
  if (!(audioVolume >= 0 && audioVolume <= 1)) {
    throw new RangeError(`audioVolume must be from 0 to 1: ${audioVolume}`);
  }
  return {
    hapticSupportLevel,
    seek,
    amplitudeScale,
    frequencyOffset,
    durationScale,
    accuratePulses,
    audioVolume,
  };
}

/**
 * Starts a native playback with an id of its own, which `signal` aborts.
 *
 * @param seek Where the playback starts, which it stays at if `signal` is
 * aborted already
 * @param play Starts the playback with its id, resolving once it completes or
 * is aborted, with where it was then
 * @returns Where the playback was when it completed or was aborted, in seconds
 * of its time, as `seek` counts them
 */
async function playAbortably(
  seek: number,
  signal: AbortSignal | undefined,
  play: (playbackId: number) => Promise<number>
): Promise<number> {
  if (signal?.aborted) {
    return seek;
  }
  const playbackId = nextPlaybackId++;
  const abort = () => NativeHapticlabs.abortPlayback(playbackId);
  signal?.addEventListener('abort', abort);
  try {
    return await play(playbackId);
  } finally {
    signal?.removeEventListener('abort', abort);
  }
}

/**
 * Plays a file with one of the haptics engine's players.
 *
 * @param videoViewId The id of the `HapticVideoView` that plays along, or -1
 * @param loop Whether the file and the video of `videoViewId` play on repeat
 * until aborted, each round lasting until both ended
 * @returns Where the playback was when it completed or was aborted, in seconds
 * of its time, as `seek` counts them: of the round it was in
 * @throws RangeError for options outside of their ranges
 */
export async function playFile(
  format: EngineFormat,
  path: string,
  options: PlaybackOptions,
  videoViewId: number = -1,
  loop: boolean = false
): Promise<number> {
  const {
    hapticSupportLevel,
    seek,
    amplitudeScale,
    frequencyOffset,
    durationScale,
    accuratePulses,
    audioVolume,
  } = nativePlaybackOptions(options);
  return playAbortably(seek, options.signal, (playbackId) =>
    NativeHapticlabs.play(
      playbackId,
      format,
      path,
      hapticSupportLevel,
      seek,
      amplitudeScale,
      frequencyOffset,
      durationScale,
      accuratePulses,
      audioVolume,
      videoViewId,
      loop
    )
  );
}

/**
 * Plays a `HapticVideoView` by itself, from `seek` seconds until its video
 * ends.
 *
 * @param loop Whether the video plays on repeat until aborted
 * @returns Where the video was when it ended or was aborted, in seconds
 */
export function playVideo(
  videoViewId: number,
  seek: number,
  signal: AbortSignal,
  loop: boolean
): Promise<number> {
  return playAbortably(seek, signal, (playbackId) =>
    NativeHapticlabs.playVideo(playbackId, videoViewId, seek, loop)
  );
}

/**
 * The format a file on Android plays as, by its extension.
 */
export function androidFormat(
  path: string
): EngineFormat | 'hac' | 'hla' | 'ogg' | 'directory' {
  const extension = path.slice(path.lastIndexOf('.') + 1).toLowerCase();
  if (path.lastIndexOf('.') <= path.lastIndexOf('/')) {
    return 'directory';
  }
  switch (extension) {
    case 'ahap':
    case 'xml':
    case 'hac':
    case 'hla':
    case 'ogg':
      return extension;
    default:
      return 'directory';
  }
}
