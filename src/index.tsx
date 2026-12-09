import { Platform } from 'react-native';
import NativeHapticlabs, {
  type NativeHapticMetadata,
} from './NativeHapticlabs';
import { constants } from './constants';
import {
  androidFormat,
  nativeHapticSupportLevel,
  playFile,
  type AndroidHapticSupportLevel,
  type EngineFormat,
  type LoadOptions,
  type PlatformPaths,
  type PlaybackOptions,
} from './playback';

export {
  HapticVideoView,
  type HapticVideoPlaybackOptions,
  type HapticVideoViewProps,
} from './HapticVideoView';
export type {
  AndroidHapticSupportLevel,
  LoadOptions,
  PlatformPaths,
  PlaybackOptions,
};

/**
 * What a haptic file plays.
 */
export interface HapticMetadata {
  /**
   * The media the file links to, each as an http(s) URL, an absolute path in
   * the filesystem or a path in the app's assets (Android) or resources (iOS).
   * Empty if it links none.
   */
  mediaPaths: string[];
  /**
   * How long the file plays, in seconds: until both its haptics and its media
   * end. `Infinity` if its haptics repeat forever.
   */
  duration: number;
  /** Whether any of the media has audio. */
  referencesAudio: boolean;
  /** Whether any of the media has video. */
  referencesVideo: boolean;
}

async function getMetadataOfFile(
  format: EngineFormat,
  path: string
): Promise<HapticMetadata | null> {
  const metadata: NativeHapticMetadata | null =
    await NativeHapticlabs.getMetadata(format, path);
  if (metadata === null) {
    return null;
  }
  return {
    mediaPaths: metadata.mediaPaths,
    duration: metadata.duration < 0 ? Infinity : metadata.duration,
    referencesAudio: metadata.referencesAudio,
    referencesVideo: metadata.referencesVideo,
  };
}

/**
 * Plays an AHAP file from the specified `path`, together with the AHAP files
 * its description lists and the audio files it references.
 *
 * Plays right away if the file is preloaded, see `preloadAHAP`. Otherwise,
 * loads it in the background first.
 *
 * @param path The path to the AHAP file. On Android, this can be a path
 * relative to the assets directory or a fully qualified path. On iOS, a path
 * in the app's resources or a fully qualified path.
 * @param options How the file plays.
 * @returns A promise that resolves when the playback is complete or aborted,
 * and rejects for options outside of their ranges.
 */
export async function playAHAP(
  path: string,
  options: PlaybackOptions = {}
): Promise<void> {
  await playFile('ahap', path, options);
}

/**
 * Preloads an AHAP file for low-latency playback, and keeps it in memory
 * until `unloadAHAP` or `unloadAllAHAP`.
 *
 * @param path The path to the AHAP file, as for `playAHAP`.
 * @param options How the file is loaded.
 * @returns A promise that resolves once the file is loaded. From then on,
 * `playAHAP` starts right away.
 */
export async function preloadAHAP(
  path: string,
  options: LoadOptions = {}
): Promise<void> {
  await NativeHapticlabs.preload(
    'ahap',
    path,
    nativeHapticSupportLevel(options)
  );
}

/**
 * Unloads an AHAP file preloaded with `preloadAHAP`.
 *
 * @param path The path the file was preloaded with.
 * @param options The options the file was preloaded with.
 */
export function unloadAHAP(path: string, options: LoadOptions = {}): void {
  NativeHapticlabs.unload('ahap', path, nativeHapticSupportLevel(options));
}

/**
 * Unloads all AHAP files preloaded with `preloadAHAP`.
 */
export function unloadAllAHAP(): void {
  NativeHapticlabs.unloadAll('ahap');
}

/**
 * Gets what an AHAP file plays.
 *
 * @param path The path to the AHAP file, as for `playAHAP`.
 * @returns A promise that resolves to the file's metadata, or to `null` if the
 * file can't be read.
 */
export function getAHAPMetadata(path: string): Promise<HapticMetadata | null> {
  return getMetadataOfFile('ahap', path);
}

