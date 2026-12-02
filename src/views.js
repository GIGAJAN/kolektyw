// Switching between places (the raid boiler room and the cellar base).
// Each "view" has its own scene, camera and mouse controls. Only the
// active one is drawn and listens to the mouse. Switching fades to black.
import { hideClickLabel } from './pick.js';

export function createViews(renderer, views, startWith) {
  let active = startWith;
  let fading = false;

  const fade = document.createElement('div');
  fade.style.cssText = 'position:fixed;inset:0;background:#000;opacity:0;pointer-events:none;transition:opacity .45s;';
  document.body.appendChild(fade);

  const button = document.getElementById('switch-view');
  const refreshButton = () => { button.textContent = views[active].switchLabel; };

  const apply = () => {
    for (const [name, v] of Object.entries(views)) v.controls.enabled = name === active;
    const v = views[active];
    renderer.toneMapping = v.toneMapping;
    renderer.toneMappingExposure = v.exposure ?? 1;
    document.getElementById('hint').textContent = v.hint;
    renderer.domElement.style.cursor = '';
    hideClickLabel();
    refreshButton();
  };

  function goTo(name) {
    if (fading || name === active) return;
    fading = true;
    fade.style.opacity = 1;
    setTimeout(() => {
      views[active].onLeave?.();
      active = name;
      apply();
      fade.style.opacity = 0;
      fading = false;
    }, 450);
  }

  button.addEventListener('click', () => goTo(views[active].switchTo));

  window.addEventListener('resize', () => {
    for (const v of Object.values(views)) {
      v.camera.aspect = innerWidth / innerHeight;
      v.camera.updateProjectionMatrix();
    }
    renderer.setSize(innerWidth, innerHeight);
  });

  apply();
  let last = performance.now();
  renderer.setAnimationLoop((now) => {
    const dt = Math.min(0.05, (now - last) / 1000); // cap so a lag spike doesn't jump things
    last = now;
    const v = views[active];
    v.update(dt);
    renderer.render(v.scene, v.camera);
  });

  return { goTo, get active() { return active; } };
}
