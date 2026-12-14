// Wear layers (#481, docs/STYLE_UNIFICATION_PLAN.md 3a): a calm base texture mapped in WORLD space (own triplanar, so bricks lie
// horizontal on every vertical face; no UVs needed, depot 6 meshes are merged) plus dirt added BY POSITION, never painted in the tile:
//   1. macro variation (slow world noise, so a long wall never shows the tile repeating),
//   2. grime (darker band from the floor up, ragged upper edge),
//   3. streaks (soft vertical runs, sparse),
//   4. character (#492, depot 6 only): soot / oil / paint from a world map that says what each building is. The map and
//      its switch are GLOBAL uniforms set by scripts/depot6/depot6_character.gd; every other place keeps place_char_on = 0.
// Dirt noise comes from one small shared noise texture (RGB = three different noises) instead of procedural noise: cheap.
// All numbers are uniforms, baked from data/wear_layers.json by tools/bake_layer_bases.gd.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D base_tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform bool use_uv = false;  // atlas props (#499): base colour from the mesh UVs; the world noise below still applies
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
uniform float prop_grime_height = 0.12;  // atlas props (use_uv): a low band only, the picture carries the rest
uniform float prop_grime_strength = 0.35;
uniform vec3 grime_tint = vec3(0.46, 0.42, 0.40);
uniform float streak_scale = 0.55;
uniform float streak_stretch = 10.0;
uniform float streak_density = 0.18;
uniform float streak_strength = 0.16;

// Character map (#492). R soot, G oil, B paint, A indoor. Sampled char_step metres to the side the face looks at, so the outside of a
// wall reads the outdoor texel and its inside face reads the building's.
global uniform sampler2D place_char_map;
global uniform vec4 place_char_rect;
global uniform float place_char_on;
uniform float char_step = 0.75;
uniform float soot_start = 1.2;
uniform float soot_full = 5.0;
uniform float soot_strength = 0.8;
uniform float soot_floor = 0.3;
uniform vec4 soot_tint : source_color = vec4(0.18, 0.16, 0.15, 1.0);
uniform float oil_gain = 1.3;
uniform float oil_wall_h = 0.4;
uniform float oil_strength = 0.6;
uniform vec4 oil_tint : source_color = vec4(0.16, 0.15, 0.15, 1.0);
uniform float oil_rough_drop = 0.25;
uniform float paint_lo = 1.0;
uniform float paint_hi = 4.0;
uniform float paint_strength = 0.5;
uniform float paint_speckle = 0.45;
uniform float paint_drip = 0.7;
uniform vec4 paint_a : source_color = vec4(0.25, 0.35, 0.29, 1.0);
uniform vec4 paint_b : source_color = vec4(0.43, 0.23, 0.17, 1.0);
uniform float rain_strength = 0.3;
uniform float rain_start = 0.5;
uniform float rain_full = 3.0;
uniform float plinth_h = 0.5;
uniform float plinth_strength = 0.5;
uniform vec3 plinth_tint = vec3(0.55, 0.58, 0.55);
uniform float moss_h = 1.4;
uniform float moss_strength = 0.55;
uniform vec4 moss_color : source_color = vec4(0.31, 0.35, 0.23, 1.0);

