// The new depot's people (#314, stage 3b): where the two OKT guards walk, the signalman in his box, the dog on the
// graveyard wire and the railway worker by the goods train. Metres and seconds; x east, z north (see src/data/depot2.js).
// The guards' own numbers (speeds, sight, bribes, baton) stay in src/data/guards.js: they are the same men as in the old depot.

// Patrol beats ([x, z] points, walked in a loop; worked out once at load, A* is only for chasing and searching).
export const ROUTES = {
  // Guard A (КАБАН): the road between the yards (z 32) from the warehouse-yard gate to the works gate, then into the works
  // yard up the works road to the office (door faces east, x -63) and back, then a lap of the warehouse yard.
  yards: [[24, 32], [-36, 32], [-42, 32], [-45, 45], [-45, 76], [-57, 83], [-45, 95], [-45, 50], [-42, 32], [-30, 32],
    [24, 32], [30, 40], [30, 62], [48, 66], [30, 52]],
  // Guard B (СУХАРЬ): the platform east to west (the stair steps are at its east end), on along the main line past the
  // signal box end (Z1 turnout at x -80), north over the tracks, back along their north side, and across again beside the
  // standing goods train (wagons at x -11..32) to the platform. z -2.2 on the platform keeps off the canopy posts (z -3).
  tracks: [[30, -3.2], [21, -3.2], [16, -2.2], [-34, -2.2], [-40, -1.9], [-78, -1.9], [-74, 13], [-14, 13], [-14, -2.2], [10, -2.2]],
};

// The guards' crew: who walks which beat, and the odds of a night in the hut.
export const CREW = {
  hutChance: 0.45,      // share of nights on which the hut roll happens at all (then vodka / asleep as in the old depot: HUT_TUNING)
  startFarFrom: true,   // each guard starts at the point of his beat farthest from where you arrive, so you hear him coming
};

// Ground the guards may walk on although a collider fills it: nothing is skipped by chance, these are the platform and
// its two steps (the player walks up them) and the footbridge's stairs (nobody patrols there).
export const WALKABLE = {
  platformSteps: [[17.5, 18.7, 0.5], [18.7, 19.9, 0.25]],   // x from, x to, height; the steps' z is the platform's door lane (-4.4 .. -2)
  stepsZ: [-4.4, -2.0],
  skip: [   // rectangles { x0, x1, z0, z1 }: colliders wholly inside are not obstacles
    { x0: -35, x1: 20, z0: -5.1, z1: -1.6 },        // the platform and its steps
    { x0: -35, x1: -26.5, z0: -4.5, z1: -2.4 },     // the footbridge's south stairs
    { x0: -35, x1: -26.5, z0: 27.8, z1: 30.4 },     // ...and the north stairs
  ],
  ditch: [{ x0: -110, x1: -45, z0: -7.2, z1: -4.8 }, { x0: 45, x1: 110, z0: -7.2, z1: -4.8 }],   // guards walk round the ditch (not into it)
  track: { z0: -1.2, z1: 10.8, slow: 0.35 },          // the ballast and rails across the station: rougher going (0 fine .. 1 worst)
};

// How the obstacle lists are sorted (obstacles.js).
export const OBSTACLES = {
  mapEdgeLength: 150,   // m: a collider longer than this is a map-edge wall
  walkAbove: 1.9,       // m: a collider starting above this (a bridge deck) is walked under
  lowest: 0.5,          // m: lower than this is stepped over (a kerb)
  navMin: 0.9,          // m: only things this long (one side) go on the guards' map; poles and trunks are steered round
  navHeight: 0.8,       // m: and only if taller than this
  sightHeight: 1.8,     // m: a thing this tall hides you from a man's eyes (a crate does not: it is a 3D blocker)
  eyeLevel: 1.4,        // m: ...if it starts below this (a wagon with a gap under it still blocks the view)
};

// Fixed points near the hut: its kennel and where a guard's dog is chained at night.
export const HUT = {
  kennel: { dx: 2.6, dz: -4.9, turn: Math.PI * 0.8 },   // from the hut's centre, round the corner from its door (as in the old depot; the hole looks away from the hut wall)
};

