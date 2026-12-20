// Depot 6 roofs (#553): tar paper and rusty corrugated sheet, generated from world XZ + the surface normal. NO tile textures:
// everything is procedural noise snapped to the 40 px/m texel grid (hard PS1 pixels), like ground_wear.gdshader.
// Detail is DARKER variation only; no texel passes `light_cap` x its palette colour (no white specks). Seams, laps and ribs are
// faint and irregular (wandering, some missing). Per-vertex data from Depot6Merge: CUSTOM0 = roof rect (x0, z0, x1, z1),
// UV2 = (eave y, ridge y) of the slope, so the shader knows edges, corners and the low (rain) edge without any map.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 c_base : source_color; // TAR or RUST (set from Palette)
uniform vec3 c_moss : source_color;
uniform vec3 c_moss_light : source_color;
uniform vec3 c_paint : source_color;
uniform vec3 c_oxide : source_color;
uniform vec3 c_dust : source_color; // weathered grey of tar paper (FENCE_GREY)
uniform float rust_roof = 0.0; // 0 = tar paper, 1 = corrugated sheet
uniform vec3 chimneys[4]; // x, z, unused
uniform int chimney_n = 0;
uniform float texels_per_m = 40.0;
uniform float light_cap = 1.08;
uniform float roughness = 0.95;
uniform float specular = 0.1;
uniform float strip_w = 0.9; // tar strips (m)
uniform float seam_w = 0.045;
uniform float seam_str = 0.05; // how much a seam darkens
uniform float seam_keep = 0.6; // share of seams that exist
uniform float patch_cell = 5.0;
uniform float patch_prob = 0.7; // cell is patched when its hash is above this
uniform float moss_cut = 1.0;
uniform float moss_edge = 0.5;
uniform float soot_r = 3.2;
uniform float soot_dark = 0.3;
uniform float sheet_w = 0.9;
uniform float sheet_l = 2.0;
uniform float rib_period = 0.14;
uniform float rib_str = 0.06;
uniform float lap_str = 0.05;
uniform float paint_cut = 0.74;
// #616 stage 3 (style 1; 0 = the old look): tar paper as strips with real overlaps (a dusty lip and a dark shadow line), pieces
// of a few metres with staggered butt joints, rectangular repair patches of fresher tar, dried puddle rings on flat roofs and
// only very broad weathering. Before this, ~1 m noise blotches over the whole roof read as camouflage from above.
uniform float style = 0.0;
uniform float piece_l = 7.0;       // metres: length of one strip piece (butt joints staggered per strip)
uniform float lap_w = 0.07;        // metres: the overlap lip
uniform float lap_dust = 0.3;      // how far the lip goes toward dust grey
uniform float strip_tone = 0.07;
uniform float tpatch_chance = 0.35; // share of patch cells that hold a repair patch
uniform float tpatch_tone = 0.82;
uniform float puddle_scale = 5.0;   // metres: size of the dried puddle stains
uniform float puddle_cut = 0.68;
uniform float puddle_ring = 0.08;   // metres: width of the dusty ring
uniform float weather_scale = 9.0;  // metres: broad weathering
// #616 stage 3b (style 2, tar only): readable tar-paper strips (lighter lap lip + dark shadow every strip, alternating strip
// tones), big tonal fields by the roof's shape (sun-faded grey-brown in the middle and the south, dark damp toward the low
// edge, wet hollows), repair patches of many sizes (some rotated, ragged), fresh black or old faded, blisters and tears where
// the felt lifted, dirt silt along the low edge and round chimneys, a grime + moss band along the parapet.
uniform vec3 c_dirt : source_color; // silt and dirt washed to the low edge (DIRT)
uniform float s2_strip_tone = 0.12;  // tone step between neighbouring strips
uniform float s2_lip = 0.14;         // lap lip toward dust grey
uniform float s2_shadow = 0.3;       // dark line under the lip
uniform float s2_fade = 0.32;        // sun-faded fields toward dust grey
uniform float s2_wet = 0.25;         // damp dark fields
uniform float s2_patch_big = 6.0;    // metres: cell of the big patches
uniform float s2_patch_small = 2.2;  // metres: cell of the small patches
uniform float s2_patch_chance = 0.3;
uniform float s2_blister_cell = 1.6; // metres
uniform float s2_blister_chance = 0.12;
uniform float s2_silt = 0.45;        // dirt at the low edge and round chimneys
uniform float s2_grime = 0.3;        // dark band along the parapet / roof edge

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

