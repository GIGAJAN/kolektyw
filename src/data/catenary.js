// Tunable numbers for the overhead traction line above the depot's main line
// (src/raid/depotCatenary.js, depotCatenaryCut.js; the spec and the sources are in docs/TRACTION.md).
// Modelled on a Soviet 3 kV DC main line: pole type СО 136.6, contact wire МФ-100, carrying cable М-120.
// The main line runs along z at x = 0 heading -z, 1520 mm gauge (src/raid/depotTrack.js).

export const CATENARY = {
  // --- the wires ---
  wireY: 6.5,          // m above the rails: the contact wire. The norm for open line, and the wireHum already plays at 6.5 (src/data/raidSounds.js)
  carrierY: 8.3,       // m: the carrying cable at the pole. The 1800 mm "structural height" between the two wires
  sagPerM: 0.004,      // sag of the carrying cable, fed to wireGeoms() in depotPowerLine.js; the contact wire hangs almost straight
  dropperEvery: 6,     // m between droppers. The norm allows up to 8 m; 6 looks denser and reads better from below
  zigzag: 0.3,         // m the contact wire swings either side of the track centre, alternating pole to pole. The real +/- 300 mm
  wireThick: 0.045,    // m: thickness of a wire box. The real wire is 13 mm, invisible at any distance, so this is deliberately fat
  // --- the poles (СО 136.6: 13.6 m long, Ø290 mm at the top, Ø492 mm at the foot, spun hollow concrete) ---
  poleOffset: 3.1,     // m from the track centre to the pole face. The normative minimum clearance
  poleH: 10,           // m above ground. Sources differ (9.6 to 11.1 m) because the burial depth is not confirmed
  poleR0: 0.246,       // m: radius at the foot
  poleR1: 0.145,       // m: radius at the top
  climbOffset: 0.75,   // m from the pole centre to where you hang while climbing: outside the 0.3 m collider plus your 0.35 m body
  armLength: 3.2,      // m: the cantilever arm, a 60 x 7 mm tube. Real lengths are 2500 / 2850 / 3200 mm
  armTubeR: 0.03,      // m: radius of that tube
  discsSuspension: 2,  // porcelain discs in the insulator chain at an ordinary pole, for 3 kV DC
  discsAnchor: 3,      // and at the anchor pole
  plateY: 2.4,         // m: height of the warning plate and the number plate on the pole
  plateSize: [0.3, 0.15], // m: the real «НЕ ВЛЕЗАЙ! УБЬЁТ!» plate is 300 x 150 mm
  weightDisc: [0.175, 0.13], // m: radius and thickness of one counterweight disc (Ø350 x 130 mm, 25 kg each)
  weightClear: 0.2,    // m: the lowest the counterweight stack may hang above the ground
  // --- where the run goes. Confirm z0 against the yard when the geometry is built (stage 3). ---
  run: { z0: 86, count: 4, span: 45, side: 1 },  // first support at z = 86, then every `span` m towards -z; side 1 = east of the line,
  // because the ditch (x -3.2) takes the whole west side. depot.js derives z0 from the turnout and
  // picks pole or cross-span per support from the real track positions; these values drive the preview page.
  // The rigid cross-span, used ONLY where a pole has nowhere to stand (at the turnout).
  cross: {
    x0: -4.7,          // m: the west leg, clear of the ditch that runs down the west side of the main line
    len: 16.9,         // m: the beam. Real beams come in fixed lengths only, hence `lengths` below
    yLow: 8.8,         // m: the lower chord. It has to clear the carrying cable it holds up at 8.3 m
    deep: 0.5,         // m: lattice depth. The real table ties this to the length: 500 mm at 16.9 m, 700 at 22.5 m, 1200 from 30.3 m
    wide: 0.4,         // m: lattice width, 400-740 mm in the real range
    lengths: [16.9, 22.5, 30.3, 34, 39.2, 44.2],  // the real ladder of beam lengths, covering 2 to 8 tracks
  },
  // yLow is the one figure no source gave us. It is derived, not normative: the beam carries the
  // carrier, so it must sit above 8.3 m. Marked (open) in docs/TRACTION.md.
  legClear: 2.45,      // m from a non-main track centre to a pole or a cross-span leg; 3100 mm from a main line
  alwaysLive: true,    // decided: no sectioning, no manual cut-off, no substation automation. The wire is live, always
  // Real spans are 60 m typical and 70 m maximum, 40-50 m on embankments and bridges. We use 45 m,
  // the short end of the real band, so a whole span fits inside the depot.
  // --- lethality (stage 4) ---
  arcRadius: 1.0,      // m from your HEAD to any live wire: an arc jumps the gap and the raid ends at once (gloves do not help)
  warnRadius: 2.0,     // m: from here the wire crackles and hisses, louder and denser towards arcRadius
  sparkFrom: 1.4,      // m: closer than this, small fake sparks pop on the wire nearest you (no real light)
  headUp: 0.1,         // m above the camera for the head point
  crackleVolume: 0.5,  // gain at arcRadius (it is 0 at warnRadius)
  crackleRate: [0.8, 1.5], // playback speed of the crackle loop: slow and sparse far out, fast and dense close
  sparkEveryNear: [0.12, 0.5], // s between sparks: [at arcRadius, at sparkFrom]
  sparkSeconds: 0.1,   // s a spark stays lit
  sparkSize: 0.06,     // m, edge of a spark box
  killRadius: 0.35,    // m round a wire's centre line: inside this, touching it ends the raid at once
  // --- cutting (stage 6) ---
  cutSeconds: 4.5,     // s of holding the cut with the insulated gloves
  cutFaster: 0.6,      // multiplier on cutSeconds if you also own the bolt cutters
  cutNoise: 100,       // where the HALAS bar jumps to: a short circuit is heard across the whole yard (0..100)
  noiseRadius: 45,     // m the guards hear it from. Louder than 'breaker' (40) in GUARD_TUNING.noiseRadius
  arcFlash: 0.4,       // s of the white flash when the wire parts. A fake flash, like the office beacon: no new real light
  coilsPerSpan: 6,     // catenary_wire items one span yields. 45 m of МФ-100 plus М-120 is about 88 kg of copper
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
