import type { ReactTestRenderer } from 'react-test-renderer';
import type { HapticVideoViewProps } from '../index';
import type { Spec } from '../NativeHapticlabs';

type Api = typeof import('../index');

const mockNative: jest.Mocked<Spec> = {
  play: jest.fn(),
  playVideo: jest.fn(),
  abortPlayback: jest.fn(),
  preload: jest.fn(),
  unload: jest.fn(),
  unloadAll: jest.fn(),
  clearCache: jest.fn(),
  getMetadata: jest.fn(),
  playHLA: jest.fn(),
  playOGG: jest.fn(),
  playHAC: jest.fn(),
  playAndroidHaptics: jest.fn(),
  preloadOGG: jest.fn(),
  preloadAndroidHaptics: jest.fn(),
  unloadOGG: jest.fn(),
  unloadAndroidHaptics: jest.fn(),
  unloadAllAndroidHaptics: jest.fn(),
  getAndroidConstants: jest.fn(() => ({
    hapticSupportLevel: 3,
    areOnOffHapticsSupported: true,
    areAmplitudeControlHapticsSupported: true,
    areAudioCoupledHapticsSupported: true,
    areEnvelopeHapticsSupported: false,
    areVendorHapticsSupported: true,
    vendorHapticsVersion: 2,
    resonanceFrequency: 160,
    qFactor: null,
    minFrequency: null,
    maxFrequency: null,
    maxAcceleration: null,
    frequencyResponseKeys: [100, 200],
    frequencyResponseValues: [0.5, 1],
    envelopeControlPointMinDurationMillis: null,
    envelopeControlPointMaxDurationMillis: null,
    envelopeMaxDurationMillis: null,
    envelopeMaxControlPointCount: null,
    isVideoEnabled: true,
  })),
  setHapticsMute: jest.fn(),
  isHapticsMuted: jest.fn(),
  setAudioMute: jest.fn(),
  isAudioMuted: jest.fn(),
  playPredefinedHaptics: jest.fn(),
};

jest.mock('../NativeHapticlabs', () => ({
  __esModule: true,
  default: mockNative,
}));

const mockPlatform: { OS: 'ios' | 'android' } = { OS: 'ios' };

jest.mock('react-native', () => ({
  Platform: mockPlatform,
  requireNativeComponent: (name: string) => name,
}));

/**
 * Loads the API as if the app ran on `os`, with the native module mocked.
 */
function loadApi(os: 'ios' | 'android'): Api {
  mockPlatform.OS = os;
  let api: Api | undefined;
  jest.isolateModules(() => {
    api = require('../index');
  });
  if (api === undefined) {
    throw new Error('The API did not load');
  }
  return api;
}

const playbackDefaults = [-1, 0, 1, 0, 1, false, 1, -1, false];

beforeEach(() => {
  jest.clearAllMocks();
  jest.spyOn(console, 'error').mockImplementation(() => {});
  jest.spyOn(console, 'warn').mockImplementation(() => {});
});

