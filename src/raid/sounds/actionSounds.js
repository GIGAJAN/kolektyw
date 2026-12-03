// Short flat sounds for things you do on a raid: pick up a cable, cut its end,
// a full bag, and driving home.
import { playUI } from '../../audio/audio.js';
import { RAID_SOUNDS } from '../../data/raidSounds.js';
import { raidBuffer } from './raidSounds.js';
import { RAID } from '../../data/raid.js';

const U = RAID_SOUNDS.ui;

// scene: the raid place, so it is only heard while you are there.
export const playPickup = (scene) => playUI(raidBuffer('pickup'), { volume: U.pickupVolume, scene });
export const playSnip = (scene) => playUI(raidBuffer('snip'), { volume: U.snipVolume, scene });
export const playGrind = (scene) => playUI(raidBuffer('grind'), { volume: U.grindVolume, scene });
export const playClick = () => playUI(raidBuffer('click'), { volume: U.clickVolume }); // flashlight switch
export const playBagFull = (scene) => playUI(raidBuffer('bagFull'), { volume: U.bagFullVolume, scene });

export const playZap = (scene) => playUI(raidBuffer('zap'), { volume: RAID.live.zapVolume, scene });

// Car door and engine start. Deliberately NOT tied to the raid place: you are
// faded out to the cellar while it plays, and you should still hear the engine.
export const playDriveHome = () => playUI(raidBuffer('driveHome'), { volume: U.driveHomeVolume });
