import { useEffect, useRef, useState } from 'react';
import {
  Platform,
  requireNativeComponent,
  type NativeSyntheticEvent,
  type ViewProps,
} from 'react-native';
import { constants } from './constants';
import {
  androidFormat,
  nativePlaybackOptions,
  playFile,
  playVideo,
  type EngineFormat,
  type PlatformPaths,
  type PlaybackOptions,
} from './playback';

/**
 * How the haptic file of a `HapticVideoView` plays: like any playback, except
 * that the view decides where it starts and when it stops.
 */
export type HapticVideoPlaybackOptions = Omit<
  PlaybackOptions,
  'seek' | 'signal'
>;

export type HapticVideoViewProps = ViewProps & {
  /**
   * The video: an http(s) URL, a file URL, an absolute path in the filesystem
   * or a path in the app's assets (Android) or resources (iOS), like the
   * `mediaPaths` of a file's metadata. Another video joins the haptics where
   * they are, which play on, or without them starts from its beginning.
   */
  source: string;
  /**
   * The haptic file that plays along with the video, with the audio of the
   * media it links: an AHAP file, or on Android a vibration XML file. Without
   * one, the video plays by itself. Another file, or one added, starts where
   * the video is, and removing it lets the video play on. Replacing both the
   * video and the haptic file starts from the beginning.
   */
  haptics?: PlatformPaths;
  /**
   * Whether the haptics, the audio and the video stop where they are, to go
   * on from there once it's `false` again. `false` by default.
   */
  paused?: boolean;
  /**
   * Whether the haptics and the video play on repeat. Each round lasts until
   * both the haptic file and the video ended, so the longer of the two sets
   * its length, and then both start again from their beginning. Without
   * `haptics`, the video repeats. Preload the haptic file, or each round loads
   * it before it starts. A change while it plays goes on from where it is.
   * `false` by default.
   */
  loop?: boolean;
  /**
   * How the haptic file plays. A change while it plays restarts it from where
   * it is. Without `haptics`, they don't apply.
   */
  playbackOptions?: HapticVideoPlaybackOptions;
  /** Called once the video is loaded and shows its first frame. */
  onLoad?: () => void;
  /** Called with why, if the video fails to load. */
  onError?: (message: string) => void;
  /**
   * Called once the haptic file, or without one the video, played to its end,
   * which a `loop` never does. The video is back at its start then, and plays
   * again once `paused` turned `true` and then `false`.
   */
  onEnd?: () => void;
};

type NativeProps = ViewProps & {
  source: string;
  /** By which the native side finds the view to play along with a playback */
  videoViewId: number;
  onVideoLoad?: () => void;
  onVideoError?: (event: NativeSyntheticEvent<{ message: string }>) => void;
};

/**
 * The native view, which a legacy view manager makes on each platform, and the
 * new architecture renders through its interop layer.
 */
const NativeHapticVideoView = requireNativeComponent<NativeProps>(
  'HapticlabsVideoView'
);

let nextVideoViewId = 1;

/** What a view plays. */
interface Items {
  source: string;
  /** The format and path of the haptic file, if any */
  haptics: string | undefined;
  /**
   * Advances when neither the video nor the haptic file stays as it was, which
   * starts from the beginning
   */
  epoch: number;
}

/** Where a view's playback stopped. */
interface Position {
  /** The epoch of the items it's in */
  epoch: number;
  /**
   * In the time of the media: the haptic file's own, before `durationScale`
   * stretches it, which is the video's
   */
  seconds: number;
}

/**
 * The file of `haptics` that plays on this platform, and its format.
 *
 * @throws Error for a format that the haptics engine doesn't play
 */
function engineFileOf({ iosPath, androidPath }: PlatformPaths): {
  format: EngineFormat;
  path: string;
} {
  if (Platform.OS === 'ios') {
    return { format: 'ahap', path: iosPath };
  }
  const format = androidFormat(androidPath);
  if (format !== 'ahap' && format !== 'xml') {
    throw new Error(
      `HapticVideoView plays AHAP and vibration XML files: ${androidPath}`
    );
  }
  return { format, path: androidPath };
}

