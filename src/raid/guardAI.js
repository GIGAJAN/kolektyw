// The OKT guard's behaviour. Money first, baton second, dog for those who ignore him.
//
// patrol → suspicious → ONE shout → CLOSE (he walks up to baton reach; with mates a circle first, guardSurround.js)
//   close → (he stands at baton reach) → SHAKEDOWN (5 s to pay) → (paid) bribed
//                                             \ (you stand there and don't pay) → BEAT → (paid) bribed
//   close → (you sprint or walk off) → release: the dog comes off the lead and BITES
//          → chase → (he reaches you) → shakedown, now at the higher price
//
// Some raids he isn't on patrol at all (rolled in depot.js): asleep on the sofa in the
// hut (ASLEEP), or both guards at the table with a bottle (VODKA). Either way he gets up
// the moment he notices you, and from then on it's the same story as above.
//
// The second crew (roles 'young' = КАПИШОН and 'old' = МУСОР, see DUO_TUNING): the young one
// does not summon, he walks up to you (APPROACH), and from <= confirmRange with a clear line he
// fires a blank into the air (AIM): that is the ALARM. Every guard goes for you (raiseAlarm) and
// nobody takes money until the raid ends. The old one trails behind him, rests a lot, and sends
// the young one to check noises; he is bribable like the others, and he cuffs you if you go down.
//
// While the depot office's alarm rings every guard is in CORDON: he walks to his point on a ring round the building
// (depot.js hands it out), faces the wall with his torch on it and stands there. He still sees and hears like on
// patrol, with seeing first: once he SEES you (awareness full) he goes straight to the chase (no shout, no talk, no deal).
// Only hearing you (or half-seeing) sends him to check as usual. He does NOT answer his mates' calls (the ring must hold so you
// can't slip out) and the siren itself is no noise for anybody: it changes no detection value. After the chase or the search
// he comes back to the ring while the alarm rings.
//
// He only hits you if you are standing in front of him and refuse to pay. He only sets
// the dog on you if you ignore him for the whole countdown. Freezing beats his ears,
// the swaying beam beats his eyes, stepping back while the baton is up beats the baton,
// and paying beats everything.

import * as THREE from 'three';
import {
  GUARD_TUNING, GUARD_VARIANT_TUNING, DOG_TUNING as D, HUT_TUNING as H, GUARD_LINES, DUO_LINES, DUO_TUNING as DUO, SURROUND_TUNING as SU, CALL_TUNING as CALL, SEARCH_TUNING as ST, rollGuardName, rollDogName,
} from '../data/guards.js';
import { createGuard, animateGuard, aimBeam, setStrikePose, setSeated, setTorch, setSmoking, clipBeam, setFiring, setMuzzleFlash } from './guardModel.js';
import { createDog, animateDog } from './dogModel.js';
import { stepSearch, enterSearch } from './guardSearch.js';
import { enterSearchOrWatch, stepDoorWatch, cutOffGoal } from './guardTactics.js';
import { surroundGoal, encirclers } from './guardSurround.js';
import { followPath } from './navGraph.js';
import { pathGate } from './pathQueue.js';
import { steer, blocksSight, sightKind, sealedFrom, SIGHT, freeSpotNear } from './navObstacles.js';
import { SPOT, HEARING, EYE, GLASS } from '../data/stealth.js';
import { hearThreshold, hearingMargin, sightMargin, eyeSensitivity, fillFactor, coverOfHits, moveLevelOf } from './detection.js';
import { CONTROLS } from '../data/controls.js';
import { OFFICE_ALARM } from '../data/officeAlarm.js';

const _v = new THREE.Vector3();
const _w = new THREE.Vector3();
const _eye = new THREE.Vector3();
const _ray = new THREE.Ray();
const _hitP = new THREE.Vector3();
const _flank = new THREE.Vector3();
const _side = new THREE.Vector3();

// The states in which he is dealing with a particular player (the depot uses this to
// keep him on the same person, and to call him off when that person goes down).
export const HOSTILE_STATES = ['close', 'shakedown', 'beat', 'release', 'chase', 'approach', 'aim'];
const SWING_PHASES = ['windup', 'strike', 'recover'];
// Lines that carry across the yard: whoever says one calls the calm guards in earshot (callOthers).
const CALL_KEYS = ['summonStart', 'summon', 'summonLate', 'beat', 'release', 'chase', 'spot', 'aim'];
// Guards who answer a call. Not asleep / vodka (the hut's own rules), bribed, on the alarm ring (cordon) or already after you.
const CALLABLE = ['patrol', 'smoke', 'drink', 'investigate', 'giveup', 'join', 'suspicious'];
const YOUNG_HOT = ['approach', 'aim', 'chase'];   // the young one is on your case: the old one comes too

function pick(list) {
  return list[Math.floor(Math.random() * list.length)];
}

// Distance along the ground only. The player's position is his eyes, 1.7 m up, while
// the dog runs at ankle height — so a straight 3D distance between them never drops
// below about 1.7 m and the dog could never catch anybody. Always compare on the floor.
function groundDist(a, b) {
  return Math.hypot(a.x - b.x, a.z - b.z);
}

const between = ([a, b]) => THREE.MathUtils.randFloat(a, b);

// Where his torch points, by state: down at the floor while he drinks or sleeps.
function beamDrop(state) {
  if (state === 'drink') return 52;
  if (state === 'asleep') return 65;
  if (state === 'vodka') return 35;
  return 0;
}
// At rest he switches the torch off; on a break, at the table, or paid off he lights up.
const TORCH_OFF = ['asleep', 'vodka', 'smoke'];
const SMOKING = ['smoke', 'vodka', 'bribed'];
// What a paid-off guard drops at once (#248): everything that is about you, short of the hut's own states and the bribe itself.
const PROTECT_CANCELS = ['suspicious', 'investigate', 'close', 'shakedown', 'beat', 'release', 'chase', 'approach', 'aim', 'assist', 'join', 'search', 'doorwatch', 'giveup'];
const seatFor = (state) => (state === 'asleep' ? 'sleep' : state === 'vodka' ? 'drink' : null);

export class GuardPost {
  /**
   * @param {object} o
   * @param {THREE.Scene} o.scene
   * @param {THREE.Vector3[]} o.waypoints  patrol route, at least 2 points
   * @param {number} [o.startIndex]      which waypoint he starts at (default 0)
   * @param {string} o.variant             'kaban' | 'suchar' — also picks his speed and blows
   * @param {Function} o.onSay             ({ru, pl, state, name}) => void — subtitles
   * @param {Function} o.onPrompt          (text|null) => void — the bribe prompt and countdown
   * @param {Function} o.onCaught          () => void — kept for older pages; the dog now bites via onHit
   * @param {Function} o.onNoise           (amount) => void — feeds the noise meter
   * @param {Function} o.onHit             (damage, fromPosition, source) => void — a baton blow
   *                                       (source 'baton') or a dog bite (source 'dog') landed
   */
  constructor({ scene, waypoints, startIndex = 0, variant = 'kaban', crew = null, onSay, onPrompt, onCaught, onNoise, onHit, blockers = [] }) {
    this.scene = scene;
    this.blockers = blockers; // crates and walls (Box3): they block his eyes, never the dog's nose
    this.waypoints = waypoints;
    this.startIndex = startIndex;
    this.onSay = onSay ?? (() => {});
    this.onPrompt = onPrompt ?? (() => {});
    this.onCaught = onCaught ?? (() => {});
    this.onNoise = onNoise ?? (() => {});
    this.onHit = onHit ?? (() => {});

    this.variant = variant;
    this.role = variant === 'kapiszon' ? 'young' : variant === 'musor' ? 'old' : null; // the second crew
    this.carrying = () => false;   // set by the depot: does his target have scrap in the bag?
    this.crew = crew;       // all the posts in the depot (the alarm goes to every one of them)
    this.follow = null;     // old: the young one he trails behind (also КАБАН / СУХАРЬ when they walk together, #248)
    this.buddy = null;      // young: the old one he waits for (likewise)
    this.spawnAt = null;    // where the depot put him this raid (#248); null = at his route's far end
    this.canCuff = this.role === 'old';
    this.t = { ...GUARD_TUNING, ...(GUARD_VARIANT_TUNING[variant] ?? {}) };

    this.guard = createGuard(variant);
    scene.add(this.guard);

    this.dog = createDog();
    scene.add(this.dog);

    // The lead, drawn as a line between the ring on his belt and the dog's collar. It
    // disappears the moment he lets the dog go, which is the clearest possible warning.
    this.leash = new THREE.Line(
      new THREE.BufferGeometry().setFromPoints([new THREE.Vector3(), new THREE.Vector3()]),
      new THREE.LineBasicMaterial({ color: 0x6b6252 }),
    );
    scene.add(this.leash);

    this.lastKnown = new THREE.Vector3();
    this.hut = null;        // the guards' hut (guardHut.js), so he walks through its door, not its walls
    this.hasDog = true;     // rolled per raid (GUARD_TUNING.dogChance); without one he does it all himself
    this.heightSources = []; // functions (x, z) -> ground height (ditch, shed floor, steps...) or null if not theirs; the highest wins, none = flat
    this.roughSources = [];  // functions (x, z) -> 0..1 how bad the going is (ballast, rails); slows him down
    this.rooms = [];        // other buildings you can walk into (the goods shed): same door logic
    this.partner = null;    // the other guard: drinking together, they get up together
    this.shield = new Map(); // player key -> { left, warned, grace }: the peace he was paid for (see grantProtection)
    this.cordonSearch = false;   // the alarm sent him into the office to search (host only; state 'search')
    this.cordon = null;     // { point, face }: his place on the ring round the alarmed office, while the alarm rings
    this.searchSpots = null;   // hiding places he checks when he searches (depot.js): { out, inside }
    this.search = null;        // the search in progress (guardSearch.js)
    this.doorwatch = null;     // the door he watches while his mate searches inside (guardTactics.js)
    this.cutSayAt = -99;       // this.age when he last called out that he cuts you off from the car
    this.exitAt = null;        // your car (depot.js): where the cut-off line ends; null on maps without one
    this.nav = null;        // big things to walk round ({x0,z0,x1,z1}, navObstacles.js)
    this.navGraph = null;   // walkable points between them (navGraph.js), built once per location; without it he falls back to steer()
    this.paths = new Map(); // guard / dog position -> the route that walker is following (navGraph.js followPath)
    this.office = null;     // the depot office's ground floor (officeNav.js): its own map of walkable points, doors, rooms to search
    this.innerPaths = new Map(); // the same, for walking inside the office
    this.interiors = [];    // the office, the goods shed and the hut as places to walk and search INSIDE (officeNav.js, shedNav.js, hutNav.js)
    this.openDoor = null;   // (gate, guard position) => opens the shut doors of a gate the way a player would (depot.js), without the office alarm
    this.gateWait = 0;      // s still to stand at the door he has just opened
    this.sightBoxes = null; // big things he can't see through (an obstacle grid, obstacleGrid.js, or a plain list of boxes)
    this.blockerGrid = null; // the crates as a grid (obstacleGrid.js): same boxes as `blockers`, only the ones near a ray are tested
    this.aiLevel = 0;       // how hard he thinks: 0 full, 1 saving, 2 on rails, 3 asleep (aiLevels.js; it also wraps sees / hears / dogSmells)
    this.repathScale = 1;   // x the re-plan interval: bigger while nobody can see him (aiLevels.js)
    this.targetId = null;   // multiplayer: which player he's dealing with (see depot.js)
    this.moving = false;
    this.pace = 0;
    this.dogAnim = 'idle';
    this.swayDeg = 0;
    this.reset();
  }