describe('playing AHAP files', () => {
  it('plays with the default options', async () => {
    const api = loadApi('ios');

    await api.playAHAP('AHAP/Button.ahap');

    expect(mockNative.play).toHaveBeenCalledWith(
      1,
      'ahap',
      'AHAP/Button.ahap',
      ...playbackDefaults
    );
  });

  it('passes the options on, giving each playback its own id', async () => {
    const api = loadApi('android');

    await api.playAHAP('a.ahap', {
      hapticSupportLevel: 2,
      seek: 0.5,
      amplitudeScale: 2,
      frequencyOffset: -0.25,
      durationScale: 1.5,
      accuratePulses: true,
      audioVolume: 0.5,
    });
    await api.playAHAP('b.ahap');

    expect(mockNative.play).toHaveBeenNthCalledWith(
      1,
      1,
      'ahap',
      'a.ahap',
      2,
      0.5,
      2,
      -0.25,
      1.5,
      true,
      0.5,
      -1,
      false
    );
    expect(mockNative.play).toHaveBeenNthCalledWith(
      2,
      2,
      'ahap',
      'b.ahap',
      ...playbackDefaults
    );
  });

  it.each([
    ['hapticSupportLevel', 5],
    ['hapticSupportLevel', 1.5],
    ['seek', -1],
    ['seek', Infinity],
    ['amplitudeScale', -0.1],
    ['frequencyOffset', 1.1],
    ['frequencyOffset', NaN],
    ['durationScale', 0],
    ['audioVolume', 2],
  ])('rejects a %s of %p before playing', async (name, value) => {
    const api = loadApi('ios');

    await expect(
      api.playAHAP('a.ahap', { [name]: value })
    ).rejects.toBeInstanceOf(RangeError);
    expect(mockNative.play).not.toHaveBeenCalled();
  });

  it('aborts the playback when its signal is aborted', async () => {
    const api = loadApi('ios');
    let complete: (position: number) => void = () => {};
    mockNative.play.mockReturnValue(
      new Promise<number>((resolve) => {
        complete = resolve;
      })
    );
    const controller = new AbortController();

    const playing = api.playAHAP('a.ahap', { signal: controller.signal });
    controller.abort();
    complete(0);
    await playing;

    expect(mockNative.abortPlayback).toHaveBeenCalledWith(1);
  });

  it('stops listening to the signal once the playback completes', async () => {
    const api = loadApi('ios');
    const controller = new AbortController();

    await api.playAHAP('a.ahap', { signal: controller.signal });
    controller.abort();

    expect(mockNative.abortPlayback).not.toHaveBeenCalled();
  });

  it('plays nothing for a signal that is aborted already', async () => {
    const api = loadApi('ios');
    const controller = new AbortController();
    controller.abort();

    await api.playAHAP('a.ahap', { signal: controller.signal });

    expect(mockNative.play).not.toHaveBeenCalled();
  });
});

describe('loading files and their metadata', () => {
  it('preloads, unloads and unloads all with the format and level', async () => {
    const api = loadApi('android');

    await api.preloadAHAP('a.ahap', { hapticSupportLevel: 3 });
    api.unloadAHAP('a.ahap', { hapticSupportLevel: 3 });
    await api.preloadAndroidXML('b.xml');
    api.unloadAndroidXML('b.xml');
    api.unloadAllAHAP();
    api.unloadAllAndroidXML();
    api.clearHapticsCache();

    expect(mockNative.preload).toHaveBeenNthCalledWith(1, 'ahap', 'a.ahap', 3);
    expect(mockNative.unload).toHaveBeenNthCalledWith(1, 'ahap', 'a.ahap', 3);
    expect(mockNative.preload).toHaveBeenNthCalledWith(2, 'xml', 'b.xml', -1);
    expect(mockNative.unload).toHaveBeenNthCalledWith(2, 'xml', 'b.xml', -1);
    expect(mockNative.unloadAll.mock.calls).toEqual([['ahap'], ['xml']]);
    expect(mockNative.clearCache).toHaveBeenCalled();
  });

  it('reads the metadata, with an infinite duration for repeating haptics', async () => {
    const api = loadApi('android');
    mockNative.getMetadata.mockResolvedValueOnce({
      mediaPaths: ['video.mp4'],
      duration: -1,
      referencesAudio: true,
      referencesVideo: true,
    });
    mockNative.getMetadata.mockResolvedValueOnce(null);

    const metadata = await api.getAndroidXMLMetadata('heartbeat.xml');
    const missing = await api.getAHAPMetadata('missing.ahap');

    expect(metadata).toEqual({
      mediaPaths: ['video.mp4'],
      duration: Infinity,
      referencesAudio: true,
      referencesVideo: true,
    });
    expect(missing).toBeNull();
    expect(mockNative.getMetadata.mock.calls).toEqual([
      ['xml', 'heartbeat.xml'],
      ['ahap', 'missing.ahap'],
    ]);
  });
});

describe('vibration XML on iOS', () => {
  it('logs an error instead of calling the native module', async () => {
    const api = loadApi('ios');

    await api.playAndroidXML('a.xml');
    await api.preloadAndroidXML('a.xml');
    api.unloadAndroidXML('a.xml');
    api.unloadAllAndroidXML();
    const metadata = await api.getAndroidXMLMetadata('a.xml');

    expect(metadata).toBeNull();
    expect(mockNative.play).not.toHaveBeenCalled();
    expect(mockNative.preload).not.toHaveBeenCalled();
    expect(mockNative.unload).not.toHaveBeenCalled();
    expect(mockNative.unloadAll).not.toHaveBeenCalled();
    expect(mockNative.getMetadata).not.toHaveBeenCalled();
    expect(console.error).toHaveBeenCalledTimes(5);
  });
});

