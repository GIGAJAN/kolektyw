// The depot office's burglar alarm: just the state, no graphics or sound (those listen to it:
// depotOfficeBeacon.js, depotAlarmSiren.js, the substation, and the guards via depot.js).
//
//   armed    -> someone tries to get in (trigger)          -> ringing
//   ringing  -> the siren times out, or the right wire is cut -> done (the siren stops, the guards stay a few seconds)
//   done     nothing more happens until the next raid (reset)
//
// In multiplayer the host owns it; a friend's copy just follows (net() on the host, applyNet() on the guest).
import { OFFICE_ALARM as A, WIRES, WIRE_TAGS } from '../data/officeAlarm.js';

const CODE = { armed: 0, ringing: 1, done: 2 };
const NAME = ['armed', 'ringing', 'done'];
const shuffled = (list) => list.map((v) => [Math.random(), v]).sort((a, b) => a[0] - b[0]).map((p) => p[1]);

export function createOfficeAlarm() {
  const on = { ring: [], quiet: [], release: [], reroll: [] };
  const emit = (name, ...args) => on[name].forEach((fn) => fn(...args));
  const S = { status: 'armed', t: 0, linger: 0, wire: 0, tags: [0, 1, 2, 3, 4], cut: WIRES.map(() => false) };

  // Which wire is the alarm's and what each one is tagged (index 0 = the alarm tag, 1.. = the other tags).
  function roll() {
    S.wire = Math.floor(Math.random() * WIRES.length);
    const others = shuffled(WIRE_TAGS.others.map((_, i) => i + 1));
    S.tags = WIRES.map((_, i) => (i === S.wire ? 0 : others.pop()));
  }
  roll();

  const api = {
    on: (name, fn) => on[name].push(fn),
    get status() { return S.status; },
    get armed() { return S.status === 'armed'; },
    get ringing() { return S.status === 'ringing'; },
    get cordon() { return S.status === 'ringing' || S.linger > 0; },   // the guards stand at the building
    get wire() { return S.wire; },
    get cut() { return S.cut; },
    tagText: (i) => (S.tags[i] === 0 ? WIRE_TAGS.alarm : WIRE_TAGS.others[S.tags[i] - 1]),

    /** A new raid: armed again, new wire, nothing cut. */
    reset() {
      S.status = 'armed'; S.t = 0; S.linger = 0; S.cut = WIRES.map(() => false);
      roll();
      emit('reroll');
    },
    /** Someone tried to get in (or cut a wrong wire). Returns true if it went off. */
    trigger(who = null) {
      if (S.status !== 'armed') return false;
      S.status = 'ringing'; S.t = 0; S.linger = 0;
      emit('ring', who);
      return true;
    },
    /** The alarm is switched off for the rest of the raid. */
    disarm() {
      if (S.status === 'done') return;
      const was = S.status;
      S.status = 'done';
      if (was === 'ringing') { S.linger = A.cordonLinger; emit('quiet'); }
    },
    /** Cut a wire. Returns 'right', 'wrong' or null (already cut). */
    cutWire(i) {
      if (i < 0 || i >= WIRES.length || S.cut[i]) return null;
      S.cut[i] = true;
      if (i === S.wire) { api.disarm(); return 'right'; }
      api.trigger('wire');
      return 'wrong';
    },
    /** Timers: call every frame while someone is in the depot (host or alone). */
    update(dt) {
      if (S.status === 'ringing') {
        S.t += dt;
        if (S.t >= A.ringSeconds) { S.status = 'done'; S.linger = A.cordonLinger; emit('quiet'); }
      }
      if (S.linger > 0) { S.linger -= dt; if (S.linger <= 0) { S.linger = 0; emit('release'); } }
    },

    // --- multiplayer ---
    net() {
      return { s: CODE[S.status], w: S.wire, t: S.tags, c: S.cut.reduce((m, v, i) => m | (v ? 1 << i : 0), 0) };
    },
    /** A friend's copy follows the host's picture. */
    applyNet(n) {
      if (!n) return;
      const code = NAME[n.s] ? n.s : 0;
      const fresh = n.w !== S.wire || (Array.isArray(n.t) && n.t.join() !== S.tags.join());
      if (fresh) { S.wire = n.w; if (Array.isArray(n.t)) S.tags = n.t.slice(); }
      S.cut = WIRES.map((_, i) => !!((n.c | 0) & (1 << i)));   // the host's picture is the truth
      const was = S.status;
      S.status = NAME[code];
      if (was !== 'ringing' && S.status === 'ringing') { S.t = 0; emit('ring', null); }
      if (was === 'ringing' && S.status !== 'ringing') emit('quiet');
      if (fresh) emit('reroll');
    },
  };
  return api;
}
