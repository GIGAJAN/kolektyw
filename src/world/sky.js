// The sky: a simple PS1 dome that follows the camera, driven by the world clock and the weather.
// Colours by time of day (night / dusk / day), stars, the moon in its real phase, a vague sun
// glow and a few scrolling bands of cloud, all cut into hard steps and dithered like a PS1 sky.
// It also nudges the place: fog colour and distance, the background, and the lights it is given.
//
//   const sky = attachSky(scene, { camera, outdoor: true, moon: moonLight });
//   ...each frame:  sky.update(dt);
//
// opts (all optional except camera):
//   camera    the player's eyes (the dome follows them)
//   outdoor   rain / snow around the camera and a quiet rain loop (src/world/precip.js)
//   moon      a DirectionalLight whose intensity is the place's night moonlight; it becomes the sun by day
//   sun       a DirectionalLight whose intensity is the place's daylight (the cellar windows); by night it is a dim moon
//   spill     point lights that only exist by day (daylight spilling in)
//   dayFade   materials (beams, dust) that only show in daylight
//   dim       a group whose flat unlit materials (the blocks outside a window) darken at night
//   fill      false = leave the hemisphere / ambient lights alone (the cellar stays dim and warm)
//   fog       false = leave scene.fog / scene.background alone (the cellar's own smoky fog)
//   stealth   tell src/raid/stealth.js what the weather does to you (rain hides your noise)
//   sight     outdoors with no sun / moon light object: sky light still makes you easier to see
//   fogDay    0..1, how much daylight and weather fog show here (indoor places keep most of their own fog); default 1
//   hold      () => true while something else drives fog (the ending): skip fog and background
// Hemisphere and ambient lights already in the scene are found by themselves and brighten by day.
import * as THREE from 'three';
import { SKY } from '../data/sky.js';
import { now } from './clock.js';
import { sunTimes, sunHeight } from './calendar.js';
import { createPrecip } from './precip.js';
import { setSkyEffect } from '../raid/stealth.js';

const VERT = `
varying vec3 vDir;
void main() {
  vDir = normalize(position);
  gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
}`;

