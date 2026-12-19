// Hall floor wear (#488): a calm poured-concrete tile mapped in WORLD space plus the dirt added BY POSITION, so the
// stains differ everywhere and nothing repeats every 4 m. Layers: macro tone, dust drifts, worn patches (aggregate
// speckle), faded oil, rust run-off (sparse, from a cell grid), faint soot. Stain coordinates are snapped to the texel
// grid (40 px/m) so their edges are hard pixels like the tile. All numbers are uniforms, written by tools/bake_js_ground.gd
// from data/wear_layers.json ("floor"); #616: `proc` = 1 swaps the repeating tile for a procedural slab floor (proc_base.gdshaderinc); `wear` (0.5 / 1 / 1.6) scales every strength for the light/base/heavy grime steps.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D base_tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float tile_m = 4.0;
uniform float texels_per_m = 40.0;
#include "res://shaders/proc_base.gdshaderinc"
uniform float slab_w = 5.0;       // proc: slab grid of the hall floor, metres
uniform float slab_d = 5.0;
uniform float slab_joint = 0.35;  // joint darkness
uniform float slab_crack_chance = 0.4;
uniform float wear = 1.0;
uniform float roughness = 0.9;
uniform float specular = 0.2;
uniform float macro_scale = 9.0;
uniform float macro_amount = 0.07;
uniform float macro_warm = 0.03;
uniform float dust_scale = 26.0;
uniform float dust_threshold = 0.5;
uniform float dust_soft = 0.22;
uniform float dust_strength = 0.35;
uniform vec4 dust_color : source_color = vec4(0.55, 0.54, 0.5, 1.0);
uniform float dust_roughness = 0.05;
uniform float worn_scale = 11.0;
uniform float worn_threshold = 0.62;
uniform float worn_soft = 0.08;
uniform float worn_speckle = 0.2;
uniform float oil_cell_m = 4.0;
uniform float oil_chance = 0.3;
uniform float oil_min_m = 0.4;
uniform float oil_max_m = 1.1;
uniform float oil_wobble = 0.25;
uniform float oil_soft = 0.35;
uniform float oil_strength = 0.45;
uniform vec4 oil_color : source_color = vec4(0.24, 0.24, 0.23, 1.0);
uniform float oil_ring = 0.25;
uniform float oil_roughness = -0.08;
uniform float rust_cell_m = 3.0;
uniform float rust_chance = 0.25;
uniform float rust_blob_m = 0.18;
uniform float rust_streak_min = 0.3;
uniform float rust_streak_max = 1.2;
uniform float rust_streak_width_m = 0.1;
uniform float rust_strength = 0.5;
uniform vec4 rust_color : source_color = vec4(0.35, 0.23, 0.15, 1.0);
uniform vec4 rust_bright_color : source_color = vec4(0.53, 0.32, 0.17, 1.0);
uniform float soot_scale = 5.0;
uniform float soot_strength = 0.12;
uniform vec4 soot_color : source_color = vec4(0.1, 0.1, 0.09, 1.0);

uniform float eroded_scale = 5.0;
uniform float eroded_threshold = 0.5;
uniform float eroded_soft = 0.05;
uniform float eroded_dark = 0.3;
uniform float eroded_stone = 0.55;
uniform float eroded_pit = 0.5;
uniform float eroded_stone_chance = 0.22;
uniform float eroded_pit_chance = 0.2;
uniform float eroded_lip = 0.5;
uniform float eroded_lip_width = 0.035;
uniform float eroded_roughness = 0.1;
uniform vec4 eroded_stone_color : source_color = vec4(0.56, 0.55, 0.52, 1.0);
uniform vec4 eroded_pit_color : source_color = vec4(0.24, 0.24, 0.23, 1.0);
uniform vec4 eroded_lip_color : source_color = vec4(0.64, 0.63, 0.6, 1.0);
uniform float wash_scale = 14.0;
uniform float wash_strength = 0.5;
uniform float wash_rust = 0.35;
uniform vec4 wash_color : source_color = vec4(0.36, 0.33, 0.26, 1.0);
uniform vec4 wash_rust_color : source_color = vec4(0.35, 0.23, 0.15, 1.0);

