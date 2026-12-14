// Hall floor wear (#488): a calm poured-concrete tile mapped in WORLD space plus the dirt added BY POSITION, so the
// stains differ everywhere and nothing repeats every 4 m. Layers: macro tone, dust drifts, worn patches (aggregate
// speckle), faded oil, rust run-off (sparse, from a cell grid), faint soot. Stain coordinates are snapped to the texel
// grid (40 px/m) so their edges are hard pixels like the tile. All numbers are uniforms, written by tools/bake_js_ground.gd
// from data/wear_layers.json ("floor"); `wear` (0.5 / 1 / 1.6) scales every strength for the light/base/heavy grime steps.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D base_tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float tile_m = 4.0;
uniform float texels_per_m = 40.0;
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
uniform float oil_scale = 15.0;
uniform float oil_threshold = 0.63;
uniform float oil_soft = 0.12;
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

varying vec3 w_pos;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 xz = w_pos.xz;
	vec2 sn = floor(xz * texels_per_m) / texels_per_m; // texel grid: hard stain edges
	vec3 alb = texture(base_tex, xz / tile_m).rgb;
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

	// d. old faded oil: brownish darkening, a slightly darker ring at the edge
	float on = texture(noise_tex, sn / oil_scale + vec2(0.13, 0.71)).b;
	float oth = oil_threshold - 0.04 * (wear - 1.0);
	float om = smoothstep(oth, oth + oil_soft, on);
	float ring = smoothstep(oth, oth + oil_soft * 0.35, on) * (1.0 - smoothstep(oth + oil_soft * 0.35, oth + oil_soft * 0.8, on));
	vec3 oc = oil_color.rgb * vec3(1.05, 0.98, 0.9);
	alb = mix(alb, oc, om * oil_strength * min(wear, 1.3));
	alb *= 1.0 - ring * oil_ring * 0.3 * wear;
	rough += oil_roughness * om;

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
		float streak = (t > 0.0 && t < len && perp < rust_streak_width_m * ft) ? ft : 0.0;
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
