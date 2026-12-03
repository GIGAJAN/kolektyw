// Tunable numbers for the acoustics engine (src/audio/acoustics/, docs/ACOUSTICS.md):
// echo (reverb) measured from the real space around you, and walls muffling sounds.

// What each surface is made of, and how it treats sound.
//   absorb: share of sound energy soaked up on each bounce, in three bands:
//           [low ~250 Hz, mid ~1 kHz, high ~4 kHz]. 0 = a perfect mirror, 1 = nothing comes back.
//           Values follow the usual Sabine absorption tables (rounded).
//   tl:     how much a wall of it muffles a sound that passes through (decibels, "game scale":
//           real walls block 40+ dB, we keep sounds behind walls audible but dull).
//   debug:  colour of the feeler rays in the ?debug&acoustics view.
// Tag a mesh with mesh.userData.acoustic = 'brick' (or a whole place, see docs/ACOUSTICS.md).
export const ACOUSTIC_MATERIALS = {
  concrete: { absorb: [0.03, 0.04, 0.07], tl: 16, debug: 0x9a9a92 },
  brick:    { absorb: [0.03, 0.04, 0.07], tl: 14, debug: 0xb0553a },
  plaster:  { absorb: [0.10, 0.05, 0.05], tl: 8,  debug: 0xd8d2c0 },
  tile:     { absorb: [0.01, 0.01, 0.02], tl: 10, debug: 0x7fb6c8 },
  metal:    { absorb: [0.12, 0.07, 0.06], tl: 7,  debug: 0x5f7f9f }, // sheet steel: rings, thin
  wood:     { absorb: [0.18, 0.10, 0.08], tl: 6,  debug: 0x8a5a2b },
  glass:    { absorb: [0.25, 0.12, 0.04], tl: 5,  debug: 0x9fe0ff },
  fabric:   { absorb: [0.25, 0.55, 0.65], tl: 2,  debug: 0xc060c0 }, // carpets, curtains, mattresses
  soil:     { absorb: [0.15, 0.30, 0.45], tl: 25, debug: 0x6b4f2f },
  grass:    { absorb: [0.15, 0.30, 0.55], tl: 25, debug: 0x5a8a3a },
  gravel:   { absorb: [0.25, 0.50, 0.70], tl: 25, debug: 0x8c8470 },
  sand:     { absorb: [0.15, 0.40, 0.60], tl: 25, debug: 0xd8c080 },
  water:    { absorb: [0.01, 0.01, 0.02], tl: 10, debug: 0x3060c0 },
  foliage:  { absorb: [0.10, 0.25, 0.40], tl: 1.5, debug: 0x2f6f2f }, // trees, bushes: scatter more than block
  open:     { absorb: [1, 1, 1], tl: 0, debug: 0x404040 },             // nothing there: sky, far away
};

export const ACOUSTICS = {
  // Master level of the echo (0 = all sounds dry, as before #184). There's no settings toggle on purpose.
  wetLevel: 0.8,

  // The feeler rays sent out from your head.
  probe: {
    rays: 40,             // rays per sweep (spread evenly over a sphere, turned a bit at random each sweep)
    sweepSeconds: 0.5,    // one full sweep takes this long (a few rays per frame)
    maxDistance: 60,      // metres; further than this counts as open air
    upWeight: 2,          // rays going up count this much extra for "how closed-in": open sky matters most
    jitter: 0.08,         // random wobble of each ray (radians-ish), so sweeps don't always hit the same spots
    msPerFrame: 0.6,      // time budget per frame for all ray work (probe + muffling)
  },

  // What the rays are tested against (the place's meshes, cached when you enter it).
  scene: {
    minSize: 0.25,        // metres; smaller objects (cups, cables) are ignored
    maxTriangles: 80000,  // bigger meshes are ignored (too slow to build)
    maxInstances: 2000,   // per instanced mesh (trees, sleepers)
    buildMsPerFrame: 2,   // time budget per frame while building the cache after entering
    rebuildEvery: 30,     // seconds; re-scan the place now and then (things get built, dropped)
    watchPerFrame: 24,    // cached objects checked per frame for having moved (doors, guards)
    moverAfter: 4,        // moved this many times: it's a walking thing, ignore it from then on
  },

  // Turning ray hits into a room: how big, how hard, how long it rings.
  space: {
    smoothing: 0.8,       // seconds; measurements blend over this long (walking through a doorway)
    clutter: 0.05,        // extra absorption for the stuff in every real room (junk, people, dust)
    air: [0.0003, 0.001, 0.0055], // air absorption per metre (highs die faster in big spaces)
    rt60Min: 0.12,        // seconds; shortest echo tail
    rt60Max: 4,           // longest (an empty steel and concrete hall)
    outdoorBelow: 0.45,   // closed-in less than this = outdoors (a short quiet tail and a slap-back echo)
    outdoorTail: 0.35,    // seconds; longest tail outdoors
    reflectors: 6,        // early reflections taken from the nearest strong surfaces
    slapMinDistance: 18,  // metres; a hard surface at least this far away outdoors gives a distinct echo
  },

  // Building the echo itself (the impulse response).
  ir: {
    sampleRate: 22050,
    maxSeconds: 3.8,
    minInterval: 0.7,     // seconds between rebuilds at most
    change: 0.12,         // rebuild when the ring time changes by more than this share
    crossfade: 0.35,      // seconds to blend from the old echo to the new one
    chunk: 6000,          // samples generated per frame (keeps every frame cheap)
    bands: [1, 0.85, 0.6],// low / mid / high loudness of the tail (echo is a bit darker than the sound)
    tailLevel: 0.8,       // loudness of the tail for a 2 s room
    outdoorTailLevel: 0.25, // share of that outdoors
    earlyGain: 0.45,      // loudness of the early reflections
    floorTap: 0.5,        // the floor's reflection counts this much (it smears footsteps otherwise)
    slapGain: 0.22,       // loudness of the far slap-back echo outdoors
  },

  // How much of each sound goes into the echo.
  send: {
    flat: 0.7,            // flat place sounds (your own footsteps, breathing)
    source: 0.8,          // 3D sounds
    distanceExponent: 0.5,// echo fades slower than the direct sound: 0.5 = half as fast (in dB)
    maxBoost: 5,          // far sounds get at most this much more echo than near ones
  },

  // Walls between a sound and you.
  occlusion: {
    perFrame: 3,          // sources checked per frame (round-robin)
    interval: 0.2,        // seconds; each source is re-checked about this often
    maxWalls: 3,
    dryFactor: 1,         // share of a wall's tl taken off the direct sound
    wetFactor: 0.35,      // ...and off its echo (sound leaks around through the room)
    minDry: 0.08,         // the direct sound never drops below this
    lowpassMax: 18000,    // Hz, no wall
    lowpassMin: 280,      // Hz, the dullest
    lowpassPerDb: 0.16,   // how fast the highs go per dB of wall
    smooth: 0.08,         // seconds of glide when a wall comes or goes
    skipNearSource: 0.6,  // metres; ignore hits this close to the source (its own body)
    skipNearListener: 0.35,
  },
};
