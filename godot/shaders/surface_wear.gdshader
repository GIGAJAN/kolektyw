// Surface wear (#588): depot 6 concrete, plaster, fence, wood, roofs, wagons, locos, steel, galvanised sheet and grating.
// A calm PS1 base tile (40 px/m, nearest) mapped in WORLD space, plus everything that makes a surface look used laid out
// BY WORLD POSITION, so no 4-6 m repeat shows: macro tone, dark and pale patches, hairline cracks, rust patches, rain / rust
// streaks running DOWN walls, damp + moss rising from the ground, faded graffiti and stencils. Patch edges snap to the texel
// grid (hard pixels). Walls (normal mostly sideways) use the wall plane (u, y), roofs and floors use world XZ.
// Numbers come from data/wear_layers.json "surface" via tools/surface_wear_tres.gd (uniforms); a layer with strength 0 is
// off. `wear` (0.5 / 1 / 1.6) is the light / base / heavy step: it scales every strength and grows the rust area.
// Colours are Palette names written as uniforms. Same ideas as ground_wear.gdshader (#587), tuned for upright surfaces.
// #616: `proc` = 1 swaps the repeating base tile for a hash value-noise fbm (3 octaves) of `pb_plain` in world space on the texel
// grid (concrete, plaster); `tone` still applies. proc = 0 (default) keeps the tile.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D base_tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float tile_m = 4.0;
uniform float proc = 0.0;
uniform vec4 pb_plain : source_color = vec4(0.56, 0.55, 0.52, 1.0);
uniform float pb_plain_amount = 0.12;
uniform float pb_plain_scale = 1.3;
uniform float texels_per_m = 40.0;
uniform float seed = 0.0;
uniform float wear = 1.0;
uniform float roughness = 0.9;
uniform float specular = 0.2;
uniform float tone = 1.0;            // overall brightness fix so the average stays the palette colour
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
uniform float crack_strength = 0.0;  // hairline cracks: contour lines of a world noise, only where a second noise allows
uniform float crack_scale = 1.6;      // metres: size of the cell grid the cracks follow
uniform float crack_keep = 0.3;       // share of cell borders that are cracked
uniform float crack_width = 1.2;       // texels
uniform float crack_zone_scale = 9.0;
uniform float crack_zone_threshold = 0.5;
uniform vec4 crack_color : source_color = vec4(0.1, 0.1, 0.09, 1.0);
uniform float joint_strength = 0.0;  // slab joints on horizontal surfaces (#599): staggered rows, some joints missing, never a grid
uniform float joint_slab_w = 4.5;    // metres along a row
uniform float joint_slab_d = 2.5;    // metres between rows
uniform float joint_keep = 0.6;      // share of joint segments that are visible
uniform float joint_alpha = 0.4;
uniform float rust_strength = 0.0;   // rust patches: rim + darker core, hard edges
uniform float rust_scale = 3.0;
uniform float rust_threshold = 0.66;
uniform float rust_wear_gain = 0.08; // how much the threshold drops per +1 of wear (more wear = more rust)
uniform float rust_core_step = 0.07;
uniform float rust_min_lum = 0.0;    // rust only where the calm tile is at least this bright (linear): grating bars rust, its dark holes do not
uniform float rust_rim_alpha = 0.4;
uniform float rust_core_alpha = 0.6;
uniform vec4 rust_rim_color : source_color = vec4(0.53, 0.32, 0.17, 1.0);
uniform vec4 rust_core_color : source_color = vec4(0.35, 0.23, 0.15, 1.0);
uniform float streak_strength = 0.0; // vertical streaks running down from a start point (walls only)
uniform float streak_density = 0.12; // chance that a column has a streak in a given segment
uniform float streak_len = 1.6;
uniform float streak_width = 2.0;    // texels
uniform float streak_alpha = 0.3;
uniform float streak_zone_scale = 6.0;
uniform float streak_rust_share = 0.0; // share of the streaks drawn in streak_rust_color instead of streak_color
uniform vec4 streak_color : source_color = vec4(0.09, 0.08, 0.06, 1.0);
uniform vec4 streak_rust_color : source_color = vec4(0.35, 0.23, 0.15, 1.0);
uniform float damp_strength = 0.0;   // damp band rising from the ground (walls only)
uniform float damp_height = 0.6;
uniform float damp_alpha = 0.4;
uniform vec4 damp_color : source_color = vec4(0.29, 0.31, 0.25, 1.0);
uniform float moss_strength = 0.0;
uniform float moss_height = 0.35;
uniform vec4 moss_color : source_color = vec4(0.31, 0.35, 0.23, 1.0);
uniform vec4 moss_light_color : source_color = vec4(0.42, 0.46, 0.28, 1.0);
uniform float ground_y = 0.0;
uniform float tag_strength = 0.0;    // faded spray tags and stencil blocks, one lucky cell each (walls only)
uniform float tag_cell_w = 6.4;
uniform float tag_cell_h = 3.0;
uniform float tag_chance = 0.4;
uniform float tag_alpha = 0.4;
uniform vec4 tag_color_a : source_color = vec4(0.7, 0.6, 0.29, 1.0);
uniform vec4 tag_color_b : source_color = vec4(0.91, 0.87, 0.78, 1.0);
uniform vec4 tag_color_c : source_color = vec4(0.42, 0.45, 0.4, 1.0);
uniform vec4 tag_color_d : source_color = vec4(0.54, 0.23, 0.19, 1.0);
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

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), f.x), mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0)), f.x), f.y);
}