  // --- multiplayer: the host runs him, friends only draw him ---------------

  /** A small picture of him and his dog, sent by the host about 12 times a second. */
  snapshot() {
    const r = (v) => Math.round(v * 100) / 100;
    const sw = this.swing;
    return {
      s: this.state, t: this.targetId,
      gx: r(this.guard.position.x), gz: r(this.guard.position.z), gr: r(this.guard.rotation.y),
      gy: r(this.guard.position.y), dy: r(this.dog.position.y), dx: r(this.dog.position.x), dz: r(this.dog.position.z), dr: r(this.dog.rotation.y),
      dm: this.dogMode, da: this.dogAnim, mv: this.moving, sw: r(this.swayDeg), hd: this.hasDog ? 1 : 0,
      aw: r(this.awareness),
      pc: r(this.pace), od: this.overdue ? 1 : 0, sp: r(this.guard.userData.sip),
      // The baton: phase index and how far into it, so friends see the blow coming too.
      bp: sw ? SWING_PHASES.indexOf(sw.phase) : -1, bk: sw ? r(sw.k) : 0,
      // The alarm (once per raid, kept to the end), the raised revolver and the muzzle flash.
      al: this.alarmed ? 1 : 0, ak: r(this.guard.userData.aimK ?? 0), fl: this.flashT > 0 ? 1 : 0,
    };
  }

  /** On a friend's computer: move towards the host's latest picture and animate. */
  applySnapshot(snap, dt) {
    const k = 1 - Math.exp(-12 * dt); // glide, so 12 pictures a second look smooth
    this.guard.position.x += (snap.gx - this.guard.position.x) * k;
    this.guard.position.z += (snap.gz - this.guard.position.z) * k;
    this.guard.rotation.y += Math.atan2(Math.sin(snap.gr - this.guard.rotation.y), Math.cos(snap.gr - this.guard.rotation.y)) * k;
    if (snap.gy !== undefined) { this.guard.position.y += (snap.gy - this.guard.position.y) * k; this.dog.position.y += (snap.dy - this.dog.position.y) * k; }
    this.dog.position.x += (snap.dx - this.dog.position.x) * k;
    this.dog.position.z += (snap.dz - this.dog.position.z) * k;
    this.dog.rotation.y += Math.atan2(Math.sin(snap.dr - this.dog.rotation.y), Math.cos(snap.dr - this.dog.rotation.y)) * k;
    if (snap.s !== this.state) this.setState(snap.s, true); // the music listens for this
    const seat = seatFor(snap.s);
    if (this.guard.userData.seated !== seat) setSeated(this.guard, seat);
    this.guard.userData.sip = snap.sp ?? 0;
    this.targetId = snap.t;
    this.awareness = snap.aw ?? 0;
    this.dogMode = snap.dm;
    this.moving = snap.mv;
    this.overdue = !!snap.od;
    if (snap.hd !== undefined && !!snap.hd !== this.hasDog) this.setHasDog(!!snap.hd);
    this.leash.visible = snap.dm === 'leashed' && this.hasDog;
    aimBeam(this.guard, snap.sw, beamDrop(this.state));
    if (this.beamBlockers) { this.guard.updateMatrixWorld(true); clipBeam(this.guard, this.beamBlockers); }
    setStrikePose(this.guard, snap.bp >= 0 ? SWING_PHASES[snap.bp] : null, snap.bk ?? 0);
    this.alarmed = !!snap.al;
    if (this.role === 'young') {
      setFiring(this.guard, snap.ak ?? 0);
      if (snap.fl && !(this.flashT > 0)) this.flashT = DUO.alarm.flashFor;   // the sound and flash start on the guest too
      if (this.flashT > 0) { this.flashT -= dt; setMuzzleFlash(this.guard, this.flashT > 0); }
    }
    animateGuard(this.guard, dt, snap.mv, (snap.pc || this.t.walkSpeed) / GUARD_TUNING.walkSpeed);
    animateDog(this.dog, dt, snap.da);
    this.updateLeash();
  }

  /**
   * Puts the pair back to how they are at the start of a raid: the guard at the start
   * of his route (far from where you arrive), patrolling, the dog on its lead, a new
   * name, and a fresh arrival grace period. The depot is built only once, so without
   * this the 2nd raid would carry on from wherever the 1st one ended.
   */
  reset() {
    const T = this.t;
    const wps = this.waypoints;
    this.wpIndex = (this.startIndex + 1) % wps.length; // he walks away from where he starts
    this.age = 0; // seconds since he spawned, for the arrival grace period

    this.name = rollGuardName();
    this.dogName = rollDogName();

    this.guard.position.copy(wps[this.startIndex]);
    let faceFrom = wps[this.startIndex];
    if (this.spawnAt) {
      // The depot drew a start place for his pair (#248): he appears there and first walks to the nearest waypoint of his route.
      this.guard.position.copy(this.spawnAt);
      faceFrom = this.spawnAt;
      this.wpIndex = wps.reduce((best, p, i) => (groundDist(p, this.spawnAt) < groundDist(wps[best], this.spawnAt) ? i : best), 0);
    } else if (this.follow) {
      // The old one starts a few metres behind the young one, back along the route.
      const prev = wps[(this.startIndex - 1 + wps.length) % wps.length];
      _v.subVectors(prev, wps[this.startIndex]).setY(0);
      if (_v.length() > 0.01) this.guard.position.addScaledVector(_v.normalize(), Math.min(DUO.old.followGap, 0.9 * prev.distanceTo(wps[this.startIndex])));
    }
    // Face the way he is about to walk (the model faces +z).
    this.guard.rotation.y = Math.atan2(
      wps[this.wpIndex].x - faceFrom.x,
      wps[this.wpIndex].z - faceFrom.z,
    );

    this.dog.position.copy(this.heelPoint());
    this.dog.rotation.y = this.guard.rotation.y + Math.PI;  // the dog model faces -z

    this.state = 'patrol';
    this.timer = 0;
    this.swayT = Math.random() * T.coneSwayPeriod;
    this.sayTimer = 0;
    this.nextDrink = THREE.MathUtils.randFloat(T.drinkEvery[0], T.drinkEvery[1]);
    this.sinceDrink = 0;
    this.nextSmoke = between(T.smokeEvery);
    this.sinceSmoke = 0;
    this.cordon = null;
    this.lastKnown.set(0, 0, 0);
    this.awareness = 0; // 0..1: how sure he is that someone's there (1 = he's seen you)
    this.paid = false;
    this.shield.clear();          // no deals carried over from the last raid
    this.swing = null;            // { phase: 'windup' | 'strike' | 'recover', t, k }
    this.alarmed = false;         // the young one fired the alarm: hostile, and no money taken, until the raid is over
    this.fireCd = 0;              // young: s until the revolver is loaded again
    this.callCd = 0;              // s until he can shout for help again
    this.caller = null;           // the mate whose shout he is running to (assist)
    this.lastPlayer = null;       // who he last dealt with (the shout says where)
    this.arrivedT = 0;            // s spent looking round at the spot (investigate, assist)
    this.noBreakT = 0;            // s until he may drink or smoke again (counts down once the pursuit is over)
    this.delegateCd = 0;          // old: s until he sends the young one to check a noise again
    this.youngBusyT = 0;          // old: s the young one has been checking or closing in
    this.unreachable = false;     // you are up on a roof or a wagon: baton and dog can't reach you
    this.shot = false;            // young: the blank has been fired in this AIM
    this.lostT = 0;               // young: s since he last saw you while closing in
    this.search = null;           // the search in progress (guardSearch.js)
    this.doorwatch = null;
    this.cutSayAt = -99;
    this.flashT = 0;              // muzzle flash
    this.pursuit = 0;             // s spent chasing or beating since he last patrolled
    this.summonLeft = null;       // (old "come here" clock, no longer used)
    this.ringT = 0;               // s he has stood on the ring waiting for his mates (guardSurround.js)
    this.bribeT = 0;              // s of the pay-now window used up in SHAKEDOWN
    this.closePrompt = false;     // the pay prompt is up while he walks in
    this.lastDt = 0;
    this.noCloseT = 0;
    this.overdue = false;         // you ignored the clock: too late to pay for this encounter
    this.lateShown = false;       // the "Za późno" prompt is up
    this.rest = null;             // { kind, seat, dogSpot } while he's sitting in the hut
    this.sipT = 0;
    this.sipIn = between(H.sipEvery);
    this.nextLine = 0;
    setStrikePose(this.guard, null);
    setSeated(this.guard, null);
    setFiring(this.guard, 0);
    setMuzzleFlash(this.guard, false);
    this.applyLook();
    this.onPrompt(null); // no bribe prompt left over from the last raid

    this.dogMode = 'leashed';      // 'leashed' | 'loose' | 'distracted' | 'returning' | 'resting'
    this.dogTimer = 0;
    this.biteCooldown = 0;
    this.sausage = null;
    this.leash.visible = this.hasDog;
    this.updateLeash();
  }

  /** With or without a dog this raid: a guard without one hides it and never mentions it. */
  setHasDog(on) {
    this.hasDog = on;
    this.dog.visible = on;
    this.leash.visible = on && this.dogMode === 'leashed';
  }

  say(key) {
    let lines = DUO_LINES[this.variant]?.[key] ?? GUARD_LINES[key] ?? GUARD_LINES.chase;
    if (!this.hasDog) {
      if (key === 'release') lines = GUARD_LINES.releaseSolo;
      lines = lines?.filter((l) => !/Шарик|собак/.test(l.ru));
    }
    const line = pick(lines);
    if (line) this.onSay({ ...line, state: key, name: this.name, dog: this.dogName });
    if (CALL_KEYS.includes(key)) this.callOthers();
  }

  // --- calling each other ------------------------------------------------------