/**
 * Plays a vibration XML file from the specified `path`, together with the
 * media it links in an `hl_media` comment.
 *
 * Both of Android's root tags play, `vibration-effect` and `hapticPattern`.
 * Repeating effects play until the playback is aborted with the `signal`
 * option.
 *
 * *Note*: This command is only supported on Android.
 * @param path The path to the XML file. This can be a path relative to the
 * assets directory or a fully qualified path.
 * @param options How the file plays.
 * @returns A promise that resolves when the playback is complete or aborted,
 * and rejects for options outside of their ranges.
 */
export async function playAndroidXML(
  path: string,
  options: PlaybackOptions = {}
): Promise<void> {
  if (Platform.OS === 'android') {
    await playFile('xml', path, options);
  } else {
    console.error('Vibration XML playback is only supported on Android');
  }
}

/**
 * Preloads a vibration XML file for low-latency playback, and keeps it in
 * memory until `unloadAndroidXML` or `unloadAllAndroidXML`.
 *
 * *Note*: This command is only supported on Android.
 * @param path The path to the XML file, as for `playAndroidXML`.
 * @param options How the file is loaded.
 * @returns A promise that resolves once the file is loaded. From then on,
 * `playAndroidXML` starts right away.
 */
export async function preloadAndroidXML(
  path: string,
  options: LoadOptions = {}
): Promise<void> {
  if (Platform.OS === 'android') {
    await NativeHapticlabs.preload(
      'xml',
      path,
      nativeHapticSupportLevel(options)
    );
  } else {
    console.error('Vibration XML playback is only supported on Android');
  }
}

/**
 * Unloads a vibration XML file preloaded with `preloadAndroidXML`.
 *
 * *Note*: This command is only supported on Android.
 * @param path The path the file was preloaded with.
 * @param options The options the file was preloaded with.
 */
export function unloadAndroidXML(
  path: string,
  options: LoadOptions = {}
): void {
  if (Platform.OS === 'android') {
    NativeHapticlabs.unload('xml', path, nativeHapticSupportLevel(options));
  } else {
    console.error('Vibration XML playback is only supported on Android');
  }
}

/**
 * Unloads all vibration XML files preloaded with `preloadAndroidXML`.
 *
 * *Note*: This command is only supported on Android.
 */
export function unloadAllAndroidXML(): void {
  if (Platform.OS === 'android') {
    NativeHapticlabs.unloadAll('xml');
  } else {
    console.error('Vibration XML playback is only supported on Android');
  }
}

/**
 * Gets what a vibration XML file plays.
 *
 * *Note*: This command is only supported on Android.
 * @param path The path to the XML file, as for `playAndroidXML`.
 * @returns A promise that resolves to the file's metadata, or to `null` if the
 * file can't be read, or on iOS.
 */
export async function getAndroidXMLMetadata(
  path: string
): Promise<HapticMetadata | null> {
  if (Platform.OS === 'android') {
    return await getMetadataOfFile('xml', path);
  } else {
    console.error('Vibration XML playback is only supported on Android');
    return null;
  }
}

/**
 * Deletes the files rendered for AHAP and vibration XML files from disk, such
 * as the audio extracted from their media. They are rendered again when the
 * files play or preload next.
 */
export function clearHapticsCache(): void {
  NativeHapticlabs.clearCache();
}

/**
 * Whether options other than `signal` are set, which the deprecated formats
 * don't play with.
 */
function hasPlaybackOptions(options: PlaybackOptions): boolean {
  return Object.entries(options).some(
    ([name, value]) => name !== 'signal' && value !== undefined
  );
}

/**
 * Plays the haptic pattern specified by the `iosPath` on iOS and the
 * `androidPath` on Android.
 *
 * On iOS, this plays the AHAP file at `iosPath` like `playAHAP`. On Android,
 * `androidPath` plays by its extension: an AHAP file like `playAHAP`, a
 * vibration XML file like `playAndroidXML`, and the deprecated formats like
 * `playHAC`, `playHLA`, `playOGG` or `playAndroidHaptics`, without `options`.
 *
 * @param paths The paths of the files that play on each platform.
 * @param options How the file plays.
 * @returns A promise that resolves when the playback is complete or aborted.
 */
