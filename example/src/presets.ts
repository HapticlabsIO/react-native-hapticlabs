/**
 * The presets of Hapticlabs Studio, exported as AHAP files, by the folders
 * they are in: one per preset project of Studio. The folders are in `AHAP`,
 * which both native projects bundle.
 */
export const presetFolders: Record<string, string[]> = {
  'mobile-presets': [
    '8bit',
    'Bouncing',
    'Button',
    'Double',
    'Purringcat',
    'Rebound',
    'RocketLaunch',
    'Sharp',
    'Soft',
    'Spring',
    'Swoosh',
    'TockTockTock',
  ],
  'sample-tracks': [
    'Frequencyfade',
    'Frequencyfun',
    'Frequencyramps',
    'Intensityfade',
    'Intensityramps',
    'Pulseramp',
    'Pulsevibration',
    'Rampclick',
    'Simplepattern',
    'SingleVibration',
  ],
};

/** The path a preset plays by, on both platforms */
export function presetPath(folder: string, name: string): string {
  return `AHAP/${folder}/${name}.ahap`;
}