  /** He shouted: every calm crew guard within earshot (straight line, walls ignored) comes running. */
  callOthers() {
    if (this.callCd > 0 || this.alarmed || !this.crew || !this.lastPlayer) return;   // the cap gun already called everybody
    let any = false;
    for (const q of this.crew) {
      if (q === this || !CALLABLE.includes(q.state)) continue;
      if (groundDist(q.guard.position, this.guard.position) > CALL.callRange) continue;
      q.hearCall(this, this.lastPlayer.position);
      any = true;
    }
    if (any) this.callCd = CALL.callCooldown;
  }

  /** A mate shouted: answer and run to where he is looking. */
  hearCall(caller, where) {
    if (this.shielded()) return;   // paid off: not his business
    if (this.rest) {
      this.rest = null;
      setSeated(this.guard, null);
      if (this.dogMode === 'resting') this.dogMode = 'returning';
    }
    this.caller = caller;
    this.lastKnown.copy(where);
    this.arrivedT = 0;
    this.say('heardCall');
    this.setState('assist');
  }

  /**
   * The railway worker ran up and told him about a theft at `where`. Wakes him like a mate's shout and sends him to the
   * spot with the same 'assist' state (it works for every role; 'investigate' is the young one's own and ends in 'approach'/'aim').
   * Never call it on a guard who is already after you (isHostile).
   * lineKey: what he says (GUARD_LINES); the signalman's phone call uses 'phoneCheck' (depot2/signalman.js).
   */
  reportTheft(where, lineKey = 'theftReport') {
    if (this.isHostile() || this.state === 'cordon' || this.shielded()) return false;   // busy with you / ringing the office / paid off
    if (this.rest) {
      this.rest = null;
      setSeated(this.guard, null);
      if (this.dogMode === 'resting') this.dogMode = 'returning';
    }
    this.caller = null;
    this.lastKnown.copy(where);
    this.arrivedT = 0;
    this.say(lineKey);
    this.setState('assist');
    return true;
  }

  /** He has seen you for sure: the same step his role takes on a full sighting. */
  sawPlayer(player) {
    const T = this.t;
    this.lastKnown.copy(player.position);
    if (this.role === 'young') { this.overdue = true; this.lostT = 0; this.say('spot'); this.setState('approach'); }
    else if (this.role === 'old') { this.overdue = true; this.say('chase'); this.setState('chase'); }
    else { this.say('summonStart'); this.onNoise(T.noiseOnShout); this.setState('close'); }
  }

  /** You ran from the talk: no more deals. The dog (if any) comes off the lead at once, else he just chases. */
  flee() {
    this.overdue = true;
    this.noCloseT = 4;   // no walking up to you again at once: stops chase/close flapping while you walk away
    if (this.hasDog && this.dogMode === 'leashed') { this.say('release'); this.setState('release'); }
    else { this.say('chase'); this.setState('chase'); }
  }

  /** A crew mate within earshot is hostile or running to a shout. */
  mateBusy() {
    return (this.crew ?? []).some((q) => q !== this && q.pursuing() && groundDist(q.guard.position, this.guard.position) <= CALL.callRange);
  }

  /** Is he after you (or on his way to a shout)? Partners flank each other. */
  pursuing() {
    return HOSTILE_STATES.includes(this.state) || this.state === 'assist'
      || (this.state === 'join' && !!this.follow && YOUNG_HOT.includes(this.follow.state));
  }

  /**
   * Where to run when going for `target` (you, or the spot): with a partner also pursuing, a point to
   * the side of it, away from the partner, so the two come from two sides. The offset fades out
   * close in, so the last metres go straight at you.
   */
  flankGoal(target) {
    const cut = cutOffGoal(this, target);   // the farther of two, you heading for the car: stand in your way (guardTactics.js)
    if (cut) return cut;
    const gp = this.guard.position;
    let partner = null;
    let best = CALL.flankPartnerRange;
    for (const q of this.crew ?? []) {
      if (q === this || !q.pursuing()) continue;
      const d = groundDist(q.guard.position, gp);
      if (d < best) { best = d; partner = q; }
    }
    if (!partner) return target;
    const k = THREE.MathUtils.clamp((groundDist(gp, target) - CALL.flankNearTo) / (CALL.flankFarFrom - CALL.flankNearTo), 0, 1);
    if (k <= 0) return target;
    _side.set(target.x - gp.x, 0, target.z - gp.z).normalize();
    _side.set(-_side.z, 0, _side.x);                                  // perpendicular
    const dot = _side.x * (partner.guard.position.x - gp.x) + _side.z * (partner.guard.position.z - gp.z);
    // Away from the partner; if he is dead ahead of us, split by who we are so they never pick the same side.
    const sign = Math.abs(dot) < 0.5 ? (this.role === 'old' || this.variant === 'suchar' ? -1 : 1) : (dot > 0 ? -1 : 1);
    return _flank.set(target.x + _side.x * sign * CALL.flankOffset * k, target.y, target.z + _side.z * sign * CALL.flankOffset * k);
  }

  // quiet: a friend's copy following the host — just the state, none of the side effects.
  setState(next, quiet = false) {
    if (!quiet && this.alarmed && next === 'shakedown') { this.overdue = true; next = 'chase'; } // no more talking
    // МУСОР: caught with scrap on you, there is nothing to talk about. He goes straight for you.
    if (!quiet && this.role === 'old' && this.carrying() && (next === 'close' || next === 'shakedown')) { this.overdue = true; next = 'chase'; }
    if (!quiet) {
      if (this.state === 'aim' && next !== 'aim') { setFiring(this.guard, 0); this.shot = false; }
      if ((this.state === 'close' || this.state === 'shakedown' || this.state === 'beat') && next !== this.state) {
        this.onPrompt(null); this.closePrompt = false;
      }
      if (next !== 'beat') { this.swing = null; setStrikePose(this.guard, null); }
      if (next === 'patrol' && !['patrol', 'smoke', 'drink', 'cordon'].includes(this.state)) { this.sinceDrink = 0; this.sinceSmoke = 0; }   // back from trouble: no bottle straight away
      if (next === 'patrol') { this.pursuit = 0; this.summonLeft = null; this.overdue = false; }
      if (this.lateShown && !['release', 'chase', 'beat'].includes(next)) { this.lateShown = false; this.onPrompt(null); }
    }
    if (next !== 'search') this.cordonSearch = false;   // the alarm's office search ends with any other state
    if (next === 'chase') this.lostT = 0;   // a new chase: the trail is fresh
    if (next === 'close') { this.ringT = 0; this.lostT = 0; this.closeMin = Infinity; }
    if (next === 'shakedown') this.bribeT = 0;
    this.state = next;
    this.applyLook();
    window.dispatchEvent(new CustomEvent('raid:guard', { detail: { id: this, state: next } })); // the score listens (audio/music.js)
    this.timer = 0;
    this.sayTimer = 0;
  }

  /**
   * Sit him down in the hut for this raid instead of patrolling.
   * kind: 'asleep' (on the sofa) or 'vodka' (at the table). seat and dogSpot come from guardHut.js.
   */
  restAt(kind, seat, dogSpot) {
    this.rest = { kind, seat, dogSpot };
    this.guard.position.copy(seat.position);
    this.guard.rotation.y = seat.rotationY;
    setSeated(this.guard, seatFor(kind));
    this.dog.position.copy(dogSpot.position);
    this.dog.rotation.y = dogSpot.rotationY;
    this.dogMode = 'resting';        // off the lead, lying on the floor
    this.leash.visible = false;
    if (!this.hasDog) this.dog.position.copy(this.guard.position);
    this.nextLine = between(kind === 'asleep' ? H.sleepTalkEvery : H.toastEvery) * 0.5;
    this.setState(kind);
  }

  /** He noticed you from the sofa or the table: up, swearing, and looking where you were. */
  wakeUp(where, fromPartner = false) {
    if (!this.rest) return;
    this.rest = null;
    setSeated(this.guard, null);
    if (this.dogMode === 'resting') this.dogMode = 'returning';
    this.lastKnown.copy(where);
    this.say('wake');
    this.onNoise(this.t.noiseOnShout * 0.5);
    this.setState('suspicious');
    // Drinking together, they get up together.
    if (!fromPartner && this.partner?.rest) this.partner.wakeUp(where, true);
  }

  /**
   * Where to actually head for to reach target from a point: through the hut's door if
   * one of the two is inside it and the other isn't, otherwise straight there.
   */
  via(from, target) {
    const goal = this.hutVia(from, target);
    const direct = goal === target;
    // ...and round the shed, the train and the lorry rather than through them.
    if (!this.nav) return goal;
    // Inside the office he walks the map of his storey; to the other one he goes by the stairs (officeNav.js leg()).
    // The shed and the hut have one map each (shedNav.js, hutNav.js): same idea, one floor.
    const inner = this.interiors.find((n) => n.room.inside(from)) ?? null;
    if (inner && this.navGraph) {
      const leg = inner.leg(from, goal);
      if (!leg.graph) return leg.goal;   // on the stairs: straight to their other end
      let st = this.innerPaths.get(from);
      if (!st || st.g !== leg.graph) this.innerPaths.set(from, st = { g: leg.graph, y: leg.floor.y });   // a route made on the other storey is no use
      return followPath(leg.graph, st, from, leg.goal, this.age, { repathDist: GUARD_TUNING.repathDist, repathTime: GUARD_TUNING.repathTime * this.repathScale, push: direct || leg.goal !== goal, gate: pathGate });
    }
    // A door point (hutVia / room.leg) is a goal inside its own building's nav box: steer()
    // must not swap it for a stand-in outside that box, or he stops in the doorway for good.
    if (this.navGraph) {
      let st = this.paths.get(from);
      if (!st) this.paths.set(from, st = {});
      return followPath(this.navGraph, st, from, goal, this.age, { repathDist: GUARD_TUNING.repathDist, repathTime: GUARD_TUNING.repathTime * this.repathScale, push: goal === target, gate: pathGate });
    }
    const boxes = goal === target ? this.nav : this.nav.filter((b) => !(goal.x > b.x0 && goal.x < b.x1 && goal.z > b.z0 && goal.z < b.z1));
    return steer(from, goal, boxes);
  }

  hutVia(from, target) {
    // A dog never goes into the office: it waits on the doorstep.
    if (from === this.dog.position && this.office?.room.inside(target, 0.3)) target = this.office.door.out;
    // A room may bend the route (the shed's dock is entered by its steps only): room.leg(from, goal).
    return this.rooms.reduce((goal, rm) => (rm.leg ? rm.leg(from, goal) : goal), this.hutVia0(from, target));
  }

