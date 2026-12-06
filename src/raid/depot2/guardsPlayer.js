// What happens to YOU when the new depot's guards (and the yard dog) get hold of you (#314, 3b): the baton and dog bites
// (health), being sent home ("ZŁAPANY"), the handcuffs and summons, paying a bribe (F), throwing a sausage (G), the HUD lines.
// This is the old depot's logic (depot.js, "guards" section) moved out of the place file, with its numbers and texts unchanged.
import * as THREE from 'three';
import { state, saveGame } from '../../state.js';
import { CONTROLS } from '../../data/controls.js';
import { DUO_TUNING } from '../../data/guards.js';
import { NET_MSG as M } from '../../data/depot2Guards.js';
import { isOnline, myRole, myNetId, send, sendTo } from '../../net/net.js';
import { createDepotHud } from '../depotHud.js';
import { createCuffScene } from '../cuffScene.js';
import { setAlarmNoise } from '../stealthBars.js';

const flat2 = (a, b) => Math.hypot(a.x - b.x, a.z - b.z);

/**
 * posts: the GuardPost list (filled by the caller). dog: the yard dog (throwSausage). mirroring(): am I a friend drawing the host's guards.
 * carrying(): is my bag not empty. Everything the player sees of the guards goes through the returned `hud`.
 */