const FRAG = `
uniform vec3 uTop;
uniform vec3 uHorizon;
uniform vec3 uCloudCol;
uniform vec3 uMoonCol;
uniform vec3 uSunCol;
uniform vec3 uStarCol;
uniform vec3 uMoonDir;
uniform vec3 uSunDir;
uniform vec2 uWind;
uniform float uCloud;
uniform float uStars;
uniform float uTime;
uniform float uMoonVis;
uniform float uPhase;
uniform float uSunGlow;
varying vec3 vDir;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float vnoise(vec2 p) {
  vec2 i = floor(p);
  vec2 f = fract(p);
  f = f * f * (3.0 - 2.0 * f);
  float a = hash(i);
  float b = hash(i + vec2(1.0, 0.0));
  float c = hash(i + vec2(0.0, 1.0));
  float d = hash(i + vec2(1.0, 1.0));
  return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// 4x4 ordered dither, 0..1 (the same kind of pattern the retro pass uses).
float b2(vec2 p) { p = mod(p, 2.0); return mod(p.x * 2.0 + p.y * 3.0, 4.0); }
float bayer(vec2 p) {
  vec2 q = mod(floor(p), 4.0);
  return (b2(q) * 4.0 + b2(floor(q * 0.5))) / 16.0 + 0.03;
}

void main() {
  vec3 v = normalize(vDir);
  float bay = bayer(gl_FragCoord.xy);

  // Gradient in a few visible steps.
  float h = clamp(v.y, 0.0, 1.0);
  float t = floor(pow(h, 0.55) * 8.0 + 0.5) / 8.0;
  vec3 col = mix(uHorizon, uTop, t);

  // Cloud bands: two octaves of value noise on a flat plane, stretched along the wind.
  float above = smoothstep(0.0, 0.14, v.y);
  vec2 p = v.xz / (v.y + 0.28);
  p = vec2(p.x * 0.55, p.y * 1.5) * 1.6 + uWind;
  float n = vnoise(p) * 0.6 + vnoise(p * 2.3 + 7.0) * 0.4;
  float thr = 1.0 - uCloud * 0.95;
  float dens = smoothstep(thr - 0.12, thr + 0.12, n) * above;
  float thick = smoothstep(thr + 0.1, thr + 0.4, n);
  vec3 cc = uCloudCol * mix(1.0, 0.82, thick);
  float a = clamp(floor(dens * 0.92 * 4.0 + bay) / 4.0, 0.0, 1.0);

  // Stars: one hashed point in a few cells of an angular grid, a slow twinkle.
  if (uStars > 0.01 && v.y > 0.04) {
    vec2 uv = vec2(atan(v.x, v.z), asin(clamp(v.y, -1.0, 1.0))) * 30.0;
    vec2 id = floor(uv);
    vec2 f = fract(uv);
    float r = hash(id);
    vec2 sp = vec2(hash(id + 3.1), hash(id + 7.7)) * 0.8 + 0.1;
    float tw = 0.75 + 0.25 * sin(uTime * 2.0 + r * 40.0);
    float star = step(0.955, r) * step(length(f - sp), 0.09) * tw;
    col = mix(col, uStarCol, star * uStars * smoothstep(0.04, 0.2, v.y));
  }

  // The moon: a disc, lit from the side the phase says; a dark side that is barely there.
  float md = dot(v, uMoonDir);
  if (uMoonVis > 0.01 && md > 0.97) {
    vec3 right = normalize(cross(uMoonDir, vec3(0.0, 1.0, 0.0)));
    vec3 up2 = cross(right, uMoonDir);
    vec2 q = vec2(dot(v, right), dot(v, up2)) / 0.055;
    float rr = dot(q, q);
    if (rr < 1.0) {
      vec3 nrm = vec3(q, sqrt(1.0 - rr));
      float al = uPhase * 6.2831853;
      vec3 L = vec3(sin(al), 0.0, -cos(al));
      float lit = dot(nrm, L);
      float s = floor(clamp(lit, 0.0, 1.0) * 3.0) / 3.0;
      float mare = 1.0 - 0.18 * step(0.55, vnoise(q * 3.0 + 2.0));
      float bright = 0.07 + 0.93 * step(0.02, lit) * (0.6 + 0.4 * s) * mare;
      col = mix(col, uMoonCol * bright, uMoonVis);
    }
  }
  col += uMoonCol * 0.07 * smoothstep(0.985, 0.998, md) * uMoonVis;

  // A vague glow where the sun is, in a few bands.
  float sd = dot(v, uSunDir);
  float glow = floor(smoothstep(0.78, 1.0, sd) * 4.0 + 0.5) / 4.0;
  col += uSunCol * glow * uSunGlow;

  col = mix(col, cc, a * 0.95);
  gl_FragColor = vec4(col, 1.0);
  #include <colorspace_fragment>
}`;

const C = (hex) => new THREE.Color(hex);
const smooth = THREE.MathUtils.smoothstep;
const lerp = THREE.MathUtils.lerp;
const clamp01 = (x) => Math.max(0, Math.min(1, x));
const wrap = (m) => ((m % 1440) + 1440) % 1440;