describe('cross-platform playback', () => {
  const paths = { iosPath: 'AHAP/Button.ahap', androidPath: 'Button.xml' };

  it('plays the iOS path as an AHAP file on iOS', async () => {
    const api = loadApi('ios');

    await api.playHaptics(paths, { seek: 1 });

    expect(mockNative.play).toHaveBeenCalledWith(
      1,
      'ahap',
      'AHAP/Button.ahap',
      -1,
      1,
      1,
      0,
      1,
      false,
      1,
      -1,
      false
    );
  });

  it.each([
    ['Button.xml', 'xml'],
    ['AHAP/Button.ahap', 'ahap'],
    ['samples/button.XML', 'xml'],
  ])(
    'plays the Android path %s with the %s player on Android',
    async (androidPath, format) => {
      const api = loadApi('android');

      await api.playHaptics({ ...paths, androidPath }, { durationScale: 2 });

      expect(mockNative.play).toHaveBeenCalledWith(
        1,
        format,
        androidPath,
        -1,
        0,
        1,
        0,
        2,
        false,
        1,
        -1,
        false
      );
    }
  );

  it.each([
    ['Button.hac', mockNative.playAndroidHaptics],
    ['8bit/main.hla', mockNative.playHLA],
    ['8bit/main.ogg', mockNative.playOGG],
    ['Android samples/8bit', mockNative.playAndroidHaptics],
    ['Android.samples/8bit', mockNative.playAndroidHaptics],
  ])(
    'plays the deprecated format of %s with its own function, without options',
    async (androidPath, play) => {
      const api = loadApi('android');

      await api.playHaptics({ ...paths, androidPath });
      await api.playHaptics({ ...paths, androidPath }, { seek: 1 });

      expect(play).toHaveBeenCalledTimes(2);
      expect(play).toHaveBeenCalledWith(androidPath);
      expect(mockNative.play).not.toHaveBeenCalled();
      expect(console.warn).toHaveBeenCalledTimes(1);
    }
  );

  it('preloads, unloads and reads the metadata of the platform path', async () => {
    const api = loadApi('android');
    mockNative.getMetadata.mockResolvedValue(null);

    await api.preloadHaptics(paths, { hapticSupportLevel: 4 });
    api.unloadHaptics(paths, { hapticSupportLevel: 4 });
    await api.getHapticsMetadata(paths);
    await api.preloadHaptics({ ...paths, androidPath: 'a.ogg' });
    api.unloadHaptics({ ...paths, androidPath: 'a.ogg' });
    await api.preloadHaptics({ ...paths, androidPath: 'a.hac' });
    api.unloadHaptics({ ...paths, androidPath: 'a.hac' });
    api.unloadAllHaptics();

    expect(mockNative.preload).toHaveBeenCalledWith('xml', 'Button.xml', 4);
    expect(mockNative.unload).toHaveBeenCalledWith('xml', 'Button.xml', 4);
    expect(mockNative.getMetadata).toHaveBeenCalledWith('xml', 'Button.xml');
    expect(mockNative.preloadOGG).toHaveBeenCalledWith('a.ogg');
    expect(mockNative.unloadOGG).toHaveBeenCalledWith('a.ogg');
    expect(mockNative.preloadAndroidHaptics).toHaveBeenCalledWith('a.hac');
    expect(mockNative.unloadAndroidHaptics).toHaveBeenCalledWith('a.hac');
    expect(mockNative.unloadAll.mock.calls).toEqual([['ahap'], ['xml']]);
  });

  it('loads only AHAP files on iOS', async () => {
    const api = loadApi('ios');
    mockNative.getMetadata.mockResolvedValue(null);

    await api.preloadHaptics(paths);
    api.unloadHaptics(paths);
    await api.getHapticsMetadata(paths);
    api.unloadAllHaptics();

    expect(mockNative.preload).toHaveBeenCalledWith(
      'ahap',
      'AHAP/Button.ahap',
      -1
    );
    expect(mockNative.unload).toHaveBeenCalledWith(
      'ahap',
      'AHAP/Button.ahap',
      -1
    );
    expect(mockNative.getMetadata).toHaveBeenCalledWith(
      'ahap',
      'AHAP/Button.ahap'
    );
    expect(mockNative.unloadAll.mock.calls).toEqual([['ahap']]);
  });
});

