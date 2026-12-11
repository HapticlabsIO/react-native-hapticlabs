import { useEffect, useState, type ReactNode } from 'react';
import {
  Button,
  Platform,
  ScrollView,
  StatusBar,
  StyleSheet,
  Text,
  View,
} from 'react-native';
import {
  androidHapticSupportLevel,
  AndroidPredefinedHaptics,
  areAmplitudeControlHapticsSupported,
  areAudioCoupledHapticsSupported,
  areEnvelopeHapticsSupported,
  areOnOffHapticsSupported,
  areVendorHapticsSupported,
  clearHapticsCache,
  envelopeControlPointMaxDurationMillis,
  envelopeControlPointMinDurationMillis,
  envelopeMaxControlPointCount,
  envelopeMaxDurationMillis,
  frequencyResponse,
  getAHAPMetadata,
  getAndroidXMLMetadata,
  getHapticsMetadata,
  HapticVideoView,
  IOSPredefinedHaptics,
  isAudioMuted,
  isHapticsMuted,
  maxAcceleration,
  maxFrequency,
  minFrequency,
  playAHAP,
  playAndroidHaptics,
  playAndroidXML,
  playHAC,
  playHaptics,
  playHLA,
  playOGG,
  playPredefinedHaptics,
  preloadAHAP,
  preloadAndroidHaptics,
  preloadAndroidXML,
  preloadHaptics,
  preloadOGG,
  qFactor,
  resonanceFrequency,
  setAudioMute,
  setHapticsMute,
  unloadAHAP,
  unloadAllAHAP,
  unloadAllAndroidHaptics,
  unloadAllAndroidXML,
  unloadAllHaptics,
  unloadAndroidHaptics,
  unloadAndroidXML,
  unloadHaptics,
  unloadOGG,
  vendorHapticsVersion,
  type HapticMetadata,
  type PlatformPaths,
} from 'react-native-hapticlabs';
import { presetFolders, presetPath } from './presets';

/**
 * The AHAP files play on both platforms: on iOS from the app's resources, on
 * Android from its assets.
 */
const buttonAhap = 'AHAP/Button.ahap';
const purringAhap = 'AHAP/CatPurring.ahap';

/**
 * An AHAP file that links a video, `sintel.mp4` next to it. The video's path
 * is like the file's metadata lists it in `mediaPaths`. The video is 0:25 to
 * 0:31 of the Sintel trailer, (c) copyright Blender Foundation |
 * durian.blender.org, licensed under CC BY 3.0.
 */
const sintelAhap = 'AHAP/sintel.ahap';
const sintelVideo = 'AHAP/sintel.mp4';

/** The Android-only files, from the app's assets */
const envelopeXml = 'Android samples/envelope.xml';
const heartbeatXml = 'Android samples/heartbeat.xml';
const eightBitHac = 'Android samples/8bit.hac';
const eightBitHla = 'Android samples/8bit/main.hla';
const eightBitOgg = 'Android samples/8bit/main.ogg';

/**
 * What the cross-platform functions play on each platform. The Android file
 * plays by its extension: here a vibration XML file, like `playAndroidXML`.
 */
const crossPlatform: PlatformPaths = {
  iosPath: buttonAhap,
  androidPath: envelopeXml,
};

/** What a file's metadata says */
function describe(path: string, metadata: HapticMetadata | null): string {
  if (metadata === null) {
    return `${path} can't be read`;
  }
  const lasts = Number.isFinite(metadata.duration)
    ? `lasts ${metadata.duration.toFixed(2)} s`
    : 'repeats forever';
  const media =
    metadata.mediaPaths.length === 0
      ? ''
      : ` with ${
          metadata.referencesAudio ? 'audio' : 'media'
        }: ${metadata.mediaPaths.join(', ')}`;
  return `${path} ${lasts}${media}`;
}

function Section({ title, children }: { title: string; children: ReactNode }) {
  return (
    <View style={styles.section}>
      <Text style={styles.heading}>{title}</Text>
      {children}
    </View>
  );
}

