// Depot 6 brick walls as ONE building (#501): a calm brick tile mapped in WORLD space (bricks horizontal on every vertical face)
// plus all the dirt added BY POSITION, so nothing repeats every 6.6 m. Layers: per-brick tone from the world brick cell,
// per-building tone shift, big slow soot/damp blotches, a ragged grime band from the ground up, rain streaks running down
// from the top of the wall (sparse, from a cell grid). Stain coordinates snap to the texel grid (40 px/m): hard pixels.
// Per-vertex data from Depot6Merge (UV2): x = top of the wall (y), y = building seed 0..1. Missing data (UV2 = 0) = no streaks.
// #552: the same shader also draws PLASTER (kind 1: flaked patches with red brick under them, drawn from brick_tex) and CONCRETE
// (kind 2: formwork board lines + panel joints). Kind 0 (brick) is unchanged: every new layer is off unless its uniform is set.
// All numbers are uniforms written by tools/bake_js_bricks.gd from data/wear_layers.json ("wall"); `wear` scales every strength.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D base_tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D brick_tex : source_color, filter_nearest_mipmap, repeat_enable; // plaster flakes show this brick tile
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform int kind = 0; // 0 brick, 1 plaster, 2 concrete
uniform float brick_tile_m = 3.3;
uniform float tile_m = 6.6;
uniform float texels_per_m = 40.0;
uniform float brick_w_px = 22.0;
uniform float brick_h_px = 6.0;
uniform float wear = 1.0;
uniform float roughness = 0.9;
uniform float specular = 0.2;
uniform float brick_tone = 0.06;
uniform float brick_warm = 0.03;
uniform float building_tone = 0.05;
uniform float building_warm = 0.03;
uniform float blotch_scale = 3.5;
uniform float blotch_amount = 0.16;
uniform vec4 soot_color : source_color = vec4(0.18, 0.16, 0.15, 1.0);
uniform float damp_scale = 4.5;
uniform float damp_threshold = 0.6;
uniform float damp_strength = 0.2;
uniform vec4 damp_color : source_color = vec4(0.31, 0.35, 0.23, 1.0);
uniform float grime_height = 0.65;
uniform float grime_noise_m = 0.3;
uniform float grime_strength = 0.5;
uniform float grime_damp = 0.25;
uniform float streak_cell_m = 1.2;
uniform float streak_chance = 0.4;
uniform float streak_min_m = 0.5;
uniform float streak_max_m = 3.0;
uniform float streak_width_m = 0.09;
uniform float streak_strength = 0.3;
uniform float streak_soft = 0.7;
uniform float dust_amount = 0.2;
uniform float dust_desat = 0.2;
uniform float dust_top = 0.3;
uniform float dust_noise_scale = 11.0;
uniform float dust_noise = 0.2;
uniform vec4 streak_color : source_color = vec4(0.35, 0.22, 0.15, 1.0);
uniform float streak_tint = 0.0; // 0 = streaks are soot (brick), 1 = streak_color (rust on concrete)
uniform float flake_scale = 22.0; // plaster flakes: noise period (m; the noise has ~20 features per period, so 22 m = plates of ~0.5-1 m), threshold (area), extra at the foot, ragged edge
uniform float flake_threshold = 0.24;
uniform float flake_low = 0.07;
uniform float flake_low_m = 1.5;
uniform float flake_ragged = 0.012;
uniform float flake_detail = 0.15; // weight and period (x flake_scale) of the small noise that only roughens the plate edges
uniform float flake_detail_scale = 0.15;
uniform float flake_shadow = 0.6; // brightness of the brick texel just under a plaster edge
uniform float flake_dark = 0.82; // the exposed brick is a bit sooty
uniform float board_h_px = 7.0; // concrete formwork: board height, line strength, tone spread per board / panel, panel width range (m)
uniform float board_line = 0.1;
uniform float board_h_jitter = 0.3; // sloppy formwork: board height spread per panel (fraction), slope (px per px), line wander (px), share of missing joints
uniform float board_slope = 0.015;
uniform float board_wobble_px = 1.5;
uniform float board_skip = 0.2;
uniform float board_tone = 0.03;
uniform float panel_min_m = 1.2;
uniform float panel_max_m = 2.4;
uniform float panel_line = 0.08;
uniform float panel_tone = 0.03;
uniform vec4 dust_color : source_color = vec4(0.48, 0.47, 0.44, 1.0);

varying vec3 w_pos;
varying vec3 w_nrm;
varying vec2 w_data;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