export async function playHaptics(
  { iosPath, androidPath }: PlatformPaths,
  options: PlaybackOptions = {}
): Promise<void> {
  if (Platform.OS === 'ios') {
    await playFile('ahap', iosPath, options);
  } else if (Platform.OS === 'android') {
    const format = androidFormat(androidPath);
    if (format === 'ahap' || format === 'xml') {
      await playFile(format, androidPath, options);
      return;
    }
    if (hasPlaybackOptions(options)) {
      console.warn(`Playback options don't apply to ${androidPath}`);
    }
    switch (format) {
      case 'hla':
        await NativeHapticlabs.playHLA(androidPath);
        break;
      case 'ogg':
        await NativeHapticlabs.playOGG(androidPath);
        break;
      default:
        await NativeHapticlabs.playAndroidHaptics(androidPath);
    }
  } else {
    console.error('Haptics are only supported on iOS and Android');
  }
}

/**
 * Preloads the file that `playHaptics` plays on the platform the app runs on,
 * like `preloadAHAP` or `preloadAndroidXML`. The deprecated formats preload
 * like `preloadAndroidHaptics` and `preloadOGG`.
 *
 * @param paths The paths of the files that play on each platform.
 * @param options How the file is loaded.
 * @returns A promise that resolves once the file is loaded.
 */
export async function preloadHaptics(
  { iosPath, androidPath }: PlatformPaths,
  options: LoadOptions = {}
): Promise<void> {
  if (Platform.OS === 'ios') {
    await preloadAHAP(iosPath, options);
  } else if (Platform.OS === 'android') {
    const format = androidFormat(androidPath);
    switch (format) {
      case 'ahap':
      case 'xml':
        await NativeHapticlabs.preload(
          format,
          androidPath,
          nativeHapticSupportLevel(options)
        );
        break;
      case 'ogg':
        NativeHapticlabs.preloadOGG(androidPath);
        break;
      case 'hla':
        console.error('HLA files are preloaded by their directory');
        break;
      default:
        NativeHapticlabs.preloadAndroidHaptics(androidPath);
    }
  } else {
    console.error('Haptics are only supported on iOS and Android');
  }
}

/**
 * Unloads the file that `preloadHaptics` preloaded on the platform the app
 * runs on.
 *
 * @param paths The paths the files were preloaded with.
 * @param options The options the file was preloaded with.
 */
export function unloadHaptics(
  { iosPath, androidPath }: PlatformPaths,
  options: LoadOptions = {}
): void {
  if (Platform.OS === 'ios') {
    unloadAHAP(iosPath, options);
  } else if (Platform.OS === 'android') {
    const format = androidFormat(androidPath);
    switch (format) {
      case 'ahap':
      case 'xml':
        NativeHapticlabs.unload(
          format,
          androidPath,
          nativeHapticSupportLevel(options)
        );
        break;
      case 'ogg':
        NativeHapticlabs.unloadOGG(androidPath);
        break;
      case 'hla':
        console.error('HLA files are unloaded by their directory');
        break;
      default:
        NativeHapticlabs.unloadAndroidHaptics(androidPath);
    }
  } else {
    console.error('Haptics are only supported on iOS and Android');
  }
}

/**
 * Unloads all AHAP and vibration XML files that were preloaded. The deprecated
 * formats stay loaded, see `unloadAllAndroidHaptics`.
 */
export function unloadAllHaptics(): void {
  NativeHapticlabs.unloadAll('ahap');
  if (Platform.OS === 'android') {
    NativeHapticlabs.unloadAll('xml');
  }
}

/**
 * Gets what the file that `playHaptics` plays on the platform the app runs on
 * plays.
 *
 * @param paths The paths of the files that play on each platform.
 * @returns A promise that resolves to the file's metadata, or to `null` if the
 * file can't be read, or is of one of the deprecated formats.
 */
export async function getHapticsMetadata({
  iosPath,
  androidPath,
}: PlatformPaths): Promise<HapticMetadata | null> {
  if (Platform.OS === 'ios') {
    return await getMetadataOfFile('ahap', iosPath);
  } else if (Platform.OS === 'android') {
    const format = androidFormat(androidPath);
    if (format === 'ahap' || format === 'xml') {
      return await getMetadataOfFile(format, androidPath);
    }
    console.error(`Metadata isn't available for ${androidPath}`);
    return null;
  } else {
    console.error('Haptics are only supported on iOS and Android');
    return null;
  }
}

