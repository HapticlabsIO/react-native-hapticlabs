import { existsSync, readdirSync, readFileSync } from 'node:fs';
import path from 'node:path';
import { presetFolders, presetPath } from '../presets';

/** Where each native project has the files that the app plays by their paths */
const bundleRoots = {
  android: path.join(__dirname, '../../android/app/src/main/assets'),
  ios: path.join(__dirname, '../../ios'),
};

describe.each(Object.entries(bundleRoots))('the %s app', (_platform, root) => {
  it('bundles the presets the example lists, and no others', () => {
    for (const [folder, names] of Object.entries(presetFolders)) {
      const bundled = readdirSync(path.join(root, 'AHAP', folder))
        .filter((file) => file.endsWith('.ahap'))
        .map((file) => path.basename(file, '.ahap'));

      expect(bundled.sort()).toEqual([...names].sort());
    }
  });

  it('bundles the audio that presets link, next to them', () => {
    const linkedAudio = Object.entries(presetFolders).flatMap(
      ([folder, names]) =>
        names.flatMap((name) => {
          const preset = path.join(root, presetPath(folder, name));
          const waveforms = readFileSync(preset, 'utf8').matchAll(
            /"EventWaveformPath"\s*:\s*"([^"]+)"/g
          );
          return [...waveforms].map(([, waveform = '']) =>
            path.join(path.dirname(preset), waveform)
          );
        })
    );

    expect(linkedAudio.map((audio) => path.basename(audio))).toEqual([
      'Button.wav',
    ]);
    expect(linkedAudio.filter((audio) => !existsSync(audio))).toEqual([]);
  });
});
