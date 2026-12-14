// Wear layers (#481, docs/STYLE_UNIFICATION_PLAN.md 3a): a calm base texture mapped in WORLD space (own triplanar, so bricks lie
// horizontal on every vertical face; no UVs needed, depot 6 meshes are merged) plus dirt added BY POSITION, never painted in the tile:
//   1. macro variation (slow world noise, so a long wall never shows the tile repeating),
//   2. grime (darker band from the floor up, ragged upper edge),
//   3. streaks (soft vertical runs, sparse).
// Dirt noise comes from one small shared noise texture (RGB = three different noises) instead of procedural noise: cheap.
// All numbers are uniforms, baked from data/wear_layers.json by tools/bake_layer_bases.gd.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D base_tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float tile_m = 2.0;
uniform float roughness = 0.9;
uniform float specular = 0.2;
uniform float floor_y = 0.0;
uniform float macro_scale = 7.3;
uniform float macro_amount = 0.08;
uniform float macro_warm = 0.05;
uniform float grime_height = 0.6;
uniform float grime_noise = 0.35;
uniform float grime_strength = 0.7;
uniform vec3 grime_tint = vec3(0.46, 0.42, 0.40);
uniform float streak_scale = 0.55;
uniform float streak_stretch = 10.0;
uniform float streak_density = 0.18;
uniform float streak_strength = 0.16;

varying vec3 w_pos;
varying vec3 w_nrm;

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 a = abs(w_nrm);
	bool top = a.y > max(a.x, a.z);
	// Face coordinates in metres: u runs along the wall, v is up (so bricks are horizontal).
	vec2 uv;
	if (top) {
		uv = w_pos.xz;
	} else if (a.x > a.z) {
		uv = vec2(w_pos.z, -w_pos.y);
	} else {
		uv = vec2(w_pos.x, -w_pos.y);
	}
	vec3 alb = texture(base_tex, uv / tile_m).rgb;

	// 1. macro: two samples at unrelated scales never line up, so the repeat is far longer than either
	vec2 mp = w_pos.xz + vec2(w_pos.y * 1.3, w_pos.y * 0.7);
	float m = 0.5 * (texture(noise_tex, mp / macro_scale).r + texture(noise_tex, mp / (macro_scale * 1.63) + 0.37).r) - 0.5;
	alb *= 1.0 + m * 2.0 * macro_amount;
	alb *= vec3(1.0 + m * macro_warm * 2.0, 1.0, 1.0 - m * macro_warm * 2.0);

	// Vertical faces only: grime and streaks fade out as the normal turns up/down (floors, roofs, earth keep just the macro patches).
	float vert = 1.0 - smoothstep(0.35, 0.7, a.y);
	if (vert > 0.0) {
		// 2. grime: dark band from the floor, upper edge wobbles with a noise along the wall
		float h = w_pos.y - floor_y;
		float edge = grime_height * (1.0 + (texture(noise_tex, vec2(uv.x / 3.1, 0.31)).g - 0.5) * 2.0 * grime_noise);
		float g = (1.0 - smoothstep(edge * 0.55, edge, h)) * grime_strength;
		alb = mix(alb, alb * grime_tint, g * vert);
		// 3. streaks: noise stretched along Y, thresholded so only a few soft runs stay; fades near the floor (grime owns it)
		float s = texture(noise_tex, vec2(uv.x / (streak_scale * 8.0), uv.y / (streak_scale * 8.0 * streak_stretch))).b;
		float sm = smoothstep(1.0 - streak_density - 0.2, 1.0 - streak_density + 0.1, s);
		alb *= 1.0 - streak_strength * sm * smoothstep(0.2, 1.2, h) * vert;
	}
	ALBEDO = alb;
	ROUGHNESS = roughness;
	METALLIC = 0.0;
	SPECULAR = specular;
}