export function createGuardPlayer({ scene, camera, player, isPlaying, failRaid, posts, dog, mirroring }) {
  const hud = createDepotHud();
  const cuff = createCuffScene({ camera, scene, player });
  let noise = 0;          // the HAŁAS bar's alarm part: a shout or a fight, decays by itself
  let caughtTimer = 0;
  let health = 100;
  const push = new THREE.Vector3();
  const isMe = (id) => id === null || id === undefined || id === myNetId() || !isOnline();

  // Caught by a dog, or beaten to the ground: a red flash, then you're sent home and lose part of the bag.
  function caught(text = 'ZŁAPANY', sub = '') {
    if (caughtTimer > 0 || cuff.active) return;
    caughtTimer = 2.2;
    hud.caught(true, text, sub);
  }
  // The old one cuffs you: the same loss as being caught, plus a summons to the militia (state.summons, +20 Heat until paid at the Komisariat).
  function cuffed(by = null) {
    if (cuff.active) return;
    state.summons = true;
    saveGame();
    cuff.start(mirroring() ? null : by, () => caught('ZAKUTY', 'Dostałeś wezwanie na milicję. Komisariat wyjaśni resztę.'));
  }

  // Baton blows and bites. Health only matters inside the depot: full again every time you arrive or get sent back.
  function hit(damage, from, source = 'baton', by = null) {
    if (caughtTimer > 0 || cuff.active) return;
    health = Math.max(0, health - damage);
    hud.health(health);
    hud.hurt();
    noise = Math.min(100, noise + 20);
    push.subVectors(camera.position, from).setY(0);
    if (push.lengthSq() > 1e-6) { push.normalize().multiplyScalar(0.7); player.knock(push.x, push.z); }   // slides along walls, never into them
    if (health <= 0) {
      if (mirroring()) send({ t: M.down });
      else for (const p of posts) if (p.isHostile() && isMe(p.targetId)) p.playerDown();
      const nearCuffer = posts.find((p) => p.canCuff && p.isHostile() && flat2(p.guard.position, camera.position) < DUO_TUNING.old.cuffRange);
      const cuffer = by?.canCuff || nearCuffer;
      if (cuffer) cuffed(by?.guard ? by : nearCuffer ?? posts.find((p) => p.canCuff));
      else caught(source === 'dog' ? 'POGRYZIONY' : source === 'shock' ? 'PORAŻONY' : 'POBITY');
    }
  }

  // Each guard deals with one player at a time; what he does goes to that player (a friend gets it by message).
  const lastPrompt = new Map();
  const forTarget = (post) => ({
    onPrompt: (text) => {
      if (isMe(post.targetId)) { hud.prompt(text); return; }
      const was = lastPrompt.get(post.targetId), now = performance.now();
      if (was && was.text === text && now - was.at < 400) return;
      lastPrompt.set(post.targetId, { text, at: now });
      sendTo(post.targetId, { t: M.prompt, text });
    },
    onCaught: () => (isMe(post.targetId) ? caught() : sendTo(post.targetId, { t: M.caught })),
    onNoise: (n) => (isMe(post.targetId) ? (noise = Math.min(100, noise + n)) : sendTo(post.targetId, { t: M.noise, n })),
    onHit: (d, from, source, by) => (isMe(post.targetId)
      ? hit(d, from, source, by)
      : sendTo(post.targetId, { t: M.hit, d, x: from.x, z: from.z, s: source, c: by?.canCuff ? 1 : 0 })),
  });

  // F: pay the guard who is shaking you down (or beating you, which costs more) from your real money.
  window.addEventListener('keydown', (e) => {
    if (!isPlaying() || e.repeat || e.code !== CONTROLS.use.code) return;
    const post = posts.find((p) => p.price() > 0 && isMe(p.targetId));
    if (!post) {
      if (posts.some((p) => p.state === 'close' && isMe(p.targetId))) hud.notice('Podejdź bliżej.');
      else if (posts.some((p) => p.alarmed)) hud.notice('Nikt nie bierze łapówek.');
      else if (posts.some((p) => p.overdue && p.isHostile() && isMe(p.targetId))) hud.notice('Za późno na układy.');
      return;
    }
    const price = post.price();
    if (state.money < price) { hud.notice(`Nie masz ${price} rub.`); return; }
    if (mirroring()) { send({ t: M.pay, i: posts.indexOf(post) }); return; }   // the host decides; the money comes off on 'paid'
    if (post.pay()) state.money -= price;
  });

  // G: a sausage lands 6 m ahead of you; the nearest dog goes for it (a guard's, or the yard dog if it lies within his chain).
  const lookDir = new THREE.Vector3();
  function dropSausage(spot) {
    const sausage = new THREE.Mesh(new THREE.BoxGeometry(0.22, 0.09, 0.09), new THREE.MeshLambertMaterial({ color: 0x8a4232, flatShading: true }));
    sausage.position.copy(spot).setY(0.05);
    scene.add(sausage);
    setTimeout(() => scene.remove(sausage), 12000);
  }
  function feedNearestDog(spot) {
    const flat = (p) => flat2(p, spot);
    const withDogs = posts.filter((p) => p.hasDog);
    const nearest = withDogs.length ? withDogs.reduce((a, b) => (flat(a.dog.position) < flat(b.dog.position) ? a : b)) : null;
    // The yard dog takes it if it lands within his chain and he is nearer than any guard's dog.
    if (dog && dog.inReach(spot, 0.4) && (!nearest || flat(dog.dog.position) <= flat(nearest.dog.position))) { dog.throwSausage(spot); return; }
    nearest?.throwSausage(spot);   // no dogs tonight: the sausage just lies there
  }
  function throwSausage() {
    camera.getWorldDirection(lookDir);
    lookDir.y = 0;
    lookDir.normalize();
    const spot = camera.position.clone().addScaledVector(lookDir, 6).setY(0);
    dropSausage(spot);
    if (mirroring()) send({ t: M.sausage, x: spot.x, z: spot.z });   // the host's dog goes for it
    else feedNearestDog(spot);
  }
  window.addEventListener('keydown', (e) => {
    if (e.code === CONTROLS.sausage.code && !e.repeat && isPlaying()) throwSausage();
  });

  return {
    hud, cuff, isMe, forTarget, hit, caught, dropSausage, feedNearestDog,
    get health() { return health; },
    get noise() { return noise; },
    bumpNoise(n) { noise = Math.min(100, noise + n); },
    get caughtTimer() { return caughtTimer; },
    /** Every frame while I am in the depot. */
    update(dt) {
      hud.show(true);
      hud.update(dt);
      cuff.update(dt, { poseGuards: !mirroring() });
      if (caughtTimer > 0) {
        caughtTimer -= dt;
        if (caughtTimer <= 0) {
          hud.caught(false);
          health = 100;
          hud.health(health);
          failRaid('caught');
        }
      }
      noise = Math.max(0, noise - 9 * dt);
      setAlarmNoise(noise);   // the HAŁAS bar shows the louder of your own noise and this
    },
    /** Leaving the depot: everything back to a fresh start. */
    leave() {
      hud.show(false);
      caughtTimer = 0;
      cuff.reset();
      health = 100;
      hud.health(health);
      noise = 0;
      setAlarmNoise(0);
    },
  };
}
