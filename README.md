# react-native-hapticlabs

A package to play back rich, custom haptics on both Android and iOS. We recommend using [Hapticlabs Studio](https://hapticlabs.io/mobile), our no-code haptics development tool, to design and prototype custom haptic signals.

## Installation

```sh
npm install react-native-hapticlabs
```

On Android, the app has to compile with SDK 36 or later and Kotlin 2.1 or later.

### Expo

The package works with Expo SDK 54 or later. It has native code, so it needs a [development build](https://docs.expo.dev/develop/development-builds/introduction/) and doesn't run in Expo Go.

```sh
npx expo install react-native-hapticlabs
```

Its config plugin bundles your haptic files with the app. Put them in a folder of your project, together with the audio and video they link, and name that folder in `app.json`:

```json
{
  "expo": {
    "plugins": [
      ["react-native-hapticlabs", { "haptics": "./haptics", "video": true }]
    ]
  }
}
```

- **haptics**: The folder to bundle, relative to the project's root. Its files play on both platforms by paths that start with the folder's name, like `playAHAP('haptics/Button.ahap')`.
- **video**: Whether the Android app includes the [video view](#video), which adds to its size as described below. On iOS it's always included.

Both are optional. The files are bundled when Expo generates the native projects, so run `npx expo prebuild` again after you change the files or the options.

### Without Expo

Put your haptic files into `android/app/src/main/assets/` on Android, and add them to the app target in Xcode on iOS, a folder of them as a folder reference so that it keeps its paths. Include the video view on Android with `Hapticlabs_video=true` in `android/gradle.properties`.

## Usage

Play AHAP files, Apple's Core Haptics patterns, on both platforms. On iOS they play from the app's resources, on Android from its assets:

```typescript
import { playAHAP } from 'react-native-hapticlabs';

// Plays the AHAP file, the AHAP files its description lists and the audio files it references
playAHAP('AHAP/Button.ahap').then(() => {
  console.log('Played ahap');
});
```

Play vibration XML files, Android's haptic format, on Android:

```typescript
import { playAndroidXML } from 'react-native-hapticlabs';

playAndroidXML('Android samples/envelope.xml').then(() => {
  console.log('XML played');
});
```

Play a different file per platform:

```typescript
import { playHaptics } from 'react-native-hapticlabs';

// Plays an AHAP file on iOS and a vibration XML file on Android
playHaptics({
  iosPath: 'AHAP/Button.ahap',
  androidPath: 'Android samples/envelope.xml',
}).then(() => {
  console.log('Played haptics');
});
```

Seek into a file, scale its haptics, and abort its playback:

```typescript
import { playAHAP } from 'react-native-hapticlabs';

const controller = new AbortController();
playAHAP('AHAP/CatPurring.ahap', {
  seek: 1, // seconds
  durationScale: 2, // half as fast, the audio too
  amplitudeScale: 0.5,
  frequencyOffset: 0.3, // sharper
  signal: controller.signal,
}).then(() => {
  console.log('Playback complete or aborted');
});
controller.abort();
```

Preload files for low-latency playback, and read what they play:

```typescript
import { preloadAHAP, getAHAPMetadata } from 'react-native-hapticlabs';

await preloadAHAP('AHAP/Button.ahap');
const metadata = await getAHAPMetadata('AHAP/Button.ahap');
console.log(`Lasts ${metadata?.duration} seconds`);
```

Play a video with a haptic file, in sync with its haptics and the audio the file links:

```tsx
import { HapticVideoView } from 'react-native-hapticlabs';

<HapticVideoView
  source="AHAP/sintel.mp4"
  haptics={{ iosPath: 'AHAP/sintel.ahap', androidPath: 'AHAP/sintel.ahap' }}
  paused={paused}
  onEnd={() => setPaused(true)}
  style={{ aspectRatio: 16 / 9 }}
/>;
```

On Android, include the video view with `Hapticlabs_video=true` in `android/gradle.properties`, or in Expo apps with the config plugin's `video` option. It plays videos with [Media3 ExoPlayer](https://developer.android.com/media/media3/exoplayer), which adds about 1 MB to apps that shrink their code with R8, and about 5 MB to those that don't, so apps without video leave it out. On iOS it's always included as the size difference is negligible.

For more information on these file formats, please consult our [documentation](https://docs.hapticlabs.io/mobile).

## API Reference

Files play through the haptics engine, which mixes the haptics of files playing together, plays the audio of the media they link, and caches what it renders on disk. Paths are relative to the assets directory on Android and to the app's resources on iOS, or fully qualified.

### Cross-Platform

#### playHaptics

```typescript
function playHaptics(
  { iosPath, androidPath }: PlatformPaths,
  options?: PlaybackOptions
): Promise<void>;
```

Plays the AHAP file at `iosPath` on iOS, and the file at `androidPath` on Android by its extension: an AHAP file like `playAHAP`, a vibration XML file like `playAndroidXML`, and the deprecated formats like `playHAC`, `playHLA`, `playOGG` or `playAndroidHaptics`, without `options`.

- **Platform:** iOS and Android
- **Parameters:**
  - `iosPath`: string — Path to the AHAP file for iOS
  - `androidPath`: string — Path to the AHAP, XML, HAC, HLA or OGG file or the directory for Android
  - `options`: [PlaybackOptions](#playbackoptions) — How the file plays
- **Returns:** A `Promise<void>` that resolves when the playback is complete or aborted

---

#### preloadHaptics, unloadHaptics, unloadAllHaptics, getHapticsMetadata

```typescript
function preloadHaptics(paths: PlatformPaths, options?: LoadOptions): Promise<void>;
function unloadHaptics(paths: PlatformPaths, options?: LoadOptions): void;
function unloadAllHaptics(): void;
function getHapticsMetadata(paths: PlatformPaths): Promise<HapticMetadata | null>;
```

The same for the file `playHaptics` plays on the platform the app runs on: `preloadAHAP`, `unloadAHAP`, `unloadAllAHAP` and `getAHAPMetadata`, or their vibration XML counterparts. The deprecated formats preload and unload like `preloadAndroidHaptics`, `preloadOGG`, `unloadAndroidHaptics` and `unloadOGG`, and have no metadata. `unloadAllHaptics` unloads all AHAP and vibration XML files, leaving the deprecated formats loaded.

- **Platform:** iOS and Android

---

#### playAHAP

```typescript
function playAHAP(path: string, options?: PlaybackOptions): Promise<void>;
```

Plays an AHAP file from the specified `path`, together with the AHAP files its description lists and the audio files it references. Plays right away if the file is preloaded, otherwise loads it in the background first.

- **Platform:** iOS and Android
- **Parameters:**
  - `path`: string — Path to the AHAP file
  - `options`: [PlaybackOptions](#playbackoptions) — How the file plays
- **Returns:** A `Promise<void>` that resolves when the playback is complete or aborted, and rejects for options outside of their ranges

---

#### preloadAHAP

```typescript
function preloadAHAP(path: string, options?: LoadOptions): Promise<void>;
```

Preloads an AHAP file for low-latency playback, and keeps it in memory until `unloadAHAP` or `unloadAllAHAP`. On iOS it also keeps Core Haptics players made for it, which playbacks with the options it was loaded with and the full audio volume start on. Core Haptics holds about 4 MB of media audio across the app: once that runs out, the players kept the longest are released first, and are made again when their file plays next. Preloading also starts the engine they play on, until it stops after about 2 minutes idle, so that the first playback needn't wait for it. For a file whose media audio Core Haptics plays, that uses the app's audio session, as playing does, which with the default category stops other apps' music.

- **Platform:** iOS and Android
- **Parameters:**
  - `path`: string — Path to the AHAP file
  - `options`: [LoadOptions](#loadoptions) — How the file is loaded
- **Returns:** A `Promise<void>` that resolves once the file is loaded. From then on, `playAHAP` starts right away

---

#### unloadAHAP

```typescript
function unloadAHAP(path: string, options?: LoadOptions): void;
```

Unloads an AHAP file preloaded with `preloadAHAP`.

- **Platform:** iOS and Android
- **Parameters:**
  - `path`: string — The path the file was preloaded with
  - `options`: [LoadOptions](#loadoptions) — The options the file was preloaded with

---

#### unloadAllAHAP

```typescript
function unloadAllAHAP(): void;
```

Unloads all AHAP files preloaded with `preloadAHAP`.

- **Platform:** iOS and Android

---

#### getAHAPMetadata

```typescript
function getAHAPMetadata(path: string): Promise<HapticMetadata | null>;
```

Gets what an AHAP file plays.

- **Platform:** iOS and Android
- **Parameters:**
  - `path`: string — Path to the AHAP file
- **Returns:** A `Promise` that resolves to the file's [HapticMetadata](#hapticmetadata), or to `null` if the file can't be read

---

#### clearHapticsCache

```typescript
function clearHapticsCache(): void;
```

Deletes the files rendered for AHAP and vibration XML files from disk, such as the audio extracted from their media. They are rendered again when the files play or preload next.

- **Platform:** iOS and Android

---

#### playPredefinedHaptics

```typescript
function playPredefinedHaptics(signal: {
  android?: AndroidPredefinedHaptics;
  ios?: IOSPredefinedHaptics;
}): void;
```

Plays a predefined (built-in) haptic signal. Only one signal per platform is used.

- **Platform:** iOS and Android
- **Parameters:**
  - `signal`: object — `{ android?: AndroidPredefinedHaptics; ios?: IOSPredefinedHaptics }`

### Video

#### HapticVideoView

```tsx
<HapticVideoView
  source={videoPath}
  haptics={{ iosPath, androidPath }}
  paused={…}
  loop={…}
  playbackOptions={…}
  onLoad={…}
  onEnd={…}
  onError={(message) => …}
  style={…}
/>
```

A view that shows a video, muted and letterboxed to fit, and plays a haptic file along with it, with the audio of the media the file links. The haptic playback sets the time, and the video follows it natively: the playback starts once the video is loaded, from the start, and the video plays from where the playback is, at the rate `durationScale` plays the media's audio. Pausing stops the haptics, the audio and the video where they are, and they go on from there together. At the end, the video goes back to its start. Without `haptics`, the video plays by itself, still muted, and pausing, resuming and `onEnd` work the same.

- **Props:** the `View` props, and:
  - `source`: The video: an http(s) URL, a file URL, an absolute path in the filesystem or a path in the app's assets (Android) or resources (iOS), like the `mediaPaths` of a file's [metadata](#hapticmetadata). Another video joins the haptics where they are, which play on, or without them starts from its beginning.
  - `haptics`: [PlatformPaths](#platformpaths), optional — The haptic file that plays along: an AHAP file, or on Android a vibration XML file. Another file, or one added, starts where the video is, and removing it lets the video play on. Replacing both the video and the haptic file starts from the beginning.
  - `paused`: Whether the haptics, the audio and the video stop where they are. `false` by default, which plays them once the video is loaded.
  - `loop`: Whether the haptics and the video play on repeat. Each round lasts until both the haptic file and the video ended, so the longer of the two sets its length, and then both start again from their beginning. Without `haptics`, the video repeats. A change while it plays goes on from where it is. `false` by default.
  - `playbackOptions`: How the haptic file plays, the [PlaybackOptions](#playbackoptions) other than `seek` and `signal`. A change while it plays restarts it from where it is. Without `haptics`, they don't apply.
  - `onLoad`: Called once the video is loaded and shows its first frame.
  - `onEnd`: Called once the haptic file, or without one the video, played to its end, which a `loop` never does. It plays again once `paused` turned `true` and then `false`.
  - `onError`: Called with why, if the video fails to load.
- **Throws:** On Android, if the app doesn't include video with `Hapticlabs_video=true` in `android/gradle.properties`, or if `haptics` is another format than AHAP or vibration XML. A `RangeError` for `playbackOptions` outside of their ranges.

The video's audio doesn't play: link the video in the haptic file to play its audio along with the haptics. Preload the haptic file to start without delay, and with `loop`, so that each round doesn't load it before it starts. Unmounting the view stops its playback. The video starts when the playback does, and then runs on its own clock. Videos at URLs stream, and may fall behind while they buffer. It's the haptics engine's `HapticVideoView` of [Android](https://github.com/HapticlabsIO/android-haptics-engine) and [iOS](https://github.com/HapticlabsIO/swift-haptics-engine), which both architectures render, the new one through its interop layer.

### Android

#### playAndroidXML

```typescript
function playAndroidXML(path: string, options?: PlaybackOptions): Promise<void>;
```

Plays a vibration XML file from the specified `path`, together with the media it links in an `hl_media` comment. Both of Android's root tags play, `vibration-effect` and `hapticPattern`. Repeating effects play until the playback is aborted with the `signal` option.

- **Platform:** Android only
- **Parameters:**
  - `path`: string — Path to the XML file
  - `options`: [PlaybackOptions](#playbackoptions) — How the file plays
- **Returns:** A `Promise<void>` that resolves when the playback is complete or aborted, and rejects for options outside of their ranges

---

#### preloadAndroidXML, unloadAndroidXML, unloadAllAndroidXML, getAndroidXMLMetadata

```typescript
function preloadAndroidXML(path: string, options?: LoadOptions): Promise<void>;
function unloadAndroidXML(path: string, options?: LoadOptions): void;
function unloadAllAndroidXML(): void;
function getAndroidXMLMetadata(path: string): Promise<HapticMetadata | null>;
```

Like `preloadAHAP`, `unloadAHAP`, `unloadAllAHAP` and `getAHAPMetadata`, for vibration XML files. The metadata of a file with repeating effects has an infinite duration.

- **Platform:** Android only

---

#### playOGG

```typescript
function playOGG(path: string): Promise<void>;
```

Plays an OGG file from the specified `path`, including encoded haptic feedback.

- **Platform:** Android only
- **Parameters:**
  - `path`: string — Path to the OGG file
- **Returns:** A `Promise<void>` that resolves when the playback terminates
- **Note:** If the device's haptic support level is less than 3, only audio will play

---

#### preloadOGG

```typescript
function preloadOGG(path: string): void;
```

Preloads an OGG file to reduce latency. Only OGG files <1MB (uncompressed) can be preloaded.

- **Platform:** Android only
- **Parameters:**
  - `path`: string — Path to the OGG file

---

#### unloadOGG

```typescript
function unloadOGG(path: string): void;
```

Unloads a preloaded OGG file to free memory.

- **Platform:** Android only
- **Parameters:**
  - `path`: string — Path to the OGG file

---

#### unloadAllAndroidHaptics

```typescript
function unloadAllAndroidHaptics(): void;
```

Unloads all OGG files, HAC files and directories that have been preloaded or played. AHAP and vibration XML files stay loaded, see `unloadAllHaptics`.

- **Platform:** Android only

---

#### Deprecated: playHLA, playHAC, playAndroidHaptics, preloadAndroidHaptics, unloadAndroidHaptics

```typescript
function playHLA(path: string): Promise<void>;
function playHAC(path: string): Promise<void>;
function playAndroidHaptics(directoryOrHACPath: string): Promise<void>;
function preloadAndroidHaptics(directoryOrHACPath: string): void;
function unloadAndroidHaptics(directoryOrHACPath: string): void;
```

HLA files, HAC files and directories of HLA and OGG files are deprecated: export AHAP or vibration XML files from Hapticlabs Studio instead, and play them with `playAHAP` or `playAndroidXML`. These functions keep playing them as before, without [PlaybackOptions](#playbackoptions).

`playHLA` plays an HLA file with its audio files. `playHAC` plays a HAC file, which contains a haptic pattern for each haptic support level, choosing the device's. `playAndroidHaptics` plays a HAC file, or a directory with `lvl1/main.hla`, `lvl2/main.hla` and `lvl3/main.ogg`, choosing the device's level. `preloadAndroidHaptics` and `unloadAndroidHaptics` preload and unload what `playAndroidHaptics` plays.

- **Platform:** Android only

### iOS

#### setHapticsMute

```typescript
function setHapticsMute(mute: boolean): void;
```

Mutes or unmutes the haptics of AHAP files. Playbacks go on meanwhile, and the audio of their media plays on. While Core Haptics plays media audio, the haptics fade out, and back in, over about a second.

- **Platform:** iOS only
- **Parameters:**
  - `mute`: boolean

---

#### isHapticsMuted

```typescript
function isHapticsMuted(): Promise<boolean>;
```

Returns whether the haptics of AHAP files are muted.

- **Platform:** iOS only

---

#### setAudioMute

```typescript
function setAudioMute(mute: boolean): void;
```

Mutes or unmutes the audio of the media AHAP files reference. Playbacks go on meanwhile, and their haptics play on.

- **Platform:** iOS only
- **Parameters:**
  - `mute`: boolean

---

#### isAudioMuted

```typescript
function isAudioMuted(): Promise<boolean>;
```

Returns whether the audio of the media AHAP files reference is muted.

- **Platform:** iOS only

## Types

### PlaybackOptions

How a file plays. The scales and the offset change the haptics, and `durationScale` stretches the audio of the file's media along with them. Each is optional.

- `hapticSupportLevel: 0 | 1 | 2 | 3 | 4` — The playback method, such as `3` to always play OGGs. The device's level by default. Android only
- `seek: number` — Where to start playing, in seconds after the start, in the playback's time, where `durationScale` stretched the haptics and the audio. Haptics and audio that started before then play from there on, except transients, which can't start part-way through. `0` or more, `0` by default
- `amplitudeScale: number` — What to multiply the intensity of the haptics with, up to full scale. `0` or more, `1` by default
- `frequencyOffset: number` — What to add to the sharpness of the haptics, from `-1` to `1`. It stays from 0 to 1. `0` by default
- `durationScale: number` — What to multiply the durations of the haptics with, such as `2` to play them half as fast. More than `0`, `1` by default. Transients stay transients. Stretches the media's audio too, by 0.5 to 2
- `accuratePulses: boolean` — Whether pulses play as the device's primitives on haptic support levels 1, 2 and 4, which is crisper, but silences the other haptics around each pulse for about a tenth of a second. `false` by default. Android only
- `audioVolume: number` — The volume of the media's audio, from `0` for silence to `1` for the volume the file sets. `1` by default
- `signal: AbortSignal` — Aborts the playback when it's aborted, which completes the playback

### LoadOptions

How a file is loaded.

- `hapticSupportLevel: 0 | 1 | 2 | 3 | 4` — The playback method to load for, as for `PlaybackOptions`. Android only

### HapticMetadata

What a haptic file plays.

- `mediaPaths: string[]` — The media the file links to, each as an http(s) URL, an absolute path in the filesystem or a path in the app's assets (Android) or resources (iOS)
- `duration: number` — How long the file plays, in seconds: until both its haptics and its media end. `Infinity` if its haptics repeat forever
- `referencesAudio: boolean` — Whether any of the media has audio
- `referencesVideo: boolean` — Whether any of the media has video

### PlatformPaths

- `iosPath: string` — The path to the AHAP file for iOS
- `androidPath: string` — The path to the file for Android: an AHAP file, a vibration XML file, or one of the deprecated formats

## Constants

- `androidHapticSupportLevel: 0 | 1 | 2 | 3 | 4` — Device haptic support level (Android only)
- `areOnOffHapticsSupported: boolean` — On/off haptic support (Android only)
- `areAmplitudeControlHapticsSupported: boolean` — Amplitude control support (Android only)
- `areAudioCoupledHapticsSupported: boolean` — Audio-coupled haptic support (Android only)
- `areEnvelopeHapticsSupported: boolean` — Envelope-controlled haptic support (Android only)
- `areVendorHapticsSupported: boolean` — Whether the OS has a vendor haptics engine, such as Xiaomi's for IEEE 2861.3 (Android only)
- `vendorHapticsVersion: number | null` — Version of the format the vendor haptics engine plays (Android only)
- `resonanceFrequency: number | null` — Resonance frequency (Android only)
- `qFactor: number | null` — Q factor (Android only)
- `minFrequency: number | null` — Minimum frequency (Android only)
- `maxFrequency: number | null` — Maximum frequency (Android only)
- `maxAcceleration: number | null` — Maximum acceleration (Android only)
- `frequencyResponse: Map<number, number> | null` — Frequency response (Android only)
- `envelopeControlPointMinDurationMillis: number | null` — Envelope control point min duration (Android only)
- `envelopeControlPointMaxDurationMillis: number | null` — Envelope control point max duration (Android only)
- `envelopeMaxDurationMillis: number | null` — Envelope max duration (Android only)
- `envelopeMaxControlPointCount: number | null` — Envelope max control points (Android only)

---

## Enums

### AndroidPredefinedHaptics

```typescript
enum AndroidPredefinedHaptics {
  CLICK = 'Click',
  DOUBLE_CLICK = 'Double Click',
  HEAVY_CLICK = 'Heavy Click',
  TICK = 'Tick',
}
```

### IOSPredefinedHaptics

```typescript
enum IOSPredefinedHaptics {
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
```

## Upgrading from 0.12

- `playAHAP` plays on Android too, and takes `options`. Paths in the app's resources no longer need a bundle path prefix on iOS, and no longer play without their `.ahap` extension.
- `playHaptics` routes `androidPath` by its extension, so AHAP and vibration XML files play with their options, and HAC files and directories as before.
- `playHLA`, `playHAC`, `playAndroidHaptics`, `preloadAndroidHaptics` and `unloadAndroidHaptics` are deprecated and keep working. OGG files aren't deprecated.
- On Android, the files `playAHAP` and `playAndroidXML` play mix with each other, and with the haptics of the other players of the app.
- `HapticVideoView` plays a video with a haptic file, in sync, see [Video](#video).

## Contributing

See the [contributing guide](CONTRIBUTING.md) to learn how to contribute to the repository and the development workflow.

## License

MIT

The example app's `sintel.mp4` is 0:25 to 0:31 of the [Sintel trailer](https://durian.blender.org/), © copyright Blender Foundation | durian.blender.org, licensed under [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/). It's scaled down to 640×360 and faded in and out.

---

Made with [create-react-native-library](https://github.com/callstack/react-native-builder-bob)
