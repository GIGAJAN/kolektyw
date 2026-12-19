// Depot 6 garages and fences (#555): faded-paint sheet metal and poured concrete panels, generated from world position, the face
// direction and the object's own rect. NO tile textures: noise snapped to the 40 px/m texel grid (hard PS1 pixels).
// kind 0 = sheet-metal garage wall: STEEL_DARK + peeling PAINT_GREEN_FADED (more or less per garage), RUST from the ground up and
//   around bolt rows, streaks running down from bolts and laps, rubbed bare patches beside the door gap, faint ribs and sheet laps.
// kind 1 = fence panel / post: dirt splash from the ground (ragged), damp foot, moss low on the +Z (north) side, rain streaks from
//   the top rail, a tone shift per object so no two panels match.
// Detail is mostly DARKER than the base; nothing passes `light_cap` x the lightest palette colour of the material.
// Per-vertex data from Depot6Merge (same slots as roofs): CUSTOM0 = object rect (x0, z0, x1, z1), UV2 = (top y, door side +1 N / -1 S / 0).
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform float kind = 0.0;
uniform vec3 c_base : source_color;
uniform vec3 c_steel : source_color;
uniform vec3 c_paint : source_color;
uniform vec3 c_rust : source_color;
uniform vec3 c_rust_bright : source_color;
uniform vec3 c_moss : source_color;
uniform vec3 c_dirt : source_color;
uniform float texels_per_m = 40.0;
uniform float light_cap = 1.08;
uniform float roughness = 0.95;
uniform float specular = 0.1;
// sheet metal
uniform float rib_period = 0.075;
uniform float rib_str = 0.07;
uniform float sheet_w = 0.9;
uniform float lap_str = 0.1;
uniform float paint_cut = 0.5;
uniform float paint_bias_min = -0.22; // per garage: some almost bare, some mostly painted
uniform float paint_bias_max = 0.22;
uniform float peel_edge = 0.55; // how far (m) paint peels in from corners, top and laps
uniform float rust_rise_min = 0.35; // rust from the ground up: height (m) it reaches, min / extra
uniform float rust_rise_var = 0.7;
uniform float streak_len_min = 0.4;
uniform float streak_len_var = 1.6;
uniform float bolt_every = 0.3;
uniform float door_half = 1.2;
uniform float rub_lo = 0.85;
uniform float rub_hi = 1.3;
uniform float rub_reach = 0.55;
// concrete
uniform float dirt_h = 0.32;
uniform float dirt_var = 0.2;
uniform float damp_h = 0.12;
uniform float damp_str = 0.2;
uniform float moss_cut = 1.0;
uniform float moss_h = 0.7;
uniform float rain_len = 0.7;
uniform float rain_str = 0.14;
uniform float tone_shift = 0.12;
// #616 stage 3 (style 1; 0 = the old look): the sheet garage wall is a PAINTED wall first. The paint is one calm coat per garage
// (slow tone drift only); it chips where wear happens (corners, the eaves, sheet laps, the door gap, the foot), a few big flakes
// per garage show rusty steel, damp rises from the ground with a ragged top, and dark rain streaks run down from the roof edge.
// Before this, high-frequency peeling over the whole face read as a camouflage pattern.
uniform float style = 0.0;
uniform float chip_reach = 0.35;   // metres: how far chipping reaches in from a corner, the eaves or a lap
uniform float flake_cut = 0.8;     // big flakes: slow-noise threshold (higher = fewer)
uniform float damp_rise = 0.4;     // metres: damp from the ground, mean height
uniform float damp_dark = 0.22;
uniform float streak_chance = 0.3; // share of wall columns with a rain streak from the eaves
uniform float streak_len = 1.2;    // metres, longest streak
uniform float streak_dark = 0.22;

varying vec3 w_pos;
varying vec3 w_n;
varying flat vec4 w_rect;
varying flat vec2 w_lv;

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	w_rect = CUSTOM0;
	w_lv = UV2;
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), f.x), mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Scale a colour down (never up) until every channel is under the cap.
vec3 fit(vec3 c, vec3 cap) {
	vec3 r = cap / max(c, vec3(0.001));
	return c * min(1.0, min(r.x, min(r.y, r.z)));
}