describe('the constants', () => {
  it('come from the native module on Android', () => {
    const api = loadApi('android');

    expect(api.androidHapticSupportLevel).toBe(3);
    expect(api.areVendorHapticsSupported).toBe(true);
    expect(api.vendorHapticsVersion).toBe(2);
    expect(api.resonanceFrequency).toBe(160);
    expect(api.frequencyResponse).toEqual(
      new Map([
        [100, 0.5],
        [200, 1],
      ])
    );
  });

  it('describe full support on iOS', () => {
    const api = loadApi('ios');

    expect(api.androidHapticSupportLevel).toBe(4);
    expect(api.areVendorHapticsSupported).toBe(false);
    expect(api.vendorHapticsVersion).toBeNull();
    expect(api.frequencyResponse).toBeNull();
    expect(mockNative.getAndroidConstants).not.toHaveBeenCalled();
  });
});

describe('the video view', () => {
  const haptics = { iosPath: 'sintel.ahap', androidPath: 'AHAP/sintel.ahap' };
  const props: HapticVideoViewProps = { source: 'AHAP/sintel.mp4', haptics };

  /**
   * A playback the mocked native module started: of a haptic file with its
   * format, path and scales, or of a video by itself without them
   */
  interface NativePlayback {
    playbackId: number;
    format?: string;
    path?: string;
    seek: number;
    amplitudeScale?: number;
    durationScale?: number;
    videoViewId: number;
    loop: boolean;
    /** Completes the playback as having played to its end */
    end: () => void;
  }

  /** Whether a rendered node is the native view, a type React's types don't know */
  const isNativeVideoView = (node: { type: unknown }) =>
    node.type === 'HapticlabsVideoView';

  /** The playbacks the native module started, in order */
  let playbacks: NativePlayback[];
  /** Where the native module reports the playbacks it aborts to have been, in seconds */
  let abortedAt: number;

  beforeEach(() => {
    Object.assign(globalThis, { IS_REACT_ACT_ENVIRONMENT: true });
    playbacks = [];
    abortedAt = 0;
    const playing = new Map<number, (position: number) => void>();
    /** Starts a playback that plays until it ends or is aborted */
    const start = (details: Omit<NativePlayback, 'end'>) =>
      new Promise<number>((resolve) => {
        playing.set(details.playbackId, resolve);
        playbacks.push({
          ...details,
          end: () => {
            playing.delete(details.playbackId);
            resolve(10);
          },
        });
      });
    mockNative.play.mockImplementation(
      (
        playbackId,
        format,
        path,
        _hapticSupportLevel,
        seek,
        amplitudeScale,
        _frequencyOffset,
        durationScale,
        _accuratePulses,
        _audioVolume,
        videoViewId,
        loop
      ) =>
        start({
          playbackId,
          format,
          path,
          seek,
          amplitudeScale,
          durationScale,
          videoViewId,
          loop,
        })
    );
    mockNative.playVideo.mockImplementation(
      (playbackId, videoViewId, seek, loop) =>
        start({ playbackId, seek, videoViewId, loop })
    );
    mockNative.abortPlayback.mockImplementation((playbackId) => {
      playing.get(playbackId)?.(abortedAt);
      playing.delete(playbackId);
    });
  });

  /**
   * Loads the API as if the app ran on `os`, with the React and the renderer
   * it renders with.
   */
  function loadVideoApi(os: 'ios' | 'android') {
    mockPlatform.OS = os;
    let modules:
      | {
          api: Api;
          react: typeof import('react');
          renderer: typeof import('react-test-renderer');
        }
      | undefined;
    jest.isolateModules(() => {
      modules = {
        api: require('../index'),
        react: require('react'),
        renderer: require('react-test-renderer'),
      };
    });
    if (modules === undefined) {
      throw new Error('The API did not load');
    }
    const { renderer } = modules;
    return {
      ...modules,
      /** Runs `action`, and lets the playbacks it starts or stops settle */
      settle: (action: () => void) =>
        renderer.act(async () => {
          action();
          await new Promise((resolve) => setTimeout(resolve, 0));
        }),
    };
  }

  /** Renders a `HapticVideoView` as if the app ran on `os`. */
  async function renderVideoView(
    os: 'ios' | 'android',
    initialProps: HapticVideoViewProps
  ) {
    const { api, react, renderer, settle } = loadVideoApi(os);
    let root: ReactTestRenderer | undefined;
    await settle(() => {
      root = renderer.create(
        react.createElement(api.HapticVideoView, initialProps)
      );
    });
    const nativeView = () => {
      if (root === undefined) {
        throw new Error('The view did not render');
      }
      return root.root.find(isNativeVideoView);
    };
    return {
      nativeProps: () => nativeView().props,
      update: (newProps: HapticVideoViewProps) =>
        settle(() =>
          root?.update(react.createElement(api.HapticVideoView, newProps))
        ),
      loadVideo: () => settle(() => nativeView().props.onVideoLoad()),
      end: (playback: NativePlayback) => settle(() => playback.end()),
      unmount: () => settle(() => root?.unmount()),
    };
  }

  it('renders the native view, passing its props and events on', async () => {
    const onLoad = jest.fn();
    const onError = jest.fn();
    const view = await renderVideoView('android', {
      ...props,
      onLoad,
      onError,
      testID: 'video',
    });

    await view.loadVideo();
    view.nativeProps().onVideoError({ nativeEvent: { message: 'Not found' } });

    expect(view.nativeProps().source).toBe('AHAP/sintel.mp4');
    expect(view.nativeProps().testID).toBe('video');
    expect(onLoad).toHaveBeenCalled();
    expect(onError).toHaveBeenCalledWith('Not found');
  });

  it('gives each view an id of its own', async () => {
    const { api, react, renderer, settle } = loadVideoApi('android');
    let root: ReactTestRenderer | undefined;

    await settle(() => {
      root = renderer.create(
        react.createElement(
          react.Fragment,
          null,
          react.createElement(api.HapticVideoView, props),
          react.createElement(api.HapticVideoView, props)
        )
      );
    });

    const ids = root?.root
      .findAll(isNativeVideoView)
      .map((node) => node.props.videoViewId);
    expect(new Set(ids).size).toBe(2);
  });

  it('plays its haptics from the start once the video is loaded', async () => {
    const view = await renderVideoView('android', props);
    expect(mockNative.play).not.toHaveBeenCalled();

    await view.loadVideo();

    expect(playbacks).toEqual([
      expect.objectContaining({
        format: 'ahap',
        path: 'AHAP/sintel.ahap',
        seek: 0,
        videoViewId: view.nativeProps().videoViewId,
      }),
    ]);
  });

  it('plays the AHAP file for iOS on iOS', async () => {
    const view = await renderVideoView('ios', props);

    await view.loadVideo();

    expect(playbacks[0]).toMatchObject({ format: 'ahap', path: 'sintel.ahap' });
  });

  it('plays vibration XML files on Android', async () => {
    const view = await renderVideoView('android', {
      ...props,
      haptics: { ...haptics, androidPath: 'a.xml' },
    });

    await view.loadVideo();

    expect(playbacks[0]).toMatchObject({ format: 'xml', path: 'a.xml' });
  });

  it('plays nothing while paused', async () => {
    const view = await renderVideoView('android', { ...props, paused: true });

    await view.loadVideo();

    expect(mockNative.play).not.toHaveBeenCalled();
  });

  it('stops where it is when paused, and plays on from there', async () => {
    const view = await renderVideoView('android', props);
    await view.loadVideo();
    abortedAt = 2.5;

    await view.update({ ...props, paused: true });
    expect(mockNative.abortPlayback).toHaveBeenCalledWith(
      playbacks[0]?.playbackId
    );
    await view.update({ ...props, paused: false });

    expect(playbacks).toHaveLength(2);
    expect(playbacks[1]?.seek).toBe(2.5);
  });

  it('plays on from the same point of the file as durationScale changes', async () => {
    const stretched = { ...props, playbackOptions: { durationScale: 2 } };
    const view = await renderVideoView('android', stretched);
    await view.loadVideo();
    abortedAt = 3;

    await view.update({ ...stretched, paused: true });
    await view.update({ ...props, playbackOptions: { durationScale: 1 } });

    expect(playbacks[1]).toMatchObject({ seek: 1.5, durationScale: 1 });
  });

  it('restarts from where it is when its options change', async () => {
    const view = await renderVideoView('android', props);
    await view.loadVideo();
    abortedAt = 1;

    await view.update({ ...props, playbackOptions: { amplitudeScale: 0.5 } });

    expect(mockNative.abortPlayback).toHaveBeenCalledWith(
      playbacks[0]?.playbackId
    );
    expect(playbacks[1]).toMatchObject({ seek: 1, amplitudeScale: 0.5 });
  });

  it('plays on for options that are new objects of the same values', async () => {
    const view = await renderVideoView('android', props);
    await view.loadVideo();

    await view.update({ ...props, playbackOptions: { amplitudeScale: 1 } });

    expect(mockNative.abortPlayback).not.toHaveBeenCalled();
    expect(playbacks).toHaveLength(1);
  });

  it('calls onEnd at the end, and plays again once paused and resumed', async () => {
    const onEnd = jest.fn();
    const view = await renderVideoView('android', { ...props, onEnd });
    await view.loadVideo();

    await view.end(playbacks[0]!);
    expect(onEnd).toHaveBeenCalledTimes(1);
    await view.update({
      ...props,
      onEnd,
      playbackOptions: { audioVolume: 0.5 },
    });
    expect(playbacks).toHaveLength(1);
    await view.update({ ...props, onEnd, paused: true });
    await view.update({ ...props, onEnd, paused: false });

    expect(playbacks).toHaveLength(2);
    expect(playbacks[1]?.seek).toBe(0);
  });

  it('starts another haptic file where the video is', async () => {
    const view = await renderVideoView('android', props);
    await view.loadVideo();
    abortedAt = 2;

    await view.update({
      ...props,
      haptics: { ...haptics, androidPath: 'AHAP/other.ahap' },
    });

    expect(mockNative.abortPlayback).toHaveBeenCalledWith(
      playbacks[0]?.playbackId
    );
    expect(playbacks[1]).toMatchObject({ path: 'AHAP/other.ahap', seek: 2 });
  });

  it('plays its haptics on while another video joins them', async () => {
    const view = await renderVideoView('android', props);
    await view.loadVideo();

    await view.update({ ...props, source: 'other.mp4' });
    await view.loadVideo();

    expect(view.nativeProps().source).toBe('other.mp4');
    expect(mockNative.abortPlayback).not.toHaveBeenCalled();
    expect(playbacks).toHaveLength(1);
  });

  it('starts from the beginning once both the video and the haptic file are replaced', async () => {
    const view = await renderVideoView('android', props);
    await view.loadVideo();
    abortedAt = 2;

    await view.update({
      source: 'other.mp4',
      haptics: { ...haptics, androidPath: 'AHAP/other.ahap' },
    });
    expect(mockNative.abortPlayback).toHaveBeenCalledWith(
      playbacks[0]?.playbackId
    );
    expect(playbacks).toHaveLength(1);
    await view.loadVideo();

    expect(playbacks[1]).toMatchObject({ path: 'AHAP/other.ahap', seek: 0 });
  });

  it('stops playing once unmounted', async () => {
    const view = await renderVideoView('android', props);
    await view.loadVideo();

    await view.unmount();

    expect(mockNative.abortPlayback).toHaveBeenCalledWith(
      playbacks[0]?.playbackId
    );
  });

  it('plays once by default', async () => {
    const view = await renderVideoView('android', props);

    await view.loadVideo();

    expect(playbacks[0]?.loop).toBe(false);
  });

  it('plays the haptics and the video on repeat with loop', async () => {
    const onEnd = jest.fn();
    const view = await renderVideoView('ios', { ...props, loop: true, onEnd });

    await view.loadVideo();

    expect(playbacks).toEqual([
      expect.objectContaining({
        path: 'sintel.ahap',
        seek: 0,
        videoViewId: view.nativeProps().videoViewId,
        loop: true,
      }),
    ]);
    expect(onEnd).not.toHaveBeenCalled();
  });

  it('loops on from where it was paused', async () => {
    const looping = { ...props, loop: true };
    const view = await renderVideoView('android', looping);
    await view.loadVideo();
    abortedAt = 2.5;

    await view.update({ ...looping, paused: true });
    await view.update({ ...looping, paused: false });

    expect(playbacks[1]).toMatchObject({ seek: 2.5, loop: true });
  });

  it('goes on from where it is when loop changes', async () => {
    const view = await renderVideoView('android', props);
    await view.loadVideo();
    abortedAt = 1;

    await view.update({ ...props, loop: true });

    expect(mockNative.abortPlayback).toHaveBeenCalledWith(
      playbacks[0]?.playbackId
    );
    expect(playbacks[1]).toMatchObject({ seek: 1, loop: true });
  });

  describe('without haptics', () => {
    const videoProps: HapticVideoViewProps = { source: 'AHAP/sintel.mp4' };

    it('plays the video by itself once it is loaded', async () => {
      const view = await renderVideoView('android', videoProps);
      expect(mockNative.playVideo).not.toHaveBeenCalled();

      await view.loadVideo();

      expect(mockNative.play).not.toHaveBeenCalled();
      expect(playbacks).toEqual([
        expect.objectContaining({
          seek: 0,
          videoViewId: view.nativeProps().videoViewId,
        }),
      ]);
    });

    it('stops where it is when paused, and plays on from there', async () => {
      const view = await renderVideoView('ios', videoProps);
      await view.loadVideo();
      abortedAt = 2;

      await view.update({ ...videoProps, paused: true });
      await view.update({ ...videoProps, paused: false });

      expect(mockNative.abortPlayback).toHaveBeenCalledWith(
        playbacks[0]?.playbackId
      );
      expect(mockNative.playVideo).toHaveBeenLastCalledWith(
        playbacks[1]?.playbackId,
        view.nativeProps().videoViewId,
        2,
        false
      );
    });

    it('plays the video on repeat with loop', async () => {
      const view = await renderVideoView('android', {
        ...videoProps,
        loop: true,
      });

      await view.loadVideo();

      expect(mockNative.playVideo).toHaveBeenCalledWith(
        playbacks[0]?.playbackId,
        view.nativeProps().videoViewId,
        0,
        true
      );
    });

    it('calls onEnd once the video ended', async () => {
      const onEnd = jest.fn();
      const view = await renderVideoView('android', { ...videoProps, onEnd });
      await view.loadVideo();

      await view.end(playbacks[0]!);

      expect(onEnd).toHaveBeenCalledTimes(1);
    });

    it('starts another video from its beginning', async () => {
      const view = await renderVideoView('android', videoProps);
      await view.loadVideo();
      abortedAt = 2;

      await view.update({ ...videoProps, source: 'other.mp4' });
      await view.loadVideo();

      expect(playbacks[1]?.seek).toBe(0);
    });

    it('plays on when playback options change, as they do not apply', async () => {
      const view = await renderVideoView('android', videoProps);
      await view.loadVideo();

      await view.update({
        ...videoProps,
        playbackOptions: { durationScale: 2 },
      });

      expect(mockNative.abortPlayback).not.toHaveBeenCalled();
      expect(playbacks).toHaveLength(1);
    });

    it('plays the video on from where it is once the haptics are gone', async () => {
      const view = await renderVideoView('android', {
        ...props,
        playbackOptions: { durationScale: 2 },
      });
      await view.loadVideo();
      abortedAt = 3;

      await view.update(videoProps);

      expect(mockNative.playVideo).toHaveBeenCalledWith(
        playbacks[1]?.playbackId,
        view.nativeProps().videoViewId,
        1.5,
        false
      );
    });

    it('starts added haptics where the video is', async () => {
      const view = await renderVideoView('android', videoProps);
      await view.loadVideo();
      abortedAt = 2;

      await view.update({ ...props, playbackOptions: { durationScale: 2 } });

      expect(playbacks[1]).toMatchObject({
        path: 'AHAP/sintel.ahap',
        seek: 4,
        durationScale: 2,
      });
    });
  });

  it('throws on Android if the app does not include video', () => {
    mockNative.getAndroidConstants.mockReturnValueOnce({
      ...mockNative.getAndroidConstants(),
      isVideoEnabled: false,
    });
    const api = loadApi('android');

    expect(() => api.HapticVideoView(props)).toThrow('Hapticlabs_video=true');
  });

  it('throws for haptics that the haptics engine does not play', () => {
    const api = loadApi('android');

    expect(() =>
      api.HapticVideoView({
        ...props,
        haptics: { ...haptics, androidPath: 'a.hac' },
      })
    ).toThrow('AHAP and vibration XML');
  });

  it('throws for options outside of their ranges', () => {
    const api = loadApi('ios');

    expect(() =>
      api.HapticVideoView({ ...props, playbackOptions: { audioVolume: 2 } })
    ).toThrow(RangeError);
  });
});
