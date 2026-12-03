// The look of a guard's torch beam: a soft, fading, dithered light cone, and the pool of
// light where it lands. Only the look lives here; the real light is the SpotLight in
// guardModel.js, and what the guard can see is decided in guardAI.js (not here).
//
// Cone: open cone, apex on the lens. Brightest at the lens and fading along its length
// (so when clipBeam shortens the cone the fade still ends at the hit point), a bright core
// that fades to nothing at the silhouette (view-dependent, so no hard cone wall), quantised
// to a few steps with a 4x4 Bayer dither in screen pixels (the PS1 touch) and a slow dusty
// shimmer drifting along it. Fog dims it like the rest of the scene. No lights, no shadows.

import * as THREE from 'three';
import { GUARD_COLORS as C, GUARD_TUNING as T } from '../data/guards.js';

// One clock for all beams (seconds since load). Each mesh refreshes it just before it draws.
const timeU = { value: 0 };
const now = () => performance.now() / 1000;

// Shared GLSL: ordered dither, and fog dimming that works with additive blending (the stock
// fog chunk would paint the fog colour ON TOP of the beam, which makes it a grey haze).
const COMMON_FRAG = /* glsl */`
  float bayer2(vec2 a) { a = floor(a); return fract(a.x * 0.5 + a.y * a.y * 0.75); }
  float bayer4(vec2 a) { return bayer2(0.5 * a) * 0.25 + bayer2(a); }
  float quantise(float v, float steps) {
    return clamp(floor(v * steps + bayer4(gl_FragCoord.xy)) / steps, 0.0, 1.0);
  }
  float fogKeep() {
    #ifdef USE_FOG
      #ifdef FOG_EXP2
        return exp(-fogDensity * fogDensity * vFogDepth * vFogDepth);
      #else
        return 1.0 - smoothstep(fogNear, fogFar, vFogDepth);
      #endif
    #else
      return 1.0;
    #endif
  }
`;

const VERT = /* glsl */`
  #include <fog_pars_vertex>
  varying vec3 vNormalV;
  varying vec3 vPosV;
  varying vec2 vUv;
  void main() {
    vUv = uv;
    vNormalV = normalMatrix * normal;
    vec4 mvPosition = modelViewMatrix * vec4(position, 1.0);
    vPosV = mvPosition.xyz;
    gl_Position = projectionMatrix * mvPosition;
    #include <fog_vertex>
  }
`;

const CONE_FRAG = /* glsl */`
  uniform vec3 uColor;
  uniform float uOpacity, uFade, uEdge, uSteps, uShimmer, uShimmerSpeed, uTime;
  #include <fog_pars_fragment>
  varying vec3 vNormalV;
  varying vec3 vPosV;
  varying vec2 vUv;
  ${COMMON_FRAG}
  void main() {
    float along = 1.0 - vUv.y;                      // 0 at the lens, 1 at the far end
    float dist = length(vPosV);
    vec3 n = normalize(vNormalV);
    if (!gl_FrontFacing) n = -n;
    float facing = abs(dot(n, -vPosV / max(dist, 0.0001)));
    float core = pow(facing, uEdge);                // 1 in the middle of the beam, 0 at its rim
    float fade = pow(1.0 - along, uFade) * smoothstep(0.0, 0.05, along + 0.02);
    // Dust drifting away from the torch: two slow waves, never fully dark.
    float dust = 0.5 + 0.5 * sin(along * 13.0 - uTime * uShimmerSpeed + vUv.x * 18.85)
                     * sin(along * 5.0 - uTime * uShimmerSpeed * 0.6 - vUv.x * 12.57);
    float i = core * fade * (1.0 - uShimmer * (1.0 - dust));
    i *= smoothstep(0.5, 3.0, dist);                // no full-screen wash when you stand in it
    i = quantise(i, uSteps);
    float a = i * uOpacity * fogKeep();
    if (a < 0.002) discard;
    gl_FragColor = vec4(uColor, a);
    #include <colorspace_fragment>
  }
`;

const POOL_FRAG = /* glsl */`
  uniform vec3 uColor;
  uniform float uOpacity, uSteps, uShimmer, uShimmerSpeed, uTime, uAppear;
  #include <fog_pars_fragment>
  varying vec3 vPosV;
  varying vec2 vUv;
  ${COMMON_FRAG}
  void main() {
    float r = length(vUv - 0.5) * 2.0;              // 0 in the middle, 1 at the rim
    float i = pow(1.0 - clamp(r, 0.0, 1.0), 1.6);
    i *= 1.0 - uShimmer * (0.5 + 0.5 * sin(uTime * uShimmerSpeed * 2.0 + r * 6.0));
    i = quantise(i * uAppear, uSteps);
    float a = i * uOpacity * fogKeep();
    if (a < 0.002) discard;
    gl_FragColor = vec4(uColor, a);
    #include <colorspace_fragment>
  }
`;

