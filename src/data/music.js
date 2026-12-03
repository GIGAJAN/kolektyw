// Tunable numbers for the generated score (src/audio/music.js).
export const MUSIC = {
  volume: 0.4,        // 0..1 music bus, on top of the master volume (SFX are louder; M mutes all, N only music)
  fade: 3,            // seconds to crossfade between moods
  levels: {           // how loud each mood is on the music bus (raid is the quietest: it must never cover the guard's keys)
    cellar: 0.55,
    raid: 0.3,
    courtyard: 0.5,
    ending: 0.8,
  },
  tension: {
    maxGain: 0.9,       // loudest the danger layer gets (times the raid level)
    riseTime: 1.2,      // seconds (time constant) for the layer to swell when danger rises
    fallTime: 4,        // ...and to fall back when it is safe
    heartRate: [0.85, 1.35], // heartbeat speed at tension 0 and 1
    bumpSize: 0.35,     // a short scare from a cable cut or the fuse box ('raid:noise')
    bumpDecay: 4,       // seconds for that scare to fade
    // How alarming each guard state is (0..1). Anything missing counts as calm.
    guardStates: { suspicious: 0.5, summon: 0.75, shakedown: 0.8, beat: 0.95, release: 1, chase: 1 },
  },
  cellar: {
    gapSeconds: [7, 16],     // silence between melody phrases
    noteSeconds: [0.9, 1.7], // spacing of notes in a phrase
    radioEvery: [45, 90],    // seconds between radio warbles
    radioVolume: 0.22,
  },
  courtyard: { themeEvery: [18, 32] }, // seconds between hints of the elevator theme
  ending: { resolveFade: 6, restEvery: [6, 12] },
  storageKey: 'zlomiarz.music', // remembers N (music off) in this browser
};
