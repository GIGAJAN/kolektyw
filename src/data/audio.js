// Tunable numbers for the sound system (src/audio/audio.js).
export const AUDIO = {
  masterVolume: 0.8,  // 0..1 for the whole game; M mutes
  placeFade: 0.25,    // seconds to fade between places when you switch scenes
  // How 3D sounds fade with distance (Web Audio "inverse" model):
  refDistance: 3,     // metres at which a sound is at full volume
  rolloff: 1.2,       // how fast it fades beyond that
  maxDistance: 60,    // metres; past this it stops getting quieter
};