function baseUniforms(extra) {
  const u = THREE.UniformsUtils.merge([
    THREE.UniformsLib.fog,
    {
      uColor: { value: new THREE.Color(C.beam) },
      uOpacity: { value: 0.1 },
      uSteps: { value: T.beamSteps },
      uShimmer: { value: T.beamShimmer },
      uShimmerSpeed: { value: T.beamShimmerSpeed },
      ...extra,
    },
  ]);
  u.uTime = timeU; // after merge: merge() copies every uniform, which would freeze the shared clock
  return u;
}

function makeMaterial(uniforms, frag) {
  return new THREE.ShaderMaterial({
    uniforms, vertexShader: VERT, fragmentShader: frag, fog: true,
    transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, side: THREE.DoubleSide,
  });
}

// One material for every guard's cone (same look, no per-guard values).
let coneMat = null;
function getConeMaterial() {
  if (!coneMat) {
    coneMat = makeMaterial(baseUniforms({
      uFade: { value: T.beamFade }, uEdge: { value: T.beamEdge },
    }), CONE_FRAG);
    coneMat.uniforms.uOpacity.value = T.beamOpacity;
  }
  return coneMat;
}

/**
 * The cone mesh, L metres long, in the same pose the old plain cone had: its axis along
 * the mesh's local y, apex at +y, so rotation.x = -PI/2 puts the apex on the lens.
 * The caller sets the rotation, position and userData.beamLength.
 */
export function createBeamCone(L) {
  const mesh = new THREE.Mesh(new THREE.ConeGeometry(L * 0.27, L, 12, 1, true), getConeMaterial());
  mesh.renderOrder = 2;
  mesh.onBeforeRender = () => { timeU.value = now(); };
  mesh.raycast = () => {};                            // never in the way of a ray
  return mesh;
}

// The pool is a small flat disc; one shared geometry, one material per guard (it has its
// own fade-in value).
let poolGeo = null;
/** A flat additive dithered disc, hidden until clipBeam says the beam landed on something. */
export function createBeamPool() {
  if (!poolGeo) poolGeo = new THREE.CircleGeometry(1, 12);
  const u = baseUniforms({ uAppear: { value: 0 } });
  u.uOpacity.value = T.beamPoolOpacity;
  const mat = makeMaterial(u, POOL_FRAG);
  mat.side = THREE.FrontSide;
  mat.polygonOffset = true;                           // sits on the surface without flicker
  mat.polygonOffsetFactor = -2;
  mat.polygonOffsetUnits = -2;
  const pool = new THREE.Mesh(poolGeo, mat);
  pool.renderOrder = 2;
  pool.visible = false;
  pool.raycast = () => {};
  pool.userData.want = 0;                             // 1 while the beam hits something
  pool.userData.k = 0;                                // how far faded in
  let last = 0;
  pool.onBeforeRender = () => {
    const t = now();
    const dt = last ? Math.min(0.1, t - last) : 0.016;
    last = t;
    timeU.value = t;
    const d = pool.userData;
    d.k += (d.want - d.k) * Math.min(1, dt * 6);
    u.uAppear.value = d.k;
    if (d.want === 0 && d.k < 0.02) { d.k = 0; pool.visible = false; }
  };
  return pool;
}

/**
 * Put the pool where the beam landed, or fade it out. point/normal are in the pool
 * parent's space; reach is how far along the beam it landed (m), L the full beam length.
 */
const _q = new THREE.Quaternion(), _z = new THREE.Vector3(0, 0, 1);
export function placeBeamPool(pool, hit, point, normal, reach, L) {
  const d = pool.userData;
  if (!hit) { d.want = 0; return; }
  d.want = 1;
  pool.visible = true;
  pool.position.copy(point).addScaledVector(normal, 0.02);
  pool.quaternion.copy(_q.setFromUnitVectors(_z, normal));
  // The beam spreads as it travels, so the pool is bigger the further it lands.
  pool.scale.setScalar(T.beamPoolRadius * (0.35 + 0.65 * Math.min(1, reach / L)));
}

/** Torch off: the pool goes at once. */
export function hideBeamPool(pool) {
  pool.userData.want = 0;
  pool.userData.k = 0;
  pool.visible = false;
}