/**
 * This command will play an HLA file from the specified `path`, including corresponding audio files.
 *
 * *Note*: This command is only supported on Android.
 * @deprecated HLA files are deprecated. Export AHAP or vibration XML files from Hapticlabs Studio instead, and play them with `playAHAP` or `playAndroidXML`.
 * @param path The path to the HLA file. This can be a path relative to the assets directory or a fully qualified path.
 * @returns A promise that resolves when the HLA file has been played.
 */
export async function playHLA(path: string): Promise<void> {
  if (Platform.OS === 'android') {
    return await NativeHapticlabs.playHLA(path);
  } else {
    console.error('HLA playback is only supported on Android');
  }
}

/**
 * This command will play an OGG file from the specified `path`, including encoded haptic feedback.
 * If the device's haptic support level is less than 3, the device will play the audio file without haptic feedback.
 *
 * *Note*: This command is only supported on Android.
 * @param path The path to the OGG file. This can be a path relative to the assets directory or a fully qualified path.
 * @returns A promise that resolves when the OGG file has been played.
 */
export async function playOGG(path: string): Promise<void> {
  if (Platform.OS === 'android') {
    return await NativeHapticlabs.playOGG(path);
  } else {
    console.error('OGG playback is only supported on Android');
  }
}

/**
 * This command will play a HAC file from the specified `path`, including corresponding audio files.
 *
 * The HAC file itself contains multiple haptic patterns for different haptic support levels.
 * The device will automatically select and play the optimal haptic pattern based on its haptic support level.
 *
 * *Note*: This command is only supported on Android.
 * @deprecated HAC files are deprecated. Export AHAP or vibration XML files from Hapticlabs Studio instead, and play them with `playAHAP` or `playAndroidXML`.
 * @param path The path to the HAC file. This can be a path relative to the assets directory or a fully qualified path.
 * @returns A promise that resolves when the HAC file has been played.
 */
export async function playHAC(path: string): Promise<void> {
  if (Platform.OS === 'android') {
    return NativeHapticlabs.playHAC(path);
  } else {
    console.error('HAC playback is only supported on Android');
  }
}

/**
 * This command will play a haptic pattern from the specified `directoryOrHACPath`.
 *
 * The type of input will be automatically detected:
 *
 * If a HAC file is specified, the function behaves like `playHAC`.
 *
 * If a directory is specified, the function will select and play the appropriate haptic pattern based on the device's haptic support level.
 * Depending on the device's haptic support level, different haptic feedback will be played.
 * For instance, if the device's haptic support level is 3, the device will play the haptic pattern
 * specified in the `lvl3` subdirectory. If the device's haptic support level is 0, no haptic feedback will be played.
 * Make sure that the directory follows the following structure:
 * ```
 * directoryPath
 * ├── lvl1
 * │   └── main.hla
 * ├── lvl2
 * │   └── main.hla
 * └── lvl3
 *     └── main.ogg
 * ```
 * *Note*: This command is only supported on Android.
 * @deprecated HAC files and HLA directories are deprecated. Export AHAP or vibration XML files from Hapticlabs Studio instead, and play them with `playAHAP` or `playAndroidXML`.
 * @param directoryOrHACPath The path to the haptic pattern directory or HAC file. This can be a path relative to the assets directory or a fully qualified path.
 * @returns A promise that resolves when the haptic pattern has been played.
 */
export async function playAndroidHaptics(
  directoryOrHACPath: string
): Promise<void> {
  if (Platform.OS === 'android') {
    return await NativeHapticlabs.playAndroidHaptics(directoryOrHACPath);
  } else {
    console.error('Android haptics are only supported on Android');
  }
}

/**
 * This command will preload the OGG file from the specified `path`.
 *
 * This is useful for reducing latency when playing haptic patterns. Currently,
 * OGG files will only be preloaded and cached if their uncompressed size is
 * less than 1 MB
 * (see [Android's SoundPool documentation](https://developer.android.com/reference/android/media/SoundPool)).
 *
 * *Note*: This command is only supported on Android.
 * @param path The path to the OGG file. The same you would pass to `playOGG`.
 */
export function preloadOGG(path: string): void {
  if (Platform.OS === 'android') {
    NativeHapticlabs.preloadOGG(path);
  } else {
    console.error('OGG haptics are only supported on Android');
  }
}

