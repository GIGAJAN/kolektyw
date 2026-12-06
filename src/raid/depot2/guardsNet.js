// Playing the new depot with friends (#314, 3b): the old depot's pattern, kept as it was: the HOST runs the guards (and the worker, the
// signalman and the yard dog) for everybody; a friend only draws what the host sends ~12 times a second and sends back "I pay",
// "I threw a sausage" and so on. Message names are in data/depot2Guards.js NET_MSG (with a 2 so the old depot's handlers stay).
// NOT TESTED with a real friend (the preview has one browser): this mirrors depot.js lines 873-1030 and was checked only by reading.
import * as THREE from 'three';
import { state } from '../../state.js';
import { NET_MSG as M } from '../../data/depot2Guards.js';
import { myRole, send, sendTo, onMessage } from '../../net/net.js';

const SNAP_EVERY = 1 / 12;

/**
 * posts / worker / signalman / dog: what the host simulates. gp: guardsPlayer.js (health, caught, noise). simulate(dt): one step of
 * everybody (guards.js). sayHere(i, line, to): show a guard's line (bubble, sound, subtitle). here(): am I in this depot.
 */
export function installGuardNet({ posts, worker, signalman, dog, gp, simulate, here, hud, sayHere }) {
  let lastSnapAt = -1e9, snaps = null, promptUntil = 0, snapTimer = 0;
  const mirroring = () => myRole() === 'guest' && performance.now() - lastSnapAt < 2000;   // a friend: draw the host's guards

  // ---- a friend gets: the guards' picture, lines, prompts, hits ----
  onMessage(M.snap, (msg) => {
    if (myRole() !== 'guest' || !Array.isArray(msg.p)) return;
    snaps = msg; lastSnapAt = performance.now();
  });
  onMessage(M.say, (msg) => { if (myRole() === 'guest' && here() && msg.line && posts[msg.i]) sayHere(msg.i, msg.line, msg.to); });
  onMessage(M.prompt, (msg) => { if (myRole() === 'guest') { hud.prompt(msg.text ?? null); promptUntil = performance.now() + 700; } });
  onMessage(M.prot, (msg) => { if (myRole() === 'guest') hud.protect(Number(msg.s) || 0); });
  onMessage(M.caught, () => { if (myRole() === 'guest' && here()) gp.caught(); });
  onMessage(M.noise, (msg) => { if (myRole() === 'guest') gp.bumpNoise(Number(msg.n) || 0); });
  onMessage(M.paid, (msg) => { if (myRole() === 'guest') state.money -= Number(msg.price) || 0; });
  onMessage(M.hit, (msg) => {
    if (myRole() !== 'guest' || !here()) return;
    gp.hit(Number(msg.d) || 0, new THREE.Vector3(Number(msg.x) || 0, 0, Number(msg.z) || 0), msg.s, msg.c ? { canCuff: true } : null);
  });
  // ---- the host gets: a friend went down, pays, throws a sausage ----
  onMessage(M.down, (msg) => {
    if (myRole() !== 'host') return;
    for (const p of posts) if (p.isHostile() && p.targetId === msg.id) p.playerDown();
  });
  onMessage(M.pay, (msg) => {
    if (myRole() !== 'host') return;
    const post = posts[msg.i];
    if (!post || post.targetId !== msg.id) return;
    const price = post.price();
    if (price > 0 && post.pay()) sendTo(msg.id, { t: M.paid, price });
  });
  onMessage(M.sausage, (msg) => {
    if (myRole() !== 'host') return;
    const spot = new THREE.Vector3(Number(msg.x) || 0, 0, Number(msg.z) || 0);
    if (here()) gp.dropSausage(spot);
    gp.feedNearestDog(spot);
  });

  // Host in the cellar while friends are in the depot: the guards keep going (a hidden tab ticks once a second: catch up in small steps).
  let bgLast = performance.now();
  setInterval(() => {
    const now = performance.now();
    let left = Math.min(1, (now - bgLast) / 1000);
    bgLast = now;
    if (myRole() !== 'host' || here()) return;
    while (left > 1e-3) { const step = Math.min(0.05, left); simulate(step); left -= step; }
  }, 50);

  return {
    mirroring,
    get snaps() { return snaps; },
    /** A friend: move everything towards the host's latest picture. */
    apply(dt) {
      posts.forEach((p, i) => snaps.p[i] && p.applySnapshot(snaps.p[i], dt));
      if (snaps.w) worker.applySnapshot(snaps.w, dt);
      if (snaps.s) signalman.applySnapshot(snaps.s, dt);
      if (snaps.d) dog.applySnapshot(snaps.d, dt);
    },
    /** Host: the picture of everybody, 12 times a second. */
    host(dt) {
      if (myRole() !== 'host') return;
      snapTimer += dt;
      if (snapTimer >= SNAP_EVERY) { snapTimer = 0; send({ t: M.snap, p: posts.map((p) => p.snapshot()), w: worker.snapshot(), s: signalman.snapshot(), d: dog.snapshot() }); }
    },
    after() { if (mirroring() && promptUntil && performance.now() > promptUntil) { hud.prompt(null); promptUntil = 0; } },
    /** Host: a guard's line goes to everybody in the depot. */
    say(i, line, to) { if (myRole() === 'host') send({ t: M.say, i, line, to }); },
    protect(id, left) { sendTo(id, { t: M.prot, s: Math.round(left * 10) / 10 }); },
    hitFriend(id, d, from) { sendTo(id, { t: M.hit, d, x: from.x, z: from.z, s: 'dog', c: 0 }); },
  };
}