// Plaster flaked off here? 1 = bare brick. Noise on the texel grid with a ragged texel-sized edge; more flaking low on the wall.
float flake_mask(vec2 q, float seed) {
	vec2 sp = floor(q * texels_per_m);
	vec2 p = sp / texels_per_m;
	// a few big plates, not many small dots (moodboard: weathering, never spots): one slow noise picks the plates, a weak fast one
	// only roughens their edges. lod 0: the snapped coords would pick a blurry mip
	float n = (1.0 - flake_detail) * textureLod(noise_tex, (p + vec2(seed * 41.0, 0.0)) / flake_scale, 0.0).b + flake_detail * textureLod(noise_tex, (p + vec2(seed * 17.0 + 5.0, 3.0)) / (flake_scale * flake_detail_scale), 0.0).b;
	n += (hash12(sp + 3.0) - 0.5) * flake_ragged;
	float thr = flake_threshold + flake_low * (1.0 - smoothstep(0.0, flake_low_m, q.y));
	return step(n, thr * wear);
}

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w_nrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
	w_data = UV2;
}

void fragment() {
	bool side = abs(w_nrm.y) < 0.7;
	// u = metres along the wall face, v = metres up (a top face uses plain x, z)
	float u = side ? (abs(w_nrm.x) > abs(w_nrm.z) ? w_pos.z : w_pos.x) : w_pos.x;
	float v = side ? w_pos.y : w_pos.z;
	vec2 pos = vec2(u, v);
	vec2 tex_uv = vec2(u, -v) / tile_m;
	vec3 alb = texture(base_tex, tex_uv).rgb;
	float seed = w_data.y;
	float top = w_data.x;
	vec2 sn = floor(pos * texels_per_m) / texels_per_m; // texel grid: hard stain edges

	// a. per-brick tone from the world brick cell (rows staggered half a brick like the baked tile)
	vec2 tx = floor(vec2(u, -v) * texels_per_m);
	float row = floor(tx.y / brick_h_px);
	float shift = mod(row, 2.0) * brick_w_px * 0.5;
	vec2 bc = vec2(floor((tx.x + shift) / brick_w_px), row);
	float bt = hash12(bc + 7.0 + seed * 131.0) - 0.5;
	float bw = hash12(bc + 19.0 + seed * 131.0) - 0.5;
	float near_k = 1.0 - smoothstep(1.0, 3.0, fwidth(u * texels_per_m) + fwidth(v * texels_per_m)); // far away a brick is under a pixel: no tone noise (moire)
	bt *= near_k;
	bw *= near_k;
	vec3 btone = (1.0 + bt * 2.0 * brick_tone) * vec3(1.0 + bw * 2.0 * brick_warm, 1.0, 1.0 - bw * 2.0 * brick_warm);
	if (kind == 0) {
		alb *= btone;
	}

	// b. one tone for a whole building, a bit different between buildings
	float bs = seed - 0.5;
	alb *= (1.0 + bs * 2.0 * building_tone) * vec3(1.0 + bs * 2.0 * building_warm, 1.0, 1.0 - bs * 2.0 * building_warm);

	if (side && kind == 1) {
		// plaster: bare red brick where the whitewash flaked off, darker rim of plaster thickness on the edge facing up
		vec3 br = texture(brick_tex, vec2(u, -v) / brick_tile_m).rgb * btone * flake_dark;
		float fm = flake_mask(pos, seed);
		float above = flake_mask(pos + vec2(0.0, 1.0 / texels_per_m), seed);
		br *= mix(1.0, flake_shadow, (1.0 - above) * fm);
		alb = mix(alb, br, fm * near_k + fm * (1.0 - near_k) * 0.5);
	}
	if (side && kind == 2) {
		// concrete: formwork boards and vertical panel joints, set up by a sloppy crew: every form panel (one lift of ~6 boards
		// high, 1.2-2.4 m wide) has its own board height, a slight slope and a vertical shift, so the lines never meet across a
		// joint; the lines wander a pixel or two and some joints are missing (boards butted tight). A tone per board and per panel.
		float ty = floor(v * texels_per_m);
		float tx = floor(u * texels_per_m);
		float lift = floor(ty / (board_h_px * 6.0));
		float pw = mix(panel_min_m, panel_max_m, hash12(vec2(lift, seed * 53.0) + 9.0)) * texels_per_m;
		float po = hash12(vec2(lift, seed * 53.0) + 21.0) * pw;
		float tu = tx + po;
		float pidx = floor(tu / pw);
		float px = tu - pidx * pw;
		vec2 pk = vec2(pidx, lift) + seed * 77.0;
		float bh = board_h_px * (1.0 + (hash12(pk + 4.0) - 0.5) * 2.0 * board_h_jitter);
		float slope = (hash12(pk + 6.0) - 0.5) * 2.0 * board_slope;
		float wob = (textureLod(noise_tex, vec2(tx, ty * 0.25) / (texels_per_m * 1.7) + seed * 3.1, 0.0).g - 0.5) * 2.0 * board_wobble_px;
		float yy = ty + hash12(pk + 8.0) * bh + slope * px + wob;
		float brow = floor(yy / bh);
		float by = yy - brow * bh;
		float skip = step(hash12(vec2(brow, pidx) + seed * 13.0 + 31.0), board_skip);
		float tone = (hash12(vec2(brow, pidx) + seed * 91.0 + 2.0) - 0.5) * 2.0 * board_tone;
		tone += (hash12(pk) - 0.5) * 2.0 * panel_tone;
		float ln = (by < 1.0 ? board_line * (1.0 - skip) : 0.0) + (px < 1.0 ? panel_line : 0.0);
		alb *= 1.0 + tone * near_k - ln * near_k;
	}

	// b2. even dusty film (dirty air): grey tint + slight desaturation, a bit more under the eaves, a very slow low-contrast noise
	float up = side ? clamp(1.0 - (top - v) / 5.0, 0.0, 1.0) : 1.0;
	float dnz = texture(noise_tex, (pos + vec2(seed * 29.0, 0.0)) / dust_noise_scale + 0.13).r - 0.5;
	float film = clamp(dust_amount * wear * (1.0 + dust_top * (up - 0.5) * 2.0) * (1.0 + dnz * 2.0 * dust_noise), 0.0, 0.6);
	alb = mix(alb, vec3(dot(alb, vec3(0.299, 0.587, 0.114))), dust_desat * film / max(dust_amount, 0.01));
	alb = mix(alb, dust_color.rgb, film);

	// c. large slow soot / damp blotches (two unrelated scales never line up)
	vec2 bp = pos + vec2(seed * 53.0, 0.0);
	float m = 0.5 * (texture(noise_tex, bp / blotch_scale).r + texture(noise_tex, bp / (blotch_scale * 1.7) + 0.31).g);
	alb = mix(alb, soot_color.rgb, smoothstep(0.56, 0.30, m) * blotch_amount * wear);
	float dn = texture(noise_tex, bp / damp_scale + 0.6).b;
	alb = mix(alb, damp_color.rgb, smoothstep(damp_threshold - 0.1, damp_threshold + 0.1, dn) * damp_strength * wear);

	if (side) {
		// d. grime band from the ground up with a ragged noisy top edge, a bit of green-grey damp inside it
		float edge = grime_height + (texture(noise_tex, vec2(sn.x / 1.3, 0.5) + seed).r - 0.5) * 2.0 * grime_noise_m
			+ (hash12(floor(vec2(u * texels_per_m * 0.25, 3.0))) - 0.5) * 0.03;
		float gk = 1.0 - smoothstep(edge - 0.6, edge, sn.y); // soft gradient, no hard line
		alb = mix(alb, soot_color.rgb, gk * grime_strength * wear);
		alb = mix(alb, damp_color.rgb, gk * grime_damp * smoothstep(0.35, 0.65, texture(noise_tex, sn / 2.1 + 0.2).g) * wear);

		// e. rain streaks running DOWN from the top of the wall: one lucky cell column = one streak
		vec2 cell = vec2(floor(sn.x / streak_cell_m), floor(seed * 977.0));
		float h0 = hash12(cell + 11.0);
		if (h0 < streak_chance * wear && top > 0.0) {
			float cx = (cell.x + 0.2 + 0.6 * hash12(cell + 3.0)) * streak_cell_m;
			float len = mix(streak_min_m, streak_max_m, hash12(cell + 9.0));
			float t = top - sn.y; // distance below the wall top
			float wob = (texture(noise_tex, vec2(sn.y / 1.1, cell.x * 0.37)).r - 0.5) * 0.08;
			float ft = 1.0 - t / len;
			float wd = streak_width_m * (0.5 + 0.5 * hash12(cell + 5.0)) * (0.75 + 0.25 * ft);
			float sk = (1.0 - smoothstep(wd * (1.0 - streak_soft), wd, abs(sn.x - cx - wob))) * smoothstep(0.0, 0.3, t) * smoothstep(0.0, 0.3, len - t);
			alb = mix(alb, mix(soot_color.rgb, streak_color.rgb, streak_tint), sk * streak_strength * (0.5 + 0.5 * ft) * (0.7 + 0.3 * hash12(cell + 13.0)));
		}
	}

	ALBEDO = alb;
	ROUGHNESS = roughness;
	METALLIC = 0.0;
	SPECULAR = specular;
}
