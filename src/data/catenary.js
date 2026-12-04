// Tunable numbers for the overhead traction line above the depot's main line
// (src/raid/depotCatenary.js, depotCatenaryCut.js; the spec and the real-world sources are in docs/TRACTION.md).
// Modelled on Soviet 3 kV DC main-line catenary. The main line runs along z at x = 0 heading -z,
// 1520 mm gauge (src/raid/depotTrack.js).

export const CATENARY = {
  // --- the wires ---
  wireY: 6.5,          // m above the rails: the contact wire. Matches the wireHum already playing at 6.5 (src/data/raidSounds.js)
  carrierY: 7.4,       // m: the carrying cable that holds it up
  sagPerM: 0.004,      // sag of the carrying cable, fed to wireGeoms() in depotPowerLine.js; the contact wire hangs almost straight
  dropperEvery: 6,     // m between the droppers hanging between the two wires
  zigzag: 0.3,         // m the contact wire swings either side of the track centre, alternating pole to pole
  wireThick: 0.045,    // m: thickness of a wire box. Thicker than the power line's 0.028 so it reads against the sky
  // --- the poles ---
  poleOffset: 3.2,     // m from the track centre line to the pole, clear of the loading gauge
  poleH: 8.6,          // m above ground: a 10.8 m concrete pole buried about 3 m
  poleR0: 0.22,        // m: radius at the foot
  poleR1: 0.15,        // m: radius at the top
  armLength: 3.0,      // m: the cantilever arm reaching out over the track
  plateY: 2.4,         // m: height of the warning plate and the number plate on the pole
  // --- where the run goes. Confirm z0 against the yard when the geometry is built (stage 3). ---
  run: { z0: 24, count: 5, span: 42, side: 1 },  // first pole at z = 24, then every `span` m towards -z; side 1 = east of the line
  // Real spans are 45-70 m; we use the short end so a whole span fits inside the depot.
  // --- lethality (stage 4) ---
  killRadius: 0.35,    // m round a wire's centre line: inside this, touching it ends the raid at once
  // --- cutting (stage 6) ---
  cutSeconds: 4.5,     // s of holding the cut with the insulated gloves
  cutFaster: 0.6,      // multiplier on cutSeconds if you also own the bolt cutters
  cutNoise: 100,       // where the HALAS bar jumps to: a short circuit is heard across the whole yard (0..100)
  noiseRadius: 45,     // m the guards hear it from. Louder than 'breaker' (40) in GUARD_TUNING.noiseRadius
  arcFlash: 0.4,       // s of the white flash when the wire parts. A fake flash, like the office beacon: no new real light
  coilsPerSpan: 6,     // catenary_wire items one span yields. 6 x 15 kg is about the 90 kg of copper really up there
  // --- feedback (stage 8) ---
  humRefDistance: 9,   // m: the hum is at full volume this close to a wire
  sparkEvery: [4, 11], // s between idle sparks on an insulator, picked at random in this range
};

// Which tool does what. The gloves are the only way to touch the wire and live through it.
export const CATENARY_TOOLS = {
  required: 'insulated_gloves',  // src/data/tools.js: without them, cutting kills you like any live cable
  warns: 'voltage_tester',       // shows the wire is live before you reach for it
  quicker: 'bolt_cutters',       // owning these applies cutFaster
};

// What the plates on a pole say. Invented numbering; the warning line is the ordinary railway one,
// no emblem and no state symbol (docs/MOODBOARD.md section 9).
export const CATENARY_SIGNS = {
  warn: { ru: 'НЕ ВЛЕЗАЙ! УБЬЁТ!', pl: 'Nie wchodź! Zabije!' },
  volts: '3000 В',
  poleNumbers: ['14', '16', '18', '20', '22'],  // even numbers down one side, as a real line is numbered
};