export default function App() {
  /** What the last action reports */
  const [status, setStatus] = useState('');
  const [hapticsMuted, setHapticsMuted] = useState(false);
  const [audioMuted, setAudioMuted] = useState(false);
  /** Aborts the AHAP file playing, while one does */
  const [ahap, setAhap] = useState<AbortController | null>(null);
  /** Aborts the repeating heartbeat, which doesn't end by itself */
  const [heartbeat, setHeartbeat] = useState<AbortController | null>(null);
  /** Whether the video and its haptics stay where they are */
  const [videoPaused, setVideoPaused] = useState(true);
  /** Whether the AHAP file plays along with the video, or the video by itself */
  const [videoHaptics, setVideoHaptics] = useState(true);
  /** Whether the video and its haptics play on repeat */
  const [videoLoops, setVideoLoops] = useState(false);

  useEffect(() => {
    if (Platform.OS === 'ios') {
      isHapticsMuted().then(setHapticsMuted);
      isAudioMuted().then(setAudioMuted);
    } else if (Platform.OS === 'android') {
      /**
       * The device's haptic support level:
       * - `0`: The device does not support haptics.
       * - `1`: The device supports on/off haptic feedback.
       * - `2`: The device supports amplitude control haptic feedback.
       * - `3`: The device supports fully customizable audio-coupled haptic feedback.
       * - `4`: The device supports parametric envelope-controlled haptic feedback.
       */
      console.log('Android haptic support level:', androidHapticSupportLevel);
      console.log('Supports on / off haptics:', areOnOffHapticsSupported);
      console.log(
        'Supports amplitude control haptics:',
        areAmplitudeControlHapticsSupported
      );
      console.log(
        'Supports audio coupled haptics:',
        areAudioCoupledHapticsSupported
      );
      console.log(
        'Supports envelope-controlled haptics:',
        areEnvelopeHapticsSupported
      );
      console.log('Has vendor haptics:', areVendorHapticsSupported);
      console.log('Vendor haptics version:', vendorHapticsVersion);
      console.log('Resonance frequency:', resonanceFrequency);
      console.log('Q Factor:', qFactor);
      console.log('Min frequency:', minFrequency);
      console.log('Max frequency:', maxFrequency);
      console.log('Max acceleration:', maxAcceleration);
      console.log('Frequency response:', frequencyResponse);
      console.log(
        'Envelope control point min duration (ms):',
        envelopeControlPointMinDurationMillis
      );
      console.log(
        'Envelope control point max duration (ms):',
        envelopeControlPointMaxDurationMillis
      );
      console.log('Envelope max duration (ms):', envelopeMaxDurationMillis);
      console.log(
        'Envelope max control point count:',
        envelopeMaxControlPointCount
      );
    }
  }, []);

  /** Runs an action, and shows what it reports, or the error it rejects with */
  function run(action: () => Promise<string>) {
    action().then(setStatus, (error: unknown) => setStatus(String(error)));
  }

  /**
   * Plays with `play`, whose playback the controller in `setController` aborts
   * meanwhile, and reports `done` once it's complete or aborted.
   */
  function playAbortable(
    setController: (controller: AbortController | null) => void,
    play: (signal: AbortSignal) => Promise<void>,
    done: string
  ) {
    const controller = new AbortController();
    setController(controller);
    setStatus('Playing');
    run(async () => {
      await play(controller.signal);
      setController(null);
      return done;
    });
  }

  return (
    // Light in dark mode too, where the text, black by default, wouldn't show
    <ScrollView style={styles.screen} contentContainerStyle={styles.container}>
      <StatusBar barStyle="dark-content" />
      <Text style={styles.status}>{status}</Text>
      <Section title="Cross-platform">
        <Button
          title="Play haptics (cross-platform)"
          onPress={() =>
            run(async () => {
              /**
               * Plays the file of the platform: the AHAP file on iOS, and on
               * Android the file by its extension. If the device does not
               * support haptics, no haptic feedback will be played.
               */
              await playHaptics(crossPlatform);
              return 'Haptics played';
            })
          }
        />
        <Button
          title={ahap === null ? 'Play AHAP' : 'Stop AHAP'}
          onPress={() => {
            if (ahap !== null) {
              // Aborting completes the playback, which resolves its promise
              ahap.abort();
              return;
            }
            /**
             * AHAP files play on both platforms, with the AHAP files their
             * description lists and the audio files they reference.
             */
            playAbortable(
              setAhap,
              (signal) => playAHAP(purringAhap, { signal }),
              'AHAP played'
            );
          }}
        />
        <Button
          title="Play AHAP from 1 s, half as fast, softer, sharper, quieter"
          onPress={() =>
            run(async () => {
              /**
               * The options seek into the file and scale its haptics.
               * `durationScale` stretches the audio too, and `audioVolume`
               * turns it down. Options outside of their ranges reject.
               */
              await playAHAP(purringAhap, {
                seek: 1,
                durationScale: 2,
                amplitudeScale: 0.5,
                frequencyOffset: 0.3,
                audioVolume: 0.3,
              });
              return 'AHAP played with options';
            })
          }
        />
        <Button
          title="Preload AHAP and read its metadata"
          onPress={() =>
            run(async () => {
              /**
               * Preloading keeps a file in memory, so that it plays with low
               * latency. The metadata tells what a file plays, such as how
               * long it lasts and which media it references.
               */
              await preloadAHAP(buttonAhap);
              return `Preloaded: ${describe(
                buttonAhap,
                await getAHAPMetadata(buttonAhap)
              )}`;
            })
          }
        />
        <Button
          title="Unload AHAP"
          onPress={() =>
            run(async () => {
              unloadAHAP(buttonAhap);
              return 'AHAP unloaded';
            })
          }
        />
        <Button
          title="Unload all AHAP"
          onPress={() =>
            run(async () => {
              unloadAllAHAP();
              return 'All AHAP files unloaded';
            })
          }
        />
        <Button
          title="Preload haptics (cross-platform) and read their metadata"
          onPress={() =>
            run(async () => {
              // Preloads and reads the file of the platform, like `playHaptics`
              await preloadHaptics(crossPlatform);
              const path =
                Platform.OS === 'ios'
                  ? crossPlatform.iosPath
                  : crossPlatform.androidPath;
              return `Preloaded: ${describe(
                path,
                await getHapticsMetadata(crossPlatform)
              )}`;
            })
          }
        />
        <Button
          title="Unload haptics (cross-platform)"
          onPress={() =>
            run(async () => {
              unloadHaptics(crossPlatform);
              return 'Haptics unloaded';
            })
          }
        />
        <Button
          title="Unload all haptics"
          onPress={() =>
            run(async () => {
              // Unloads all AHAP and vibration XML files that were preloaded
              unloadAllHaptics();
              return 'All haptics unloaded';
            })
          }
        />
        <Button
          title="Clear haptics cache"
          onPress={() =>
            run(async () => {
              /**
               * Deletes what was rendered for AHAP and vibration XML files
               * from disk, such as the audio extracted from their media. It's
               * rendered again when the files play or preload next.
               */
              clearHapticsCache();
              return 'Haptics cache cleared';
            })
          }
        />
        <Button
          title='Predefined: "Heavy"'
          onPress={() =>
            run(async () => {
              playPredefinedHaptics({
                ios: IOSPredefinedHaptics.HEAVY,
                android: AndroidPredefinedHaptics.HEAVY_CLICK,
              });
              return 'Played predefined "Heavy" haptics';
            })
          }
        />
      </Section>
      <Section title="Presets of Hapticlabs Studio">
        {Object.entries(presetFolders).map(([folder, names]) => (
          <View key={folder} style={styles.presets}>
            <Text style={styles.presetFolder}>{folder}</Text>
            {names.map((name) => (
              <Button
                key={name}
                title={name}
                onPress={() =>
                  run(async () => {
                    await playAHAP(presetPath(folder, name));
                    return `${name} played`;
                  })
                }
              />
            ))}
          </View>
        ))}
      </Section>
      <Section title="Video">
        {/*
         * Shows the video and plays the AHAP file along with it, with the
         * video's audio, which the file links. The haptics set the time and the
         * video follows them. Without haptics, the video plays by itself,
         * muted. With `loop`, they play on repeat, as long as the longer of the
         * two lasts. Android apps include the view with `Hapticlabs_video=true`
         * in android/gradle.properties.
         */}
        <HapticVideoView
          source={sintelVideo}
          haptics={
            videoHaptics
              ? { iosPath: sintelAhap, androidPath: sintelAhap }
              : undefined
          }
          paused={videoPaused}
          loop={videoLoops}
          style={styles.video}
          onEnd={() => {
            setVideoPaused(true);
            setStatus('Video played');
          }}
          onError={(message) => setStatus(`The video failed: ${message}`)}
        />
        <Button
          title={videoPaused ? 'Play video' : 'Pause video'}
          onPress={() => setVideoPaused(!videoPaused)}
        />
        <Button
          title={videoHaptics ? 'Play without haptics' : 'Play with haptics'}
          onPress={() => setVideoHaptics(!videoHaptics)}
        />
        <Button
          title={videoLoops ? 'Play once' : 'Play on repeat'}
          onPress={() => setVideoLoops(!videoLoops)}
        />
      </Section>
      {Platform.OS === 'ios' && (
        <Section title="iOS">
          <Text style={[styles.mute, hapticsMuted ? styles.on : styles.off]}>
            Haptics muted: {hapticsMuted ? 'Yes' : 'No'}
          </Text>
          <Button
            title="Toggle Haptics Mute"
            onPress={() =>
              run(async () => {
                /**
                 * Mutes the haptics of the files played through this library,
                 * not system haptics or haptics played through other
                 * libraries. Playbacks go on meanwhile, and their audio plays on.
                 */
                setHapticsMute(!hapticsMuted);
                setHapticsMuted(await isHapticsMuted());
                return '';
              })
            }
          />
          <Text style={[styles.mute, audioMuted ? styles.on : styles.off]}>
            Audio muted: {audioMuted ? 'Yes' : 'No'}
          </Text>
          <Button
            title="Toggle Audio Mute"
            onPress={() =>
              run(async () => {
                // Mutes the audio of the media the files reference
                setAudioMute(!audioMuted);
                setAudioMuted(await isAudioMuted());
                return '';
              })
            }
          />
        </Section>
      )}
      {Platform.OS === 'android' && (
        <>
          <Section title="Android">
            <Text>Haptic support level: {androidHapticSupportLevel}</Text>
            <Button
              title="Play XML with accurate pulses"
              onPress={() =>
                run(async () => {
                  /**
                   * Vibration XML files play with the media they link in an
                   * `hl_media` comment. Accurate pulses play as the device's
                   * primitives.
                   */
                  await playAndroidXML(envelopeXml, { accuratePulses: true });
                  return 'XML played';
                })
              }
            />
            <Button
              title={
                heartbeat === null ? 'Play repeating XML' : 'Stop repeating XML'
              }
              onPress={() => {
                if (heartbeat !== null) {
                  heartbeat.abort();
                  return;
                }
                // Repeating effects play until their playback is aborted
                playAbortable(
                  setHeartbeat,
                  (signal) => playAndroidXML(heartbeatXml, { signal }),
                  'Heartbeat stopped'
                );
              }}
            />
            <Button
              title="Play AHAP as on a level 1 device"
              onPress={() =>
                run(async () => {
                  /**
                   * `hapticSupportLevel` loads the file for another playback
                   * method than the device's best: here on/off haptics.
                   */
                  await playAHAP(buttonAhap, {
                    hapticSupportLevel: 1,
                    accuratePulses: true,
                  });
                  return 'AHAP played as on/off haptics';
                })
              }
            />
            <Button
              title="Preload XML and read its metadata"
              onPress={() =>
                run(async () => {
                  await preloadAndroidXML(envelopeXml);
                  return `Preloaded: ${describe(
                    envelopeXml,
                    await getAndroidXMLMetadata(envelopeXml)
                  )}`;
                })
              }
            />
            <Button
              title="Read the repeating XML's metadata"
              onPress={() =>
                run(async () => {
                  // A file with repeating effects has no duration
                  return describe(
                    heartbeatXml,
                    await getAndroidXMLMetadata(heartbeatXml)
                  );
                })
              }
            />
            <Button
              title="Unload XML"
              onPress={() =>
                run(async () => {
                  unloadAndroidXML(envelopeXml);
                  return 'XML unloaded';
                })
              }
            />
            <Button
              title="Unload all XML"
              onPress={() =>
                run(async () => {
                  unloadAllAndroidXML();
                  return 'All XML files unloaded';
                })
              }
            />
          </Section>
          <Section title="Android, deprecated formats">
            <Button
              title="Play HAC (deprecated)"
              onPress={() =>
                run(async () => {
                  /**
                   * HAC files are deprecated: export AHAP or vibration XML
                   * files from Hapticlabs Studio instead.
                   */
                  await playHAC(eightBitHac);
                  return 'HAC played';
                })
              }
            />
            <Button
              title="Play HLA (deprecated)"
              onPress={() =>
                run(async () => {
                  /**
                   * HLA files are deprecated, like HAC files. This one
                   * references an audio file that plays along.
                   */
                  await playHLA(eightBitHla);
                  return 'HLA played';
                })
              }
            />
            <Button
              title="Play HAC by its path (deprecated)"
              onPress={() =>
                run(async () => {
                  // Plays a HAC file or a directory of HLA and OGG files
                  await playAndroidHaptics(eightBitHac);
                  return 'HAC played by its path';
                })
              }
            />
            <Button
              title="Preload HAC (deprecated)"
              onPress={() =>
                run(async () => {
                  preloadAndroidHaptics(eightBitHac);
                  return 'HAC preloaded';
                })
              }
            />
            <Button
              title="Unload HAC (deprecated)"
              onPress={() =>
                run(async () => {
                  unloadAndroidHaptics(eightBitHac);
                  return 'HAC unloaded';
                })
              }
            />
            <Button
              title="Preload OGG"
              onPress={() =>
                run(async () => {
                  /**
                   * OGG files are only preloaded and cached if their
                   * uncompressed size is less than 1 MB (see Android's
                   * SoundPool documentation).
                   */
                  preloadOGG(eightBitOgg);
                  return 'OGG preloaded';
                })
              }
            />
            <Button
              title="Play OGG"
              onPress={() =>
                run(async () => {
                  /**
                   * OGG playback requires haptic support level 3: below it,
                   * no haptic feedback will be played.
                   */
                  await playOGG(eightBitOgg);
                  return 'OGG played';
                })
              }
            />
            <Button
              title="Unload OGG"
              onPress={() =>
                run(async () => {
                  unloadOGG(eightBitOgg);
                  return 'OGG unloaded';
                })
              }
            />
            <Button
              title="Unload all HAC and OGG"
              onPress={() =>
                run(async () => {
                  // AHAP and vibration XML files stay loaded, see `unloadAllHaptics`
                  unloadAllAndroidHaptics();
                  return 'All HAC and OGG files unloaded';
                })
              }
            />
          </Section>
        </>
      )}
    </ScrollView>
  );
}

const styles = StyleSheet.create({
  screen: {
    backgroundColor: 'white',
  },
  container: {
    flexGrow: 1,
    alignItems: 'center',
    paddingVertical: 40,
  },
  status: {
    marginVertical: 8,
    marginHorizontal: 16,
    textAlign: 'center',
  },
  section: {
    alignSelf: 'stretch',
    alignItems: 'center',
    marginVertical: 8,
  },
  presets: {
    flexDirection: 'row',
    flexWrap: 'wrap',
    justifyContent: 'center',
    gap: 8,
    marginHorizontal: 16,
    marginBottom: 8,
  },
  presetFolder: {
    width: '100%',
    textAlign: 'center',
  },
  video: {
    alignSelf: 'stretch',
    aspectRatio: 16 / 9,
    backgroundColor: 'black',
  },
  heading: {
    fontSize: 18,
    fontWeight: 'bold',
    marginVertical: 8,
  },
  mute: {
    fontSize: 16,
    fontWeight: 'bold',
    marginVertical: 8,
  },
  on: {
    color: 'red',
  },
  off: {
    color: 'green',
  },
});
