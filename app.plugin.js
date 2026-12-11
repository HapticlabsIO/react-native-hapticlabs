// @ts-check
const fs = require('node:fs');
const path = require('node:path');
const {
  AndroidConfig,
  IOSConfig,
  createRunOncePlugin,
  withDangerousMod,
  withGradleProperties,
  withXcodeProject,
} = require('expo/config-plugins');
const { name, version } = require('./package.json');

/**
 * What an app's config passes to the plugin.
 *
 * @typedef {object} PluginOptions
 * @property {string} [haptics] The folder of haptic files to bundle with the app, with the media
 *   they link, relative to the project's root. Its files play by paths that start with the
 *   folder's name, like `haptics/Button.ahap`.
 * @property {boolean} [video] Whether the Android app includes the video view. Without it, the
 *   app's `Hapticlabs_video` Gradle property stays as it is.
 */

/** The types of the options, by their names */
const OPTION_TYPES = new Map([
  ['haptics', 'string'],
  ['video', 'boolean'],
]);

/**
 * @param {PluginOptions | void} options What the app's config passes, which nothing has checked
 *   yet
 * @returns {PluginOptions} The options, none if it passes none
 * @throws {Error} For an option the plugin doesn't have, or a value that isn't of the option's
 *   type
 */
function checkedOptions(options) {
  const given = options ?? {};
  for (const [option, value] of Object.entries(given)) {
    const type = OPTION_TYPES.get(option);
    if (type === undefined) {
      const known = [...OPTION_TYPES.keys()].join('" and "');
      throw new Error(
        `${name} has no option "${option}". Its options are "${known}".`
      );
    }
    if (typeof value !== type) {
      throw new Error(
        `${name}: the option "${option}" takes a ${type}, not ${JSON.stringify(
          value
        )}.`
      );
    }
  }
  return given;
}

/**
 * @param {string} projectRoot
 * @param {string} haptics The haptics folder as the app's config names it
 * @returns {string} The folder's absolute path
 * @throws {Error} If there is no such folder
 */
function hapticsFolderOf(projectRoot, haptics) {
  const folder = path.resolve(projectRoot, haptics);
  const isFolder = fs
    .statSync(folder, { throwIfNoEntry: false })
    ?.isDirectory();
  // A filesystem root has no name to bundle it under
  if (!isFolder || path.basename(folder) === '') {
    throw new Error(
      `${name}: there is no haptics folder at ${folder}. Set the option "haptics" to a folder of your project, like "./haptics".`
    );
  }
  return folder;
}

/**
 * Replaces the folder of the haptics folder's name in the Android app's assets with a copy of
 * the haptics folder.
 *
 * @type {import('expo/config-plugins').ConfigPlugin<string>}
 */
const withAndroidHaptics = (config, haptics) =>
  withDangerousMod(config, [
    'android',
    async (modConfig) => {
      const { projectRoot, platformProjectRoot } = modConfig.modRequest;
      const folder = hapticsFolderOf(projectRoot, haptics);
      const copy = path.join(
        platformProjectRoot,
        'app/src/main/assets',
        path.basename(folder)
      );
      await fs.promises.rm(copy, { recursive: true, force: true });
      await fs.promises.cp(folder, copy, { recursive: true });
      return modConfig;
    },
  ]);

/**
 * Adds a folder to the resources of the app's target as a folder reference, unless the project
 * has it already.
 *
 * @param {import('xcode').XcodeProject} project
 * @param {string} folderPath The folder, relative to the directory of the Xcode project
 */
function addFolderReference(project, folderPath) {
  // The group that resources are listed in, which Expo's projects don't have
  IOSConfig.XcodeUtils.ensureGroupRecursively(project, 'Resources');
  const file = project.addResourceFile(folderPath, {
    lastKnownFileType: 'folder',
    sourceTree: 'SOURCE_ROOT',
    target: project.getTarget('com.apple.product-type.application')?.uuid,
  });
  const reference =
    file && file.fileRef
      ? project.pbxFileReferenceSection()[file.fileRef]
      : undefined;
  if (typeof reference === 'object') {
    // Folders have neither, and the project would say `undefined` for them
    delete reference.explicitFileType;
    delete reference.fileEncoding;
  }
}

/**
 * Adds the haptics folder to the iOS app's resources as a folder reference, which bundles the
 * folder as it is when the app is built.
 *
 * @type {import('expo/config-plugins').ConfigPlugin<string>}
 */
const withIosHaptics = (config, haptics) =>
  withXcodeProject(config, (modConfig) => {
    const { projectRoot, platformProjectRoot } = modConfig.modRequest;
    const folder = hapticsFolderOf(projectRoot, haptics);
    addFolderReference(
      modConfig.modResults,
      path.relative(platformProjectRoot, folder)
    );
    return modConfig;
  });

/**
 * Includes the video view in the Android app, or leaves it out.
 *
 * @type {import('expo/config-plugins').ConfigPlugin<boolean>}
 */
const withAndroidVideo = (config, video) =>
  withGradleProperties(config, (modConfig) => {
    modConfig.modResults =
      AndroidConfig.BuildProperties.updateAndroidBuildProperty(
        modConfig.modResults,
        'Hapticlabs_video',
        String(video)
      );
    return modConfig;
  });

/**
 * Sets an Expo app up for the package: bundles a folder of haptic files with the app on both
 * platforms, and includes the video view on Android. Without options it changes nothing.
 *
 * @type {import('expo/config-plugins').ConfigPlugin<PluginOptions | void>}
 */
const withHapticlabs = (config, options) => {
  const { haptics, video } = checkedOptions(options);
  const withHaptics =
    haptics === undefined
      ? config
      : withIosHaptics(withAndroidHaptics(config, haptics), haptics);
  return video === undefined
    ? withHaptics
    : withAndroidVideo(withHaptics, video);
};

module.exports = createRunOncePlugin(withHapticlabs, name, version);