  hutVia0(from, target) {
    const rooms = this.allRooms();
    // Leaving the room he's in comes first, then going into the target's.
    // The doorway is a little outside the walls, but a guard still in it belongs to the room until
    // he reaches the door's outer point; without that he flipped between "inside" and "outside"
    // at the threshold (one pulled him in, the other out) and stood there for ever.
    const leaving = rooms.find((rm) => !rm.inside(target) && (rm.inside(from) || (rm.inDoorway(from) && (rm.beforeOut ? rm.beforeOut(from) : from.x < rm.door.out.x - 0.3))));
    const h = leaving ?? rooms.find((rm) => !rm.inside(from) && rm.inside(target));
    if (!h) return target;
    if (leaving) return h.inside(from) && !h.inDoorway(from) && groundDist(from, h.door.in) > 0.3 ? h.door.in : h.door.out;
    return h.inDoorway(from) ? h.door.in : h.door.out;
  }

  allRooms() {
    return this.hut ? [this.hut, ...this.rooms] : this.rooms;
  }

  /** Torch and cigarette follow the state (also on a friend's computer, via setState). */
  applyLook() {
    setTorch(this.guard, !TORCH_OFF.includes(this.state));
    setSmoking(this.guard, SMOKING.includes(this.state));
  }

  /** True if the hut's walls stand between him and a point (the doorway counts as open). */
  wallBetween(p) {
    return this.allRooms().some((rm) => !rm.noWall && rm.inside(this.guard.position, 0.3) !== rm.inside(p, 0.3));
  }

  /** True while he is busy with a particular player (or his dog is). */
  isHostile() {
    return HOSTILE_STATES.includes(this.state) || this.dogMode === 'loose';
  }

  /** HUD: the deal window is closed (the pay prompt is gone). */
  showLate() {
    this.lateShown = true;
    if (this.alarmed) { this.onPrompt(DUO.alarm.text); return; }
    if (this.role === 'young') { this.onPrompt('Ten młody nie bierze łapówek'); return; }
    if (this.role === 'old' && this.carrying()) { this.onPrompt('Stary nie bierze łapówek, kiedy masz złom'); return; }
    this.onPrompt('Za późno na układy');
  }

  /** What it costs right now to make him stop, or 0 if he is not taking money. */
  price() {
    if (this.alarmed || this.role === 'young') return 0;   // the alarm is up (or he is the young one): nobody can be bought
    if (this.role === 'old' && this.carrying()) return 0;   // МУСОР: no deal while you carry scrap
    if (this.overdue) return 0;     // the deal window closed: "too late", no price at any state
    if (this.state === 'shakedown') return this.t.bribePrice;
    // Walking up to you: you may already pay once he is close enough to hear it.
    if (this.state === 'close' && this.lastPlayer && groundDist(this.guard.position, this.lastPlayer.position) < this.t.shakedownRange) return this.t.bribePrice;
    if (this.state === 'beat') return this.t.beatPrice;
    return 0;
  }

  /** The player hands over the money. The dog is called off too. */
  pay() {
    if (!this.price()) return false;
    this.paid = true;
    if (this.dogMode === 'loose' || this.dogMode === 'distracted') this.dogMode = 'returning';
    this.say('bribed');
    this.setState('bribed');
    this.grantProtection(this.targetId);
    return true;
  }

  // --- the peace you paid for (#248) -----------------------------------------------

  /** The pair this guard works with: first crew `partner`, the duo (and a КАБАН + СУХАРЬ walking together) `follow` / `buddy`. */
  mates() { return [...new Set([this.partner, this.follow, this.buddy].filter(Boolean))]; }

  /** Per player, so a friend who did not pay is still fair game. Solo (no id) has one key. */
  shieldFor(id) { return this.shield.get(id ?? 'me'); }
  /** Is this player under the deal right now (not yet run out)? */
  shielded(id = this.targetId) { return (this.shieldFor(id)?.left ?? 0) > 0; }
  /** Seconds of peace left for this player (0 = none), for the HUD. */
  protectLeft(id) { return Math.max(0, this.shieldFor(id)?.left ?? 0); }

  /** `id` paid: he and his mate(s) look the other way for protectFor seconds. */
  grantProtection(id) {
    for (const g of [this, ...this.mates()]) {
      g.shield.set(id ?? 'me', { left: this.t.protectFor, warned: false, grace: 0 });
      if (g !== this) g.calmDown();
    }
  }

  /** The deal is off for this player (alarm, a loud noise, a blow): both of them are back to normal, with no warning. */
  breakProtection(id) {
    for (const g of [this, ...this.mates()]) g.shield.delete(id ?? 'me');
  }

  /** A protected guard drops whatever he was doing about you and goes back to the rounds. */
  calmDown() {
    this.awareness = 0;
    if (!PROTECT_CANCELS.includes(this.state)) return;
    if (this.dogMode === 'loose' || this.dogMode === 'distracted') this.dogMode = 'returning';
    this.search = null; this.doorwatch = null; this.cordon = null;
    this.setState('patrol');
  }

  /**
   * He is about to act on this player (notice, shout, walk up). Returns true to hold him back: the deal still stands, or it has
   * just run out and he is giving you the warning time. The first time after the deal he warns you out loud, once per bribe.
   */
  holdOff(id = this.targetId) {
    const e = this.shieldFor(id);
    if (!e) return false;
    if (e.left > 0) return true;
    if (!e.warned) { e.warned = true; e.grace = this.t.protectWarnGrace; this.say('warn'); return true; }
    if (e.grace > 0) return true;
    this.shield.delete(id ?? 'me');   // the grace is over: the normal flow again
    return false;
  }

  /** Every frame: run the clocks and keep the guard calm for the player he is looking at. */
  tickShield(dt, player, dist) {
    if (this.alarmed) { this.shield.clear(); return; }
    for (const e of this.shield.values()) { if (e.left > 0) e.left = Math.max(0, e.left - dt); else if (e.warned) e.grace -= dt; }
    if (!this.shielded(player.id)) return;
    // A sprint or a heavy landing right next to him is the end of the deal.
    if ((player.noise ?? 0) >= this.t.protectBreakNoise && dist < this.t.protectBreakDist) { this.breakProtection(player.id); return; }
    this.calmDown();
  }

  /** The player went down under the baton or the dog. He is satisfied; back to the rounds. */
  playerDown() {
    if (this.dogMode === 'loose') this.dogMode = 'returning';
    this.say(this.canCuff ? 'cuff' : 'beaten');
    if (this.canCuff) { this.setState('giveup'); return; }
    this.say('beaten');
    this.setState('giveup');
  }

  /** Throw a sausage at a point on the ground to pull the dog off your scent. */
  throwSausage(point) {
    this.sausage = point.clone();
    this.dogMode = 'distracted';
    this.dogTimer = 0;
  }

  // --- the second crew -------------------------------------------------------

  /** The blank goes off. Every guard in the depot (this one too) turns on you and stops taking money. */
  fireAlarm(player) {
    this.fireCd = DUO.young.fireCooldown;
    this.flashT = DUO.alarm.flashFor;
    this.say('alarm');
    this.onNoise(DUO.alarm.noise);
    for (const q of this.crew ?? [this]) q.raiseAlarm(player.position, this);
  }

  raiseAlarm(where, shooter) {
    this.alarmed = true;
    if (this === shooter) return;
    if (this.rest) {
      this.rest = null;
      setSeated(this.guard, null);
      if (this.dogMode === 'resting') this.dogMode = 'returning';
    }
    this.lastKnown.copy(where);
    this.overdue = true;
    this.pursuit = 0;
    this.summonLeft = null;
    if (this.hasDog && this.dogMode !== 'distracted') {
      this.dogMode = 'loose'; this.dogTimer = 0; this.biteCooldown = 0.3; this.leash.visible = false;
    }
    if (!['chase', 'beat', 'release'].includes(this.state)) {
      this.say(this.role === 'old' ? 'alarmHear' : 'chase');
      this.setState('chase');
    }
  }

  /** How long he keeps running after you: longer once the alarm is up. */
  chaseLimit() {
    return this.t.chaseMaxTime * (this.alarmed ? DUO.alarm.chaseMult : 1);
  }

  /** The old one, who heard something but is not sure: he sends the young one. Returns true if he handled it. */
  delegate(player) {
    const y = this.follow;
    if (!y || this.awareness >= 0.5 || !['patrol', 'smoke', 'investigate', 'giveup'].includes(y.state)) return false;
    if (this.delegateCd <= 0) {
      this.delegateCd = DUO.old.delegateCooldown;
      this.say('send');
      y.sendCheck(player.position);
      if (this.state === 'patrol') this.setState('smoke');   // he stops to rest while the young one goes
    }
    return true;
  }

  /** The young one is sent to look at a spot. */
  sendCheck(point) {
    if (!['patrol', 'smoke', 'investigate', 'giveup'].includes(this.state)) return;
    this.lastKnown.copy(point);
    if (this.state !== 'investigate') { this.say('suspicious'); this.setState('investigate'); } else this.timer = 0;
  }

  // --- the office alarm's cordon ----------------------------------------------

  /** The office alarm went off: go to `point` (on the ring) and face `face` (a spot on the wall). speak: he shouts the order. */
  startCordon(point, face, speak = false, searchAt = null) {
    this.cordon = { point: point.clone(), face: face.clone() };
    if (this.rest) {            // the alarm wakes the hut
      this.rest = null;
      setSeated(this.guard, null);
      if (this.dogMode === 'resting') this.dogMode = 'returning';
    }
    // Busy with you (suspicious, chasing...): he finishes that first and joins the ring when he is back on his rounds (update()).
    if (['patrol', 'smoke', 'drink', 'giveup', 'bribed', 'asleep', 'vodka'].includes(this.state)) {
      if (speak) this.say('cordon');
      this.setState('cordon');
      // One guard (the one nearest the door) goes in and searches the rooms; the rest keep the ring. Seeing you is the chase as ever (stepSearch).
      if (searchAt) { this.lastKnown.copy(searchAt); this.cordonSearch = true; enterSearch(this); }
    }
  }

  /** The alarm is over: back to the rounds. */
  endCordon() {
    this.cordon = null;
    if (this.state === 'cordon' || (this.state === 'search' && this.cordonSearch)) this.setState('patrol');   // (the alarm's search ends with the alarm)
  }

  // --- senses -------------------------------------------------------------

  // The numbers his eyes work with (detection.js): how far he sees, how wide his good view is, how you move.
  sightOpts(player = {}) {
    const T = this.t;
    return {
      viewDistance: T.viewDistance * (this.state === 'smoke' ? T.smokeSight : 1),   // with a cigarette in his face he sees less far
      eyeScale: T.coneAngle / EYE.refCone,
      moveLevel: moveLevelOf(player.moving, player.running),
    };
  }

