// Switching between places (the raid boiler room and the cellar base).
// There is one player (one camera, one set of walking controls) who is
// moved from place to place. Each place has its own scene, walls, start
// spot and lighting style. Switching fades to black.
import { PLAYER } from './data/player.js';
import { DEBUG } from './debug.js';
import { setActiveScene } from './audio/audio.js';
import { setMusicMood } from './audio/music.js';
import { peekView } from './raid/keyhole.js';
import { createRetroPass } from './ui/retroPass.js'; // optional PS1 look (Settings)

// colliders: the very list the walking controls check; we swap its contents.
export function createViews({ renderer, camera, player, colliders }, places, startWith) {
  let active = null;
  let fading = false;
  const frameFns = []; // run right after you move each frame (e.g. your own body follows you)

  const fade = document.createElement('div');
  fade.style.cssText = 'position:fixed;inset:0;background:#000;opacity:0;pointer-events:none;transition:opacity .45s;';
  document.body.appendChild(fade);
  const button = document.getElementById('switch-view');
  if (!DEBUG) button.style.display = 'none'; // the skip button is a debug tool (?debug)

  // Put the player in a place, at its start spot.
  function enter(name) {
    if (active) places[active].onLeave?.();
    active = name;
    const p = places[name];
    p.onEnter?.(); // a place may rebuild itself before we read its colliders and spawn
    colliders.length = 0;
    colliders.push(...p.colliders);
    camera.far = p.far ?? 100;
    camera.updateProjectionMatrix();
    camera.position.copy(p.spawn.position).setY(PLAYER.eyeHeight);
    player.resetVertical?.(); // a new place: feet on the floor, standing up
    player.setCeiling?.(p.ceiling, p.storey); // storey: buildings with upper floors repeat the ceiling every storey // jumping stops at this room's ceiling (none outdoors)
    camera.lookAt(p.spawn.lookAt);
    renderer.toneMapping = p.toneMapping;
    setActiveScene(p.scene); // only this place's sounds are audible
    setMusicMood(name === 'cellar' || name === 'courtyard' ? name : 'raid'); // the score follows the place
    renderer.toneMappingExposure = p.exposure ?? 1;
    button.textContent = p.switchLabel ?? '';
    button.style.display = DEBUG && p.switchLabel ? '' : 'none'; // debug only; the cellar has none (raids start from the map)
  }

  function goTo(name) {
    if (fading || name === active) return;
    fading = true;
    fade.style.opacity = 1;
    setTimeout(() => {
      enter(name);
      fade.style.opacity = 0;
      fading = false;
    }, 450);
  }

  button.addEventListener('click', (e) => {
    e.stopPropagation(); // don't also count as a click on the pause screen
    if (places[active].onSwitch) places[active].onSwitch(); // a place may route the button its own way (raids: drive home)
    else goTo(places[active].switchTo);
  });

  window.addEventListener('resize', () => {
    camera.aspect = innerWidth / innerHeight;
    camera.updateProjectionMatrix();
    renderer.setSize(innerWidth, innerHeight);
  });

  const retro = createRetroPass(renderer);
  enter(startWith);
  let last = performance.now();
  renderer.setAnimationLoop((now) => {
    const dt = Math.min(0.05, (now - last) / 1000); // cap so a lag spike doesn't jump things
    last = now;
    if (!fading) player.update(dt);
    for (const fn of frameFns) fn(dt, places[active]);
    places[active].update(dt);
    retro.render(places[active].scene, peekView.camera ?? camera); // (a keyhole peek draws from the far side of a door)
  });

  return { goTo, get active() { return active; }, onFrame: (fn) => frameFns.push(fn) };
}