float fbm(vec2 p, float sc, float off) {
	vec2 r = vec2(p.x * 0.8 - p.y * 0.6, p.x * 0.6 + p.y * 0.8);
	return 0.45 * texture(noise_tex, p / (sc * 1.47) + off).r + 0.35 * texture(noise_tex, r / (sc * 2.31) + off * 1.7).g + 0.2 * texture(noise_tex, p / (sc * 0.61) + off * 0.3).b;
}

// Streak strength 0..1 at a texel: one lucky column per segment starts at a random height and fades out downwards.
float streak_at(vec2 cell, float sd) {
	float seg = max(streak_len * texels_per_m, 4.0);
	float sw = max(streak_width, 1.0);
	float col = floor(cell.x / sw);
	float cy0 = floor(cell.y / seg);
	float best = 0.0;
	for (int k = 0; k < 2; k++) {
		float cy = cy0 + float(k);
		vec2 id = vec2(col, cy) + sd;
		float zone = clamp(0.15 + 1.9 * fbm(vec2(col * sw, cy * seg) / texels_per_m, streak_zone_scale, 0.71), 0.1, 2.0);
		if (hash12(id) < streak_density * zone) {
			float y0 = (cy + hash12(id + 3.1)) * seg;
			float len = seg * (0.35 + 0.65 * hash12(id + 7.7));
			float d = y0 - cell.y;
			if (d >= 0.0 && d < len) {
				best = max(best, floor((1.0 - d / len) * 3.0 + 1.0) / 4.0);
			}
		}
	}
	return best;
}