/**
 * This command will preload haptic patterns from the specified `directoryOrHACPath`.
 *
 * This is useful for reducing latency when playing haptic patterns. Currently,
 * only OGG files will be preloaded and cached, and only so if their
 * uncompressed size is less than 1 MB
 * (see [Android's SoundPool documentation](https://developer.android.com/reference/android/media/SoundPool)).
 *
 * *Note*: This command is only supported on Android.
 * @deprecated HAC files and HLA directories are deprecated, see `playAndroidHaptics`. Preload AHAP and vibration XML files with `preloadAHAP` and `preloadAndroidXML`.
 * @param directoryOrHACPath The path to the haptic pattern directory or HAC file. See the
 * `playAndroidHaptics` documentation for further details.
 */
export function preloadAndroidHaptics(directoryOrHACPath: string): void {
  if (Platform.OS === 'android') {
    NativeHapticlabs.preloadAndroidHaptics(directoryOrHACPath);
  } else {
    console.error('Android haptics are only supported on Android');
  }
}

/**
 * This command will unload the OGG file from the specified `path`.
 *
 * This is useful for freeing up memory when the haptic patterns are no longer
 * needed, and to clear the cache and enforce a reload if the file has changed.
 *
 * *Note*: This command is only supported on Android.
 * @param path The path to the OGG file to unload. The same you would pass to `playOGG`.
 */
export function unloadOGG(path: string): void {
  if (Platform.OS === 'android') {
    NativeHapticlabs.unloadOGG(path);
  } else {
    console.error('Android haptics are only supported on Android');
  }
}

/**
 * This command will unload the haptic patterns loaded from the specified
 * `directoryOrHACPath`.
 *
 * This is useful for freeing up memory when the haptic patterns are no longer
 * needed, and to clear the cache and enforce a reload if the files have
 * changed.
 *
 * *Note*: This command is only supported on Android.
 * @deprecated HAC files and HLA directories are deprecated, see `playAndroidHaptics`. Unload AHAP and vibration XML files with `unloadAHAP` and `unloadAndroidXML`.
 * @param directoryOrHACPath The path to the haptic pattern directory or HAC file. See the
 * `playAndroidHaptics` documentation for further details
 */
export function unloadAndroidHaptics(directoryOrHACPath: string): void {
  if (Platform.OS === 'android') {
    NativeHapticlabs.unloadAndroidHaptics(directoryOrHACPath);
  } else {
    console.error('Android haptics are only supported on Android');
  }
}

/**
 * This command will unload all OGG files, HAC files and directories that have
 * been preloaded or played.
 *
 * Equivalent to calling `unloadOGG()` and `unloadAndroidHaptics()` for all
 * OGG files, HAC files and directories that have been preloaded or played.
 * AHAP and vibration XML files stay loaded, see `unloadAllHaptics`.
 *
 * *Note*: This command is only supported on Android.
 */
export function unloadAllAndroidHaptics(): void {
  if (Platform.OS === 'android') {
    NativeHapticlabs.unloadAllAndroidHaptics();
  } else {
    console.error('Android haptics are only supported on Android');
  }
}

/**
 * The device's haptic support level.
 * This value is a number between 0 and 4, where:
 * - 0: The device does not support haptics.
 * - 1: The device supports on / off haptic feedback.
 * - 2: The device supports amplitude control haptic feedback.
 * - 3: The device supports fully customizable audio-coupled haptic feedback.
 * - 4: The device supports parametric envelope-controlled haptic feedback.
 *
 * *Note*: This value is only supported on Android.
 */
export const androidHapticSupportLevel: AndroidHapticSupportLevel =
  constants.hapticSupportLevel ?? 0;

/**
 * Whether the device supports on/off haptic feedback.
 *
 * On/Off haptic feedback is the most basic form of haptic feedback with timing
 * being the only controllable parameter.
 *
 * *Note**: This value is only supported on Android.
 */
export const areOnOffHapticsSupported: boolean =
  constants.areOnOffHapticsSupported ?? false;

/**
 * Whether the device supports amplitude control haptic feedback.
 *
 * Amplitude control haptic feedback allows for more nuanced haptic feedback
 * by controlling the amplitude of the haptic signal over time.
 *
 * **Note**: This value is only supported on Android.
 */
export const areAmplitudeControlHapticsSupported: boolean =
  constants.areAmplitudeControlHapticsSupported ?? false;