export function attachSky(scene, opts = {}) {
  const { camera } = opts;

  const uniforms = {
    uTop: { value: C(0x0e1220) }, uHorizon: { value: C(0x232a2c) }, uCloudCol: { value: C(SKY.cloudDay) },
    uMoonCol: { value: C(SKY.moonColor) }, uSunCol: { value: C(SKY.sunGlow) }, uStarCol: { value: C(SKY.starColor) },
    uMoonDir: { value: new THREE.Vector3(0, 0.5, -1).normalize() }, uSunDir: { value: new THREE.Vector3(0, -1, 0) },
    uWind: { value: new THREE.Vector2() },
    uCloud: { value: 0 }, uStars: { value: 0 }, uTime: { value: 0 }, uMoonVis: { value: 0 }, uPhase: { value: 0 }, uSunGlow: { value: 0 },
  };
  // Low segment count on purpose: it is a PS1 dome. Radius 40 stays inside every place's far plane.
  const dome = new THREE.Mesh(
    new THREE.SphereGeometry(40, 16, 10),
    new THREE.ShaderMaterial({ uniforms, vertexShader: VERT, fragmentShader: FRAG, side: THREE.BackSide, depthWrite: false, depthTest: false, fog: false }),
  );
  dome.renderOrder = -1000; // first
  dome.frustumCulled = false;
  dome.raycast = () => {}; // nothing can be hit by the sky (pickups, looks, sound rays)
  dome.name = 'sky';
  scene.add(dome);

  // What the place looked like at night is its starting point.
  const useFog = opts.fog !== false && scene.fog && scene.background?.isColor;
  const nightHorizon = scene.background?.isColor ? scene.background.clone() : C(0x232a2c);
  const fogBase = useFog ? { color: scene.fog.color.clone(), near: scene.fog.near, far: scene.fog.far } : null;
  const nightTop = nightHorizon.clone().lerp(C(SKY.nightTop), SKY.nightTopMix);
  const nightCloud = nightHorizon.clone().multiplyScalar(1.3);

  const fills = [];
  if (opts.fill !== false) scene.traverse((o) => { if (o.isHemisphereLight || o.isAmbientLight) fills.push({ light: o, base: o.intensity }); });
  const dir = (l) => (l ? { light: l, base: l.intensity, color: l.color.clone() } : null);
  const moon = dir(opts.moon), sun = dir(opts.sun);
  const spills = (opts.spill ?? []).map((l) => ({ light: l, base: l.intensity }));
  const fades = (opts.dayFade ?? []).map((m) => ({ m, base: m.opacity }));
  const dims = [];
  opts.dim?.traverse((o) => {
    for (const m of [].concat(o.material ?? [])) if (m.isMeshBasicMaterial && o !== dome && !dims.some((d) => d.m === m)) dims.push({ m, base: m.color.clone() });
  });

  const precip = opts.outdoor && camera ? createPrecip(scene, camera) : null;

  // Scratch colours.
  const top = new THREE.Color(), horizon = new THREE.Color(), grey = new THREE.Color(), tmp = new THREE.Color();
  let weather = null, dayLight = 0;
  let timer = 0, time = 0;

  function refresh() {
    const n = now();
    const w = n.weather, dl = n.daylight, cloud = w.cloud;
    weather = w; dayLight = dl;

    // ---- colours: night -> dusk -> day, flattened and greyed by overcast ----
    if (dl < 0.5) {
      top.copy(nightTop).lerp(tmp.set(SKY.dusk.top), dl * 2);
      horizon.copy(nightHorizon).lerp(tmp.set(SKY.dusk.horizon), dl * 2);
    } else {
      top.set(SKY.dusk.top).lerp(tmp.set(SKY.day.top), (dl - 0.5) * 2);
      horizon.set(SKY.dusk.horizon).lerp(tmp.set(SKY.day.horizon), (dl - 0.5) * 2);
    }
    const flat = smooth(cloud, 0.5, 1) * 0.75 * smooth(dl, 0, 0.6);
    grey.set(SKY.overcast).multiplyScalar(0.25 + 0.75 * dl);
    top.lerp(grey, flat);
    horizon.lerp(grey, flat * 0.85);
    uniforms.uTop.value.copy(top);
    uniforms.uHorizon.value.copy(horizon);

    const wet = Math.max(w.rain, cloud > 0.9 ? 0.5 : 0);
    uniforms.uCloudCol.value.copy(nightCloud).lerp(tmp.set(SKY.cloudDay), smooth(dl, 0, 0.8))
      .lerp(tmp.set(SKY.cloudRain).multiplyScalar(0.25 + 0.75 * dl), wet * 0.7);
    uniforms.uCloud.value = cloud;

    // ---- sun and moon in the sky ----
    const [rise, set] = sunTimes(n.day);
    const noon = (rise + set) / 2;
    const tm = wrap(n.minutes - n.moon * 1440);          // the moon trails the sun by its phase
    const moonH = sunHeight(n.day, tm);
    const th = (2 * Math.PI * (tm - noon)) / 1440;
    uniforms.uMoonDir.value.set(Math.sin(th) * 0.9, moonH * 0.85, -0.5).normalize();
    uniforms.uMoonVis.value = smooth(moonH, -0.02, 0.1) * (1 - dl * 0.9) * (1 - cloud * 0.85);
    uniforms.uPhase.value = n.moon;
    const ts = (2 * Math.PI * (n.minutes - noon)) / 1440;
    uniforms.uSunDir.value.set(Math.sin(ts) * 0.9, n.sun * 0.85, -0.5).normalize();
    uniforms.uSunGlow.value = 0.45 * clamp01(dl * 2) * (1 - cloud * 0.8);
    uniforms.uStars.value = (1 - smooth(dl, 0, 0.5)) * (1 - cloud * 0.95);

    // ---- the place: fog, background ----
    if (useFog && !opts.hold?.()) {
      const fk = opts.fogDay ?? 1, wf = w.fog * fk;
      const dayMix = Math.max(SKY.fogDayMix * fk * smooth(dl, 0, 0.8), wf * 0.5);
      scene.fog.color.copy(fogBase.color).lerp(horizon, dayMix);
      scene.background.copy(horizon);
      scene.fog.near = fogBase.near * (1 - SKY.fogNearCut * wf);
      scene.fog.far = Math.max(scene.fog.near + 2, fogBase.far * (1 - SKY.fogFarCut * wf) * (1 - SKY.rainFarCut * w.rain));
    }

    // ---- lights ----
    const cloudK = 1 - SKY.cloudDim * cloud;
    const fill = 1 + (SKY.dayFill - 1) * dl * (1 - (1 - SKY.overcastFill) * cloud);
    for (const f of fills) f.light.intensity = f.base * fill;
    if (moon) {
      const night = (SKY.moonFloor + (1 - SKY.moonFloor) * n.moonLight) * (1 - dl);
      moon.light.intensity = moon.base * cloudK * (night + SKY.sunMul * dl);
      moon.light.color.copy(moon.color).lerp(tmp.set(SKY.sunColor), dl);
    }
    if (sun) {
      sun.light.intensity = sun.base * cloudK * (dl + SKY.windowMoon * n.moonLight * (1 - dl));
      sun.light.color.copy(tmp.set(SKY.windowMoonColor)).lerp(sun.color, dl);
    }
    const dayK = dl * (1 - 0.4 * cloud);
    for (const s of spills) s.light.intensity = s.base * dayK;
    for (const f of fades) f.m.opacity = f.base * dl * cloudK;
    const outside = lerp(SKY.outsideNight, 1, dl) * (1 - 0.25 * cloud);
    for (const d of dims) d.m.color.copy(d.base).multiplyScalar(outside);

    // ---- what it does to you ----
    if (opts.stealth) {
      const light = opts.sight && !moon ? SKY.moonSight * n.moonLight * (1 - cloud) * (1 - dl) + SKY.daySight * dl * (1 - 0.5 * cloud) : 0;
      setSkyEffect({ noise: 1 - SKY.rainNoiseCut * w.rain, light });
    }
  }
  refresh();

  return {
    object: dome,
    refresh,
    update(dt) {
      if (camera) dome.position.copy(camera.position); // always the same distance away
      time += dt;
      uniforms.uTime.value = time;
      if (weather) { // the clouds drift with the wind
        uniforms.uWind.value.x += dt * (0.01 + 0.05 * weather.wind);
        uniforms.uWind.value.y += dt * 0.004;
      }
      timer -= dt;
      if (timer <= 0) { timer = SKY.refreshEvery; refresh(); }
      precip?.update(dt, weather, dayLight);
    },
  };
}
