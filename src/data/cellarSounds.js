// Tunable numbers for the cellar's sounds (src/cellar/sounds.js, cellarAudio.js).
// Volumes are 0..1 before the master volume. Quiet on purpose: warm and damp.
export const CELLAR_SOUNDS = {
  // Fire pit in the middle of the room: a soft crackle with random pops.
  fire: { volume: 0.5, refDistance: 1.6, popsPerSecond: 7 },
  // Barrel stove (and the brick stove after the level-2 upgrade): a quiet
  // crackle that swells into a roar while cable burns.
  stove: {
    idleVolume: 0.3, roarVolume: 0.85, refDistance: 1.4,
    roarEase: 4,            // how fast the roar swells / fades (per second)
    brickVolumeScale: 0.8,  // the brick stove is deeper and more muffled, so a bit quieter
  },
  // The generator (level 1 petrol, level 2 diesel): a low put-put loop in the back-right corner.
  // It idles quietly while it has fuel and swells for a few seconds whenever a machine draws power.
  generator: { idleVolume: 0.22, loadVolume: 0.55, refDistance: 1.6, loadSeconds: 3, ease: 3 },
  // The level-3 smelting furnace is deeper and heavier than the brick stove.
  furnace: { volumeScale: 0.95 },
  // Room tone: damp drips and a faint low hum.
  hum: { volume: 0.045 },
  drips: {
    volume: 0.45, refDistance: 1.2,
    minGap: 2.5, maxGap: 8,   // seconds between drips at each spot
    // Where the drips fall (x, y, z in the cellar): a pipe by the left wall, a puddle at the back.
    spots: [{ x: -3.2, y: 1.9, z: -1.0 }, { x: 1.0, y: 0.1, z: -3.5 }],
  },
  // Something from the panel block upstairs, every so often.
  upstairs: {
    volume: 0.4,
    firstDelay: [12, 30],     // seconds before the first one after you walk in
    gap: [30, 90],            // seconds between them
  },
  // Stations.
  hatch: { volume: 0.6, refDistance: 1.6 },   // stove hatch clank
  bench: { volume: 0.5, refDistance: 1.6 },   // knife scrape when a strip job starts
  shop: { openVolume: 0.35, buyVolume: 0.55, failVolume: 0.6 },
};