// Scale a colour down (never up) until every channel is under the cap: dark paint / moss that keeps its hue.
vec3 fit(vec3 c, vec3 cap) {
	vec3 r = cap / max(c, vec3(0.001));
	return c * min(1.0, min(r.x, min(r.y, r.z)));
}

// One patch layer: rectangles (some rotated, ragged edge) in cells of `cell` metres. Returns x = inside (0/1), y = edge (0/1),
// z = hash of the patch (fresh / old).
vec3 patch2(vec2 p, float cell, float salt, float grit) {
	vec2 pi = floor(p / cell);
	float h = hash12(pi + salt);
	if (h > s2_patch_chance) {
		return vec3(0.0);
	}
	vec2 c = (pi + 0.3 + 0.4 * vec2(hash12(pi + salt + 5.0), hash12(pi + salt + 9.0))) * cell;
	vec2 hs = cell * (vec2(0.08, 0.06) + 0.22 * vec2(hash12(pi + salt + 11.0), hash12(pi + salt + 13.0)));
	float ang = hash12(pi + salt + 17.0) < 0.35 ? (hash12(pi + salt + 19.0) - 0.5) * 1.2 : 0.0; // a third laid skew
	vec2 d = p - c;
	d = vec2(d.x * cos(ang) - d.y * sin(ang), d.x * sin(ang) + d.y * cos(ang));
	vec2 q = hs - abs(d);
	float dm = min(q.x, q.y) + (vnoise(p * 3.0 + salt) - 0.5) * 0.12 + (grit - 0.5) * 0.03; // ragged cut
	return vec3(step(0.0, dm), step(0.0, dm) * step(dm, 0.05), hash12(pi + salt + 23.0));
}

