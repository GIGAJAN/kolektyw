// Depot 6 roofs as WHOLE objects (#553, #616): tar paper and rusty corrugated sheet drawn in the shader from the world position and the
// box of the whole roof (shaders/obj_proc.gdshaderinc has the kit). No texture, no tile, no repeating grid:
//   tar paper : strips laid at different times (every strip has its own width, grey and age, cut in pieces of different lengths with butt
//               joints), overlap seams along the slope (dark line + dusty lip), torn bits showing the underlayer, bitumen blisters, dirty
//               repair patches with a dark outline, moss and dirt collecting at the eaves and in the corners, ponds in the low spots of flat
//               roofs (dark, with a dried rim), soot plumes downwind of the chimneys, long dirty runs down the slope.
//   rusty sheet: sheets of uneven width and length with overlap seams, corrugation, rust running down the ribs from the top lap, the ridge
//               and the bolts, a few newer galvanized sheets, a few repainted ones (peeling), holes with a rust ring.
// Per-vertex frame (CUSTOM2/3, written by Depot6Merge aim()) = the AABB of the whole roof; UV2 = (eave y, ridge y) of the slope: eave and ridge
// distances over the surface. Hard pixels on the 40 px/m grid; detail is darker than the base and nothing passes `light_cap`.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/obj_proc.gdshaderinc"

uniform vec3 c_base : source_color; // TAR or RUST (set from Palette)
uniform vec3 c_moss : source_color;
uniform vec3 c_moss_light : source_color;
uniform vec3 c_paint : source_color;
uniform vec3 c_oxide : source_color;
uniform vec3 c_dust : source_color; // weathered grey (FENCE_GREY)
uniform vec3 c_rustb : source_color; // bright rust (RUST_BRIGHT)
uniform float rust_roof = 0.0; // 0 = tar paper, 1 = corrugated sheet
uniform vec3 chimneys[4]; // x, z, unused
uniform int chimney_n = 0;
uniform float light_cap = 1.08;
uniform float roughness = 0.95;
uniform float specular = 0.1;
uniform vec2 wind = vec2(0.85, 0.5); // smoke drifts this way (downwind of the chimneys)
uniform float soot_len = 7.0;
uniform float soot_dark = 0.45;
uniform float strip_w = 0.9;     // tar strips: width, piece length (m), spread of both
uniform float strip_len = 7.0;
uniform float strip_jit = 0.5;
uniform float seam_str = 0.45;   // how much a lap seam darkens
uniform float tear_chance = 0.4;
uniform float blister_chance = 0.2;
uniform int patch_n = 10;        // repair patches tried per roof, chance each
uniform float patch_chance = 0.45;
uniform float pond_str = 0.3;
uniform float moss_cut = 1.0;
uniform float moss_edge = 0.5;
uniform float sheet_w = 0.9;     // sheets: width, length (m), spread
uniform float sheet_l = 2.4;
uniform float rib_period = 0.075;
uniform float rib_str = 0.2;
uniform float new_share = 0.1;   // share of replaced (galvanized) sheets, repainted sheets
uniform float paint_share = 0.2;
uniform float hole_chance = 0.4;
uniform int hole_n = 6;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
	OP_VERTEX(wp, wn)
}

// soot downwind of the chimneys: a plume that widens and thins out, ragged, 4 hard levels
float chim_soot(vec2 sn, float salt) {
	float s = 0.0;
	for (int k = 0; k < 4; k++) {
		if (k >= chimney_n) break;
		vec2 q = sn - chimneys[k].xy;
		vec2 w = normalize(wind);
		float al = dot(q, w);
		float cr = dot(q, vec2(-w.y, w.x)) + (op_vn(vec2(al / 1.3, float(k)), salt + 5.0) - 0.5) * 0.9;
		float hw = 0.7 + max(al, 0.0) * 0.3;
		float m = (1.0 - smoothstep(0.5, 1.0, abs(cr) / hw)) * (1.0 - smoothstep(0.2, soot_len, al)) * step(-0.8, al);
		m = max(m, 1.0 - smoothstep(0.3, 1.4, length(q) + (op_vn(sn / 0.5, salt + 6.0) - 0.5) * 0.6));
		s = max(s, m);
	}
	return s;
}