  // Degrees between where he is looking (his body + the swaying beam) and a direction to you.
  gazeOffset(toPlayer, swayDeg) {
    _w.set(0, 0, 1).applyQuaternion(this.guard.quaternion);        // the model faces +z
    const fwd = Math.atan2(_w.x, _w.z);
    const diff = THREE.MathUtils.radToDeg(Math.atan2(toPlayer.x, toPlayer.z) - fwd) - swayDeg;
    return (((diff + 180) % 360) + 360) % 360 - 180;
  }

  // He sees you when your visibility beats what his eye needs at that distance and angle (detection.js sightMargin):
  // sharp in the middle of his view, fading to the edge, nothing behind; and nothing may be in the way.
  // (aiLevels.js wraps sees / hears / dogSmells: a guard far from you looks and listens less often, or not at all beyond every sense range.)
  sees(dist, toPlayer, swayDeg, player = {}) {
    this.seeMargin = 0;
    if (this.state === 'drink') return false;
    const opts = this.sightOpts(player);
    if (dist > opts.viewDistance) return false;
    const off = this.gazeOffset(toPlayer, swayDeg);
    if (eyeSensitivity(off, opts.eyeScale, opts.moveLevel) <= 0) return false;
    // Which parts of you can he see? Head, chest, knees: behind a crate maybe only your head sticks out.
    const points = player.points ?? [player.position ?? _w.copy(this.guard.position).addScaledVector(toPlayer, dist)];
    const hits = points.map((pt) => this.clearLine(pt));
    const clear = hits.filter(Boolean).length;
    this.seenShare = clear / points.length;
    if (clear === 0) { this.cover = 1; return false; }
    this.cover = coverOfHits(hits);   // a head alone is a small target (data/stealth.js FIGURE)
    this.seeMargin = sightMargin((player.vis ?? 1) * 100, dist, off, opts, this.cover, player.hidden ?? 0);
    return this.seeMargin >= 1;
  }

  // His ears (detection.js): your noise level fades with distance and walls muffle it. Freeze and he hears nothing.
  hears(dist, player) {
    const level = 100 * (player.noise ?? (!player.moving ? 0 : player.running ? 1 : 0.5));
    if (level <= 0) return false;
    const thr = hearThreshold(this.t.hearRunning);
    if (hearingMargin(level, dist, thr) < 1) return false;   // too quiet even in the open: skip the wall checks
    return hearingMargin(level, dist, thr, this.muffleTo(player.position)) >= 1;
  }

  // How much the things between him and a point dull a sound (1 = nothing in the way).
  muffleTo(p) {
    let m = 1;
    if (this.wallBetween(p)) m *= HEARING.wall;
    // Inside the office: a partition, the stairs or a shut room door between you dulls you like any wall (an open door doesn't).
    if (this.office?.blocked(this.guard.position, p)) m *= HEARING.wall;
    if (this.sightBoxes) {
      const k = sightKind(this.guard.position, p, this.sightBoxes);
      m *= k === SIGHT.wall ? HEARING.building : k === SIGHT.big ? HEARING.bigThing : k === SIGHT.glass ? GLASS.sound : 1;   // a sealed building's wall is a wall; a window pane only dulls
    }
    return m;
  }

  // For the HUD bars (stealthBars.js): where he is, where he looks and how well he sees and hears.
  watcher() {
    const T = this.t;
    _w.set(0, 0, 1).applyQuaternion(this.guard.quaternion);
    const o = this.sightOpts();
    return {
      x: this.guard.position.x, z: this.guard.position.z,
      gazeDeg: THREE.MathUtils.radToDeg(Math.atan2(_w.x, _w.z)) + this.swayDeg,
      hearThreshold: hearThreshold(T.hearRunning), viewDistance: o.viewDistance, eyeScale: o.eyeScale,
      muffle: (x, z) => this.muffleTo(_eye.set(x, 1.5, z)),
      cover: this.cover ?? 1,
    };
  }

  // Is there open air between his eyes and you? Crates block it, and so do the brick
  // walls of the hut and the shed (from inside he only sees inside; the doorway counts
  // as both), the train and the depot's other big things (sightBoxes).
  clearLine(target) {
    if (!target) return true;
    // (You upstairs in the office with him inside it is not "up on a roof": he takes the stairs.)
    if (target.y - this.guard.position.y > this.t.reachUp && !this.office?.shares(this.guard.position, target)) {
      // Up on a roof or a wagon: outdoors, over the walls and the buildings' outlines, so he sees you
      // from the yard (and shoots), but not from inside the shed, where the roof is above his head.
      if (this.allRooms().some((rm) => rm.inside(this.guard.position, 0.3))) return false;
      // Upstairs inside a sealed building (the office): the walls still hide you; only the roof is open to the yard.
      if (this.sightBoxes && sealedFrom(this.guard.position, target, this.sightBoxes)) return false;
    } else {
      if (this.wallBetween(target)) return false;
      if (this.sightBoxes && blocksSight(this.guard.position, target, this.sightBoxes)) return false;
    }
    if (this.office?.blocked(this.guard.position, target)) return false;   // a partition or a shut door inside the office
    if (this.blockers.length === 0) return true;
    _eye.copy(this.guard.position).setY(1.6);
    _hitP.copy(target).sub(_eye);
    const dist = _hitP.length();
    _ray.set(_eye, _hitP.normalize());
    for (const box of this.blockerGrid ? this.blockerGrid.query(_eye, target) : this.blockers) {
      if (box.containsPoint(_eye)) continue;
      if (_ray.intersectBox(box, _hitP) && _hitP.distanceTo(_eye) < dist - 0.3) return false;
    }
    return true;
  }

  // Seeing you fills his awareness, faster the further your visibility is above his threshold; losing you drains it.
  watch(seen, player, dt, faster = 1) {
    if (seen) this.awareness = Math.min(1, this.awareness + dt * SPOT.rate * faster * fillFactor(this.seeMargin ?? 1));
    else this.awareness = Math.max(0, this.awareness - dt * SPOT.forget);
  }

  dogSmells(player) {
    if (!this.hasDog || this.dogMode === 'distracted') return false;
    return groundDist(this.dog.position, player.position) < D.smellRadius;
  }

  // --- movement -----------------------------------------------------------

  moveToward(target, speed, dt) {
    // Standing at a door he has just opened.
    if (this.gateWait > 0) { this.gateWait -= dt; return Infinity; }
    const real = target;
    target = this.unstick(target, speed, dt);
    const goal = this.via(this.guard.position, target);
    // A shut door on the next stretch of the way (the office's front door or a room's): open it, wait a moment, walk on.
    const gate = this.office && this.openDoor ? this.office.gateAhead(this.guard.position, goal) : null;
    if (gate) {
      this.openDoor(gate, this.guard.position);
      this.gateWait = GUARD_TUNING.doorWait;
      this.faceDirection(_v.set(gate.c.x - this.guard.position.x, 0, gate.c.z - this.guard.position.z).normalize(), dt);
      return Infinity;
    }
    _v.subVectors(goal, this.guard.position);
    _v.y = 0;
    const d = _v.length();
    // A stand-in just outside the box the target is in (navObstacles.js) counts as the target.
    const final = goal === target || goal.standIn;
    if (final && d < 0.4 && this.stuckCheck) Object.assign(this.stuckCheck, { t: 0, x: this.guard.position.x, z: this.guard.position.z });   // standing where he was sent isn't "stuck"
    if (!final && d < 0.05) return Infinity;
    if (d < 0.05) return target === real ? 0 : Infinity;
    _v.normalize();
    speed *= this.roughness(this.guard.position, _v);
    this.guard.position.addScaledVector(_v, Math.min(speed * dt, d));
    this.faceDirection(_v, dt);
    return final && target === real ? d : Infinity;   // a detour through the door (or a step out of a jam) is not "arrived"
  }

  /**
   * Stuck detector (movement only): if he has been told to walk for 1.5 s and has got less
   * than a fifth of the way he should have, he steps to a free spot nearby first (1.5 s),
   * then carries on. Catches being wedged in a gap or dithering between two corners.
   */
  unstick(target, speed, dt) {
    const p = this.guard.position;
    const st = this.stuckCheck ?? (this.stuckCheck = { t: 0, x: p.x, z: p.z, spot: null, until: 0, last: this.age });
    // Only a run of walking counts: after any pause (smoking, standing) start the window afresh.
    if (this.age - st.last > 0.3) { st.t = 0; st.x = p.x; st.z = p.z; st.spot = null; }
    st.last = this.age;
    if (st.spot) {
      st.until -= dt;
      if (st.until > 0 && groundDist(p, st.spot) > 0.3) return st.spot;
      st.spot = null; st.t = 0; st.x = p.x; st.z = p.z;
    }
    // A goal that keeps changing (he sees you, loses you...) is not a jam: start the window again.
    if (st.tx === undefined || Math.hypot(target.x - st.tx, target.z - st.tz) > 1) { st.t = 0; st.x = p.x; st.z = p.z; st.tx = target.x; st.tz = target.z; }
    st.t += dt;
    if (st.t >= 1.5) {
      const moved = Math.hypot(p.x - st.x, p.z - st.z);
      st.t = 0; st.x = p.x; st.z = p.z;
      if (moved < speed * 1.5 * 0.2 && groundDist(p, target) > 1.2 && this.nav) {
        const spot = freeSpotNear(p, this.nav);
        if (spot) { st.spot = spot; st.until = 1.5; return spot; }
      }
    }
    return target;
  }

  // y: the walker's own height, for the office (the ground and the upper floor lie over each other there).
  heightAt(x, z, y) {
    let h = -Infinity;
    for (const f of this.heightSources) { const v = f(x, z, y); if (v != null && v > h) h = v; }   // null = "nothing of mine here"
    return h === -Infinity ? 0 : h;
  }

  /** 1 on flat ground, down to GUARD_TUNING.roughSlow where the ground rises or falls steeply ahead (steps, the ditch). */
  roughness(from, dir) {
    const ahead = 0.5;
    const slope = Math.abs(this.heightAt(from.x + dir.x * ahead, from.z + dir.z * ahead, from.y) - this.heightAt(from.x, from.z, from.y)) / ahead;
    let rough = Math.min(1, slope / GUARD_TUNING.roughSlope);
    for (const f of this.roughSources) rough = Math.max(rough, f(from.x, from.z));
    return 1 - (1 - GUARD_TUNING.roughSlow) * rough;
  }

  /** Stand on the ground: ease the guard's and the dog's height towards what is under them (no popping). */
  settleHeight(dt) {
    if (this.rest) return;
    const k = 1 - Math.exp(-14 * dt);
    for (const o of [this.guard, this.dog]) {
      const want = this.heightAt(o.position.x, o.position.z, o.position.y);
      o.position.y = Math.abs(want - o.position.y) > 0.8 ? want : o.position.y + (want - o.position.y) * k;
    }
  }

