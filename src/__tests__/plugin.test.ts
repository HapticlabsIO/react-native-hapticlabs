import {
  compileModsAsync,
  IOSConfig,
  withPlugins,
  type StaticPlugin,
} from 'expo/config-plugins';
import { existsSync } from 'node:fs';
import {
  copyFile,
  mkdir,
  mkdtemp,
  readFile,
  rm,
  writeFile,
} from 'node:fs/promises';
import { tmpdir } from 'node:os';
import path from 'node:path';
import withHapticlabs from '../../app.plugin';

const example = path.join(__dirname, '../../example');
const pbxprojPath = 'ios/HapticlabsExample.xcodeproj/project.pbxproj';
const gradlePropertiesPath = 'android/gradle.properties';
const androidAssetsPath = 'android/app/src/main/assets';

/** An app with the example's native projects and a folder of haptics */
let projectRoot: string;

beforeEach(async () => {
  projectRoot = await mkdtemp(path.join(tmpdir(), 'hapticlabs-plugin-'));
  for (const nativeFile of [pbxprojPath, gradlePropertiesPath]) {
    await mkdir(path.dirname(inProject(nativeFile)), { recursive: true });
    await copyFile(path.join(example, nativeFile), inProject(nativeFile));
  }
  await mkdir(inProject('haptics'));
  await writeFile(inProject('haptics/Button.ahap'), 'button');
});

afterEach(() => rm(projectRoot, { recursive: true, force: true }));

function inProject(relativePath: string) {
  return path.join(projectRoot, relativePath);
}

function read(relativePath: string) {
  return readFile(inProject(relativePath), 'utf8');
}

/**
 * Changes the native projects as `expo prebuild` does for an app whose config lists the plugin
 * with these options.
 */
async function prebuild(options?: Record<string, unknown>) {
  const listedPlugin: StaticPlugin = [withHapticlabs, options];
  const config = withPlugins(
    {
      name: 'HapticlabsExample',
      slug: 'hapticlabs-example',
      // Expo's CLI adds this to the configs it reads
      _internal: { projectRoot },
    },
    [listedPlugin]
  );
  await compileModsAsync(config, {
    projectRoot,
    platforms: ['ios', 'android'],
  });
}

/** What the Xcode project says about the folder at a path, relative to the `ios` directory. */
function folderInXcodeProject(folderPath: string) {
  const project = IOSConfig.XcodeUtils.getPbxproj(projectRoot);
  const name = path.basename(folderPath);
  const resourcesOf = (productType: string) =>
    project
      .pbxResourcesBuildPhaseObj(project.getTarget(productType)?.uuid)
      ?.files.map((file) => file.comment)
      .filter((comment) => comment === `${name} in Resources`);
  return {
    references: Object.values(project.pbxFileReferenceSection()).filter(
      (reference) =>
        typeof reference === 'object' && reference.path === `"${folderPath}"`
    ),
    inAppResources: resourcesOf('com.apple.product-type.application'),
    inTestResources: resourcesOf('com.apple.product-type.bundle.unit-test'),
    inNavigator: project
      .pbxGroupByName('Resources')
      ?.children.filter((child) => child.comment === name),
  };
}

describe('the haptics folder', () => {
  it('is copied into the Android assets, in place of what was copied before', async () => {
    await mkdir(inProject(`${androidAssetsPath}/fonts`), { recursive: true });
    await writeFile(inProject(`${androidAssetsPath}/fonts/Inter.ttf`), 'font');

    await prebuild({ haptics: './haptics' });

    expect(await read(`${androidAssetsPath}/haptics/Button.ahap`)).toBe(
      'button'
    );

    await rm(inProject('haptics/Button.ahap'));
    await mkdir(inProject('haptics/sounds'));
    await writeFile(inProject('haptics/sounds/Click.wav'), 'click');
    await prebuild({ haptics: './haptics' });

    expect(
      existsSync(inProject(`${androidAssetsPath}/haptics/Button.ahap`))
    ).toBe(false);
    expect(await read(`${androidAssetsPath}/haptics/sounds/Click.wav`)).toBe(
      'click'
    );
    expect(await read(`${androidAssetsPath}/fonts/Inter.ttf`)).toBe('font');
  });

  it('is a folder reference in the resources of the iOS app, once however often the plugin runs', async () => {
    await prebuild({ haptics: './haptics' });
    await prebuild({ haptics: './haptics' });

    expect(folderInXcodeProject('../haptics')).toEqual({
      references: [
        {
          isa: 'PBXFileReference',
          lastKnownFileType: 'folder',
          name: '"haptics"',
          path: '"../haptics"',
          sourceTree: 'SOURCE_ROOT',
          includeInIndex: 0,
        },
      ],
      inAppResources: ['haptics in Resources'],
      // The test target's resources come first in the example's project
      inTestResources: [],
      inNavigator: [expect.objectContaining({ comment: 'haptics' })],
    });
    expect(await read(pbxprojPath)).not.toContain('undefined');
  });

  it('is bundled under its own name, wherever it is in the project', async () => {
    await mkdir(inProject('design/taps'), { recursive: true });
    await writeFile(inProject('design/taps/Soft.ahap'), 'soft');

    await prebuild({ haptics: 'design/taps' });

    expect(await read(`${androidAssetsPath}/taps/Soft.ahap`)).toBe('soft');
    expect(folderInXcodeProject('../design/taps')).toMatchObject({
      references: [expect.objectContaining({ name: '"taps"' })],
      inAppResources: ['taps in Resources'],
    });
  });

  it('fails the prebuild with its full path if it does not exist', async () => {
    await expect(prebuild({ haptics: './missing' })).rejects.toThrow(
      `there is no haptics folder at ${inProject('missing')}`
    );
  });
});

describe('the video option', () => {
  function videoProperties(gradleProperties: string) {
    return gradleProperties
      .split('\n')
      .filter((line) => line.startsWith('Hapticlabs_video'));
  }

  it('includes the video view in the Android app, or leaves it out', async () => {
    await prebuild({ video: false });
    await prebuild({ video: false });

    expect(videoProperties(await read(gradlePropertiesPath))).toEqual([
      'Hapticlabs_video=false',
    ]);

    await prebuild({ video: true });

    expect(videoProperties(await read(gradlePropertiesPath))).toEqual([
      'Hapticlabs_video=true',
    ]);
  });
});

describe('the options', () => {
  it('change nothing where there are none', async () => {
    const nativeFiles = [pbxprojPath, gradlePropertiesPath];
    const before = await Promise.all(nativeFiles.map(read));

    await prebuild();
    await prebuild({});

    expect(await Promise.all(nativeFiles.map(read))).toEqual(before);
    expect(existsSync(inProject(androidAssetsPath))).toBe(false);
  });

  it('are rejected if the plugin does not have them, or if they are of another type', async () => {
    await expect(prebuild({ haptic: './haptics' })).rejects.toThrow(
      'react-native-hapticlabs has no option "haptic". Its options are "haptics" and "video".'
    );
    await expect(prebuild({ haptics: true })).rejects.toThrow(
      'the option "haptics" takes a string, not true.'
    );
    await expect(prebuild({ video: 'yes' })).rejects.toThrow(
      'the option "video" takes a boolean, not "yes".'
    );
  });
});