// The signalman (dyżurny ruchu), upstairs in the signal box (signalBox.js: floor 3.2 m, the levers along the north windows,
// the missing pane at x -88..-87). He sits on his own chair behind the lever frame, right behind that open pane, so a
// player on the tracks sees him in the lit window. He never walks. He looks out of his windows only, with a man's eyes.
export const SIGNALMAN = {
  seat: { x: -87.5, z: -9.9, y: 3.2 },
  eyeUp: 1.15,          // m above the floor (sitting)
  // The glazing as the player sees it (signalBox.js): which wall, how far it is from his eyes, the opening in plan, and its heights.
  // A line from his eye to you must pass through one of these openings, so the brick walls below the sill hide what is near the box.
  windows: [
    { name: 'north', axis: 'z', at: -8.2, from: -89.8, to: -84.2 },   // faces the tracks
    { name: 'east', axis: 'x', at: -84.2, from: -13.8, to: -8.2 },
    { name: 'west', axis: 'x', at: -89.8, from: -13.8, to: -8.2 },
  ],
  sill: 3.9, head: 5.4,  // m above the ground: the glass runs from here to here
  viewDistance: 26,     // m: a man in a lit room looks out at the dark: he does not pick out a person farther than this
  coneAngle: 70,        // degrees, total: the good view, as the guards' (the human limits: sharp +-15, decent +-60, shapes to +-100)
  sureFor: 0.9,         // s of clear view to be SURE it is a person (a sober man needs 0.3-0.5 s, he is reading the log, so more)
  sureAt: 0.6,          // awareness from which he counts as having seen you
  forget: 0.5,          // awareness lost per second without sight
  // Where he looks: a plan of directions (degrees from north, 90 = east) and how long he stays on each, or "writing" (eyes down).
  looks: [
    { yaw: 0, hold: [3, 6], weight: 5 },        // out of the big window at the tracks
    { yaw: 40, hold: [1.5, 3], weight: 2 },
    { yaw: -40, hold: [1.5, 3], weight: 2 },
    { yaw: 90, hold: [1.5, 3], weight: 1 },
    { yaw: -90, hold: [1.5, 3], weight: 1 },
    { yaw: null, hold: [4, 8], weight: 4 },     // writing in the log book: sees nothing
  ],
  turnSpeed: 2.2,       // rad/s his chair turns
  phoneFor: 4.5,        // s on the phone
  phoneCooldown: 30,    // s before he rings again
  thinkSaving: 0.1,     // s between his looks when you are 25 .. 50 m away (guards' "saving" level)
  line: { ru: 'Алло, караулка? Кто-то шляется по путям!', pl: 'Halo, wartownia? Ktoś łazi po torach!', state: 'suspicious' },
  glow: { color: 0xe0b25a, light: 0xffd89a, intensity: 0.9, range: 9 },   // the lamp on his desk: moodboard "lamp" yellow
};

// The dog on the running chain in the graveyard: a wire ~28 m long between two posts, the dog's ring slides on it.
export const YARD_DOG = {
  wire: { x0: 64, x1: 92, z: 117.2, height: 1.9 },   // between the old2 and old3 tracks, clear of the stacks and the loco
  chain: 3.0,           // m of chain from the ring to the collar: with the wire 1.9 m up the dog reaches 2.3 m to either side
  kennel: { x: 66, z: 114.6, turn: 0 },              // the dog's house; its hole looks at the wire
  smell: 15,            // m: his nose, through anything (the guards' dogs 22; he is old and chained)
  hearRunning: 38,      // m: he hears you RUNNING this far in the open (guards 20-36, a dog's ears are sharper); walking half
  sleepingFactor: 0.6,  // while he lies asleep he notices only this share of that
  alertFor: 1.2,        // s he stands and growls before he decides it is a person
  loseAfter: 9,         // s without noticing you before he lies down again
  barkEvery: 2.4,       // s between loud barks
  barkHeardBy: 60,      // m: guards this close come to look at where he barks (a calm guard only; the nearest ones)
  barkLine: 'bark',
  catchRange: 1.0,      // m from his body: within this of him he bites
  biteDamage: 12, biteEvery: 1.1,   // as the guards' dog (DOG_TUNING)
  speed: 4.2,           // m/s along the wire (as a loose guard's dog)
  sausageDistract: 12,  // s a sausage keeps him busy (DOG_TUNING.sausageDistract)
  sausageReach: 0.35,   // m: a sausage he cannot reach (beyond his chain) he only strains towards and whines
};

// The railway worker's spots at the goods train on the loop (wagons at x -6, 5, 16, 27; the loop is z 4.8), and where he
// relieves himself: against the warehouse's west wall.
export const WORKER = {
  wagonX: [-6, 5, 16, 27], trackZ: 4.8,
  spotDX: 3.6,          // m from a wagon's middle, level with its bogies
  spotDZ: 2.0,          // m from the track's middle (the wagon is 2.8 m wide)
  bushStand: { x: 19, z: 13, yaw: Math.PI / 2 },
  senseRange: 25,       // m: farther from you than this he looks at nobody (he sees 12 m: workerSight.js)
};

// Distances at which the signalman, the dog and the worker think less (the guards use data/aiLevels.js through aiLevels.js).
export const THINKING = {
  full: 25,             // m: every frame (as AI_LEVELS.fullWithin)
  off: 55,              // m: beyond every sight and hearing range of theirs (the dog hears 38) plus a margin: nothing is checked
};

// Multiplayer message names. They carry a 2 so the old depot's handlers (net.js keeps ONE handler per name) are not replaced
// while both depots exist; the contents are the old depot's (host runs the guards, friends draw them). Not tested with a friend.
export const NET_MSG = {
  snap: 'g2snap', say: 'g2say', prompt: 'g2prompt', prot: 'g2prot', caught: 'g2caught', noise: 'g2noise',
  paid: 'g2paid', hit: 'g2hit', down: 'g2down', pay: 'g2pay', sausage: 'g2sausage',
};