/**
 * Whether the device supports audio coupled haptic feedback.
 *
 * Audio coupled haptic feedback allows for full control over the haptic
 * feedback, while at the same time offering playback synchronized with audio.
 *
 * **Note**: This value is only supported on Android.
 */
export const areAudioCoupledHapticsSupported: boolean =
  constants.areAudioCoupledHapticsSupported ?? false;

/**
 * Whether the device supports envelope-controlled haptic feedback.
 *
 * Similar to amplitude control haptic feedback, envelope-controlled haptic
 * feedback allows for controlling both the amplitude and the frequency of the
 * haptic signal over time.
 *
 * **Note**: This value is only supported on Android.
 */
export const areEnvelopeHapticsSupported: boolean =
  constants.areEnvelopeHapticsSupported ?? false;

/**
 * Whether the OS has a vendor haptics engine, such as Xiaomi's for IEEE
 * 2861.3. It doesn't change `androidHapticSupportLevel`, which is the
 * vibrator's.
 *
 * **Note**: This value is only supported on Android.
 */
export const areVendorHapticsSupported: boolean =
  constants.areVendorHapticsSupported ?? false;

/**
 * The version of the format that the OS's vendor haptics engine plays, or
 * `null` without one or where it doesn't tell.
 *
 * **Note**: This value is only supported on Android.
 */
export const vendorHapticsVersion: number | null =
  constants.vendorHapticsVersion ?? null;

/**
 * The device's haptic actuator's resonance frequency.
 *
 * This is the frequency at which the haptic actuator is driven for e.g. HLA
 * level 2 files. At this frequency, the actuator will resonate and produce
 * the strongest and most energy-efficient haptic feedback.
 *
 * **Note**: This value is only supported on Android.
 */
export const resonanceFrequency: number | null =
  constants.resonanceFrequency ?? null;

/**
 * The device's haptic actuator's q factor.
 *
 * See https://en.wikipedia.org/wiki/Q_factor for more information.
 *
 * **Note**: This value is only supported on Android.
 */
export const qFactor: number | null = constants.qFactor ?? null;

/**
 * The device's haptic actuator's self-reported minimum frequency.
 *
 * **Note**: This value is only supported on Android.
 *
 * **Note**: With audio-coupled haptics (OGG files), there are no frequency
 * limits.
 */
export const minFrequency: number | null = constants.minFrequency ?? null;

/**
 * The device's haptic actuator's self-reported maximum frequency.
 *
 * **Note**: This value is only supported on Android.
 *
 * **Note**: With audio-coupled haptics (OGG files), there are no frequency
 * limits.
 */
export const maxFrequency: number | null = constants.maxFrequency ?? null;

/**
 * The device's haptic actuator's self-reported maximum acceleration (in Gs).
 *
 * **Note**: This value is only supported on Android.
 */
export const maxAcceleration: number | null = constants.maxAcceleration ?? null;

// Deserialize the frequency response data from the native module
const frequencyResponseKeys = constants.frequencyResponseKeys;
const frequencyResponseValues = constants.frequencyResponseValues;

/**
 * The device's haptic actuator's self-reported frequency response.
 *
 * This is a map from frequency (in Hz) to acceleration (in Gs) at that
 * frequency.
 *
 * **Note**: This value is only supported on Android.
 */
let frequencyResponse: Map<number, number> | null = null;

if (frequencyResponseKeys != null && frequencyResponseValues != null) {
  if (frequencyResponseKeys.length === frequencyResponseValues.length) {
    // Valid frequency response data
    frequencyResponse = new Map<number, number>();
    for (let i = 0; i < frequencyResponseKeys.length; i++) {
      const frequency = frequencyResponseKeys[i];
      const acceleration = frequencyResponseValues[i];
      if (
        frequency != null &&
        acceleration != null &&
        !isNaN(frequency) &&
        !isNaN(acceleration)
      ) {
        frequencyResponse.set(frequency, acceleration);
      }
    }
  }
}

export { frequencyResponse };

/**
 * The minimum duration (in milliseconds) for an envelope control point.
 *
 * **Note**: This value is only supported on Android.
 */
export const envelopeControlPointMinDurationMillis: number | null =
  constants.envelopeControlPointMinDurationMillis ?? null;