void fragment() {
	bool wall = abs(w_nrm.y) < 0.7;
	vec2 pw = w_pos.xz;        // wear plane: (u, v) with v pointing UP on walls
	vec2 pt = w_pos.xz;        // texture plane: the orientation Godot's world triplanar gave the old materials
	if (wall) {
		float u = abs(w_nrm.x) > abs(w_nrm.z) ? w_pos.z : w_pos.x;
		pw = vec2(u, w_pos.y);
		pt = vec2(u, -w_pos.y);
	}
	vec2 cell = floor(pw * texels_per_m);
	vec2 sn = cell / texels_per_m + vec2(seed * 17.3, seed * 9.1);
	float sd = seed * 31.7;
	vec3 alb;
	if (proc > 0.5) {
		vec2 pp = floor(pt * texels_per_m);
		vec2 q = pp / texels_per_m + vec2(seed * 5.7, seed * 3.1);
		float fn = 0.5 * vnoise(q / pb_plain_scale) + 0.3 * vnoise(q / (pb_plain_scale * 0.37) + 11.0) + 0.2 * vnoise(q / (pb_plain_scale * 0.13) + 29.0);
		float sp0 = hash12(pp + 9.0);
		alb = pb_plain.rgb * (1.0 + (fn - 0.5) * 2.0 * pb_plain_amount) * (1.0 + (hash12(pp + 2.0) - 0.5) * 0.06 + (sp0 < 0.03 ? (sp0 < 0.015 ? -0.1 : 0.08) : 0.0));
	} else {
		alb = texture(base_tex, pt / tile_m).rgb;
	}
	float rough = roughness;
	float jit = (hash12(cell + 5.0) - 0.5) * 0.06;

	float m = 0.5 * (texture(noise_tex, sn / macro_scale).r + texture(noise_tex, sn / (macro_scale * 1.63) + 0.37).g) - 0.5;
	alb *= tone * (1.0 + m * 2.0 * macro_amount);
	alb *= vec3(1.0 + m * macro_warm * 2.0, 1.0, 1.0 - m * macro_warm * 2.0);

	float dn = floor(fbm(sn, patch_scale, 0.17) * 5.0) / 5.0;
	alb *= 1.0 - smoothstep(dark_threshold - 0.2, dark_threshold + 0.2, dn) * dark_strength * dark_amount * wear;
	float ln = floor(fbm(sn, patch_scale * 1.7, 0.63) * 5.0) / 5.0;
	alb *= 1.0 + smoothstep(light_threshold - 0.2, light_threshold + 0.2, ln) * light_strength * light_amount;

	// hairline cracks: edges of a jittered cell grid (Voronoi borders), only some of them (crack_keep) and only in zones a slow
	// noise allows, so they read as separate straight-ish cracks that fork, never a grid. 1-2 texels wide, ragged.
	if (crack_strength > 0.0) {
		float zn = texture(noise_tex, sn / crack_zone_scale + 0.37).r;
		if (zn > crack_zone_threshold - 0.04 * (wear - 1.0)) {
			vec2 q = (sn + vec2(jit, jit * 1.7) * 0.6) / crack_scale;
			vec2 ic = floor(q);
			float d1 = 8.0;
			float d2 = 8.0;
			vec2 id1 = vec2(0.0);
			vec2 id2 = vec2(0.0);
			for (int j = -1; j <= 1; j++) {
				for (int i = -1; i <= 1; i++) {
					vec2 c = ic + vec2(float(i), float(j));
					vec2 pt = c + vec2(hash12(c + sd), hash12(c + 17.0 + sd));
					float d = distance(q, pt);
					if (d < d1) {
						d2 = d1;
						id2 = id1;
						d1 = d;
						id1 = c;
					} else if (d < d2) {
						d2 = d;
						id2 = c;
					}
				}
			}
			float edge_m = (d2 - d1) * crack_scale * 0.7;
			float keep = step(hash12(id1 + id2 + 5.0 + sd), crack_keep);
			alb = mix(alb, crack_color.rgb, step(edge_m, crack_width * 0.5 / texels_per_m) * keep * crack_strength);
		}
	}

	// slab joints (#599), floors, yards and ceilings only: rows of slabs with a random shift per row, every joint segment is
	// drawn only with chance joint_keep, one texel wide, 1 texel light edge. Replaces the 2 m grid that used to be baked in the tile.
	if (joint_strength > 0.0 && !wall) {
		vec2 jp = pw * texels_per_m;
		float rowh = joint_slab_d * texels_per_m;
		float row = floor(jp.y / rowh);
		float rj = hash12(vec2(row, 3.0) + sd);
		float shift = rj * joint_slab_w * texels_per_m;
		float slw = joint_slab_w * texels_per_m * (0.8 + 0.4 * hash12(vec2(row, 9.0) + sd));
		float ry = jp.y - row * rowh;
		float col = floor((jp.x + shift) / slw);
		float rx = (jp.x + shift) - col * slw;
		float seg = floor(jp.x / (joint_slab_w * texels_per_m));
		float jd = 0.0;
		if (ry < 1.0 && hash12(vec2(row, seg) + 21.0 + sd) < joint_keep) jd = 1.0;     // joint between two rows
		if (rx < 1.0 && hash12(vec2(row, col) + 44.0 + sd) < joint_keep) jd = 1.0;     // joint between two slabs of a row
		float jl = 0.0;
		if (ry >= 1.0 && ry < 2.0 && hash12(vec2(row, seg) + 21.0 + sd) < joint_keep) jl = 1.0;
		if (rx >= 1.0 && rx < 2.0 && hash12(vec2(row, col) + 44.0 + sd) < joint_keep) jl = 1.0;
		alb *= 1.0 - jd * joint_alpha * joint_strength;
		alb = mix(alb, alb * 1.08, jl * (1.0 - jd) * joint_strength);
	}

	// rust patches: rim then darker core, hard edge from per-texel jitter; more wear = a lower threshold = more area
	if (rust_strength > 0.0) {
		float rn = fbm(sn, rust_scale, 0.57) + jit;
		float thr = rust_threshold - (wear - 1.0) * rust_wear_gain;
		float on = rust_min_lum > 0.0 ? smoothstep(rust_min_lum * 0.7, rust_min_lum, dot(alb, vec3(0.2126, 0.7152, 0.0722))) : 1.0;
		float rim = step(thr, rn) * on;
		float core = step(thr + rust_core_step, rn) * on;
		alb = mix(alb, rust_rim_color.rgb, rim * rust_rim_alpha * rust_strength);
		alb = mix(alb, rust_core_color.rgb, core * rust_core_alpha * rust_strength);
	}

	if (wall) {
		// rain / rust streaks running down
		if (streak_strength > 0.0) {
			float s = streak_at(cell, sd);
			float pick = step(1.0 - streak_rust_share, hash12(vec2(floor(cell.x / max(streak_width, 1.0)), 41.0) + sd));
			vec3 sc = mix(streak_color.rgb, streak_rust_color.rgb, pick);
			alb = mix(alb, sc, s * streak_alpha * streak_strength * clamp(wear, 0.4, 1.6));
		}
		// damp band + moss rising from the ground; the top edge wanders along the wall, 3 hard steps
		float h = w_pos.y - ground_y;
		if (damp_strength > 0.0 && h > -0.05) {
			float top = damp_height * (0.55 + 0.9 * fbm(vec2(sn.x, 0.0), 4.0, 0.19)) * clamp(wear, 0.5, 1.5) + (hash12(vec2(cell.x, 7.0) + sd) - 0.5) * 0.06;
			if (h < top) {
				float f = 1.0 - h / top;
				alb = mix(alb, damp_color.rgb, ceil(f * 3.0) / 3.0 * damp_alpha * damp_strength);
			}
		}
		if (moss_strength > 0.0 && h > -0.05) {
			float mt = moss_height * (0.4 + 1.2 * fbm(vec2(sn.x, 3.0), 3.0, 0.43));
			if (h < mt) {
				float f = 1.0 - h / mt;
				float r = hash12(cell + 11.0 + sd);
				if (r < 0.45 * f + 0.1) {
					alb = mix(alb, r < 0.2 * f ? moss_light_color.rgb : moss_color.rgb, 0.55 * moss_strength);
				}
			}
		}
		// faded graffiti: abstract strokes, no words; plus a bleached stencil block
		if (tag_strength > 0.0) {
			vec2 tc = floor(vec2(pw.x / tag_cell_w, pw.y / tag_cell_h));
			float hc = hash12(tc + sd);
			if (hc < tag_chance) {
				vec2 org = vec2(tc.x * tag_cell_w, tc.y * tag_cell_h) * texels_per_m;
				vec2 t = cell - org;
				float cw = tag_cell_w * texels_per_m;
				float ch = tag_cell_h * texels_per_m;
				float sx = 8.0 + hash12(tc + 2.0) * (cw - 100.0);
				float sy = ch * (0.3 + 0.4 * hash12(tc + 4.0));
				float k = hash12(tc + 6.0);
				vec3 c = k < 0.25 ? tag_color_a.rgb : (k < 0.5 ? tag_color_b.rgb : (k < 0.75 ? tag_color_c.rgb : tag_color_d.rgb));
				float hit = 0.0;
				float dx = t.x - sx;
				if (dx >= 0.0 && dx < 70.0) {
					float wob = 5.0 * sin(dx * 0.17 + hc * 40.0) + 2.0 * sin(dx * 0.43 + k * 20.0);
					hit = step(abs(t.y - sy - wob), 1.6) * step(0.15, hash12(cell + 1.0));
				}
				float bx = t.x - (cw * 0.15 + hash12(tc + 8.0) * cw * 0.5);
				float by = t.y - ch * (0.12 + 0.15 * hash12(tc + 9.0));
				if (hash12(tc + 12.0) < 0.5 && bx >= 0.0 && bx < 28.0 && by >= 0.0 && by < 5.0) {
					hit = 1.0;
					c = tag_color_b.rgb;
				}
				alb = mix(alb, c, hit * tag_alpha * tag_strength);
			}
		}
	}

	float sp = hash12(cell + 71.0);
	alb *= 1.0 + (sp < speckle_chance ? (hash12(cell + 3.0) - 0.5) * 2.0 * speckle : 0.0);

	ALBEDO = alb;
	ROUGHNESS = clamp(rough, 0.3, 1.0);
	METALLIC = 0.0;
	SPECULAR = specular;
}