  faceDirection(dir, dt) {
    const want = Math.atan2(dir.x, dir.z);            // the model faces +z
    let diff = want - this.guard.rotation.y;
    diff = (((diff + Math.PI) % (Math.PI * 2)) + Math.PI * 2) % (Math.PI * 2) - Math.PI;
    const turn = this.t.turnSpeed * dt;
    this.guard.rotation.y += THREE.MathUtils.clamp(diff, -turn, turn);
  }

  // --- the baton ------------------------------------------------------------

  /**
   * One blow at a time, telegraphed on purpose: the baton goes up slowly, comes down fast,
   * and only at the bottom of the swing does distance matter. Step back while it is raised
   * and he hits air. Returns true while a swing is in progress.
   */
  updateSwing(dt, dist) {
    const T = this.t;
    if (!this.swing) {
      if (dist > T.hitReach || this.unreachable) return false;
      this.swing = { phase: 'windup', t: 0, k: 0 };
      if (this.sayTimer > 1.6) { this.say('beat'); this.sayTimer = 0; }
    }
    const s = this.swing;
    s.t += dt;
    if (s.phase === 'windup') {
      s.k = Math.min(1, s.t / T.windup);
      if (s.t >= T.windup) { s.phase = 'strike'; s.t = 0; s.k = 0; }
    } else if (s.phase === 'strike') {
      s.k = Math.min(1, s.t / T.swingTime);
      if (s.t >= T.swingTime) {
        if (dist <= T.hitReach + 0.25 && !this.unreachable) this.onHit(T.hitDamage, this.guard.position, 'baton', this);
        s.phase = 'recover';
        s.t = 0;
        s.k = 0;
      }
    } else {
      s.k = Math.min(1, s.t / T.recoverTime);
      if (s.t >= T.recoverTime) { this.swing = null; setStrikePose(this.guard, null); return true; }
    }
    setStrikePose(this.guard, s.phase, s.k);
    return true;
  }

  // --- the loop -----------------------------------------------------------

