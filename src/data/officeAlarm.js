// Tunable numbers of the depot office's burglar alarm and the transformer substation that switches it off
// (src/raid/officeAlarm.js, depotSubstation*.js, depotOfficeBeacon.js; guards: GuardPost 'cordon' in guardAI.js).

export const OFFICE_ALARM = {
  ringSeconds: 75,       // s the siren rings by itself before it gives up
  cordonLinger: 8,       // s the guards keep standing at the building after the siren stops
  holdNoise: 100,        // the HAŁAS bar is kept at this while the siren rings (0..100)
  sirenVolume: 1,
  sirenRefDistance: 26,  // m: 3D sound, full volume this close, still clearly heard across the yard
  sirenMaxDistance: 400,
  // The "someone is inside" zone, in the office's own frame: the ground-floor interior (the roof and the upper floor don't count).
  zone: { x0: -4.15, x1: 4.15, z0: -6.65, z1: 6.65, y0: 0.2, y1: 3.4 },
  // The guards' cordon (guardAI.js, state 'cordon'): a ring round the building, `distance` m outside its walls.
  ring: { distance: 4.5, pace: 0.78, arrive: 0.35 },   // pace: share of the guard's chase speed
  beacon: { spinHz: 0.9, pulseHz: 3, halo: 4.6, wash: 0.75 },          // the orange-red flasher by the door
};

// The five wires behind the panel of the control cabinet. One of them (random per raid) is the alarm's.
export const WIRES = [
  { id: 'red', color: 0xd9583b, ru: 'красный', pl: 'czerwony' },
  { id: 'blue', color: 0x6a8aa0, ru: 'синий', pl: 'niebieski' },
  { id: 'green', color: 0x4f6b4c, ru: 'зелёный', pl: 'zielony' },
  { id: 'yellow', color: 0xe0b25a, ru: 'жёлтый', pl: 'żółty' },
  { id: 'white', color: 0xe8dfc8, ru: 'белый', pl: 'biały' },
];
// What the tags say: the alarm wire always carries `alarm`; the others get the rest, shuffled each raid.
export const WIRE_TAGS = { alarm: 'СИГН.', others: ['СВЕТ', 'ВВОД', 'ЗЕМЛЯ', 'ВЕНТ.', 'ОТОПЛ.', 'АВТ.'] };

export const SUBSTATION = {
  at: { x: 52.6, z: -15 },   // centre of the hut on the ground, south of the office (its south wall is at z = -6.5), east of the guards' lane x = 46; the door faces west, the cable runs straight north to the office wall
  size: { x: 3.2, z: 3.6 },  // outside size; the door is in the west wall (towards the office)
  wall: 0.25,
  height: 3.0,               // top of the walls
  doorW: 1.2, doorH: 2.1,
  lane: 3,                   // m of free ground the guards keep round it
  cableY: 4.1,               // height of the cable run to the office wall (up, straight north, down)
  wrongFlash: 0.35,          // s of the white flash when a wrong wire is cut
  wrongDamage: 50,           // health lost (of 100) by whoever cuts a wrong wire: a live cable shocks you
};
