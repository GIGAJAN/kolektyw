// Outdoor ground wear (#587): asphalt, ballast, dirt, mud, grass. A calm PS1 base tile (40 px/m, nearest) mapped in WORLD
// space, plus everything that makes a yard look lived-in laid out BY WORLD POSITION, so no 3-4 m repeat or seam shows:
// macro tone, damp/dark patches, dry/pale patches, bare patches (another palette colour), wet spots and per-texel speckle.
// Flat ground uses world XZ; steep faces (embankments, kerbs) use the wall plane so nothing stretches. Patch edges snap to
// the texel grid (hard pixels). Numbers come from data/wear_layers.json "ground" via tools/bake_js_ground.gd (uniforms);
// a layer with strength 0 is off. Colours are Palette names written as uniforms.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D base_tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float tile_m = 4.0;
uniform float texels_per_m = 40.0;
uniform float seed = 0.0;
uniform float roughness = 0.9;
uniform float specular = 0.2;
uniform float macro_scale = 13.0;
uniform float macro_amount = 0.1;
uniform float macro_warm = 0.03;
uniform float patch_scale = 7.0;
uniform float dark_strength = 0.0;
uniform float dark_threshold = 0.55;
uniform float dark_amount = 0.25;
uniform float light_strength = 0.0;
uniform float light_threshold = 0.6;
uniform float light_amount = 0.15;
uniform float bare_strength = 0.0;
uniform float bare_scale = 9.0;
uniform float bare_threshold = 0.64;
uniform vec4 bare_color : source_color = vec4(0.36, 0.33, 0.26, 1.0);
uniform float wet_strength = 0.0;
uniform float wet_scale = 6.0;
uniform float wet_threshold = 0.66;
uniform float wet_dark = 0.35;
uniform float wet_roughness = -0.4;
uniform float blade_strength = 0.0;   // grass blades drawn per world texel (0 = off)
uniform float blade_density = 0.2;     // share of texels that root a blade, before the world-noise variation
uniform float blade_len = 3.0;         // longest blade in texels
uniform float blade_dark_chance = 0.4;
uniform float blade_dark = 0.3;
uniform float blade_light = 0.22;
uniform float blade_scale = 5.0;       // metres: how fast tuft density changes
uniform float speckle = 0.06;
uniform float speckle_chance = 0.12;

varying vec3 w_pos;
varying vec3 w_nrm;

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

// three incommensurate samples on rotated axes: the noise texture's own period never lines up
float fbm(vec2 p, float sc, float off) {
	vec2 r = vec2(p.x * 0.8 - p.y * 0.6, p.x * 0.6 + p.y * 0.8);
	return 0.45 * texture(noise_tex, p / (sc * 1.47) + off).r + 0.35 * texture(noise_tex, r / (sc * 2.31) + off * 1.7).g + 0.2 * texture(noise_tex, p / (sc * 0.61) + off * 0.3).b;
}

void fragment() {
	vec2 p = w_pos.xz;
	if (abs(w_nrm.y) < 0.7) {
		p = abs(w_nrm.x) > abs(w_nrm.z) ? vec2(w_pos.z, w_pos.y) : vec2(w_pos.x, w_pos.y);
	}
	vec2 sn = floor(p * texels_per_m) / texels_per_m + vec2(seed * 17.3, seed * 9.1);
	vec3 alb = texture(base_tex, p / tile_m).rgb;
	float rough = roughness;

	float m = 0.5 * (texture(noise_tex, sn / macro_scale).r + texture(noise_tex, sn / (macro_scale * 1.63) + 0.37).g) - 0.5;
	alb *= 1.0 + m * 2.0 * macro_amount;
	alb *= vec3(1.0 + m * macro_warm * 2.0, 1.0, 1.0 - m * macro_warm * 2.0);

	// damp / dark and dry / pale patches: posterised in 5 steps so the edges are hard pixels, not a blur
	float dn = floor(fbm(sn, patch_scale, 0.17) * 5.0) / 5.0;
	alb *= 1.0 - smoothstep(dark_threshold - 0.2, dark_threshold + 0.2, dn) * dark_strength * dark_amount;
	float ln = floor(fbm(sn, patch_scale * 1.7, 0.63) * 5.0) / 5.0;
	alb *= 1.0 + smoothstep(light_threshold - 0.2, light_threshold + 0.2, ln) * light_strength * light_amount;

	// grass blades: short vertical strokes rooted in hashed world texels, denser or thinner by a world noise, so no
	// tile of blades repeats. Thinned out in bare patches (see bm below, computed from the same noise).
	vec2 cell = floor(p * texels_per_m);
	float bl = 0.0;
	if (blade_strength > 0.0) {
		float tuft = fbm(sn, blade_scale, 0.29);
		float dens = blade_density * clamp(0.25 + 1.6 * tuft, 0.2, 1.8);
		float bn0 = fbm(sn, bare_scale, 0.41);
		dens *= 1.0 - step(bare_threshold - 0.06, bn0) * bare_strength * 0.8;
		for (int j = 0; j < 5; j++) {
			vec2 rc = cell + vec2(0.0, float(j) - 0.0);
			float hr = hash12(rc + seed * 31.7);
			if (hr < dens && float(j) < 1.0 + floor(hash12(rc + 17.0 + seed) * blade_len)) {
				float hc = hash12(rc + 43.0 + seed);
				bl = hc < blade_dark_chance ? -blade_dark : blade_light * (0.5 + hc);
				break;
			}
		}
		alb *= 1.0 + bl * blade_strength;
	}

	// bare patches: ragged edge from per-texel jitter
	float jit = (hash12(floor(p * texels_per_m) + 5.0) - 0.5) * 0.06;
	float bn = fbm(sn, bare_scale, 0.41) + jit;
	float bm = step(bare_threshold, bn) * bare_strength;
	alb = mix(alb, bare_color.rgb * (0.9 + 0.2 * hash12(floor(p * texels_per_m) + 9.0)), bm);

	// wet spots: darker and glossier, hard edge
	float wn = fbm(sn, wet_scale, 0.83) + jit * 0.5;
	float wm = step(wet_threshold, wn) * wet_strength;
	alb *= 1.0 - wm * wet_dark;
	rough += wet_roughness * wm;

	// per-texel speckle so even a flat area has no regular pixel pattern
	float sp = hash12(floor(p * texels_per_m) + 71.0);
	alb *= 1.0 + (sp < speckle_chance ? (hash12(floor(p * texels_per_m) + 3.0) - 0.5) * 2.0 * speckle : 0.0);

	ALBEDO = alb;
	ROUGHNESS = clamp(rough, 0.3, 1.0);
	METALLIC = 0.0;
	SPECULAR = specular;
}