varying vec3 w_pos;
varying vec3 w_nrm;
varying vec2 v_uv;

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_uv = UV;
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
	vec3 alb = use_uv ? texture(base_tex, v_uv).rgb : texture(base_tex, uv / tile_m).rgb;

	// 1. macro: two samples at unrelated scales never line up, so the repeat is far longer than either
	vec2 mp = w_pos.xz + vec2(w_pos.y * 1.3, w_pos.y * 0.7);
	float m = 0.5 * (texture(noise_tex, mp / macro_scale).r + texture(noise_tex, mp / (macro_scale * 1.63) + 0.37).r) - 0.5;
	if (!use_uv) {
		alb *= 1.0 + m * 2.0 * macro_amount;
		alb *= vec3(1.0 + m * macro_warm * 2.0, 1.0, 1.0 - m * macro_warm * 2.0);
	}

	// Vertical faces only: grime and streaks fade out as the normal turns up/down (floors, roofs, earth keep just the macro patches).
	float vert = 1.0 - smoothstep(0.35, 0.7, a.y);
	if (vert > 0.0) {
		// 2. grime: dark band from the floor, upper edge wobbles with a noise along the wall
		float h = w_pos.y - floor_y;
		float edge = (use_uv ? prop_grime_height : grime_height) * (1.0 + (texture(noise_tex, vec2(uv.x / 3.1, 0.31)).g - 0.5) * 2.0 * grime_noise);
		float g = (1.0 - smoothstep(edge * 0.55, edge, h)) * (use_uv ? prop_grime_strength : grime_strength);
		alb = mix(alb, alb * grime_tint, g * vert);
		// 3. streaks: noise stretched along Y, thresholded so only a few soft runs stay; fades near the floor (grime owns it)
		float s = texture(noise_tex, vec2(uv.x / (streak_scale * 8.0), uv.y / (streak_scale * 8.0 * streak_stretch))).b;
		float sm = smoothstep(1.0 - streak_density - 0.2, 1.0 - streak_density + 0.1, s);
		alb *= 1.0 - streak_strength * sm * smoothstep(0.2, 1.2, h) * vert;
	}
	float rough = roughness;
	if (place_char_on > 0.5) {
		bool up = w_nrm.y > 0.5;
		bool down = w_nrm.y < -0.5;
		bool wall = !top;
		float h = w_pos.y - floor_y;
		vec2 sp = w_pos.xz + (top ? vec2(0.0) : w_nrm.xz * char_step);
		vec2 q = (sp - place_char_rect.xy) * place_char_rect.zw;
		// roofs (up faces well above the floor) and anything off the map stay as they are
		if (q.x > 0.0 && q.y > 0.0 && q.x < 1.0 && q.y < 1.0 && (wall || down || (up && h < 0.6))) {
			vec4 c = textureLod(place_char_map, q, 0.0);
			float n1 = texture(noise_tex, uv / 3.7 + 0.13).r;
			float n2 = texture(noise_tex, uv / 1.9 + 0.57).g;
			float n3 = texture(noise_tex, uv / 0.9 + 0.31).b;
			// soot: grows from the roof down (ceilings fully, walls from soot_start up to soot_full), broken by noise
			float topw = down ? 1.0 : (wall ? smoothstep(soot_start, soot_full, h) : soot_floor);
			float soot = clamp(c.r * mix(0.3, 1.0, topw) * (0.55 + 0.9 * n1), 0.0, 1.0);
			alb = mix(alb, soot_tint.rgb, soot * soot_strength);
			// oil: blotchy stains on floors, only the lowest handful of centimetres on walls; a little less rough, never glossy
			float oil = smoothstep(0.3, 0.7, c.g * oil_gain * (0.4 + 1.2 * n2));
			if (wall) {
				oil *= 1.0 - smoothstep(0.5 * oil_wall_h, oil_wall_h * (0.7 + 0.6 * n3), h);
			} else if (down) {
				oil = 0.0;
			}
			alb = mix(alb, oil_tint.rgb, oil * oil_strength);
			rough -= oil * oil_rough_drop;
			// paint overspray: a dusty haze at wagon height with fine speckle; drips on the floor
			// the two wagon colours blend softly over metres (no hard border between a green and a red patch)
			vec3 pcol = mix(paint_a.rgb, paint_b.rgb, smoothstep(0.3, 0.7, texture(noise_tex, uv / 9.0 + 0.8).r));
			if (wall) {
				float band = smoothstep(paint_lo - 0.5, paint_lo + 0.5, h) * (1.0 - smoothstep(paint_hi - 0.5, paint_hi + 0.8, h));
				// fine mist dots (a few cm), soft-edged: hard big dots read as peeling rust, not spray
				float spk = smoothstep(0.78, 0.9, texture(noise_tex, uv * 7.0).b);
				alb = mix(alb, pcol, clamp(c.b * band * ((0.3 + 0.9 * n2) * paint_strength + spk * paint_speckle), 0.0, 0.9));
			} else if (up) {
				float drip = smoothstep(0.78, 0.84, texture(noise_tex, uv * 1.3 + 0.2).g);
				alb = mix(alb, pcol, c.b * drip * paint_drip);
			}
			// outdoors (wall faces looking at an unroofed texel): rain streaks from high up, a damp plinth, moss on north faces
			if (wall) {
				float outw = 1.0 - smoothstep(0.35, 0.65, c.a);
				float rs = smoothstep(0.55, 0.8, texture(noise_tex, vec2(uv.x / 3.0, uv.y / 30.0) + 0.21).r);
				alb *= 1.0 - rain_strength * rs * smoothstep(rain_start, rain_full, h) * outw;
				float damp = 1.0 - smoothstep(0.5 * plinth_h, plinth_h * (0.7 + 0.6 * n3), h);
				alb = mix(alb, alb * plinth_tint, damp * plinth_strength * outw);
				float north = smoothstep(0.3, 0.9, w_nrm.z);
				float mpatch = smoothstep(0.55, 0.75, 0.6 * texture(noise_tex, uv / 1.4 + 0.9).r + 0.4 * n1);
				float low = 1.0 - smoothstep(0.15 * moss_h, moss_h * (0.6 + 0.8 * n2), h);
				alb = mix(alb, moss_color.rgb * (0.85 + 0.3 * n3), mpatch * low * north * moss_strength * outw);
			}
		}
	}
	ALBEDO = alb;
	ROUGHNESS = rough;
	METALLIC = 0.0;
	SPECULAR = specular;
}