/**
 * Shows a video, muted and letterboxed to fit, and plays its `haptics` along
 * with it, with the audio of the media the file links, unless `paused`: once,
 * or on repeat with `loop`.
 *
 * The haptic playback sets the time: it starts once the video is loaded, and
 * the video follows it natively, from where it is and at the rate
 * `durationScale` plays the media's audio. So link the video in the haptic
 * file to play its audio, and preload the file to start without delay. Without
 * `haptics`, the video plays by itself, still muted.
 *
 * On Android, apps include it with `Hapticlabs_video=true` in
 * `android/gradle.properties`.
 *
 * @throws Error on Android if the app doesn't include it, or if `haptics` is
 * of another format than AHAP or vibration XML
 * @throws RangeError for `playbackOptions` outside of their ranges
 */
export function HapticVideoView({
  source,
  haptics,
  paused = false,
  loop = false,
  playbackOptions = {},
  onLoad,
  onError,
  onEnd,
  ...viewProps
}: HapticVideoViewProps) {
  if (!constants.isVideoEnabled) {
    throw new Error(
      'HapticVideoView needs Hapticlabs_video=true in android/gradle.properties'
    );
  }
  const file = haptics && engineFileOf(haptics);
  const format = file?.format;
  const path = file?.path;
  const hapticsKey = file && `${file.format}:${file.path}`;
  // Checks the options, and changes when their values do, while they apply
  const optionsKey = JSON.stringify(nativePlaybackOptions(playbackOptions));
  const appliedOptionsKey = file && optionsKey;
  const [videoViewId] = useState(() => nextVideoViewId++);
  const [items, setItems] = useState<Items>({
    source,
    haptics: hapticsKey,
    epoch: 0,
  });
  let { epoch } = items;
  if (items.source !== source || items.haptics !== hapticsKey) {
    // What stays plays on, and what's new joins it there
    const staysInPart =
      items.source === source ||
      (hapticsKey !== undefined && items.haptics === hapticsKey);
    epoch = staysInPart ? items.epoch : items.epoch + 1;
    setItems({ source, haptics: hapticsKey, epoch });
  }
  const [loadedEpoch, setLoadedEpoch] = useState<number>();
  const [endedEpoch, setEndedEpoch] = useState<number>();
  if (paused && endedEpoch !== undefined) {
    setEndedEpoch(undefined);
  }
  // Starts once a video of the epoch loaded, and plays on while another
  // replaces it, which the engine plays along from where the playback is
  const plays = !paused && loadedEpoch === epoch && endedEpoch !== epoch;

  const latestProps = useRef({ playbackOptions, onEnd });
  useEffect(() => {
    latestProps.current = { playbackOptions, onEnd };
  });
  const position = useRef<Position>({ epoch, seconds: 0 });
  /** Settles once the last playback did, and `position` tells where */
  const lastPlayback = useRef(Promise.resolve());

  useEffect(() => {
    if (!plays) {
      return;
    }
    const controller = new AbortController();
    const { signal } = controller;
    const previousPlayback = lastPlayback.current;
    lastPlayback.current = (async () => {
      await previousPlayback;
      if (signal.aborted) {
        return;
      }
      const options = latestProps.current.playbackOptions;
      // How much slower the playback's time runs than the media's
      const timeScale = path === undefined ? 1 : options.durationScale ?? 1;
      const seek =
        (position.current.epoch === epoch ? position.current.seconds : 0) *
        timeScale;
      const stoppedAt =
        format === undefined || path === undefined
          ? await playVideo(videoViewId, seek, signal, loop)
          : await playFile(
              format,
              path,
              { ...options, seek, signal },
              videoViewId,
              loop
            );
      if (signal.aborted) {
        position.current = { epoch, seconds: stoppedAt / timeScale };
      } else {
        position.current = { epoch, seconds: 0 };
        setEndedEpoch(epoch);
        latestProps.current.onEnd?.();
      }
    })().catch((error: unknown) => {
      console.error(
        `HapticVideoView failed to play ${path ?? 'its video'}`,
        error
      );
    });
    return () => controller.abort();
  }, [plays, epoch, format, path, appliedOptionsKey, videoViewId, loop]);

  return (
    <NativeHapticVideoView
      {...viewProps}
      source={source}
      videoViewId={videoViewId}
      onVideoLoad={() => {
        setLoadedEpoch(epoch);
        onLoad?.();
      }}
      onVideoError={onError && ((event) => onError(event.nativeEvent.message))}
    />
  );
}
