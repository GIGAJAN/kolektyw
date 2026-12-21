// Depot 6 garages and fences as WHOLE objects (#555, #616): sheet-metal garage walls and concrete slab fences / posts drawn in the shader
// from the world position and the box of the whole object (shaders/obj_proc.gdshaderinc has the kit). No texture, no tile, no repeat.
// kind 0 = sheet-metal garage: corrugated sheets of uneven widths, some cut across (a lower sheet replaced), every garage repainted in its
//   own faded colour (green or oxide-red) with some sheets in the other repaint or bare; paint peels from the sheet edges, the foot, the roof
//   edge and the door gap; rust blooms from the ground and along the seams, runs down from the bolt rows, the hinges and the roof edge;
//   dents (hard-edged, lit from above), mud splashed at the foot, a rubbed bare patch beside the door.
// kind 1 = concrete fence panel / post: ONE cast panel per bay (the geometry's panel, its rect in CUSTOM0), each its own tone and soft
//   cast relief, a few replaced by a plain or differently ribbed casting, chipped corners with rust bleeding from the rebar, cracks, damp and mud from the ground (ragged), moss low on the north
//   side, rain runs from the top rail, cement patches.
// Per-vertex frame: CUSTOM2/3 (the AABB of the whole garage / fence run, from Depot6Merge aim()); UV2 = (top y, door side +1 N / -1 S / 0).
// Detail is mostly DARKER than the base; nothing passes `light_cap` x the lightest palette colour of the material.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/obj_proc.gdshaderinc"

uniform float kind = 0.0;
uniform vec3 c_base : source_color;
uniform vec3 c_steel : source_color;
uniform vec3 c_paint : source_color;
uniform vec3 c_oxide : source_color;
uniform vec3 c_rust : source_color;
uniform vec3 c_rust_bright : source_color;
uniform vec3 c_moss : source_color;
uniform vec3 c_dirt : source_color;
uniform float light_cap = 1.08;
uniform float roughness = 0.95;
uniform float specular = 0.1;
// sheet metal
uniform float rib_period = 0.075;
uniform float rib_str = 0.2;
uniform float sheet_w = 0.9;
uniform float sheet_cut = 0.3;       // share of sheets cut across (a lower sheet replaced)
uniform float paint_cut = 0.5;
uniform float paint_bias_min = -0.22; // per garage: some almost bare, some mostly painted
uniform float paint_bias_max = 0.22;
uniform float peel_edge = 0.3;       // how far (m) paint peels in from sheet edges
uniform float rust_rise_min = 0.35;  // rust from the ground up: height (m) it reaches, min / extra
uniform float rust_rise_var = 0.7;
uniform float dent_n = 4.0;
uniform float door_half = 1.2;
uniform float rub_lo = 0.85;
uniform float rub_hi = 1.3;
uniform float rub_reach = 0.55;
// concrete
uniform float panel_pad = 0.22;      // Depot6Sheds.aim pads the panel rect by (panelT + 0.3) / 2 each side (depot6_ground.gd _fence_piece)
uniform float panel_y0 = 0.1;        // shells.json fence panelY
uniform float replaced_share = 0.08; // panels replaced by a newer plain casting
uniform float ribbed_share = 0.12;   // panels from another mould (horizontal ribs)
uniform float spall_amount = 0.0;    // fence: how far the cement skin has weathered off, per panel (0 = layer off; sheds.json)
uniform float tone_shift = 0.14;
uniform float chip_chance = 0.25;
uniform float moss_cut = 1.0;
uniform float moss_h = 0.7;

varying flat vec4 pr; // this panel's rect (x0, z0, x1, z1), CUSTOM0

void vertex() {
	pr = CUSTOM0;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
	OP_VERTEX(wp, wn)
}