varying vec3 w_pos;

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 xz = w_pos.xz;
	vec2 sn = floor(xz * texels_per_m) / texels_per_m; // texel grid: hard stain edges
	vec3 alb;
	if (proc > 0.5) {
		// poured slabs on a world grid: calm 3-octave concrete, tone per slab, real joints, a crack in some slabs
		float sdd = seed * 31.7;
		vec2 slab = floor(xz / vec2(slab_w, slab_d));
		vec2 pp = floor(xz * texels_per_m);
		alb = proc_plain(xz) * (1.0 + (hash12(slab + sdd) - 0.5) * 2.0 * pb_tone_var);
		vec2 loc = pp - slab * vec2(slab_w, slab_d) * texels_per_m;   // texels from the slab corner
		vec2 far = vec2(slab_w, slab_d) * texels_per_m - loc;
		float jd = 0.0;
		float jl = 0.0;
		if (loc.x < 1.0 || loc.y < 1.0) jd = 1.0;
		else if (loc.x < 2.0 || loc.y < 2.0) jl = 1.0;
		alb *= 1.0 - jd * slab_joint;
		alb *= 1.0 + jl * 0.05;
		// crack: a wandering line through the slab, only in some slabs, one to two texels wide, ends inside the slab
		if (hash12(slab + sdd + 7.0) < slab_crack_chance) {
			vec2 cm = loc / texels_per_m;
			vec2 c0 = vec2(slab_w, slab_d) * vec2(0.25 + 0.5 * hash12(slab + sdd + 11.0), 0.25 + 0.5 * hash12(slab + sdd + 13.0));
			float ang = hash12(slab + sdd + 17.0) * 3.14159;
			vec2 dir = vec2(cos(ang), sin(ang));
			vec2 dq = cm - c0;
			float t = dot(dq, dir);
			float perp = dot(dq, vec2(-dir.y, dir.x)) + (vnoise(vec2(t * 5.0, hash12(slab + sdd + 19.0) * 40.0)) - 0.5) * 0.3;
			float clen = (0.6 + 1.6 * hash12(slab + sdd + 23.0));
			float ft = clamp(1.0 - abs(t) / clen, 0.0, 1.0);
			if (abs(t) < clen && abs(perp) < (0.5 + 0.6 * ft) / texels_per_m) alb *= 0.55;
		}
	} else {
		alb = texture(base_tex, xz / tile_m).rgb;
	}
	float rough = roughness;

	// a. macro tone: two samples at unrelated scales never line up
	float m = 0.5 * (texture(noise_tex, xz / macro_scale).r + texture(noise_tex, xz / (macro_scale * 1.63) + 0.37).g) - 0.5;
	alb *= 1.0 + m * 2.0 * macro_amount * wear;
	alb *= vec3(1.0 + m * macro_warm * 2.0, 1.0, 1.0 - m * macro_warm * 2.0);

	// b. dust: wide pale drifts
	float dn = 0.6 * texture(noise_tex, sn / dust_scale).r + 0.4 * texture(noise_tex, sn / (dust_scale * 0.43) + 0.2).g;
	float dm = smoothstep(dust_threshold - dust_soft, dust_threshold + dust_soft, dn) * clamp(dust_strength * wear, 0.0, 0.6);
	alb = mix(alb, dust_color.rgb, dm);
	rough += dust_roughness * dm / max(dust_strength, 0.01);

	// c. worn patches: the top skin is gone, aggregate speckle shows inside
	float wn = texture(noise_tex, sn / worn_scale + 0.5).g;
	float wm = smoothstep(worn_threshold - worn_soft * (2.0 - clamp(wear, 0.5, 1.6)), worn_threshold + worn_soft, wn);
	float sp = hash12(floor(xz * texels_per_m));
	alb *= 1.0 + wm * (sp - 0.5) * 2.0 * worn_speckle * (0.6 + 0.4 * wear);

	// c2. eroded skin (the photo's look): big ragged areas, darker, full of exposed aggregate; calmer intact skin between.
	// Domain-warped noise on the texel grid gives the ragged edge; a thin pale lip sits on the skin side of it.
	vec2 wp = sn + (vec2(texture(noise_tex, sn / 1.3).r, texture(noise_tex, sn / 1.3 + 0.5).g) - 0.5) * 0.5;
	// three incommensurate periods on rotated axes: the 4 m noise texture's own repeat never lines up
	vec2 rp = vec2(wp.x * 0.8 - wp.y * 0.6, wp.x * 0.6 + wp.y * 0.8);
	float en = 0.45 * texture(noise_tex, wp / (eroded_scale * 1.47) + 0.21).r + 0.35 * texture(noise_tex, rp / (eroded_scale * 2.31) + 0.64).g + 0.2 * texture(noise_tex, wp / (eroded_scale * 0.53) + 0.9).b;
	float thr = eroded_threshold - (wear - 1.0) * 0.12; // heavier grime = more eroded
	float em = step(thr, en);
	float lip = (1.0 - em) * step(thr - eroded_lip_width, en) * eroded_lip; // thin pale skin edge
	float spe = hash12(floor(xz * texels_per_m) + 91.0);
	float spf = hash12(floor(xz * texels_per_m) + 57.0);
	float cl = hash12(floor(xz * texels_per_m * 0.5) + 13.0); // 2 px clusters
	alb *= mix(1.0, 1.0 - eroded_dark, em);
	float stone = em * step(1.0 - eroded_stone_chance, mix(spe, cl, 0.5));
	float pit = em * step(spf, eroded_pit_chance) * (1.0 - stone);
	alb = mix(alb, eroded_stone_color.rgb * (0.8 + 0.4 * spf), stone * eroded_stone);
	alb = mix(alb, eroded_pit_color.rgb, pit * eroded_pit);
	alb = mix(alb, eroded_lip_color.rgb, lip * 0.6);
	rough += eroded_roughness * em;

	// c3. warm discolouration wash: low-frequency brown / rust-grey mottling soaked into everything
	float wn1 = texture(noise_tex, sn / wash_scale + 0.13).b;
	float wn2 = texture(noise_tex, sn / (wash_scale * 0.45) + 0.71).r;
	vec2 wr = vec2(sn.x * 0.6 + sn.y * 0.8, sn.y * 0.6 - sn.x * 0.8);
	float wv = 0.5 * texture(noise_tex, wr / (wash_scale * 1.7) + 0.13).b + 0.3 * texture(noise_tex, sn / (wash_scale * 1.13) + 0.71).r + 0.2 * texture(noise_tex, wr / (wash_scale * 0.43)).g;
	wv = floor(wv * 7.0) / 7.0; // posterised: hard tone steps, not a smooth blur
	float wsh = smoothstep(0.42, 0.62, wv) * clamp(wash_strength * wear, 0.0, 0.8);
	alb = mix(alb, wash_color.rgb, wsh);
	alb = mix(alb, wash_rust_color.rgb, smoothstep(0.58, 0.75, wv) * wash_rust * clamp(wear, 0.0, 1.3));

	// d. old faded oil: single stains from a cell grid (a noisy ellipse), soft edge, a slightly darker ring
	vec2 oc_cell = floor(sn / oil_cell_m);
	if (hash12(oc_cell + 23.0) < oil_chance * wear) {
		vec2 opt = (oc_cell + vec2(0.35 + 0.3 * hash12(oc_cell + 29.0), 0.35 + 0.3 * hash12(oc_cell + 31.0))) * oil_cell_m;
		float oa = hash12(oc_cell + 37.0) * 3.14159;
		float orx = mix(oil_min_m, oil_max_m, hash12(oc_cell + 41.0));
		float ory = orx * (0.55 + 0.4 * hash12(oc_cell + 43.0));
		vec2 oq = sn - opt;
		oq = vec2(dot(oq, vec2(cos(oa), sin(oa))) / orx, dot(oq, vec2(-sin(oa), cos(oa))) / ory);
		float od = length(oq) + (texture(noise_tex, sn / 1.7 + oc_cell * 0.13).r - 0.5) * 2.0 * oil_wobble;
		float om = 1.0 - smoothstep(1.0 - oil_soft, 1.0, od);
		float ring = smoothstep(0.7, 0.85, od) * (1.0 - smoothstep(0.85, 1.0, od));
		vec3 ocol = oil_color.rgb * vec3(1.05, 0.98, 0.9);
		float fade = 0.75 + 0.25 * hash12(oc_cell + 47.0); // older stains are paler
		alb = mix(alb, ocol, om * oil_strength * fade * min(wear, 1.3));
		alb *= 1.0 - ring * oil_ring * 0.4;
		rough += oil_roughness * om;
	}

	// e. rust run-off: sparse, one blob + a tapering streak per lucky cell
	vec2 cell = floor(sn / rust_cell_m);
	float h0 = hash12(cell + 11.0);
	if (h0 < rust_chance * wear) {
		vec2 pt = (cell + vec2(0.4 + 0.2 * hash12(cell + 3.0), 0.4 + 0.2 * hash12(cell + 5.0))) * rust_cell_m;
		float ang = hash12(cell + 7.0) * 6.2831853;
		vec2 dir = vec2(cos(ang), sin(ang));
		float len = mix(rust_streak_min, rust_streak_max, hash12(cell + 9.0));
		vec2 q = sn - pt;
		float t = dot(q, dir);
		float perp = abs(dot(q, vec2(-dir.y, dir.x)));
		float ft = 1.0 - t / len;
		float streak = (t > 0.0 && t < len && perp < rust_streak_width_m * (0.4 + 0.6 * ft)) ? 0.4 + 0.6 * ft : 0.0;
		float blob = length(q) < rust_blob_m * (0.7 + 0.6 * hash12(cell + 13.0)) ? 1.0 : 0.0;
		float ra = max(blob, streak * 0.8);
		vec3 rc = hash12(cell + 17.0) < 0.6 ? rust_color.rgb : rust_bright_color.rgb;
		alb = mix(alb, rc, ra * clamp(rust_strength * (0.8 + 0.3 * hash12(cell + 19.0)), 0.0, 0.7));
	}

	// f. faint soot / tyre streaks, stretched along X
	float sn2 = texture(noise_tex, vec2(sn.x / (soot_scale * 4.0), sn.y / soot_scale) + 0.6).r;
	alb = mix(alb, soot_color.rgb, smoothstep(0.7, 0.85, sn2) * soot_strength * wear);

	ALBEDO = alb;
	ROUGHNESS = clamp(rough, 0.3, 1.0);
	METALLIC = 0.0;
	SPECULAR = specular;
}
