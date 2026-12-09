import { TurboModuleRegistry, type TurboModule } from 'react-native';

/**
 * What a haptic file plays, as the native players report it.
 */
export type NativeHapticMetadata = {
  readonly mediaPaths: string[];
  /** In seconds, or -1 if the haptics repeat forever */
  readonly duration: number;
  readonly referencesAudio: boolean;
  readonly referencesVideo: boolean;
};

export interface Spec extends TurboModule {
  /*
   * iOS & Android: the players of the haptics engine. `format` is 'ahap', or
   * 'xml' on Android. `hapticSupportLevel` is 0 to 4, or -1 for the device's.
   * `seek` is in seconds. The video view with the `videoViewId` prop of
   * `videoViewId`, if not -1, plays along: once the playback ends it goes back
   * to its start, and once it's aborted it stays where it is. With `loop` and
   * a video view, the file and the video play on repeat until aborted, each
   * round lasting until both ended. `play` resolves with where the playback
   * was then, in seconds of its time, as `seek` counts them: of the round it
   * was in.
   */
  play(
    playbackId: number,
    format: string,
    path: string,
    hapticSupportLevel: number,
    seek: number,
    amplitudeScale: number,
    frequencyOffset: number,
    durationScale: number,
    accuratePulses: boolean,
    audioVolume: number,
    videoViewId: number,
    loop: boolean
  ): Promise<number>;
  /*
   * iOS & Android: plays the video view with the `videoViewId` prop of
   * `videoViewId` by itself, from `seek` seconds, until its video ends, like
   * `play`. With `loop`, it plays the video on repeat until aborted.
   */
  playVideo(
    playbackId: number,
    videoViewId: number,
    seek: number,
    loop: boolean
  ): Promise<number>;
  abortPlayback(playbackId: number): void;
  preload(
    format: string,
    path: string,
    hapticSupportLevel: number
  ): Promise<void>;
  unload(format: string, path: string, hapticSupportLevel: number): void;
  unloadAll(format: string): void;
  clearCache(): void;
  getMetadata(
    format: string,
    path: string
  ): Promise<NativeHapticMetadata | null>;

  /* Android: the player of HAC, HLA and OGG files */
  playHLA(path: string): Promise<void>;
  playOGG(path: string): Promise<void>;
  playHAC(path: string): Promise<void>;
  playAndroidHaptics(directoryOrHACPath: string): Promise<void>;
  preloadOGG(path: string): void;
  preloadAndroidHaptics(directoryOrHACPath: string): void;
  unloadOGG(path: string): void;
  unloadAndroidHaptics(directoryOrHACPath: string): void;
  unloadAllAndroidHaptics(): void;
  getAndroidConstants(): {
    readonly hapticSupportLevel: 0 | 1 | 2 | 3 | 4;
    readonly areOnOffHapticsSupported: boolean;
    readonly areAmplitudeControlHapticsSupported: boolean;
    readonly areAudioCoupledHapticsSupported: boolean;
    readonly areEnvelopeHapticsSupported: boolean;
    readonly areVendorHapticsSupported: boolean;
    readonly vendorHapticsVersion: number | null;
    readonly resonanceFrequency: number | null;
    readonly qFactor: number | null;
    readonly minFrequency: number | null;
    readonly maxFrequency: number | null;
    readonly maxAcceleration: number | null;
    readonly frequencyResponseKeys: number[];
    readonly frequencyResponseValues: number[];
    readonly envelopeControlPointMinDurationMillis: number | null;
    readonly envelopeControlPointMaxDurationMillis: number | null;
    readonly envelopeMaxDurationMillis: number | null;
    readonly envelopeMaxControlPointCount: number | null;
    /** Whether the app includes the video view, with `Hapticlabs_video=true` */
    readonly isVideoEnabled: boolean;
  };

  /* iOS */
  setHapticsMute(mute: boolean): void;
  isHapticsMuted(): Promise<boolean>;
  setAudioMute(mute: boolean): void;
  isAudioMuted(): Promise<boolean>;

  /* iOS & Android */
  playPredefinedHaptics(signal: string): void;
}

export default TurboModuleRegistry.getEnforcing<Spec>('Hapticlabs');