  update(dt, player) {
    const T = this.t;
    this.timer += dt;
    this.sayTimer += dt;
    this.swayT += dt;
    this.callCd -= dt;
    this.lastPlayer = player;
    this.lastDt = dt;
    this.noCloseT -= dt;
    // No breaks while it is going on, nor for a while after: the clocks run only in calm states.
    if (this.isHostile() || this.state === 'assist' || this.state === 'search' || this.state === 'doorwatch') this.noBreakT = CALL.calmAfterChase;
    else this.noBreakT = Math.max(0, this.noBreakT - dt);
    if (['patrol', 'smoke', 'drink'].includes(this.state)) { this.sinceDrink += dt; this.sinceSmoke += dt; }
    this.age += dt;
    this.fireCd -= dt;
    this.delegateCd -= dt;
    if (this.flashT > 0) { this.flashT -= dt; setMuzzleFlash(this.guard, this.flashT > 0); }
    if (this.cordon && this.state === 'patrol') this.setState('cordon');   // done with you: back to the ring

    _v.subVectors(player.position, this.guard.position);
    _v.y = 0;
    const dist = _v.length();
    const toPlayer = _v.clone().normalize();
    // In the office the two storeys lie over each other: out of reach when your feet are on another floor than his (either way).
    this.unreachable = this.office?.shares(this.guard.position, player.position)
      ? Math.abs(this.office.levelGap(this.guard.position, player.position)) > T.reachUp - 1.6
      : player.position.y - this.guard.position.y > T.reachUp;

    // The old one lets the young one go first, but he comes too (slower), once it is not just a noise any more.
    if (this.role === 'old' && this.follow && !this.alarmed) {
      const busy = ['investigate', 'approach', 'aim', 'search', 'doorwatch'].includes(this.follow.state);
      this.youngBusyT = busy ? this.youngBusyT + dt : 0;
      if (busy && this.youngBusyT > DUO.old.joinAfter && ['patrol', 'smoke'].includes(this.state)) {
        this.say('join');
        this.setState('join');
      }
    }

    // You climbed out of his reach in the middle of a talk or a beating: he stands underneath and chases.
    if (this.unreachable && ['shakedown', 'beat'].includes(this.state)) this.setState('chase');

    const swayDeg = Math.sin((this.swayT / T.coneSwayPeriod) * Math.PI * 2) * T.coneSway;
    this.swayDeg = swayDeg;
    this.targetId = player.id ?? null;
    this.tickShield(dt, player, dist);
    if (HOSTILE_STATES.includes(this.state)) this.awareness = 1;
    else if (['drink', 'bribed', 'giveup'].includes(this.state)) this.awareness = Math.max(0, this.awareness - dt * SPOT.forget);
    aimBeam(this.guard, this.rest ? 0 : swayDeg, beamDrop(this.state));
    if (this.beamBlockers) { this.guard.updateMatrixWorld(true); clipBeam(this.guard, this.beamBlockers); }

    let moving = false;
    let pace = T.walkSpeed;

    switch (this.state) {
      case 'patrol': {
        if (this.follow) {
          // The old one is lazy: he trails the young one at a distance and stops when he catches up.
          const gap = groundDist(this.guard.position, this.follow.guard.position);
          if (gap > DUO.old.followGap + DUO.old.followSlack || (this.trailing && gap > DUO.old.followGap)) {
            this.moveToward(this.follow.guard.position, T.walkSpeed, dt);
            this.trailing = moving = true;
          } else this.trailing = false;
        } else {
          const wp = this.waypoints[this.wpIndex];
          // The young one never leaves the old one far behind: he walks at his pace, and waits if he is too far ahead.
          const ahead = this.buddy ? groundDist(this.guard.position, this.buddy.guard.position) : 0;
          if (!this.buddy || ahead < DUO.young.leadMax) {
            pace = this.buddy ? Math.min(T.walkSpeed, this.buddy.t.walkSpeed * 1.25) : T.walkSpeed;
            const left = this.moveToward(wp, pace, dt);
            moving = true;
            if (left < 0.3) this.wpIndex = (this.wpIndex + 1) % this.waypoints.length;
          }
        }
        if (this.sayTimer > 12) { this.say('patrol'); this.sayTimer = 0; }

        // No break while a mate within earshot is after you (or running to a shout), after the cap gun, or soon after a pursuit.
        const breaksOk = !this.alarmed && this.noBreakT <= 0 && !this.mateBusy();
        if (breaksOk && this.sinceDrink > this.nextDrink) {
          this.say('drink');
          this.setState('drink');
          break;
        }
        if (breaksOk && this.sinceSmoke > this.nextSmoke) {
          this.say('smoke');
          this.setState('smoke');
          break;
        }
        // Nobody notices you in the first seconds: you arrive unseen and have time to listen.
        // Seeing takes a moment (awareness fills up); hearing you or the dog's nose is instant suspicion.
        const grace = this.age <= T.arrivalGrace;
        this.watch(!grace && this.sees(dist, toPlayer, swayDeg, player), player, dt);
        const alert = !grace && (this.awareness >= 0.5 || this.hears(dist, player) || this.dogSmells(player));
        if (alert && !this.holdOff(player.id)) {
          this.lastKnown.copy(player.position);
          if (this.role === 'old' && this.delegate(player)) break;      // "Капишон, проверь!"
          this.say('suspicious');
          this.setState(this.role === 'young' ? 'investigate' : 'suspicious');
        }
        break;
      }

      case 'cordon': {
        const c = this.cordon;
        if (!c) { this.setState('patrol'); break; }
        const onRing = groundDist(this.guard.position, c.point) <= OFFICE_ALARM.ring.arrive;
        if (!onRing) {
          pace = T.chaseSpeed * OFFICE_ALARM.ring.pace;
          this.moveToward(c.point, pace, dt);
          moving = true;
        } else {
          this.faceDirection(_w.subVectors(c.face, this.guard.position).setY(0).normalize(), dt);   // torch on the wall
        }
        // He watches and listens as on patrol (no arrival grace: he has been here a while).
        this.watch(this.sees(dist, toPlayer, swayDeg, player), player, dt);
        // Seeing has priority: a real sighting is the chase at once (no shout, no talk, no bribe).
        if (this.awareness >= 1) {
          this.lastKnown.copy(player.position);
          this.overdue = true;
          this.say('chase');
          this.setState('chase');
          break;
        }
        // (The dog smells you through the office walls from 22 m away: that must not keep a dog guard standing short of his place on the ring.)
        if (this.awareness >= 0.5 || this.hears(dist, player) || (onRing && this.dogSmells(player))) {
          this.lastKnown.copy(player.position);
          if (this.role === 'old' && this.delegate(player)) break;
          this.say('suspicious');
          this.setState(this.role === 'young' ? 'investigate' : 'suspicious');
        }
        break;
      }

      case 'join': {
        // Following the young one to where he is checking: slower, and he stops a few metres short to look.
        // Once the young one is on your case, he comes at you (from the other side) and stops only at cuffing range.
        const y = this.follow;
        const hot = YOUNG_HOT.includes(y.state);
        const alert = this.sees(dist, toPlayer, swayDeg, player);
        this.watch(alert, player, dt, 1.5);
        if (!hot && (this.awareness >= 0.5 || this.hears(dist, player))) {
          this.lastKnown.copy(player.position);
          this.say('suspicious');
          this.setState('suspicious');
          break;
        }
        const goal = y.lastKnown;   // where the young one last saw you, not your live position
        if (groundDist(this.guard.position, goal) > (hot ? DUO.old.cuffRange : DUO.old.joinStop)) {
          pace = hot ? T.chaseSpeed * DUO.old.joinPursuit : T.walkSpeed * DUO.old.joinSpeed;
          this.moveToward(hot ? this.flankGoal(goal) : goal, pace, dt);
          moving = true;
        } else {
          this.faceDirection(_w.subVectors(goal, this.guard.position).setY(0).normalize(), dt);
        }
        const youngDone = !['investigate', 'approach', 'aim', 'chase', 'search', 'doorwatch'].includes(y.state);
        if ((youngDone && this.timer > 3) || this.timer > DUO.old.joinMax) { this.sinceSmoke = 0; this.setState('patrol'); }
        break;
      }

      case 'assist': {
        // A mate shouted: run to where he is looking (he keeps telling us while he is after you), eyes sharp.
        const c = this.caller;
        if (c?.lastPlayer && c.isHostile()) this.lastKnown.copy(c.lastKnown);   // where he last saw you, not your live position
        this.watch(this.sees(dist, toPlayer, swayDeg, player), player, dt, CALL.assistWatch);
        if (this.awareness >= 1) { this.sawPlayer(player); break; }
        if (groundDist(this.guard.position, this.lastKnown) > CALL.assistArrive && this.timer < CALL.assistMax) {
          pace = T.chaseSpeed * CALL.assistSpeed;
          this.moveToward(this.flankGoal(this.lastKnown), pace, dt);
          moving = true;
          this.arrivedT = 0;
        } else {
          // At the spot (or out of time): stand and look about, then back to the rounds.
          this.arrivedT += dt;
          if (this.arrivedT > CALL.lookFor || this.timer > CALL.assistMax + CALL.lookFor) { this.arrivedT = 0; this.setState('patrol'); }
        }
        break;
      }

      case 'smoke': {
        // A smoke break: he stops, switches the torch off and lights up. Without the beam
        // he only sees what's close; his ears and his dog's nose work as always.
        const alert = (this.sees(dist, toPlayer, 0, player) || this.hears(dist, player) || this.dogSmells(player)) && !this.holdOff(player.id);
        if (alert && !(this.role === 'old' && this.delegate(player))) {
          this.lastKnown.copy(player.position);
          this.say('suspicious');
          this.setState('suspicious');
        } else if (alert) {
          this.lastKnown.copy(player.position);
        } else if (this.timer > T.smokeFor) {
          this.sinceSmoke = 0;
          this.nextSmoke = between(T.smokeEvery);
          this.setState('patrol');
        }
        break;
      }

      case 'drink': {
        // Beam on the ground, eyes on the bottle. This is the player's free window.
        if (this.timer > T.drinkFor) {
          this.sinceDrink = 0;
          this.nextDrink = THREE.MathUtils.randFloat(T.drinkEvery[0], T.drinkEvery[1]);
          this.setState('patrol');
        }
        break;
      }

      case 'asleep': {
        // Snoring on the sofa (guardSounds.js plays it). Mumbles now and then. Only you
        // coming right up to him, running nearby, or his dog waking up gets him on his feet.
        if (this.sayTimer > this.nextLine) { this.say('asleep'); this.sayTimer = 0; this.nextLine = between(H.sleepTalkEvery); }
        const dogD = this.hasDog ? groundDist(this.dog.position, player.position) : Infinity;
        if ((player.moving && dist < H.wakeWalking) || (player.running && dist < H.wakeRunning) || dogD < H.dogWakes) {
          this.wakeUp(player.position);
        }
        break;
      }

      case 'vodka': {
        // At the table: a glass up to the mouth every few seconds, toasts and arguments.
        // The radio and the talk cover your steps, but walk in through the door and they see you.
        const u = this.guard.userData;
        this.sipT += dt;
        if (this.sipT > this.sipIn) {
          const k = (this.sipT - this.sipIn) / 1.6;
          u.sip = Math.sin(Math.min(1, k) * Math.PI);
          if (k >= 1) { this.sipT = 0; this.sipIn = between(H.sipEvery); u.sip = 0; }
        }
        if (this.sayTimer > this.nextLine) { this.say('vodka'); this.sayTimer = 0; this.nextLine = between(H.toastEvery); }
        const dogD = this.hasDog ? groundDist(this.dog.position, player.position) : Infinity;
        const walkedIn = this.hut?.inside(player.position, 0.3);
        if (walkedIn || (player.moving && dist < H.vodkaHearWalking) || (player.running && dist < H.vodkaHearRunning) || dogD < H.vodkaDogSmell) {
          this.wakeUp(player.position);
        }
        break;
      }

      case 'suspicious': {
        if (this.wallBetween(this.lastKnown)) {
          // In the hut and the noise was outside (or the other way round): go and look.
          this.moveToward(this.lastKnown, T.walkSpeed, dt);
          moving = true;
        } else {
          this.faceDirection(_w.subVectors(this.lastKnown, this.guard.position).setY(0).normalize(), dt);
        }
        if (this.sayTimer > 2.2) { this.say('suspicious'); this.sayTimer = 0; }
        // He needs a real sighting to commit — hearing alone only makes him shout.
        this.watch(this.sees(dist, toPlayer, swayDeg, player), player, dt, 1.5);
        // After the cap gun, or while the office alarm rings (he came off the ring): no talk, straight after you.
        if (this.awareness >= 1 && this.timer > T.reactionDelay && (this.alarmed || this.cordon)) {
          this.overdue = true;
          this.say('chase');
          this.setState('chase');
        } else if (this.awareness >= 1 && this.timer > T.reactionDelay) {
          this.say('summonStart');
          this.onNoise(T.noiseOnShout);
          this.setState('close');
        } else if (this.timer > T.suspiciousFor) {
          this.setState('patrol');
        }
        break;
      }

      case 'close': {
        // One shout, then he WALKS up to baton reach (alone: straight at you; with mates: a circle first, guardSurround.js).
        const noticed = this.sees(dist, toPlayer, swayDeg, player) || this.hears(dist, player);
        if (noticed) { this.lostT = 0; this.lastKnown.copy(player.position); } else this.lostT += dt;
        const tracking = this.lostT < ST.trackFor;
        if (!tracking && groundDist(this.guard.position, this.lastKnown) < ST.arrive && dist > T.hitReach) {
          this.say('search');
          enterSearchOrWatch(this);
          break;
        }
        // You bolted (sprinting, or far away): too late to talk. The dog comes off at once.
        // Walking away counts from the nearest he has got to you: he may well have seen you from 20 m off.
        this.closeMin = Math.min(this.closeMin ?? Infinity, dist);
        if ((player.running && dist > T.hitReach + 1) || dist > this.closeMin + SU.walkOffGap) { this.flee(); break; }
        if (dist <= T.hitReach && !this.unreachable) {
          if (this.overdue || this.alarmed) { this.say('beat'); this.setState('beat'); }
          else { this.say('shakedown'); this.setState('shakedown'); }
          break;
        }
        if (tracking) {
          const { goal } = surroundGoal(this, player.position);
          if (groundDist(this.guard.position, goal) > 0.3) {
            this.moveToward(goal, T.chaseSpeed * SU.closeSpeed, dt);
            moving = true;
          } else this.faceDirection(toPlayer, dt);
        } else {
          this.moveToward(this.lastKnown, T.chaseSpeed * SU.closeSpeed, dt);
          moving = true;
        }
        if (this.price() > 0) {
          this.closePrompt = true;
          this.onPrompt(`${CONTROLS.use.label} — zapłać ${this.price()}`);
        } else if (this.closePrompt) { this.closePrompt = false; this.onPrompt(null); }
        if (this.sayTimer > 3) { this.say('close'); this.sayTimer = 0; }
        break;
      }

      case 'shakedown': {
        // He blocks your way and names his price. He would much rather be paid than
        // fill in a form, and he says so.
        this.faceDirection(toPlayer, dt);
        // The pay-now clock only runs while the circle is shut: not while a mate is still walking in.
        const circleOpen = encirclers(this, player.position).some((q) => q !== this && q.state === 'close' && groundDist(q.guard.position, player.position) > 2.5);
        if (!circleOpen) this.bribeT += dt;
        const left = Math.max(0, Math.ceil(SU.bribeWindow - this.bribeT));
        this.onPrompt(`${CONTROLS.use.label} — zapłać ${this.price()}   ·   ${left} s`);
        if (dist > T.hitReach + 0.5 && dist <= T.escapeRange) {   // you drifted: he steps after you, back to his slot
          this.moveToward(surroundGoal(this, player.position).goal, T.chaseSpeed * SU.closeSpeed, dt);
          moving = true;
        }
        if (this.sayTimer > 2.6) { this.say('shakedown'); this.sayTimer = 0; }

        if (dist > T.escapeRange) {
          this.flee();                                  // you walked off in the middle of the talk
        } else if (this.bribeT > SU.bribeWindow) {
          // You stood in front of him and didn't pay. Now the baton.
          this.say('beat');
          this.onNoise(T.noiseOnShout);
          this.setState('beat');
        }
        break;
      }

      case 'beat': {
        this.pursuit += dt;
        if (this.overdue) this.showLate();
        else this.onPrompt(`${CONTROLS.use.label} — zapłać ${T.beatPrice}, żeby przestał`);
        if (this.updateSwing(dt, dist)) {
          this.faceDirection(toPlayer, dt);           // he tracks you through the windup
        } else if (dist > T.hitReach) {
          pace = T.chaseSpeed * 0.9;
          this.moveToward(player.position, pace, dt);
          moving = true;
        }
        if (!this.swing && dist > T.escapeRange * 0.6) {
          // You got clear without paying. The clock carries on — unless it already ran out.
          if (this.overdue || this.dogMode === 'loose') {
            if (this.pursuit > this.chaseLimit()) { this.say('giveup'); this.setState('giveup'); }
            else this.setState('chase');
          } else {
            this.setState('close');
          }
        }
        break;
      }

      case 'release': {
        this.showLate();
        // «Шарик! Взять!» — the lead comes off.
        if (this.hasDog && this.dogMode === 'leashed') {
          this.dogMode = 'loose';
          this.dogTimer = 0;
          this.biteCooldown = 0.3;
          this.leash.visible = false;
        }
        if (this.timer > 0.6) this.setState('chase');
        break;
      }

      case 'chase': {
        this.pursuit += dt;
        if (this.overdue) this.showLate();
        pace = T.chaseSpeed;
        // He follows what he sees and hears; when you break the line he runs to where he last saw you (guardSearch.js).
        const noticed = this.sees(dist, toPlayer, swayDeg, player) || this.hears(dist, player);
        if (noticed) this.lostT = 0; else this.lostT += dt;
        const tracking = this.lostT < ST.trackFor;     // he still saw which way you ran
        if (tracking) this.lastKnown.copy(player.position);
        this.moveToward(this.flankGoal(this.lastKnown), pace, dt);
        moving = true;
        if (!tracking && groundDist(this.guard.position, this.lastKnown) < ST.arrive && dist >= T.shakedownRange) {
          this.say('search');
          enterSearchOrWatch(this);
          break;
        }
        if (this.sayTimer > 2.4) { this.say('chase'); this.sayTimer = 0; }
        if (!this.unreachable && this.noCloseT <= 0 && !player.running && dist < SU.closeFrom && dist > T.hitReach && this.sees(dist, toPlayer, swayDeg, player)
            && !(this.role === 'old' && this.carrying())) {
          this.setState('close');                         // near and you are not sprinting: walk up, surround, no more running
        } else if (dist < T.shakedownRange && this.overdue && !this.unreachable) {
          // He caught up after the deadline: no more talking, straight to the baton.
          this.say('beat');
          this.setState('beat');
        } else if (dist < T.shakedownRange && !this.unreachable) {
          // He caught up (you lost him mid-shakedown): money first, pay now and it all stops.
          this.say('shakedown');
          this.setState('shakedown');
        } else if (this.pursuit > this.chaseLimit()) {       // his knee and his lungs give out
          this.say('giveup');
          this.setState('giveup');
        }
        break;
      }

      case 'investigate': {
        // The young one walks to where something was heard, looks round, and goes back to the rounds.
        this.watch(this.sees(dist, toPlayer, swayDeg, player), player, dt, 2);
        if (this.awareness >= 1 && this.timer > T.reactionDelay * 0.5) {
          this.overdue = true;
          this.lostT = 0;
          this.say('spot');
          this.setState('approach');
          break;
        }
        const left = groundDist(this.guard.position, this.lastKnown);
        if (left > 1.5 && this.timer < DUO.young.investigateFor) {
          pace = T.walkSpeed * DUO.young.investigateSpeed;
          this.moveToward(this.lastKnown, pace, dt);
          moving = true;
          this.arrivedT = 0;
        } else {
          // At the spot (or out of patience): stand and look about.
          this.arrivedT = (this.arrivedT ?? 0) + dt;
          if (this.arrivedT > DUO.young.lookFor) { this.arrivedT = 0; this.setState('patrol'); }
        }
        if (this.sayTimer > 5) { this.say('suspicious'); this.sayTimer = 0; }
        break;
      }

      case 'approach': {
        // He has seen you, but he is by the book: he closes in until it is certain, no false alarms.
        this.pursuit += dt;
        this.overdue = true;
        const seen = this.sees(dist, toPlayer, swayDeg, player);
        if (seen) { this.lostT = 0; this.lastKnown.copy(player.position); } else this.lostT += dt;
        if (seen && dist <= DUO.young.confirmRange) {
          if (this.fireCd <= 0) { this.say('aim'); this.setState('aim'); }
          else { this.say('chase'); this.setState('chase'); }          // the revolver is empty: baton instead
          break;
        }
        pace = T.chaseSpeed * DUO.young.approachSpeed;
        this.moveToward(seen ? this.flankGoal(player.position) : this.lastKnown, pace, dt);
        moving = true;
        if (this.sayTimer > 3.5) { this.say('spot'); this.sayTimer = 0; }
        if (this.lostT > DUO.young.loseSightFor) { this.say('search'); enterSearchOrWatch(this); }
        else if (this.timer > DUO.young.approachMax) { this.say('giveup'); this.setState('giveup'); }
        break;
      }

      case 'aim': {
        // Revolver up, a warning shout: the cue. Then the bang, and the whole depot is after you.
        this.overdue = true;
        this.faceDirection(toPlayer, dt);
        if (!this.shot) {
          setFiring(this.guard, Math.min(1, this.timer / DUO.young.aimTime));
          if (this.timer >= DUO.young.aimTime) {
            if (this.sees(dist, toPlayer, swayDeg, player) || dist <= DUO.young.confirmRange * 0.6) { this.shot = true; this.fireAlarm(player); }
            else { this.lostT = 0; this.setState('approach'); }     // you slipped out of sight: no shot
          }
        } else if (this.timer > DUO.young.aimTime + DUO.young.shotRecover) {
          this.pursuit = 0;
          this.setState('chase');
        }
        break;
      }

      case 'search': {
        // He lost you: he checks where he last saw you, then a few places round it (guardSearch.js).
        const r = stepSearch(this, dt, player, dist, toPlayer, swayDeg);
        moving = r.moving;
        pace = r.pace;
        break;
      }

      case 'doorwatch': {
        // His mate searches inside; he stands outside the door and waits for you to come out (guardTactics.js).
        const r = stepDoorWatch(this, dt, player, dist, toPlayer, swayDeg);
        moving = r.moving;
        pace = r.pace;
        break;
      }

      case 'giveup': {
        // He stops; the dog carries on until it tires.
        if (this.timer > T.giveUpFor) this.setState('patrol');
        break;
      }

      case 'bribed': {
        // He turns his back on you. As far as he is concerned, nothing happened.
        this.faceDirection(toPlayer.clone().negate(), dt);
        if (this.sayTimer > 3.5) { this.say('bribed'); this.sayTimer = 0; }
        if (this.timer > T.bribedFor) { this.paid = false; this.setState('patrol'); }
        break;
      }
    }

    this.moving = moving;
    this.pace = moving ? pace : 0;
    this.settleHeight(dt);
    // Legs keep time with the actual speed, so the quick one visibly scurries.
    if (this.aiLevel < 2) animateGuard(this.guard, dt, moving, pace / GUARD_TUNING.walkSpeed);   // (nobody sees the swing of a guard past the fog)
    this.updateDog(dt, player);
    this.updateLeash();
  }