/**
 * The maximum duration (in milliseconds) for an envelope control point.
 *
 * **Note**: This value is only supported on Android.
 */
export const envelopeControlPointMaxDurationMillis: number | null =
  constants.envelopeControlPointMaxDurationMillis ?? null;

/**
 * The maximum duration (in milliseconds) for an envelope effect.
 *
 * **Note**: This value is only supported on Android.
 */
export const envelopeMaxDurationMillis: number | null =
  constants.envelopeMaxDurationMillis ?? null;

/**
 * The maximum number of control points for an envelope effect.
 *
 * **Note**: This value is only supported on Android.
 */
export const envelopeMaxControlPointCount: number | null =
  constants.envelopeMaxControlPointCount ?? null;

/**
 * Predefined haptic signals available on Android.
 */
export enum AndroidPredefinedHaptics {
  CLICK = 'Click',
  DOUBLE_CLICK = 'Double Click',
  HEAVY_CLICK = 'Heavy Click',
  TICK = 'Tick',
}

/**
 * Predefined haptic signals available on iOS.
 */
export enum IOSPredefinedHaptics {
  LIGHT = 'light',
  MEDIUM = 'medium',
  HEAVY = 'heavy',
  RIGID = 'rigid',
  SOFT = 'soft',
  SUCCESS = 'success',
  WARNING = 'warning',
  ERROR = 'error',
  SELECTION = 'selection',
}

/**
 * This command will play a predefined (built-in) haptic signal.
 *
 * For each platform, up to one predefined haptic signal can be specified.
 * If none is specified for the current platform, no haptic feedback will be played.
 *
 * @param android The predefined haptic signal to play on Android.
 * @param ios The predefined haptic signal to play on iOS.
 */
export function playPredefinedHaptics(signal: {
  android?: AndroidPredefinedHaptics;
  ios?: IOSPredefinedHaptics;
}): void {
  if (Platform.OS === 'android' && signal.android !== undefined) {
    NativeHapticlabs.playPredefinedHaptics(signal.android);
  } else if (Platform.OS === 'ios' && signal.ios !== undefined) {
    NativeHapticlabs.playPredefinedHaptics(signal.ios);
  }
}

/**
 * This command will mute or unmute the haptics of AHAP files. Playbacks go on
 * meanwhile, and the audio of their media plays on.
 *
 * **Note**: This command is only supported on iOS.
 *
 * **Note**: This command will not affect predefined haptic signals played via `playPredefinedHaptics`.
 *
 * @param mute Whether to mute (true) or unmute (false) haptic feedback.
 */
export function setHapticsMute(mute: boolean): void {
  if (Platform.OS === 'ios') {
    NativeHapticlabs.setHapticsMute(mute);
  } else {
    console.error('Haptics mute state is only supported on iOS');
  }
}

/**
 * This command will return whether the haptics of AHAP files are muted.
 *
 * **Note**: This command is only supported on iOS.
 *
 * **Note**: This command will not reflect the mute state of predefined haptic signals played via `playPredefinedHaptics`.
 *
 * @returns A promise that resolves to whether haptic feedback is muted.
 */
export async function isHapticsMuted(): Promise<boolean> {
  if (Platform.OS === 'ios') {
    return await NativeHapticlabs.isHapticsMuted();
  } else {
    console.error('Haptics mute state is only supported on iOS');
    return false;
  }
}

/**
 * This command will mute or unmute the audio of the media AHAP files
 * reference. Playbacks go on meanwhile, and their haptics play on.
 *
 * **Note**: This command is only supported on iOS.
 *
 * @param mute Whether to mute (true) or unmute (false) audio playback.
 */
export function setAudioMute(mute: boolean): void {
  if (Platform.OS === 'ios') {
    NativeHapticlabs.setAudioMute(mute);
  } else {
    console.error('Audio mute state is only supported on iOS');
  }
}

/**
 * This command will return whether the audio of the media AHAP files reference
 * is muted.
 *
 * **Note**: This command is only supported on iOS.
 *
 * @returns A promise that resolves to whether audio playback is muted.
 */
export async function isAudioMuted(): Promise<boolean> {
  if (Platform.OS === 'ios') {
    return await NativeHapticlabs.isAudioMuted();
  } else {
    console.error('Audio mute state is only supported on iOS');
    return false;
  }
}
