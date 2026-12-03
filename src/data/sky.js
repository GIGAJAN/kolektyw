// Tunables for the sky, the light and what the weather does to you (src/world/sky.js, precip.js).
// Colours follow docs/MOODBOARD.md: cold, grey, never a saturated blue.
export const SKY = {
  // Sky colours by time. Night has no entry here: a place's own background colour is its night
  // horizon (so each place keeps its mood) and the night top is that, pulled towards `nightTop`.
  nightTop: 0x0e1220,
  nightTopMix: 0.75,
  dusk: { top: 0x363a46, horizon: 0x6a6560 },   // dull warm grey at the ground, cold grey above
  day: { top: 0x7d8a96, horizon: 0xb4b8b4 },    // pale cold grey-blue, nothing like a summer sky
  overcast: 0x8c9094,                            // heavy cloud pulls day and dusk towards this flat grey
  // Clouds: night cloud is a hair lighter than the night sky, day cloud pale grey, rain cloud slate.
  cloudDay: 0xa9adab,
  cloudRain: 0x6a6e70,
  moonColor: 0xdfe3e0,
  sunGlow: 0xe8e4d0,
  starColor: 0xd7dde8,
  // Fog: by day it drifts towards the sky's horizon so depth still reads; the weather's fog
  // pulls the far plane in (share of the place's own near / far removed at fog = 1).
  fogDayMix: 0.85,
  fogNearCut: 0.85,
  fogFarCut: 0.7,
  rainFarCut: 0.15,
  // Lights. Fill lights (hemisphere, ambient) brighten by day; the moon / sun lights follow.
  dayFill: 2.2,          // fill light x this at full day, clear
  overcastFill: 0.7,     // thick cloud keeps this share of that gain
  moonFloor: 0.25,       // a new moon still gives this share of a place's moon light
  sunMul: 3,             // a place's "moon" light x this at noon (it becomes the sun)
  sunColor: 0xe8e4d0,
  windowMoon: 0.12,      // cellar: the sun light at night is the moon, this share of its power
  windowMoonColor: 0x8fa3c8,
  cloudDim: 0.85,        // thick cloud takes this share off moon and sun
  outsideNight: 0.12,    // cellar: the panel blocks outside the windows at night (x their colour)
  // What the weather does to you (src/raid/stealth.js).
  rainNoiseCut: 0.3,     // your noise x (1 - this x rain): rain covers your steps (x0.75 in a downpour)
  moonSight: 0.12,       // outdoors on a clear, bright-moon night you are this much easier to see
  daySight: 0.3,         // ...and in daylight
  // Precipitation.
  rainDrops: 420, snowFlakes: 320, box: 22, height: 12, rainSpeed: 15, snowSpeed: 1.3, streak: 0.55,
  rainSound: 0.07,       // loop volume at full rain (very quiet: a roof, not a storm)
  refreshEvery: 0.25,    // seconds between reading the clock
};