vec3 tar2(vec2 sn, float a, float b, float ci, float fa, float sw, float e, float ex, float ez, float eave, float seed, float grit, vec3 n, float slope_len, vec3 base, vec3 cap) {
	// strips: each a slightly different tone, pieces of a few metres, a dusty lap lip and a dark line under it
	float pidx = floor((b + hash12(vec2(ci, seed * 19.0)) * piece_l) / piece_l);
	float pfb = fract((b + hash12(vec2(ci, seed * 19.0)) * piece_l) / piece_l) * piece_l;
	float tone = 1.0 - s2_strip_tone * (0.5 * mod(ci, 2.0) + 0.5 * hash12(vec2(ci * 3.0 + pidx, seed * 31.0)));
	float lw = lap_w * (0.7 + 0.6 * vnoise(vec2(b * 0.8, ci * 3.1)));
	float lip = step(fa * sw, lw) * step(0.15, vnoise(vec2(b * 0.6, ci * 5.7 + seed)));
	float shadow = step(lw, fa * sw) * step(fa * sw, lw + 0.03) * step(0.2, vnoise(vec2(b * 0.9, ci * 7.3 + seed * 5.0)));
	float butt = step(pfb, 0.04) * step(0.3, hash12(vec2(ci, pidx + seed)));
	tone *= 1.0 - s2_shadow * max(shadow, butt * 0.7);
	// big tonal fields laid by the shape: faded in the open middle and on south slopes, damp toward the low edge
	vec2 wp = sn + 3.0 * (vec2(vnoise(sn / 7.0 + seed * 3.0), vnoise(sn / 7.0 + 9.0)) - 0.5);
	float fieldn = 0.65 * vnoise(wp / weather_scale + seed * 13.0) + 0.35 * vnoise(wp / (weather_scale * 0.4) + 4.0);
	float south = smoothstep(0.1, 0.5, -n.z);
	float open = smoothstep(0.5, 3.0, e);
	float fade = clamp(smoothstep(0.4, 0.75, fieldn) * open + 0.35 * south - 0.6 * eave, 0.0, 1.0);
	float wet = clamp(smoothstep(0.42, 0.18, fieldn) + 0.7 * eave, 0.0, 1.0);
	// patches: a big and a small layer; fresh = black, old = faded grey-brown; a tar bead along the edge
	float pt = -1.0;
	vec3 pa = patch2(vec2(a, b) + seed * 17.0, s2_patch_big, 3.0, grit);
	vec3 pb = patch2(sn + seed * 29.0, s2_patch_small, 41.0, grit);
	vec3 pp = pb.x > 0.5 ? pb : pa;
	if (pp.x > 0.5) {
		lip = 0.0;
		bool fresh = pp.z < 0.45;
		tone = fresh ? tpatch_tone * 0.95 : 0.97 - 0.05 * pp.z;
		tone *= 1.0 - (fresh ? 0.08 : 0.2) * pp.y;
		fade = fresh ? 0.0 : clamp(0.55 + fade * 0.4, 0.0, 1.0);
		wet = fresh ? 0.0 : wet;
		pt = 1.0;
	}
	vec3 col = base * tone;
	col = mix(col, c_dust, s2_fade * fade + s2_lip * lip * (1.0 - 0.6 * wet));
	col *= 1.0 - s2_wet * wet * (pt > 0.0 ? 0.5 : 1.0);
	// blisters (a raised oval, lit on top with a dark crack) and tears (the grey underlay showing in a short jagged slit)
	vec2 bq = vec2(a, b) / s2_blister_cell + seed * 5.0;
	vec2 bi = floor(bq);
	float bh = hash12(bi + 61.0);
	if (bh < s2_blister_chance && pt < 0.0) {
		vec2 bc = bi + 0.5 + 0.3 * (vec2(hash12(bi + 63.0), hash12(bi + 67.0)) - 0.5);
		vec2 bd = (bq - bc) * s2_blister_cell / vec2(0.12 + 0.2 * hash12(bi + 71.0), 0.18 + 0.25 * hash12(bi + 73.0));
		float r = length(bd);
		if (bh < s2_blister_chance * 0.6) {
			if (r < 1.0) {
				col = mix(col, c_dust, 0.25 * (1.0 - smoothstep(-0.6, 0.2, bd.y)));
				col *= 1.0 - 0.3 * step(0.75, r) * step(0.0, bd.y); // shadowed lower rim
				col *= 1.0 - 0.4 * step(abs(bd.x + 0.2 * sin(bd.y * 5.0)), 0.12) * step(0.5, hash12(bi + 79.0));
			}
		} else if (abs(bd.x + 0.3 * sin(bd.y * 7.0)) < 0.18 && abs(bd.y) < 2.0) {
			col = mix(col, c_dust * 0.8, 0.7);
		}
	}
	// silt: dirt washed to the low edge, ragged and patchy; dried puddle rings in the wet hollows of flat roofs
	float sil = eave * smoothstep(0.35, 0.7, vnoise(sn * 1.3 + seed * 7.0) + 0.3 * eave);
	if (slope_len < 0.08) {
		float pn = 0.75 * vnoise(wp / puddle_scale + seed * 23.0) + 0.25 * vnoise(sn / (puddle_scale * 0.3) + 5.0);
		float pg = length(vec2(vnoise((wp + vec2(0.05, 0.0)) / puddle_scale + seed * 23.0), vnoise((wp + vec2(0.0, 0.05)) / puddle_scale + seed * 23.0)) - vnoise(wp / puddle_scale + seed * 23.0)) / 0.05 * 0.75;
		float pdist = (pn - puddle_cut) / max(pg, 0.02);
		col *= 1.0 - 0.15 * step(0.0, pdist);
		sil = max(sil, step(abs(pdist), puddle_ring * (1.0 + 2.0 * grit)) * 0.9);
		sil = max(sil, step(0.0, pdist) * step(pdist, 0.5) * step(0.75, vnoise(sn * 4.0 + 3.0)) * 0.7);
	}
	for (int k = 0; k < 4; k++) {
		if (k < chimney_n) {
			float dd = distance(sn, chimneys[k].xy) + (vnoise(sn * 2.5 + float(k)) - 0.5) * 1.2;
			sil = max(sil, (1.0 - smoothstep(0.6, 1.8, dd)) * step(0.4, vnoise(sn * 3.0 + float(k) * 7.0)) * 0.7);
		}
	}
	col = mix(col, fit(c_dirt, cap * 1.6) * 0.75, s2_silt * sil);
	// parapet: a dark grime band hugging the edge, then moss in clumps on it and in corners
	float edge_p = 1.0 - smoothstep(0.0, 0.6 + 0.5 * vnoise(sn * 1.1 + seed), e);
	col *= 1.0 - s2_grime * edge_p;
	float corner_p = (1.0 - smoothstep(0.0, 2.5, ex)) * (1.0 - smoothstep(0.0, 2.5, ez));
	float north = smoothstep(0.1, 0.5, n.z);
	float mscore = moss_edge * edge_p + 0.7 * corner_p + 0.35 * north + 0.3 * eave + 0.2 * wet;
	float mn = 0.6 * vnoise(sn * 2.7 + seed * 9.0) + 0.25 * vnoise(sn * 7.0 + 4.0) + 0.15 * grit;
	float mv = mn + 0.6 * mscore + 0.15 * lip;
	if (mv > moss_cut) {
		col = mix(col, fit(mv > moss_cut + 0.16 ? c_moss_light : c_moss, cap * 1.5), 0.85);
	}
	for (int k = 0; k < 4; k++) {
		if (k < chimney_n) {
			float dd = distance(sn, chimneys[k].xy) + (vnoise(sn * 2.5 + float(k)) - 0.5) * 1.2;
			col *= 1.0 - soot_dark * (1.0 - smoothstep(0.4, soot_r, dd));
		}
	}
	return col;
}