void fragment() {
	OpCtx c = op_ctx(UV2.x > op_lo.y + 0.5 && UV2.x <= op_hi.y + 0.01 ? UV2.x : 0.0);
	float salt = c.salt;
	float t1 = 1.0 / texels_per_m;
	float grit = op_hash(c.sp * texels_per_m, salt + 3.0);
	float sd2 = op_hash(vec2(c.sd * 91.0, 1.7), 1.0);
	float nr = 1.0 - smoothstep(2.5, 6.0, fwidth(c.p.x * texels_per_m) + fwidth(c.p.y * texels_per_m));
	vec4 ch = op_char(c);
	ROUGHNESS = roughness;
	SPECULAR = specular;
	METALLIC = 0.0;
	vec3 cap = max(max(c_base, c_oxide), max(c_paint, kind < 0.5 ? c_steel : op_cement_col.rgb)) * light_cap;
	vec3 col;
	if (kind < 0.5) {
		// ---------------------------------------------------------------- sheet-metal garage
		col = c_steel * (0.92 + 0.14 * op_fbm(c.sp / 0.7, salt + 4.0));
		if (!c.side) { // roof edge / sill: bare dark steel with rust specks, dirt
			col = mix(col, c_rust, step(0.7, op_fbm(c.p / 0.17, salt + 5.0)) * 0.55);
			col = mix(col, c_dirt * 0.8, c.up ? 0.25 * step(0.5, op_vn(c.p / 0.6, salt + 6.0)) : 0.0);
			ALBEDO = min(col, cap);
		} else {
			float sb0;
			float sb1;
			float sid = op_cut(c.sp.x, sheet_w, 0.4, 0.0, salt + 1.0, sb0, sb1);
			float hs = op_hash(vec2(sid, 1.0), salt + 2.0);
			float yc = c.lo_y + c.hgt * (0.38 + 0.27 * op_hash(vec2(sid, 2.0), salt + 2.0));
			bool cut = hs < sheet_cut;
			bool lower = cut && c.sp.y < yc;
			float pid = sid * 2.0 + (lower ? 1.0 : 0.0);
			float ptone = op_hash(vec2(pid, 3.0), salt + 3.0);
			float pbias = op_hash(vec2(pid, 4.0), salt + 3.0);
			float yb0 = lower || !cut ? c.lo_y : yc;
			float yb1 = lower ? yc : c.lo_y + c.hgt;
			float lx = c.sp.x - sb0;
			float bd = min(min(lx, sb1 - c.sp.x), min(c.sp.y - yb0, yb1 - c.sp.y)); // to the edge of this sheet
			float sdx = min(lx, sb1 - c.sp.x);
			float ph = fract(lx / rib_period);
			// the door gap (only on the wall that has it)
			float door_w = 0.0;
			float rub = 0.0;
			float cu = (op_lo.x + op_hi.x) * 0.5;
			bool has_door = UV2.y * c.n.z > 0.5 && abs(op_wp.z - (UV2.y > 0.0 ? op_hi.z : op_lo.z)) < 0.4;
			float wob = op_fbm(c.sp / 0.2, salt + 7.0);
			if (has_door) {
				float dd = abs(c.sp.x - cu) - door_half;
				door_w = 1.0 - smoothstep(0.0, rub_reach, dd + (wob - 0.5) * 0.3);
				float hh = smoothstep(rub_lo - 0.15, rub_lo, c.sp.y) * (1.0 - smoothstep(rub_hi, rub_hi + 0.15, c.sp.y));
				rub = door_w * hh * step(0.3, op_vn(c.sp / 0.14, salt + 8.0));
			}
			// paint: the garage's own repaint (green or oxide), some sheets in the other repaint, a few bare
			bool main_green = sd2 < 0.55;
			float which = op_hash(vec2(pid, 5.0), salt + 3.0);
			vec3 pg = (which < 0.66 ? main_green : !main_green) ? c_paint : c_oxide;
			pg *= 0.62 + 0.3 * ptone;
			pg = mix(pg, vec3(dot(pg, vec3(0.333))), 0.2);
			float pv = 0.62 + 0.3 * (pbias - 0.5) + 0.35 * (op_fbm(c.sp / 0.5, salt + 9.0) - 0.5) + 0.12 * (grit - 0.5) + mix(paint_bias_min, paint_bias_max, sd2);
			pv -= 0.5 * (1.0 - smoothstep(0.0, peel_edge, bd + (op_vn(c.sp / 0.15, salt + 10.0) - 0.5) * 0.2));
			pv -= 0.5 * (1.0 - smoothstep(0.0, 0.5, c.h + (wob - 0.5) * 0.3)) + 0.25 * (1.0 - smoothstep(0.0, 0.25, c.t));
			pv -= 0.6 * door_w + 0.9 * rub;
			pv -= which > 0.92 ? 1.0 : 0.0; // a bare sheet, never painted
			float painted = step(paint_cut, pv);
			col = mix(col, pg, painted);
			// rust: from the ground up (ragged, per sheet), along the seams, under bolts, hinges and the roof edge
			float rise = rust_rise_min + rust_rise_var * op_fbm(vec2(c.sp.x / 1.3, 0.5), salt + 11.0) + 0.3 * ptone;
			float fg = op_q(1.0 - smoothstep(0.0, rise, c.h + (wob - 0.5) * 0.3), c.sp, salt + 12.0);
			float rusty = fg * step(0.3, op_vn(c.sp / 0.12, salt + 13.0) + 0.45 * fg);
			float seam = (1.0 - smoothstep(0.0, 0.06 + 0.08 * wob, sdx)) * step(0.3, hs) * (0.35 + 0.65 * (1.0 - smoothstep(0.0, 2.0, c.h)));
			rusty = max(rusty, op_q(seam, c.sp, salt + 14.0) * 0.8);
			if (cut) rusty = max(rusty, (1.0 - smoothstep(0.0, 0.05, abs(c.sp.y - yc))) * 0.7); // rust along the cross lap
			// bolt rows (low and under the eaves): positions at uneven spacing; rust runs down from some of the upper ones
			float bb0;
			float bb1;
			op_cut(c.sp.x, 0.33, 0.4, 0.0, salt + 15.0, bb0, bb1);
			float bx = (bb0 + bb1) * 0.5;
			float bhh = op_hash(vec2(bx * 7.0, 1.0), salt + 16.0);
			float in_col = step(abs(c.sp.x - bx), 1.5 * t1);
			float bolt = in_col * max(step(abs(c.h - 0.12), 1.5 * t1), step(abs(c.t - 0.12), 1.5 * t1));
			float stk = in_col * step(0.12 + 2.0 * t1, c.t) * step(c.t, 0.12 + 0.2 + 1.0 * bhh * bhh) * step(0.62, bhh);
			rusty = max(rusty, max(stk * 0.8, bolt * 0.9));
			// hinges on the door wall: rust streak down from each
			if (has_door) {
				for (int i = 0; i < 2; i++) {
					float hx = cu + (i == 0 ? -1.0 : 1.0) * (door_half + 0.06);
					for (int k = 0; k < 3; k++) {
						float hy = 0.35 + float(k) * 0.65;
						if (hy > c.hgt - 0.4) continue;
						float hl = 0.3 + 0.7 * op_hash(vec2(float(i * 3 + k), 2.0), salt + 17.0);
						float within = step(abs(c.sp.x - hx), 2.0 * t1) * step(c.sp.y, hy) * step(hy - hl, c.sp.y);
						float hinge = step(abs(c.sp.x - hx), 4.0 * t1) * step(abs(c.sp.y - hy), 3.0 * t1);
						rusty = max(rusty, max(within * 0.7, hinge));
						if (hinge > 0.5) col = c_steel * 0.6;
					}
				}
			}
			rusty = max(rusty, (1.0 - painted) * step(0.72, op_vn(c.sp / 0.07, salt + 18.0)) * 0.5); // bare steel flecks
			rusty *= 1.0 - 0.6 * rub;
			vec3 rc = mix(c_rust, c_rust_bright, 0.3 * step(0.55, op_fbm(c.sp / 0.4, salt + 19.0))) * (0.85 + 0.15 * wob);
			col = mix(col, rc, rusty * 0.8);
			col = mix(col, c_steel * 1.5, rub * 0.7); // rubbed patch: bare, slightly lighter steel
			// corrugation and laps
			col *= 1.0 - mix(0.0, rib_str, nr) * (ph < 0.34 ? 1.0 : 0.0);
			if (sdx < t1) col *= 0.55;
			else if (sdx < 2.0 * t1) col *= 1.12;
			if (cut && abs(c.sp.y - yc) < t1) col *= 0.6;
			// dents: hard-edged hollows, light above the shadowed lower rim
			for (int i = 0; i < 6; i++) {
				if (float(i) >= dent_n) break;
				float fi = float(i);
				if (op_hash(vec2(fi, 1.0), salt + 20.0) > 0.7) continue;
				vec2 ce = vec2(op_lo.x + (0.1 + 0.8 * op_hash(vec2(fi, 2.0), salt + 20.0)) * c.len, c.lo_y + (0.2 + 0.55 * op_hash(vec2(fi, 3.0), salt + 20.0)) * c.hgt);
				float rr = 0.18 + 0.3 * op_hash(vec2(fi, 4.0), salt + 20.0);
				float dq = length((c.sp - ce) / vec2(1.0, 0.75)) / rr;
				if (dq < 1.0) col *= (c.sp.y > ce.y ? 0.86 : 1.1);
				else if (dq < 1.0 + 3.0 * t1 / rr && c.sp.y < ce.y) col *= 0.82;
			}
			// mud splashed at the foot, soot under the roof edge, oil near the ground, corner dirt, big darker areas, rust runs from the top
			vec3 gd = op_ground(c);
			col = mix(col, c_dirt * 0.8, gd.x * 0.5 * clamp(op_grime_str, 0.0, 1.0));
			col *= 1.0 - 0.1 * gd.y;
			col = mix(col, op_oil_col.rgb, ch.g * op_char_str * (1.0 - smoothstep(0.1, 0.6, c.h)) * step(0.4, op_vn(c.sp / 0.5, salt + 21.0)) * 0.6);
			col = mix(col, op_soot_col.rgb, clamp(op_soot(c) * op_soot_str * (0.5 + ch.r * op_char_str), 0.0, 0.6));
			col = mix(col, c_rust, op_edge(c) * op_edge_str * 0.6);
			col = mix(col, c_rust_bright * 0.8, op_rain(c) * op_rain_str * 0.7);
			col *= 1.0 + op_big(c) * op_big_amount * 0.4;
			col *= 1.0 - 0.06 * (1.0 - grit);
			ALBEDO = min(col, cap);
		}
	} else {
		// ---------------------------------------------------------------- concrete fence slabs / posts
		if (c.up) { // top of a rail or post: dusty, a little moss
			col = c_base * (0.9 + 0.15 * op_fbm(c.p / 0.9, salt + 30.0));
			col = mix(col, c_dirt, 0.25 * step(0.5, op_vn(c.p / 0.2, salt + 31.0)));
			col = mix(col, c_moss, 0.5 * step(0.7, op_fbm(c.p / 0.3, salt + 32.0)));
			ALBEDO = min(col, cap);
		} else if (!c.side) {
			ALBEDO = min(c_base * 0.6, cap);
		} else {
			// ONE cast panel per bay, post to post, as the geometry builds it (depot6_ground.gd _fence_piece / _panel_relief): no joints
			// of its own inside a panel. The panel's ends come from its rect in CUSTOM0 (Depot6Sheds.aim, padded by panel_pad).
			bool pxn = abs(c.n.x) > 0.5;
			float pu0 = (pxn ? pr.y : pr.x) + panel_pad;
			float pu1 = (pxn ? pr.w : pr.z) - panel_pad;
			float plen = max(pu1 - pu0, 0.3);
			bool in_panel = pr.z > pr.x && c.p.x > pu0 - 0.05 && c.p.x < pu1 + 0.05 && plen < 8.0;
			vec2 pid = in_panel ? vec2(floor(pu0 * 10.0 + 0.5), floor((pxn ? pr.x : pr.y) * 10.0 + 0.5)) : vec2(floor(c.p.x / 3.0), 0.0);
			vec2 pl = vec2(in_panel ? c.p.x - pu0 : mod(c.p.x, 3.0), c.p.y - panel_y0); // panel-local metres
			float pw = in_panel ? plen : 3.0;
			float ph = max(c.lo_y + c.hgt - panel_y0, 0.5);
			float sid = op_hash(pid, salt + 41.0);
			float mould = op_hash(pid, salt + 42.0); // < replaced: a newer plain casting; < replaced + ribbed: another mould
			bool plain = mould < replaced_share;
			bool ribbed = !plain && mould < replaced_share + ribbed_share;
			col = c_base * (1.0 - tone_shift * 0.5 + tone_shift * sid) * (plain ? 1.07 : 1.0) * (ribbed ? 0.96 : 1.0);
			col *= 0.95 + 0.1 * op_fbm(c.sp / 1.1, salt + 43.0);
			// surface grain: each casting weathered its own way (a fresh smooth one beside a pitted one), coarser low by the ground
			float ga = (0.01 + 0.2 * op_hash(pid, salt + 60.0) * op_hash(pid, salt + 60.0)) * (0.6 + 0.8 * (1.0 - smoothstep(0.0, 1.2, c.h)));
			ga *= plain ? 0.3 : 1.0;  // a replaced casting is newer: its skin is still smooth
			col *= 1.0 - ga + 2.0 * ga * op_hash(c.sp * texels_per_m, salt + 36.0);
			// weathered skin: on some castings the cement skin has gone in hand-sized blotches (rougher, darker aggregate showing, a
			// lighter rim where it broke off), on others hardly at all; more low down where frost and splash work on it
			// (the oldest castings: rain and sun have bleached them lightest, sid, and taken the most skin)
			float wk = smoothstep(0.55, 0.9, sid) * spall_amount * (0.25 + 1.0 * (1.0 - smoothstep(0.4, 1.4, c.h)));
			if (wk > 0.0 && !plain) {
				float sv = op_vn(c.sp / 0.3, salt + 65.0) * 0.7 + op_vn(c.sp / 0.11, salt + 66.0) * 0.3;
				float sp_cut = 1.0 - 0.9 * wk;
				if (sv > sp_cut) col *= 0.5 + 0.26 * op_hash(floor(c.sp * texels_per_m * 0.5), salt + 67.0);
				else if (sv > sp_cut - 0.04) col *= 1.08;
			}
			// cast relief, the panel's own mould laid out on the panel: soft pyramids (or ribs), shaded as if lit from above
			if (!plain && nr > 0.0) {
				float rv = 1.0;
				if (ribbed) {
					float fy = fract(pl.y / 0.25);
					rv = fy < 0.18 ? 0.88 : (fy > 0.82 ? 1.08 : 1.0);
				} else {
					float mp = 0.42 + 0.26 * op_hash(pid, salt + 64.0); // the moulds were not all alike: pyramid size (m) per casting
					float nx = max(1.0, floor(pw / mp + 0.5));
					float ny = max(1.0, floor(ph / mp + 0.5));
					vec2 pf = fract(pl / vec2(pw / nx, ph / ny)) * 2.0 - 1.0;
					if (pf.y > abs(pf.x)) rv = 1.1;
					else if (pf.y < -abs(pf.x)) rv = 0.87;
					else rv = pf.x < 0.0 ? 1.0 : 0.94;
				}
				// how crisp the mould came out differs per casting, and the relief wears flat where mud and boots reach it
				float crisp = 0.05 + 1.1 * op_hash(pid, salt + 61.0) * op_hash(pid, salt + 62.0) + 0.15 * step(0.7, op_hash(pid, salt + 63.0));
				col *= mix(1.0, rv, crisp * (0.55 + 0.45 * smoothstep(0.2, 1.0, c.h)) * nr);
			}
			// chipped corner of THIS panel, rebar showing, rust bleeding down from it
			float chp = op_hash(pid, salt + 44.0);
			if (chp < chip_chance) {
				bool right = op_hash(pid, salt + 45.0) < 0.5;
				bool top = op_hash(pid, salt + 46.0) < 0.6;
				vec2 cn = vec2(right ? pw : 0.0, top ? ph : 0.0);
				float cs = 0.08 + 0.17 * op_hash(pid, salt + 47.0);
				vec2 dq = abs(pl - cn);
				float rag = (op_hash(c.sp * texels_per_m, salt + 48.0) - 0.5) * 0.04;
				if (dq.x + dq.y < cs + rag) {
					col = c_base * 0.55;
					if (abs(dq.y - cs * 0.4) < t1 && dq.x < cs) col = c_rust_bright * 0.8; // the rebar
				} else if (dq.x + dq.y < cs + 3.0 * t1 + rag) col *= 1.12;
				if (top && abs(pl.x - cn.x) < 2.5 * t1 + 0.04 * op_vn(vec2(c.sp.y / 0.3, 1.0), salt + 49.0) && pl.y < cn.y - cs && pl.y > cn.y - cs - 0.25 - 0.8 * op_hash(pid, salt + 50.0)) col = mix(col, c_rust, 0.3);
			}
			// air-hole pits: sparse, everywhere
			col *= 1.0 - 0.14 * step(1.0 - 0.08 * sid * sid, op_hash(floor(c.sp * texels_per_m * 0.5), salt + 52.0));
			// cement patches (kind 0 smears, 1 faded paint), dirt layers continue over them
			float pk;
			float pe;
			float pm = op_patch(c, pk, pe);
			if (pm > 0.0) {
				vec3 pc2 = pk < 0.5 ? op_cement_col.rgb * (0.86 + 0.2 * op_fbm(c.sp / 0.35, salt + 53.0)) : op_paint_col.rgb * (0.8 + 0.2 * op_fbm(c.sp / 0.3, salt + 54.0));
				col = mix(col, pc2 * (1.0 - 0.3 * pe), 0.85);
			}
			col *= 1.0 + op_big(c) * op_big_amount * 0.9;
			// mud splash and damp from the ground, moss low on the north side, soot, rain runs, cracks, corners
			vec3 gd = op_ground(c);
			// the oldest, rough castings hold the dirt, smoother ones shed it: every panel has its own dirt level, not one even band (#616)
			float hold = plain ? 0.5 : mix(0.5, 1.8, smoothstep(0.3, 0.9, sid));
			gd = min(gd * hold, vec3(1.0));
			col = mix(col, c_dirt * 0.6, clamp(gd.x * op_grime_str, 0.0, 0.92));
			col *= 1.0 - 0.36 * gd.y;
			col = mix(col, op_damp_col.rgb * 0.75, gd.y * op_damp_str * 0.8 * step(0.35, op_vn(c.sp / 0.45, salt + 55.0)));
			float north = smoothstep(-0.1, 0.5, c.n.z); // moss and damp climb higher on the north side
			col = mix(col, op_damp_col.rgb * 0.75, gd.y * 0.5 * north * step(0.45, op_vn(c.sp / 0.6, salt + 59.0)));
			float mv = 0.6 * op_vn(c.sp / 0.33, salt + 56.0) + 0.3 * op_vn(c.sp / 0.12, salt + 57.0) + 0.1 * grit + 0.4 * north - 0.5 * (c.h / moss_h) + 0.15;
			if (mv > moss_cut && c.h < moss_h) col = mix(col, c_moss, 0.8);
			col = mix(col, op_oil_col.rgb, ch.g * op_char_str * (1.0 - smoothstep(0.1, 0.5, c.h)) * 0.5 * step(0.4, op_vn(c.sp / 0.5, salt + 58.0)));
			col = mix(col, op_soot_col.rgb, clamp(op_soot(c) * op_soot_str * hold * (0.4 + ch.r * op_char_str) * (0.5 + 1.0 * op_vn(vec2(c.sp.x / 9.0, 4.5), salt + 35.0)), 0.0, 0.6));
			col = mix(col, op_rust_col.rgb * 1.2, op_rain(c) * op_rain_str * 0.7);
			col = mix(col, mix(op_soot_col.rgb, op_rust_col.rgb, 0.5), op_edge(c) * op_edge_str * 0.5);
			float ck = op_crack(c);
			col *= 1.0 - step(0.9, ck) * op_crack_str * 0.5 * nr;
			col *= 1.0 - 0.05 * sid * (1.0 - grit);
			col = mix(col, op_dust_col.rgb, op_dust * 0.4);
			ALBEDO = min(col, cap);
		}
	}
}