void fragment() {
	vec3 n = normalize(op_wn);
	OpCtx c = op_ctx(0.0);
	float salt = c.salt;
	float t1 = 1.0 / texels_per_m;
	ROUGHNESS = roughness;
	SPECULAR = specular;
	METALLIC = 0.0;
	vec3 cap = max(c_base, c_dust * 0.85) * light_cap;
	vec3 col;
	if (n.y < 0.35) { // sides and undersides of the slab: plain, soot-streaked from the top
		float ft = op_hash(c.sp * texels_per_m, salt + 1.0);
		col = c_base * (0.85 + 0.22 * op_fbm(c.sp / 1.3, salt + 2.0)) * (0.96 + 0.06 * ft);
		col = mix(col, op_soot_col.rgb, 0.4 * (1.0 - smoothstep(0.0, 0.3, c.t)) * step(0.4, op_vn(vec2(c.sp.x / 0.3, 1.0), salt + 3.0)));
		if (c.down) col *= 0.7;
		ALBEDO = min(col, cap);
	} else {
		vec2 sn = floor(op_wp.xz * texels_per_m) / texels_per_m;
		float sl = length(n.xz);
		vec2 ext = op_hi.xz - op_lo.xz;
		vec2 dd;
		if (sl > 0.08) {
			dd = abs(n.x) > abs(n.z) ? vec2(sign(n.x), 0.0) : vec2(0.0, sign(n.z));
		} else {
			dd = ext.x >= ext.y ? vec2(1.0, 0.0) : vec2(0.0, 1.0);
		}
		vec2 pd = vec2(-dd.y, dd.x);
		vec2 q = sn - (op_lo.xz + op_hi.xz) * 0.5;
		float Lb = abs(dot(ext, dd));
		float La = abs(dot(ext, pd));
		float b = dot(q, dd) + Lb * 0.5;
		float a = dot(q, pd) + La * 0.5;
		float aw = a + (op_fbm(vec2(b / 9.0, 2.5), salt + 3.0) - 0.5) * 0.5; // laid a little crooked: the lines wander
		bool slope = sl > 0.08 && (UV2.y - UV2.x) > 0.3;
		float de; // metres over the surface from the eave (or the nearest roof edge on a flat roof)
		float dr = 1000.0; // from the ridge
		if (slope) {
			de = max(op_wp.y - UV2.x, 0.0) * n.y / sl;
			dr = max(UV2.y - op_wp.y, 0.0) * n.y / sl;
		} else {
			de = min(min(sn.x - op_lo.x, op_hi.x - sn.x), min(sn.y - op_lo.z, op_hi.z - sn.y));
		}
		float nr = 1.0 - smoothstep(1.0, 3.0, fwidth(op_wp.x * texels_per_m) + fwidth(op_wp.z * texels_per_m));
		float grit = op_hash(sn * texels_per_m, salt + 4.0);
		float cd = min(min(sn.x - op_lo.x, op_hi.x - sn.x), min(sn.y - op_lo.z, op_hi.z - sn.y)); // distance to the roof edge
		float pnd = 0.0; // pond (flat roofs)
		float rim = 0.0;
		if (rust_roof < 0.5) {
			// ---------------------------------------------------------------- tar paper
			OpCell pc = irregular_cells(vec2(b, aw), vec2(strip_len, strip_w), vec2(strip_jit, 0.45), 0.0, 1.0, salt + 10.0);
			float h1 = op_hash(pc.id, salt + 11.0);
			float h3 = op_hash(vec2(pc.id.y, 3.0), salt + 13.0);
			vec3 fresh = c_base * (0.92 + 0.1 * h3);
			col = mix(fresh, c_dust, 0.03 + 0.09 * h1 * h1);
			col *= (0.93 + 0.14 * op_fbm(sn / 0.5, salt + 14.0)) * (0.95 + 0.1 * grit);
			// lap seam along the slope: dark line, a dusty lip next to it; butt joint across the strip
			float ss = 0.5 + 0.5 * op_hash(vec2(pc.id.y, 5.0), salt + 15.0);
			if (pc.local.y < t1) col *= 1.0 - seam_str * ss * nr;
			else if (pc.local.y < 3.0 * t1) col = mix(col, c_dust, 0.22 * nr);
			if (pc.local.x < 2.0 * t1) col *= 1.0 - seam_str * 1.2 * nr;
			else if (pc.local.x < 5.0 * t1 && h1 > 0.5) col *= 0.88;
			// torn bits along the lower lap of some pieces: the underlayer shows
			float tr = step(0.72, op_fbm(vec2(b / 0.45, aw / 0.3), salt + 20.0)) * step(pc.local.y, 0.03 + 0.06 * h1) * step(1.0 - tear_chance, h1);
			col = mix(col, col * 0.8, tr);
			// bitumen blisters: a few, by a jittered 0.7 m lattice (chance, place and size all random)
			vec2 bi = floor(sn / 0.7);
			if (op_hash(bi, salt + 21.0) < blister_chance) {
				vec2 ce = (bi + 0.25 + 0.5 * vec2(op_hash(bi, salt + 22.0), op_hash(bi, salt + 23.0))) * 0.7;
				float r = 0.05 + 0.1 * op_hash(bi, salt + 24.0);
				float dq = length(sn - ce);
				if (dq < r) col *= (sn.y - ce.y > 0.0 ? 1.15 : 0.82) * (dq > r - 1.5 * t1 ? 0.7 : 1.0);
			}
			// repair patches: darker fresh tar or older grey paper, dark outline, placed by the seed over the whole roof
			for (int i = 0; i < 14; i++) {
				if (i >= patch_n) break;
				float fi = float(i);
				if (op_hash(vec2(fi, 1.0), salt + 40.0) > patch_chance) continue;
				vec2 ce = op_lo.xz + vec2(0.04 + 0.92 * op_hash(vec2(fi, 2.0), salt + 40.0), 0.04 + 0.92 * op_hash(vec2(fi, 3.0), salt + 40.0)) * ext;
				vec2 hs = vec2(0.6 + 1.7 * op_hash(vec2(fi, 4.0), salt + 40.0), 0.5 + 1.5 * op_hash(vec2(fi, 5.0), salt + 40.0)) * 0.5;
				vec2 dq = abs(sn - ce) - hs;
				float dpa = max(dq.x, dq.y) + (op_hash(sn * texels_per_m, salt + 41.0) - 0.5) * 0.04 + (op_vn(sn / 0.35, salt + 42.0 + fi) - 0.5) * 0.1;
				if (dpa < 0.0) {
					vec3 pcol = op_hash(vec2(fi, 6.0), salt + 40.0) < 0.55 ? c_base * 0.7 : c_base * 0.8;
					col = pcol * (0.92 + 0.12 * op_fbm(sn / 0.4, salt + 43.0 + fi)) * (dpa > -2.0 * t1 ? 0.62 : 1.0);
					SPECULAR = 0.35;
					ROUGHNESS = 0.6;
					break;
				}
			}
			// ponds on flat roofs: darker, wet, with a dried dusty rim; follow the roof size
			if (!slope) {
				float wl = clamp(min(La, Lb) * 0.3, 2.0, 7.0);
				vec2 wp2 = sn + (vec2(op_vn(sn / (wl * 0.6), salt + 30.0), op_vn(sn / (wl * 0.6) + 5.0, salt + 31.0)) - 0.5) * wl * 0.7;
				float pn = op_fbm(wp2 / wl, salt + 32.0) + 0.12 * (1.0 - smoothstep(0.0, 3.0, cd)); // water collects nr the drains at the edges
				pnd = op_q(smoothstep(0.58, 0.64, pn), sn, salt + 33.0);
				rim = (1.0 - pnd) * op_q(smoothstep(0.53, 0.58, pn), sn, salt + 34.0);
				col *= 1.0 - pond_str * pnd;
				col = mix(col, c_dust, 0.22 * rim);
			}
			// dirty runs down the slope from the ridge: different length and width
			if (slope) {
				float s0;
				float s1;
				float ci = op_cut(aw, 0.6, 0.9, 0.0, salt + 50.0, s0, s1);
				if (op_hash(vec2(ci, 1.0), salt + 51.0) < 0.45) {
					float cx = s0 + (0.15 + 0.7 * op_hash(vec2(ci, 2.0), salt + 51.0)) * (s1 - s0);
					float len = 0.8 + 3.8 * pow(op_hash(vec2(ci, 3.0), salt + 51.0), 2.0);
					float wd = 0.04 + 0.1 * op_hash(vec2(ci, 4.0), salt + 51.0);
					float run = (1.0 - smoothstep(0.0, wd, abs(aw - cx + (op_vn(vec2(b / 1.2, ci), salt + 52.0) - 0.5) * 0.1))) * step(dr, len);
					col *= 1.0 - 0.28 * op_q(run, sn, salt + 53.0);
				}
			}
			// dirt, then moss, collecting at the eaves, in the corners and in the low spots
			float reach = 0.5 + 1.6 * op_fbm(vec2(aw / 2.5, 0.5), salt + 60.0);
			float em = op_q((1.0 - smoothstep(0.0, reach, de)) * (0.5 + 0.5 * op_vn(sn / 0.6, salt + 61.0)), sn, salt + 62.0);
			col = mix(col, mix(op_damp_col.rgb, op_soot_col.rgb, 0.5), em * 0.5);
			float ex = max(min(sn.x - op_lo.x, op_hi.x - sn.x), 0.0);
			float ez = max(min(sn.y - op_lo.z, op_hi.z - sn.y), 0.0);
			float edge_p = 1.0 - smoothstep(0.0, 1.4, cd);
			float corner_p = (1.0 - smoothstep(0.0, 2.2, ex)) * (1.0 - smoothstep(0.0, 2.2, ez));
			float north = smoothstep(0.1, 0.5, n.z);
			float mscore = moss_edge * edge_p + 0.7 * corner_p + 0.35 * north + 0.3 * em + 0.45 * rim + 0.3 * pnd;
			float mn = 0.6 * op_vn(sn / 0.45, salt + 63.0) + 0.25 * op_vn(sn / 0.17, salt + 64.0) + 0.15 * grit;
			float mv = mn + 0.55 * mscore;
			if (mv > moss_cut) col = mix(col, mv > moss_cut + 0.16 ? c_moss_light : c_moss, 0.8);
			col *= 1.0 - soot_dark * op_q(chim_soot(sn, salt), sn, salt + 65.0);
		} else {
			// ---------------------------------------------------------------- rusty corrugated sheet
			OpCell sc = irregular_cells(vec2(b, aw), vec2(sheet_l, sheet_w), vec2(0.4, 0.5), 0.0, 1.0, salt + 70.0);
			float h1 = op_hash(sc.id, salt + 71.0);
			float h2 = op_hash(sc.id, salt + 72.0);
			float ri = floor(sc.local.y / rib_period);
			float ph = fract(sc.local.y / rib_period);
			float rh = op_hash(vec2(ri, sc.id.x + sc.id.y * 17.0), salt + 73.0);
			float grain = 0.95 + 0.1 * grit;
			bool galv = h1 < new_share;
			bool painted = !galv && h1 < new_share + paint_share;
			col = c_base * (0.85 + 0.3 * h2) * (0.92 + 0.16 * op_fbm(sn / 0.6, salt + 74.0)) * grain;
			// rust blooms by patches; brighter orange where it is thick
			float rb = op_fbm(sn / 0.75, salt + 75.0) + 0.3 * (h2 - 0.5);
			col = mix(col, c_rustb * 0.7, 0.22 * step(0.62, rb));
			// rust running down the ribs: from the top lap of every sheet, from the ridge, and under the bolts
			float lx = sc.local.x;
			float rs = 0.0;
			if (rh < 0.5 && lx < 0.1 + 2.0 * rh * rh * 2.0) rs = 1.0;
			if (rh > 0.6 && dr < 0.3 + 2.5 * (rh - 0.6) * 2.5) rs = 1.0;
			float bolt_rib = mod(ri + floor(h2 * 4.0), 4.0);
			float bh = op_hash(vec2(ri, sc.id.x), salt + 76.0);
			if (bolt_rib < 0.5 && ph > 0.3 && ph < 0.75) {
				if (lx > 0.12 && lx < 0.12 + 2.0 * t1) col *= 0.45; // the bolt head
				else if (lx > 0.12 + 2.0 * t1 && lx < 0.12 + 0.25 + 1.1 * bh && bh > 0.35) col = mix(col, c_rustb * 0.8, 0.8); // rust under it
			}
			if (rs > 0.5 && ph > 0.15 && ph < 0.85) col = mix(col, c_rustb * 0.65, 0.4);
			// galvanized replaced sheet: light grey with its own rust at the seams only; or repainted sheet peeling
			if (galv) {
				col = c_dust * (0.7 + 0.12 * h2) * (0.93 + 0.1 * op_fbm(sn / 0.5, salt + 77.0)) * grain;
			} else if (painted) {
				vec3 pg = (op_hash(sc.id, salt + 78.0) < 0.6 ? c_paint : c_oxide) * (0.7 + 0.2 * h2) * grain;
				float de2 = min(sc.local.y, sc.hi.y - aw);
				float keep = op_fbm(sn / 0.5, salt + 79.0) + 0.5 * h2 - 0.3 - 0.4 * (1.0 - smoothstep(0.0, 0.2, de2 + (op_vn(sn / 0.2, salt + 80.0) - 0.5) * 0.15)) - 0.4 * (1.0 - smoothstep(0.0, 0.5, dr));
				col = mix(col, pg, step(0.45, keep));
			}
			// corrugation, crisp up close only (moire)
			float rib = ph < 0.34 ? 0.78 : (ph > 0.9 ? 1.1 : 1.0);
			col *= mix(1.0, rib, rib_str / 0.2 * nr * 0.9);
			// laps: dark line, light lip, rust bloom along the seams
			float bd = min(min(sc.local.y, sc.hi.y - aw), min(sc.local.x, sc.hi.x - b));
			if (sc.local.y < t1 || sc.local.x < t1) col *= 0.55;
			else if (sc.local.y < 2.0 * t1 || sc.local.x < 2.0 * t1) col *= 1.12;
			float bloom = (1.0 - smoothstep(0.02, 0.1 + 0.12 * op_vn(sn / 0.4, salt + 81.0), bd)) * step(0.4, h2);
			col = mix(col, c_rustb * 0.7, 0.55 * op_q(bloom, sn, salt + 82.0) * (galv ? 0.6 : 1.0));
			// holes: dark, a rust ring round them
			for (int i = 0; i < 10; i++) {
				if (i >= hole_n) break;
				float fi = float(i);
				if (op_hash(vec2(fi, 1.0), salt + 90.0) > hole_chance) continue;
				vec2 ce = op_lo.xz + vec2(0.04 + 0.92 * op_hash(vec2(fi, 2.0), salt + 90.0), 0.04 + 0.92 * op_hash(vec2(fi, 3.0), salt + 90.0)) * ext;
				float r = 0.06 + 0.22 * pow(op_hash(vec2(fi, 4.0), salt + 90.0), 2.0);
				float dh = length((sn - ce) * vec2(1.0, 1.4)) + (op_vn(sn / 0.1, salt + 91.0 + fi) - 0.5) * r * 0.9;
				if (dh < r) { col = op_oil_col.rgb * 0.5; break; }
				else if (dh < r + 3.0 * t1) { col = mix(col, c_rustb * 0.7, 0.8); break; }
			}
			// moss, sparse at the low edge and in the corners
			float em = op_q((1.0 - smoothstep(0.0, 0.5 + 1.2 * op_fbm(vec2(aw / 2.0, 1.5), salt + 92.0), de)), sn, salt + 93.0);
			float mm = 0.65 * op_vn(sn / 0.33, salt + 94.0) + 0.35 * op_vn(sn / 0.12, salt + 95.0);
			col *= 1.0 - 0.15 * em;
			if (mm + 0.5 * em > 1.2 && (de < 1.2 || bd < 0.15)) col = mix(col, c_moss * 0.8, 0.6);
			col *= 1.0 - soot_dark * op_q(chim_soot(sn, salt), sn, salt + 96.0);
		}
		// the place: soot from the character map, big lighter / darker areas along the roof, dust
		vec4 ch = op_char(c);
		col *= 1.0 - 0.3 * ch.r * op_char_str;
		float bg = op_big(c);
		col *= 1.0 + bg * 0.1;
		col = mix(col, c_dust, op_dust * 0.2);
		col *= 1.0 - 0.05 * (1.0 - grit); // texel grit, darker only
		ALBEDO = min(col, cap);
	}
}