void fragment() {
	vec3 n = normalize(w_n);
	vec3 p3 = floor(w_pos * texels_per_m) / texels_per_m; // texel grid: hard edges
	bool run_x = abs(n.z) > abs(n.x); // the face looks along Z, so the wall runs along X
	float hc = run_x ? p3.x : p3.z; // coordinate along the wall
	float y = p3.y;
	vec2 hy = vec2(hc, y);
	float grit = hash12(floor(vec2(hc, y) * texels_per_m) + 3.0);
	float seed = hash12(floor(w_rect.xy * 2.0 + 0.5) + floor(w_rect.zw * 2.0 + 0.5) * 0.37);
	float seed2 = hash12(vec2(seed * 91.0, 1.7));
	float top = w_lv.x;
	float h0 = run_x ? w_rect.x : w_rect.y;
	float h1 = run_x ? w_rect.z : w_rect.w;
	float to_top = top - y;
	ROUGHNESS = roughness;
	SPECULAR = specular;
	METALLIC = 0.0;
	vec3 cap = max(c_base, kind < 0.5 ? c_paint : c_base) * light_cap;
	vec3 col;
	if (kind < 0.5) {
		// ---------------- sheet-metal garage
		col = c_steel * (0.92 + 0.12 * vnoise(hy * 2.0 + seed * 5.0));
		if (abs(n.y) > 0.6) { // roof edge / sill: bare dark steel with rust specks
			col = mix(col, c_rust, step(0.72, vnoise(vec2(p3.x, p3.z) * 6.0 + seed * 3.0)) * 0.5);
			ALBEDO = min(col, cap);
		} else {
			float ph = fract(hc / rib_period + seed * 3.0);
			float rib = smoothstep(0.0, 0.5, ph) * (1.0 - smoothstep(0.5, 1.0, ph));
			float sx = (hc - h0) / sheet_w + 0.07 * vnoise(vec2(y * 0.5, seed * 7.0)); // laps wander a little
			float sid = floor(sx);
			float fa = fract(sx);
			float lap = step(fa * sheet_w, 0.04) * step(0.35, hash12(vec2(sid, seed * 5.0))); // some laps missing
			float sheet_tone = 0.95 + 0.08 * hash12(vec2(sid, seed * 13.0));
			float eh = min(hc - h0, h1 - hc); // distance to the corner
			float edge = min(min(eh, to_top), 1.0);
			float wob = vnoise(hy * 5.0 + seed * 9.0);
			// door gap geometry (only on the wall that has it)
			float door_w = 0.0;
			float rub = 0.0;
			float dd = 9.0;
			if (run_x && w_lv.y != 0.0) {
				float wz = w_lv.y > 0.0 ? w_rect.w : w_rect.y;
				if (abs(w_pos.z - wz) < 0.4) {
					dd = abs(hc - (w_rect.x + w_rect.z) * 0.5) - door_half; // distance from the opening's side
					door_w = 1.0 - smoothstep(0.0, rub_reach, dd + (wob - 0.5) * 0.3);
					float hh = smoothstep(rub_lo - 0.15, rub_lo, y) * (1.0 - smoothstep(rub_hi, rub_hi + 0.15, y));
					rub = door_w * hh * step(0.3, vnoise(hy * 7.0 + 2.0));
				}
			}
			if (style > 0.5) {
				// ---- paint coat: one calm tone per garage, slow drift, a little per sheet
				float fade = mix(paint_bias_min, paint_bias_max, seed2);
				vec3 pg = c_paint * (0.74 + 0.05 * vnoise(hy * 0.3 + seed2 * 7.0) + 0.3 * fade) * sheet_tone;
				vec3 paint = fit(mix(pg, vec3(dot(pg, vec3(0.333))), 0.15 + 0.3 * seed), c_paint);
				// ---- where the paint fails: chips in 2-3 texel blocks, clustered near edges
				float lapz = 1.0 - smoothstep(0.0, chip_reach * 0.5, min(fa, 1.0 - fa) * sheet_w);
				float wz = max(1.0 - smoothstep(0.0, chip_reach, edge), lapz * 0.75 * step(0.55, hash12(vec2(sid, seed * 29.0))) * (0.4 + 0.6 * vnoise(vec2(y * 1.3, sid + seed * 5.0)))); // only some laps, and only along stretches
				wz = max(wz, max(door_w, 1.0 - smoothstep(0.0, chip_reach, y)));
				vec2 cb = floor(hy * texels_per_m / 2.5);
				float cn = 0.55 * vnoise(hy * 9.0 + seed * 9.0) + 0.45 * hash12(cb + seed * 7.0);
				float bare = step(1.0 - wz * 0.75, cn);
				// a few big flakes per garage, ragged outline
				float fl = 0.75 * vnoise(hy * 0.9 + seed * 13.0) + 0.25 * vnoise(hy * 11.0 + seed * 3.0);
				bare = max(bare, step(flake_cut - 0.15 * fade, fl));
				bare = max(bare, rub);
				// bare steel is rusty, with a darker rim round each chip edge in the paint
				vec3 steel_r = mix(c_steel, fit(c_rust * (0.8 + 0.2 * vnoise(hy * 6.0 + 9.0)), cap), 0.35 + 0.45 * step(0.4, vnoise(hy * 5.0 + seed * 21.0)));
				steel_r = mix(steel_r, c_steel * 1.4, rub * 0.7);
				col = mix(paint, steel_r, bare);
				// rust running DOWN from bolts of the eaves row and from some laps (the old streak rules)
				float bi = floor(hc / bolt_every + seed * 3.0);
				float in_col = step(fract(hc / bolt_every + seed * 3.0), 0.14);
				float bolt = (step(abs(y - 0.12), 0.03) + step(abs(to_top - 0.12), 0.03)) * in_col;
				float stk = step(0.8, hash12(vec2(bi, seed * 23.0))) * in_col * step(to_top, 0.12 + streak_len_min + streak_len_var * hash12(vec2(bi, 4.0 + seed))) * step(0.12, to_top);
				col = mix(col, fit(c_rust * 0.85, cap), max(bolt * 0.7, stk * 0.55));
				// ---- rain streaks from the roof edge: dirty water, darker, thinning out downwards
				float sc = floor(hc * texels_per_m / 2.0);
				float sh = hash12(vec2(sc, seed * 17.0));
				float sl = streak_len * (0.3 + 0.7 * hash12(vec2(sc, 5.0 + seed))) * step(sh, streak_chance) * (0.6 + 0.8 * vnoise(vec2(hc * 1.5, seed * 3.0)));
				float sf = step(to_top, sl) * (1.0 - to_top / max(sl, 0.01));
				col *= 1.0 - streak_dark * step(0.15, sf) * (0.5 + 0.5 * sf);
				// ---- damp from the ground: darker foot with a ragged top, a little rust in it
				float dr = damp_rise * (0.6 + 0.8 * vnoise(vec2(hc * 1.7, seed * 11.0))) + 0.08 * (vnoise(hy * 9.0 + 3.0) - 0.5);
				float dm = step(y, dr);
				col = mix(col, fit(mix(col, c_rust, 0.25), cap), dm * step(0.6, vnoise(hy * 6.0 + seed * 5.0)));
				col *= 1.0 - damp_dark * dm * (0.6 + 0.4 * (1.0 - y / max(dr, 0.01)));
				col *= 1.0 - rib_str * (1.0 - rib);
				col *= 1.0 - lap_str * lap;
				col *= 1.0 - 0.3 * (1.0 - smoothstep(0.0, 0.08, y));
				col *= 1.0 - 0.06 * (1.0 - grit);
				ALBEDO = min(col, cap);
			} else {
			// ---- paint: a sheet's middle stays mostly intact with fine scatter; peeling is concentrated at corners, the top edge, laps and the door gap
			float big = vnoise(hy * 0.7 + seed * 13.0); // slow variation: some patches of a garage lose more paint
			float pv = 0.64 + 0.12 * big + 0.3 * (vnoise(hy * 14.0 + 5.0) - 0.5) + 0.12 * (grit - 0.5) + mix(paint_bias_min, paint_bias_max, seed2);
			pv -= 0.45 * (1.0 - smoothstep(0.0, peel_edge, edge + (vnoise(hy * 16.0 + seed * 9.0) - 0.5) * 0.3)); // peels from corners and the top edge
			pv -= 0.5 * lap + 0.3 * (1.0 - smoothstep(0.0, 0.14, min(fa, 1.0 - fa) * sheet_w + (wob - 0.5) * 0.1));
			pv -= 0.6 * door_w;
			pv -= 0.9 * rub;
			float painted = step(paint_cut, pv);
			vec3 pg = c_paint * (0.7 + 0.1 * vnoise(hy * 0.8 + seed2 * 7.0)) * sheet_tone;
			vec3 paint = fit(mix(pg, vec3(dot(pg, vec3(0.333))), 0.2), c_paint); // slightly greyer, never lighter than the palette paint
			col = mix(col, paint, painted);
			// ---- rust: from the ground up (ragged), around the bolt rows, a few short thin streaks under bolts and laps
			float rise = rust_rise_min + rust_rise_var * vnoise(vec2(hc * 2.2, seed * 17.0));
			float from_ground = 1.0 - smoothstep(0.0, rise, y + (wob - 0.5) * 0.3);
			float bolt_row = step(abs(y - 0.12), 0.03) + step(abs(to_top - 0.12), 0.03); // two bolt rows: low and under the eaves
			float bi = floor(hc / bolt_every + seed * 3.0);
			float in_col = step(fract(hc / bolt_every + seed * 3.0), 0.14);
			float bolt = bolt_row * in_col;
			// streak under a few bolts of the upper row: thin (one bolt column) and short
			float bsel = step(0.8, hash12(vec2(bi, seed * 23.0)));
			float stk = bsel * in_col * step(to_top, 0.12 + streak_len_min + streak_len_var * hash12(vec2(bi, 4.0 + seed))) * step(0.12, to_top);
			// streak under some laps, starting at a random height
			float ystart = top * (0.45 + 0.45 * hash12(vec2(sid, 8.0 + seed)));
			float lap_stk = lap * step(y, ystart) * step(ystart - streak_len_min - 0.25 * streak_len_var, y) * step(0.5, hash12(vec2(sid, 6.0 + seed)));
			float rn = vnoise(hy * 8.0 + seed * 4.0);
			float rusty = from_ground * step(0.35, rn + 0.4 * from_ground);
			rusty = max(rusty, max(stk * 0.7, lap_stk * 0.6));
			rusty = max(rusty, bolt * 0.8);
			// bare steel fleck-rusts a little; painted metal keeps its paint
			rusty = max(rusty, (1.0 - painted) * step(0.7, vnoise(hy * 14.0 + seed * 21.0)) * 0.5);
			rusty *= 1.0 - 0.6 * rub; // rubbed bare metal stays grey
			vec3 rc = c_rust * (0.85 + 0.15 * vnoise(hy * 6.0 + 9.0));
			col = mix(col, fit(rc, cap), rusty * 0.75);
			// rubbed patch: bare, slightly lighter steel
			col = mix(col, c_steel * 1.5, rub * 0.7);
			col *= 1.0 - rib_str * (1.0 - rib); // ribs
			col *= 1.0 - lap_str * lap;
			col *= 1.0 - 0.3 * (1.0 - smoothstep(0.0, 0.08, y)); // dark foot
			col *= 1.0 - 0.08 * (1.0 - grit);
			ALBEDO = min(col, cap);
			}
		}
	} else {
		// ---------------- concrete fence panel / post
		float tone = 1.0 - tone_shift * 0.5 + tone_shift * seed;
		col = c_base * tone * (0.94 + 0.1 * vnoise(hy * 1.3 + seed * 9.0));
		if (n.y > 0.6) { // top of a rail or post: dusty, a little moss
			col = mix(col, c_dirt, 0.18 * step(0.5, vnoise(vec2(p3.x, p3.z) * 5.0)));
			ALBEDO = min(col, cap);
		} else {
			// splash and dirt from the ground, ragged edge on the texel grid
			float dh = dirt_h + dirt_var * vnoise(vec2(hc * 7.0, seed * 3.0)) + 0.12 * (grit - 0.5);
			float dirty = step(y, dh);
			col = mix(col, fit(c_dirt, cap), dirty * 0.5 * (0.7 + 0.3 * vnoise(hy * 6.0 + 1.0)));
			// wet dark foot
			float foot = damp_h * (0.6 + 0.8 * vnoise(vec2(hc * 5.0, 7.0 + seed * 3.0)));
			col *= 1.0 - damp_str * step(y, foot);
			// moss, low and on the +Z side
			float north = smoothstep(-0.1, 0.5, n.z);
			float mm = 0.6 * vnoise(hy * 3.0 + seed * 9.0) + 0.3 * vnoise(hy * 8.0 + 4.0) + 0.1 * grit;
			float mv = mm + 0.4 * north - 0.5 * (y / moss_h) + 0.15;
			if (mv > moss_cut && y < moss_h) {
				col = mix(col, fit(c_moss, cap), 0.8);
			}
			// rain streaks running down from the top rail
			float rl = rain_len * (0.5 + 1.1 * vnoise(vec2(hc * 6.0, seed * 11.0)));
			float rs = step(0.66, vnoise(vec2(hc * 15.0, y * 0.5 + seed * 5.0))) * step(to_top, rl);
			col *= 1.0 - rain_str * rs;
			// a hairline crack on some panels
			col *= 1.0 - 0.12 * step(0.5, seed2) * step(abs(hc - h0 - (h1 - h0) * (0.3 + 0.4 * seed) - 0.15 * sin(y * 9.0 + seed * 6.0)), 0.012);
			col *= 1.0 - 0.06 * (1.0 - grit);
			col *= 1.0 - 0.16 * step(0.94, hash12(floor(vec2(hc, y) * texels_per_m * 0.5) + seed * 50.0)); // air-hole pits
			col *= 1.0 - 0.08 * step(0.55, vnoise(hy * 9.0 + seed * 2.0)); // mottled grain
			ALBEDO = min(col, cap);
		}
	}
}
