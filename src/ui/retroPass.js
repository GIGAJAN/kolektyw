// The optional PS1 look (Settings: "Styl retro (PS1)"). The 3D scene is drawn small into an
// off-screen picture, then one full-screen triangle blows it up with hard pixels, applies the
// place's tone mapping, and adds an ordered dither plus a little colour quantisation.
// DOM overlays (menus, HUD) are not part of the canvas, so they stay crisp.
import * as THREE from 'three';
import { settings } from './settings.js';
import { RETRO } from '../data/retro.js';
import { setMaxAnisotropy } from './decor/textures.js';

const VERT = `varying vec2 vUv;
void main() { vUv = uv; gl_Position = vec4(position.xy, 0.0, 1.0); }`;

const FRAG = `uniform sampler2D tMap; uniform vec2 res; uniform float levels; uniform float strength;
varying vec2 vUv;
const float BAYER[16] = float[16](0.,8.,2.,10., 12.,4.,14.,6., 3.,11.,1.,9., 15.,7.,13.,5.);
void main() {
  gl_FragColor = vec4(texture2D(tMap, vUv).rgb, 1.0);
  #include <tonemapping_fragment>
  #include <colorspace_fragment>
  ivec2 p = ivec2(mod(floor(vUv * res), 4.0));
  float b = mix(0.5, (BAYER[p.y * 4 + p.x] + 0.5) / 16.0, strength);
  gl_FragColor.rgb = floor(gl_FragColor.rgb * levels + b) / levels;
}`;

export function createRetroPass(renderer) {
  setMaxAnisotropy(renderer.capabilities.getMaxAnisotropy()); // for sign/poster textures made later
  const half = renderer.extensions.has('EXT_color_buffer_float') || renderer.extensions.has('EXT_color_buffer_half_float');
  const target = new THREE.WebGLRenderTarget(2, 2, {
    minFilter: THREE.NearestFilter, magFilter: THREE.NearestFilter,
    type: half ? THREE.HalfFloatType : THREE.UnsignedByteType, // linear light: needs more than 8 bits in the dark
  });
  const material = new THREE.ShaderMaterial({
    uniforms: {
      tMap: { value: target.texture }, res: { value: new THREE.Vector2(2, 2) },
      levels: { value: RETRO.levels }, strength: { value: RETRO.dither },
    },
    vertexShader: VERT, fragmentShader: FRAG, depthTest: false, depthWrite: false,
  });
  const quad = new THREE.Mesh(new THREE.PlaneGeometry(2, 2), material);
  quad.frustumCulled = false;
  const screen = new THREE.Scene();
  screen.add(quad);
  const flat = new THREE.Camera();
  const size = new THREE.Vector2();

  return {
    // Draws one frame: small + retro when the setting is on, normally when it is off.
    render(scene, camera) {
      if (!settings.retro) return renderer.render(scene, camera);
      renderer.getSize(size);
      // Height: a share of the window, clamped so small and big screens both read well, then
      // scaled by the "Ostrość retro" slider (live). Never more than the real screen pixels.
      const base = Math.min(RETRO.maxHeight, Math.max(RETRO.minHeight, size.y * RETRO.scale));
      const real = size.y * renderer.getPixelRatio();
      const h = Math.max(2, Math.round(Math.min(base * settings.retroSharp, Math.max(real, 2))));
      const w = Math.max(2, Math.round(h * size.x / size.y));
      if (w !== target.width || h !== target.height) { target.setSize(w, h); material.uniforms.res.value.set(w, h); }
      renderer.setRenderTarget(target);
      renderer.render(scene, camera);
      renderer.setRenderTarget(null);
      renderer.render(screen, flat);
    },
  };
}