void fragment() {
	vec3 n = normalize(w_n);
	vec3 base = c_base;
	vec3 cap = base * light_cap;
	vec2 sn = floor(w_pos.xz * texels_per_m) / texels_per_m; // texel grid: hard edges
	float grit = hash12(floor(sn * texels_per_m) + 3.0);
	float seed = hash12(floor(w_rect.xy * 2.0 + 0.5) + floor(w_rect.zw * 2.0 + 0.5) * 0.37);
	vec3 col = base;
	vec3 bcol = base; // broad weathered colour: the per-texel cap is relative to it, so grey areas are allowed, white specks not
	ROUGHNESS = roughness;
	SPECULAR = specular;
	METALLIC = 0.0;
	if (n.y < 0.35) { // side faces and undersides of the roof shape: plain, slightly streaked
		col = base * (0.88 + 0.1 * vnoise(vec2(sn.x + sn.y, w_pos.y) * 3.0) - 0.04 * grit);
		ALBEDO = min(col, cap);
	} else {
		float slope_len = length(n.xz);
		vec2 along_long = (w_rect.z - w_rect.x >= w_rect.w - w_rect.y) ? vec2(1.0, 0.0) : vec2(0.0, 1.0);
		vec2 d = slope_len > 0.08 ? n.xz / slope_len : along_long; // down the slope; flat roofs: along the longer side
		float ang = (seed - 0.5) * 0.14; // each roof laid a little skew
		d = vec2(d.x * cos(ang) - d.y * sin(ang), d.x * sin(ang) + d.y * cos(ang));
		vec2 pd = vec2(-d.y, d.x);
		float a = dot(sn, pd);
		float b = dot(sn, d);
		a += (vnoise(vec2(b * 0.22, seed * 40.0)) - 0.5) * 0.3; // lines wander
		// distance to the roof edge and corner, low-edge (eave) fade 0..1 (1 = at the eave)
		float ex = max(min(sn.x - w_rect.x, w_rect.z - sn.x), 0.0);
		float ez = max(min(sn.y - w_rect.y, w_rect.w - sn.y), 0.0);
		float e = min(ex, ez);
		float wob = vnoise(sn * 3.0 + seed * 11.0);
		float eave;
		if (w_lv.y - w_lv.x > 0.3) {
			eave = 1.0 - smoothstep(0.0, 0.5, (w_pos.y - w_lv.x) / (w_lv.y - w_lv.x) + (wob - 0.5) * 0.3);
		} else {
			eave = 1.0 - smoothstep(0.0, 1.3, e + (wob - 0.5) * 0.9);
		}
		float sw = rust_roof > 0.5 ? sheet_w : strip_w;
		float ac = a / sw + 0.6 * vnoise(vec2(a / sw * 0.5, seed * 20.0)); // uneven widths
		float ci = floor(ac);
		float fa = fract(ac);
		float h_i = hash12(vec2(ci, seed * 31.0));
		if (rust_roof < 0.5 && style > 1.5) {
			col = tar2(sn, a, b, ci, fa, sw, e, ex, ez, eave, seed, grit, n, slope_len, base, cap);
			bcol = col;
			bcol = max(bcol, mix(base, c_dust, s2_fade)); // the faded grey is the broad colour the texel cap is measured from
		} else if (rust_roof < 0.5 && style > 0.5) {
			// ---- tar paper, strips with overlaps
			float pidx = floor((b + hash12(vec2(ci, seed * 19.0)) * piece_l) / piece_l);
			float pfb = fract((b + hash12(vec2(ci, seed * 19.0)) * piece_l) / piece_l) * piece_l;
			float tone = 1.0 - strip_tone * hash12(vec2(ci * 3.0 + pidx, seed * 31.0));
			float lip = step(fa * sw, lap_w);                       // the upper strip's edge lying on the lower one
			float shadow = step(fa * sw, 0.025) * step(0.25, vnoise(vec2(b * 0.9, ci * 7.3 + seed * 5.0))); // dark line under the lip, broken
			float butt = step(pfb, 0.03) * step(0.3, hash12(vec2(ci, pidx + seed)));
			tone *= 1.0 - 0.18 * shadow - 0.12 * butt;
			// repair patches: axis-aligned to the strips, fresher (darker) tar, a tar-blob edge
			vec2 pq = vec2(a, b) / patch_cell + seed * 7.0;
			vec2 pi = floor(pq);
			if (hash12(pi + 3.0) < tpatch_chance) {
				vec2 lo = pi + 0.1 + 0.3 * vec2(hash12(pi + 5.0), hash12(pi + 9.0));
				vec2 hi = lo + vec2(0.15, 0.2) + 0.35 * vec2(hash12(pi + 11.0), hash12(pi + 13.0));
				vec2 dl = (pq - lo) * patch_cell;
				vec2 dh = (hi - pq) * patch_cell;
				float dm = min(min(dl.x, dl.y), min(dh.x, dh.y)) + (grit - 0.5) * 0.03;
				if (dm > 0.0) {
					tone = (dm < 0.06 ? tpatch_tone * 0.85 : tpatch_tone) * (1.0 - 0.03 * grit);
					lip = 0.0;
				}
			}
			col = base * tone;
			// very broad weathering toward dust grey: south slopes and the eave more
			float south = smoothstep(0.1, 0.5, -n.z);
			float wn = vnoise(sn / weather_scale + seed * 13.0);
			col = mix(col, c_dust, 0.1 + 0.1 * smoothstep(0.35, 0.8, wn) + 0.08 * eave + 0.06 * south);
			col = mix(col, c_dust, lap_dust * lip * (0.6 + 0.4 * vnoise(vec2(b * 0.5, ci))));
			// dried puddles on flat roofs: darker damp inside, a ragged dusty ring where the water stood
			if (slope_len < 0.08) {
				float pn = 0.75 * vnoise(sn / puddle_scale + seed * 23.0) + 0.25 * vnoise(sn / (puddle_scale * 0.3) + 5.0);
				float pg = length(vec2(vnoise((sn + vec2(0.05, 0.0)) / puddle_scale + seed * 23.0), vnoise((sn + vec2(0.0, 0.05)) / puddle_scale + seed * 23.0)) - vnoise(sn / puddle_scale + seed * 23.0)) / 0.05 * 0.75;
				float pdist = (pn - puddle_cut) / max(pg, 0.02); // metres inside the puddle outline
				col *= 1.0 - 0.12 * step(0.0, pdist);
				col = mix(col, c_dust, 0.35 * step(abs(pdist), puddle_ring) * step(0.3, grit + 0.4));
			}
			bcol = col;
			// moss: edges, corners, north-facing slopes, the eave
			float edge_p = 1.0 - smoothstep(0.0, 1.4, e);
			float corner_p = (1.0 - smoothstep(0.0, 2.2, ex)) * (1.0 - smoothstep(0.0, 2.2, ez));
			float north = smoothstep(0.1, 0.5, n.z);
			float mscore = moss_edge * edge_p + 0.7 * corner_p + 0.35 * north + 0.25 * eave;
			float mn = 0.6 * vnoise(sn * 2.7 + seed * 9.0) + 0.25 * vnoise(sn * 7.0 + 4.0) + 0.15 * grit;
			float mv = mn + 0.55 * mscore + 0.15 * lip; // moss likes the lap lips
			if (mv > moss_cut) {
				col = mix(col, fit(mv > moss_cut + 0.16 ? c_moss_light : c_moss, cap), 0.85);
			}
			for (int k = 0; k < 4; k++) {
				if (k < chimney_n) {
					float dd = distance(sn, chimneys[k].xy) + (vnoise(sn * 2.5 + float(k)) - 0.5) * 1.2;
					col *= 1.0 - soot_dark * (1.0 - smoothstep(0.4, soot_r, dd));
				}
			}
		} else if (rust_roof < 0.5) {
			// ---- tar paper
			float tone = 1.0 - 0.07 * h_i;
			float seam = step(fa, seam_w / sw) * step(1.0 - seam_keep, hash12(vec2(ci, seed * 7.0))) * step(0.3, vnoise(vec2(b * 1.3, ci * 7.3 + seed * 5.0)));
			tone *= 1.0 - seam_str * seam;
			vec2 pc = sn / patch_cell + seed * 7.0;
			vec2 pi = floor(pc);
			vec2 pf = fract(pc);
			float ph = hash12(pi + 3.0);
			if (ph > patch_prob) { // repair patch: a different tone, ragged edge
				vec2 c = vec2(hash12(pi + 5.0), hash12(pi + 9.0)) * 0.3 + 0.35;
				vec2 hs = vec2(0.1, 0.07) + vec2(hash12(pi + 11.0), hash12(pi + 13.0)) * 0.1;
				vec2 q = abs(pf - c) / hs;
				float inside = 1.0 - max(q.x, q.y) + (vnoise(sn * 6.0 + 2.0) - 0.5) * 0.6 + (grit - 0.5) * 0.15;
				if (inside > 0.0) {
					tone *= ph > (patch_prob + (1.0 - patch_prob) * 0.5) ? 0.9 : 1.05;
				}
			}
			col = base * tone;
			// broad ragged weathering (>= 0.5 m) toward dusty grey: eaves and south (-Z) slopes most, plus faint lighter seam edges
			float south = smoothstep(0.1, 0.5, -n.z);
			// soft and broad on purpose: sharp blotches read as camouflage from above
			float wn = 0.8 * vnoise(sn * 0.8 + seed * 13.0) + 0.2 * vnoise(sn * 2.2 + 7.0);
			float wt = smoothstep(0.3, 0.85, wn + 0.22 * eave + 0.18 * south);
			col = mix(col, c_dust, 0.14 + 0.14 * wt * (0.6 + 0.4 * eave + 0.3 * south));
			float lap_edge = step(seam_w / sw, fa) * step(fa, 2.2 * seam_w / sw) * step(1.0 - seam_keep, hash12(vec2(ci, seed * 7.0))) * step(0.3, vnoise(vec2(b * 1.3, ci * 7.3 + seed * 5.0)));
			col = mix(col, c_dust, 0.14 * lap_edge); // strip overlap catches dust on one side
			// faded greyer band toward the eave, broken into patches along the strips
			float band = eave * step(0.4, vnoise(vec2(a * 0.9, b * 2.5 + seed * 9.0)) + (grit - 0.5) * 0.2);
			col = mix(col, vec3(dot(col, vec3(0.333))) * 1.07, band * 0.6);
			bcol = col;
			// moss: edges, corners, north-facing slopes, the eave
			float edge_p = 1.0 - smoothstep(0.0, 1.4, e);
			float corner_p = (1.0 - smoothstep(0.0, 2.2, ex)) * (1.0 - smoothstep(0.0, 2.2, ez));
			float north = smoothstep(0.1, 0.5, n.z);
			float mscore = moss_edge * edge_p + 0.7 * corner_p + 0.35 * north + 0.25 * eave;
			float mn = 0.6 * vnoise(sn * 2.7 + seed * 9.0) + 0.25 * vnoise(sn * 7.0 + 4.0) + 0.15 * grit;
			float mv = mn + 0.55 * mscore;
			if (mv > moss_cut) {
				col = mix(col, fit(mv > moss_cut + 0.16 ? c_moss_light : c_moss, cap), 0.85);
			}
			// soot round the chimneys (no moss there: the soot comes last)
			for (int k = 0; k < 4; k++) {
				if (k < chimney_n) {
					float dd = distance(sn, chimneys[k].xy) + (vnoise(sn * 2.5 + float(k)) - 0.5) * 1.2;
					col *= 1.0 - soot_dark * (1.0 - smoothstep(0.4, soot_r, dd));
				}
			}
		} else {
			// ---- rusty corrugated sheet: fine regular ribs, broad rust blotches that ignore sheet borders
			float off = hash12(vec2(ci, seed * 17.0)) * sheet_l;
			float sl = sheet_l * (0.8 + 0.5 * hash12(vec2(ci, seed * 5.0)));
			float bc = (b + off) / sl + 0.08 * vnoise(vec2(a * 0.4, seed * 5.0));
			float cj = floor(bc);
			float fb = fract(bc);
			float sid = hash12(vec2(ci * 3.0 + cj * 7.0, seed * 11.0));
			float tone = 1.0 - 0.04 * sid;
			float ph = fract(a / rib_period);
			float rib = smoothstep(0.0, 0.5, ph) * (1.0 - smoothstep(0.5, 1.0, ph));
			tone *= 1.0 - rib_str * (1.0 - rib);
			col = base * tone * 0.9;
			float da = min(fa, 1.0 - fa) * sw;
			float db = min(fb, 1.0 - fb) * sl;
			float blot = 0.55 * vnoise(sn * 1.4 + seed * 3.0) + 0.3 * vnoise(sn * 3.6 + 5.0) + 0.15 * vnoise(sn * 8.0);
			float edge_d = 1.0 - smoothstep(0.03, 0.14, min(da, db));
			float rusty = smoothstep(0.5, 0.72, blot + 0.2 * edge_d);
			col = mix(col, base * vec3(0.7, 0.5, 0.45), rusty * 0.4); // darker brown-red, crossing sheet borders
			float lap_a = step(fa * sw, 0.025) * step(0.5, hash12(vec2(ci, seed * 3.0)));
			float lap_b = step(fb * sl, 0.03) * step(0.6, hash12(vec2(ci + cj * 5.0, seed * 2.0)));
			col *= 1.0 - lap_str * max(lap_a, lap_b);
			float bolt = step(abs(fb * sl - 0.14), 0.02) * step(fract(a / 0.32 + sid * 3.0), 0.16) * step(0.3, hash12(vec2(ci * 5.0 + cj, 9.0)));
			col *= 1.0 - 0.15 * bolt;
			float stk = vnoise(vec2(a * 16.0, b * 1.6 + seed * 5.0));
			col *= 1.0 - 0.1 * smoothstep(0.82, 0.92, stk) * rusty; // short sparse streaks
			col *= 1.0 - 0.08 * eave;
			float pn = vnoise(sn * 1.1 + seed * 3.0) * 0.7 + 0.3 * vnoise(sn * 4.0 + 2.0) + 0.05 * grit;
			if (pn > paint_cut) { // a few ragged patches of old paint
				vec3 pcol = hash12(floor(sn * 0.5)) > 0.5 ? c_paint : c_oxide;
				col = mix(col, fit(pcol, cap), 0.5 * (1.0 - 0.3 * rib));
			}
			// sparse moss at the low edge
			float mm = 0.65 * vnoise(sn * 3.0 + seed * 9.0) + 0.35 * vnoise(sn * 8.0 + 1.0);
			if (mm + 0.4 * eave > 1.08) {
				col = mix(col, fit(c_moss, cap), 0.8);
			}
			for (int k = 0; k < 4; k++) {
				if (k < chimney_n) {
					float dd = distance(sn, chimneys[k].xy) + (vnoise(sn * 2.5 + float(k)) - 0.5) * 1.2;
					col *= 1.0 - soot_dark * (1.0 - smoothstep(0.4, soot_r, dd));
				}
			}
		}
		col *= 1.0 - 0.05 * (1.0 - grit); // texel grit, darker only
		ALBEDO = min(col, max(cap, bcol * light_cap));
	}
}