  // Heel: behind him and to the side the lead is tied on, so the pair reads as one unit.
  heelPoint() {
    _v.set(-0.5, 0, -D.followDistance).applyQuaternion(this.guard.quaternion);
    return _w.copy(this.guard.position).add(_v);
  }

  updateDog(dt, player) {
    this.dogTimer += dt;
    if (!this.hasDog) {
      // No dog tonight: the (hidden) model just tags along, so nothing ever finds it elsewhere.
      this.dog.position.copy(this.heelPoint());
      this.dogAnim = 'idle';
      return;
    }
    let mode = 'idle';
    let apart = false;

    if (this.dogMode === 'leashed') {
      // On the lead it follows him through doorways too, not through the wall beside them.
      // Round the wagons and crates too (via), or the lead drags it through them.
      const heel = this.heelPoint();
      const d = groundDist(this.dog.position, this.hutVia(this.dog.position, heel));
      if (d > 0.3) {
        _v.subVectors(this.via(this.dog.position, heel), this.dog.position).setY(0).normalize();
        this.dog.position.addScaledVector(_v, Math.min(D.leashedSpeed * dt * 1.4 * this.roughness(this.dog.position, _v), d));
        this.dog.rotation.y = Math.atan2(_v.x, _v.z) + Math.PI;     // the dog model faces -z
        mode = 'walk';
      }
      // He has your scent before the man has anything.
      if (this.dogSmells(player) && this.state !== 'drink') mode = 'sniff';
      // The man went into the office, the dog waits outside: the lead is slack, not dragging him through the wall.
      apart = !!this.office && this.office.room.inside(this.guard.position) && !this.office.room.inside(this.dog.position);
      // Straining at the lead and barking while the man deals with you.
      if (this.state === 'close' || this.state === 'shakedown' || this.state === 'beat') mode = 'bark';
    } else if (this.dogMode === 'loose') {
      // Off the lead he is not a herding dog any more: he goes for you and bites, again
      // and again, until he tires, you pay, or a sausage lands.
      const d = groundDist(this.dog.position, player.position);
      this.biteCooldown -= dt;
      if (d < D.catchRange) {
        mode = 'bark';
        if (this.biteCooldown <= 0 && !this.unreachable) {
          this.biteCooldown = D.biteEvery;
          this.onHit(D.biteDamage, this.dog.position, 'dog');
          this.onNoise(D.barkNoise);
        }
      } else {
        _v.subVectors(this.via(this.dog.position, player.position), this.dog.position).setY(0).normalize();
        this.dog.position.addScaledVector(_v, D.unleashedSpeed * dt * this.roughness(this.dog.position, _v));
        this.dog.rotation.y = Math.atan2(_v.x, _v.z) + Math.PI;
        mode = 'run';
      }
      if (this.dogTimer > D.tireTime) this.dogMode = 'returning';   // he is old
    } else if (this.dogMode === 'distracted') {
      const d = groundDist(this.dog.position, this.sausage);
      if (d > 0.4) {
        _v.subVectors(this.via(this.dog.position, this.sausage), this.dog.position).setY(0).normalize();
        this.dog.position.addScaledVector(_v, D.unleashedSpeed * 0.8 * dt * this.roughness(this.dog.position, _v));
        this.dog.rotation.y = Math.atan2(_v.x, _v.z) + Math.PI;
        mode = 'run';
      } else {
        mode = 'sniff';
      }
      if (this.dogTimer > D.sausageDistract) { this.dogMode = 'returning'; this.sausage = null; }
    } else if (this.dogMode === 'returning') {
      // Back to heel — or, if the man is still sitting in the hut, back to its spot on the floor.
      const target = this.rest ? this.rest.dogSpot.position : this.heelPoint();
      const d = groundDist(this.dog.position, target);
      if (d > 0.4) {
        _v.subVectors(this.via(this.dog.position, target), this.dog.position).setY(0).normalize();
        this.dog.position.addScaledVector(_v, D.unleashedSpeed * 0.6 * dt * this.roughness(this.dog.position, _v));
        this.dog.rotation.y = Math.atan2(_v.x, _v.z) + Math.PI;
        mode = 'run';
      } else if (this.rest) {
        this.dogMode = 'resting';
        this.dog.rotation.y = this.rest.dogSpot.rotationY;
      } else {
        this.dogMode = 'leashed';
        this.leash.visible = true;
      }
    } else if (this.dogMode === 'resting') {
      mode = 'lie';       // asleep on the hut floor; guardAI wakes the man if you get close
    }

    if (this.dogMode === 'leashed') { this.leash.visible = !apart; if (!apart) this.clampLeash(); }
    this.dogAnim = mode;
    if (this.aiLevel < 2) animateDog(this.dog, dt, mode);
  }

  /** The lead is D.leashMax long and no more: if the dog is further off (a door, a turn), pull it in. */
  clampLeash() {
    const anchor = this.guard.userData.parts.leashAnchor, head = this.dog.userData.parts.headPivot;
    this.guard.updateMatrixWorld(true);
    for (let i = 0; i < 3; i++) {
      this.dog.updateMatrixWorld(true);
      anchor.getWorldPosition(_v);
      head.getWorldPosition(_w);
      _w.y -= 0.06;
      const dx = _v.x - _w.x, dz = _v.z - _w.z, dy = _v.y - _w.y;
      if (Math.hypot(dx, dy, dz) <= D.leashMax - 0.01) return;
      const flatLen = Math.hypot(dx, dz) || 1;
      const keep = Math.sqrt(Math.max(0.01, (D.leashMax - 0.02) ** 2 - dy * dy));
      const pull = flatLen - keep;
      this.dog.position.x += (dx / flatLen) * pull;
      this.dog.position.z += (dz / flatLen) * pull;
    }
  }

  updateLeash() {
    if (!this.leash.visible) return;
    this.guard.userData.parts.leashAnchor.getWorldPosition(_v);
    this.dog.userData.parts.headPivot.getWorldPosition(_w);
    _w.y -= 0.06;
    this.leash.geometry.setFromPoints([_v.clone(), _w.clone()]);
  }
}
