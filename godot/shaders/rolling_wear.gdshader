// Depot 6 rolling stock (#562, #616): every wagon and the shunter is painted as ONE object, entirely in the shader. No tile, no repeat, no base
// texture: the surface is a function of the world position and of the SHAPE of the wagon (its frame: CUSTOM2/3 from Depot6Merge for the merged
// wagons, instance uniforms obj_lo_seed / obj_hi_tag for the shunter and box wagon .glb meshes, see obj_proc.gdshaderinc). Every wagon has its
// own seed, so two wagons next to each other are of one family and still clearly different. Patterns come from the world position, so boards,
// sheets and straps run across mesh joins; wagons stand still, so world space does not swim.
//   kind 0 planks  : horizontal boards of unequal length (butts anywhere), vertical straps with rivets, a replaced fresh board here and there,
//                    paint worn off along board edges and the foot, repainted stretches (outlines follow the boards), a blank dark panel with
//                    stencilled number-like marks, rust running down from the rivets
//   kind 1 sheets  : riveted steel sheets of unequal size, rows shifted, some sheets repainted a different shade, rust bleeding from the seams
//   kind 2 enamel  : coach / loco green: big smooth panels, hairline seams, sparse rivet rows, faded and repainted panels
//   kind 3 steel   : bogies, frames, roof: dark plates, oil, brake dust, orange rust at the edges
//   kind 4 plain   : one painted colour (yellow, black) with the dirt layers
//   kind 5 wood    : bare dark floor planks
//   kind 6 decal   : a one-off painted picture of the model (box wagon .glb: lettering and graffiti, sampled once by UV, never repeated) + dirt
//   kind 7 hazard  : yellow / black diagonal warning stripes of the buffer beams, worn
// Dirt by the shape of the wagon: grime and brake dust rising from the rail (thicker around the bogies), oil, rust at the sill, soot and rain
// streaks from the roof edge, scrapes where loading happened (middle of the side), corner dirt, big lighter / darker stretches. Everything on the
// 40 px/m texel grid, masks in hard levels. Numbers: uniforms of materials/rolling/*.tres and data/wear_layers.json "rollingProc".
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/obj_proc.gdshaderinc"

uniform sampler2D decal_tex : source_color, filter_nearest_mipmap, repeat_disable;
uniform int kind = 0;
uniform vec4 albedo_color : source_color = vec4(0.431, 0.231, 0.173, 1.0);
uniform float roughness = 0.92;
uniform float specular = 0.2;
uniform float wear = 1.0;
uniform float sill_h = 1.2;          // height of the body floor above the rail head (m): rust and the lower grime line sit here
uniform float bog_a = 0.32;          // bogies sit at 0.5 +- bog_a of the wagon length: brake dust gathers there
uniform float tone_var = 0.5;        // how much the paint tone differs between wagons (family resemblance)
uniform float plank_h = 0.145;       // board height (m), strap pitch (m)
uniform float strap_pitch = 1.1;
uniform float sheet_w = 1.9;         // steel sheets (m)
uniform float sheet_h = 1.1;
uniform float loss_amount = 0.5;     // how much paint is gone (0..1)
uniform float rust_amount = 0.5;
uniform float repaint_p = 0.45;      // share of stretches repainted in another shade
uniform float stencil_p = 0.6;       // chance that a wagon side carries a stencil panel
uniform float scrape_str = 0.5;
uniform float brake_str = 1.0;
uniform vec4 wood_col : source_color = vec4(0.353, 0.275, 0.196, 1.0);   // WOOD: fresh replacement boards
uniform vec4 bare_col : source_color = vec4(0.357, 0.329, 0.263, 1.0);   // DIRT: weathered grey wood where paint is gone
uniform vec4 chalk_col : source_color = vec4(0.569, 0.557, 0.494, 1.0);  // WHITEWASH_DARK: faded stencil
uniform vec4 rust_hot : source_color = vec4(0.525, 0.318, 0.173, 1.0);   // RUST_BRIGHT
uniform vec4 yellow_col : source_color = vec4(0.702, 0.604, 0.29, 1.0);  // SAFETY_YELLOW_FADED
uniform vec4 decal_paint : source_color = vec4(0.431, 0.231, 0.173, 1.0);
uniform vec4 black_col : source_color = vec4(0.118, 0.114, 0.106, 1.0);  // WARNING_BLACK

// dirt that keeps the structure underneath: the dirt colour is scaled by the pixel's own brightness (boards, seams and rivets show through)
vec3 dirty(vec3 alb, vec3 dirt, float k) {
	return mix(alb, dirt * (0.4 + 2.2 * dot(alb, vec3(0.299, 0.587, 0.114))), clamp(k, 0.0, 1.0));
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
	OP_VERTEX(wp, wn)
}

// ---------------------------------------------------------------- small pieces
// stencilled digit-like marks: 4x6 texel glyphs in 5x8 cells, seven-segment style, some cells are blank (a space)
float glyph(vec2 lp, float salt) {
	vec2 tx = floor(lp * texels_per_m);
	vec2 gi = floor(tx / vec2(5.0, 8.0));
	vec2 lt = tx - gi * vec2(5.0, 8.0);
	if (lt.x > 3.5 || lt.y > 5.5) return 0.0;
	if (op_hash(gi, salt) < 0.14) return 0.0;
	float on = 0.0;
	on += (lt.y > 4.5 && op_hash(gi, salt + 1.0) < 0.6) ? 1.0 : 0.0;
	on += (lt.y > 1.5 && lt.y < 3.5 && op_hash(gi, salt + 2.0) < 0.5) ? 1.0 : 0.0;
	on += (lt.y < 0.5 && op_hash(gi, salt + 3.0) < 0.6) ? 1.0 : 0.0;
	on += (lt.x < 0.5 && lt.y > 2.5 && op_hash(gi, salt + 4.0) < 0.6) ? 1.0 : 0.0;
	on += (lt.x < 0.5 && lt.y < 3.5 && op_hash(gi, salt + 5.0) < 0.6) ? 1.0 : 0.0;
	on += (lt.x > 2.5 && lt.y > 2.5 && op_hash(gi, salt + 6.0) < 0.6) ? 1.0 : 0.0;
	on += (lt.x > 2.5 && lt.y < 3.5 && op_hash(gi, salt + 7.0) < 0.6) ? 1.0 : 0.0;
	return clamp(on, 0.0, 1.0);
}

// Per-wagon state from the seed, so wagons differ in the big picture: 0 = old faded pinkish oxide, 1 = freshly repainted darker with patches of
// the old paint showing, 2 = heavily rusted with many replaced grey boards. (k 4.3: neighbours with seeds ~0.3 apart land in different states.)
int wagon_state(float sd) {
	return int(floor(fract(sd * 4.3) * 3.0));
}

// vertical boards (the old PKP / PRL covered wagons: boards 0.15-0.2 m wide stand on end, unequal lengths with butt joints, held by 3 uneven
// steel belts, a sliding door with a diagonal brace), kind 0; also the wood of kind 5. paint = the wagon's paint tone. lost = paint gone
// (0..1), metal = belt / rivet pixel. Cell space: x = along the board (up), y = across.
vec3 body_planks(OpCtx c, vec3 paint, float near, float ps, bool painted, out float lost, out float metal) {
	float t = 1.0 / texels_per_m;
	vec2 p = c.p;
	metal = 0.0;
	int st = wagon_state(c.sd);
	float lossk = st == 0 ? 0.8 : (st == 1 ? 0.3 : 1.7);
	float freshk = st == 0 ? 0.3 : (st == 1 ? 0.2 : 2.2);
	float rustk = st == 0 ? 0.7 : (st == 1 ? 0.5 : 1.5);
	if (painted) {
		if (st == 0) paint = mix(paint, vec3(0.62, 0.42, 0.38), 0.4) * 1.12;
		else if (st == 1) paint *= 0.74;
		else paint = mix(paint, op_rust_col.rgb * 1.3, 0.3);
	}
	OpCell pc = irregular_cells(vec2(p.y, p.x), vec2(painted ? 1.9 : 1.6, 0.17), vec2(0.85, 0.7), 0.0, 1.0, ps + 310.0);
	float idr = op_hash(pc.id, ps + 311.0);
	float idr2 = op_hash(pc.id, ps + 312.0);
	float crisp = 0.3 + 1.5 * smoothstep(0.3, 0.7, op_vn(vec2(p.x / 8.0, 0.5), ps + 400.0));
	vec2 bc = vec2((pc.lo.y + pc.hi.y) * 0.5, (pc.lo.x + pc.hi.x) * 0.5); // board centre (x, y) in face coords
	// replaced boards: a fresh greyer batch, mostly in clusters (one bay got a repair)
	float clus = op_vn(bc / vec2(1.7, 3.1), ps + 313.0);
	bool fresh = painted && idr < 0.03 * freshk + 0.3 * freshk * smoothstep(0.62, 0.8, clus);
	vec3 col = paint * (1.0 + (idr - 0.5) * 0.06 * crisp);
	// stretches of boards painted from their own tin; in a freshly repainted wagon the odd stretch is still the old faded paint
	float zb0;
	float zb1;
	float zk = op_cut(p.x + (op_hash(vec2(pc.id.y, 3.0), ps + 314.0) - 0.5) * 0.5, 3.4, 0.5, 0.0, ps + 315.0, zb0, zb1);
	float zr = op_hash(vec2(zk, 1.0), ps + 316.0);
	if (painted) col *= 0.9 + 0.2 * op_hash(vec2(zk, 7.0), ps + 319.5);
	float ztop = c.lo_y + sill_h + 0.2 + op_hash(vec2(zk, 2.0), ps + 317.0) * 1.8;
	if (painted && zr < repaint_p && pc.lo.x < ztop) {
		vec3 rp = st == 1 ? mix(paint / 0.74, vec3(0.62, 0.42, 0.38), 0.4) : (op_hash(vec2(zk, 3.0), ps + 318.0) < 0.5 ? paint * 0.8 : mix(paint, op_paint_col.rgb * 0.8, 0.45));
		col = rp * (1.0 + (idr2 - 0.5) * 0.08 * crisp);
	}
	float grain = op_vn(vec2(p.x / 0.02, p.y / 0.5), ps + 319.0);
	// paint loss: per board (some boards flake much more), more at board edges, near the ends of a board and at the ends of the wagon
	float edge_d = min(pc.local.y, pc.hi.y - p.x);
	float ln = op_fbm(vec2(p.x / 0.7, p.y / 0.8), ps + 320.0);
	float lm = ln * 0.55 + (idr2 - 0.5) * 0.5 + (edge_d < 0.03 ? 0.14 : 0.0) + (min(pc.local.x, pc.hi.x - p.y) < 0.06 ? 0.12 : 0.0) + (1.0 - smoothstep(0.0, 1.5, min(c.p.x - c.lo_u, c.lo_u + c.len - c.p.x))) * 0.12;
	float lt = loss_amount * lossk * (kind == 6 ? 0.5 : 1.0);
	col *= 1.0 + (idr - 0.5) * 0.06; // some boards were painted a shade apart
	lost = op_q(smoothstep(0.62 - lt * 0.35, 0.95 - lt * 0.35, lm), c.sp, ps + 321.0) * wear;
	vec3 wood = mix(bare_col.rgb, wood_col.rgb, 0.5) * (1.0 + (grain - 0.5) * 0.5 * crisp);
	if (!painted) {
		col = mix(wood_col.rgb * 0.8, bare_col.rgb, 0.4 + 0.4 * idr) * (0.75 + 0.5 * grain) * (1.0 + (idr2 - 0.5) * 0.3);
		lost = 0.0;
	} else if (fresh) {
		col = mix(wood_col.rgb, bare_col.rgb, 0.4 + 0.3 * idr2) * (0.8 + 0.3 * grain);
		lost *= 0.15;
	}
	col = mix(col, wood, lost);
	col *= 1.0 + (op_hash(c.sp * texels_per_m, ps + 401.0) - 0.5) * 0.06 * crisp;
	// door: a sliding door (most wagons have it on this side) with a frame and a diagonal brace
	float side_s = c.n.x + c.n.z > 0.0 ? 1.0 : 0.0;
	float body_h = max(c.hgt - sill_h, 0.5);
	bool has_door = painted && c.len > 6.0 && (st != 2 || side_s > 0.5); // the rusty wagon has its door on one side only
	float dx = c.lo_u + c.len * ((st == 0 ? 0.14 : (st == 1 ? 0.58 : 0.38)) + 0.1 * op_hash(vec2(side_s, 21.0), ps + 341.5));
	float dw = 1.7 + 0.4 * op_hash(vec2(side_s, 22.0), ps + 342.5);
	float dy0 = c.lo_y + sill_h + 0.08;
	float dy1 = dy0 + min(2.1, body_h - 0.5);
	bool in_door = has_door && p.x > dx && p.x < dx + dw && p.y > dy0 && p.y < dy1;
	if (in_door) {
		col *= 0.9;
		float lx = p.x - dx;
		float diag = abs((p.y - dy0) - (dy1 - dy0) / dw * lx) * dw / sqrt(dw * dw + (dy1 - dy0) * (dy1 - dy0));
		float frame_d = min(min(lx, dx + dw - p.x), min(p.y - dy0, dy1 - p.y));
		if (diag < 0.05 || frame_d < 0.05) col = mix(col, paint * 0.62, 0.85);
		else if (diag < 0.065 || frame_d < 0.065) col *= 0.8;
	}
	// stencil panel on the other half of the side: a dark repainted rectangle whose edges are board edges, with number-like marks
	if (painted && c.len > 6.0 && op_hash(vec2(side_s, 9.0), ps + 322.0) < stencil_p) {
		float dc = has_door ? (dx - c.lo_u + dw * 0.5) / c.len : 0.5;
		float pw = 1.5 + 0.8 * op_hash(vec2(side_s, 11.0), ps + 324.0);
		float px = dc > 0.5 ? c.lo_u + 0.8 + (dx - c.lo_u - pw - 1.6) * op_hash(vec2(side_s, 10.0), ps + 323.0) : dx + dw + 0.8 + (c.lo_u + c.len - dx - dw - pw - 1.6) * op_hash(vec2(side_s, 10.0), ps + 323.0);
		float py0 = c.lo_y + sill_h + 0.5 + 0.9 * op_hash(vec2(side_s, 12.0), ps + 325.0);
		if (!has_door) px = c.lo_u + c.len * (0.12 + 0.62 * op_hash(vec2(side_s, 10.0), ps + 323.0));
		if (bc.x > px && bc.x < px + pw && p.y > py0 && p.y < py0 + 0.6) {
			col = mix(col, black_col.rgb * 1.1, 0.8) * (1.0 + (idr - 0.5) * 0.1);
			if (op_hash(vec2(side_s, 13.0), ps + 326.0) < 0.65) { // stencilled, or left blank
				vec2 lp = p - vec2(px + 0.1, py0 + 0.11);
				float g = max(glyph(lp, ps + 327.0), glyph(lp - vec2(0.0, 0.24), ps + 328.0));
				col = mix(col, chalk_col.rgb * 0.85, g * (0.55 + 0.35 * (1.0 - lost)) * near);
			}
		}
	}
	// gaps and butts (crisp up close)
	if (pc.local.y < t || pc.hi.y - p.x < t) col *= 1.0 - 0.2 * min(crisp, 1.0);
	if (pc.local.x < t) col *= 1.0 - 0.3 * min(crisp, 1.0);
	else if (pc.hi.x - p.y < t) col *= 1.0 + 0.05 * crisp;
	// three steel belts at uneven heights (every wagon has its own), slightly out of level, rivets in a row, rust running down from them
	float ra = rust_amount * rustk;
	for (int k = 0; k < 3; k++) {
		float fk = k == 0 ? 0.06 + 0.22 * op_hash(vec2(1.0, c.sd * 91.0), 5.0) : (k == 1 ? 0.35 + 0.28 * op_hash(vec2(2.0, c.sd * 91.0), 5.0) : 0.72 + 0.22 * op_hash(vec2(3.0, c.sd * 91.0), 5.0));
		float yb = c.lo_y + sill_h + body_h * fk + (p.x - c.lo_u) * 0.004 * (op_hash(vec2(float(k), c.sd * 91.0), 6.0) - 0.5);
		float dd = p.y - yb;
		float ad = abs(dd);
		float sg0;
		float sg1;
		float sgi = op_cut(p.x, 1.7, 0.9, float(k), ps + 338.0, sg0, sg1);
		float sgh = op_hash(vec2(sgi, float(k)), ps + 339.0);
		if (painted && ad < 0.04 && !in_door && sgh > 0.16) {
			float sh = op_hash(vec2(float(k), c.sd * 91.0), 7.0);
			vec3 sc = paint * mix(vec3(0.95), vec3(0.72, 0.7, 0.72), min(crisp, 1.0)) * (0.65 + 0.6 * sgh);
			sc = mix(sc, bare_col.rgb * 0.5, lost * 0.7);
			float rp = 7.0 + floor(sh * 7.0);
			float rx = floor((p.x + sh * 0.7) * texels_per_m);
			bool rv_on = op_hash(vec2(floor(rx / rp), float(k)), ps + 336.0) > 0.18;
			bool riv = rv_on && ad < 0.014 && mod(rx, rp) < 2.0;
			bool rsh = rv_on && ad < 0.014 && mod(rx - 1.0, rp) < 2.0 && !riv;
			if (ad > 0.034) sc *= 0.75;
			if (riv) sc *= 1.0 + 0.25 * min(crisp, 1.0);
			if (rsh) sc *= 1.0 - 0.3 * min(crisp, 1.0);
			col = sc;
			metal = 1.0;
		} else if (painted && dd < -0.03) {
			float sh = op_hash(vec2(float(k), c.sd * 91.0), 7.0);
			float rp = 7.0 + floor(sh * 7.0);
			float rx = floor((p.x + sh * 0.7) * texels_per_m);
			float hk = op_hash(vec2(floor(rx / rp), float(k) + 3.0), ps + 333.0);
			float len = 0.12 + hk * 0.7;
			if (mod(rx, rp) < 2.0 && hk < 0.5 && -dd < len && op_hash(vec2(floor(rx / rp), float(k)), ps + 336.0) > 0.18) {
				col = mix(col, op_rust_col.rgb, 0.7 * (1.0 - -dd / len) * ra * 1.6);
			}
		}
	}
	// rust scabs at board butts in a rusty wagon: flakes, no circles
	if (painted && st == 2 && min(pc.local.x, pc.hi.x - p.y) < 0.05 && op_hash(c.sp * texels_per_m, ps + 337.0) < 0.5) {
		col = mix(col, rust_hot.rgb * 0.8, 0.6);
	}
	return col;
}

// steel sheets, kinds 1 / 2 / 3
vec3 body_sheets(OpCtx c, vec3 paint, float near, float ps, vec2 cell, vec2 jit, float stag, float riv_p, out float lost, out float metal) {
	float t = 1.0 / texels_per_m;
	vec2 p = c.p;
	metal = 1.0;
	OpCell pc = irregular_cells(p, cell, jit, stag, 1.0, ps + 340.0);
	float idr = op_hash(pc.id, ps + 341.0);
	float idr2 = op_hash(pc.id, ps + 342.0);
	vec3 col = paint * (1.0 + (idr - 0.5) * 0.12);
	// a sheet that was repainted in another shade: the outline is the sheet's own edge
	if (kind != 3 && idr2 < repaint_p * 0.55) {
		bool dark = op_hash(pc.id, ps + 343.0) < 0.5;
		col = dark ? paint * vec3(0.8, 0.82, 0.8) : mix(paint, op_paint_col.rgb * 0.85, 0.35);
	}
	// stretches of faded paint across several sheets
	float fn = op_fbm(p / 2.4, ps + 344.0);
	col = mix(col, mix(vec3(dot(col, vec3(0.299, 0.587, 0.114))), op_paint_col.rgb * 0.9, 0.5), smoothstep(0.5, 0.7, fn) * 0.5);
	// paint loss: worn at the seams, the foot and in blotches, showing orange / dark rust
	float ln = op_fbm(p / 0.9, ps + 345.0);
	float seam_d = pc.joint;
	float lm = ln * 0.75 + (seam_d < 0.04 ? 0.2 : 0.0) + (1.0 - smoothstep(0.0, 1.2, c.h - sill_h)) * 0.06 + (idr - 0.5) * 0.2;
	lost = op_q(smoothstep(0.66 - loss_amount * 0.35, 0.97 - loss_amount * 0.35, lm), c.sp, ps + 346.0) * wear;
	vec3 rcol = mix(op_rust_col.rgb, rust_hot.rgb, op_hash(c.sp * texels_per_m, ps + 347.0) * 0.6 + 0.2 * op_vn(c.sp / 0.3, ps + 348.0));
	col = mix(col, rcol, lost * (kind == 3 ? 0.55 : 0.8));
	// seams: dark joint, lap highlight, a row of rivets along some edges
	float lx = p.x - pc.lo.x;
	float rx = pc.hi.x - p.x;
	float ly = p.y - pc.lo.y;
	float ry = pc.hi.y - p.y;
	float e = min(min(lx, rx), min(ly, ry));
	if (e < t) col *= 0.6;
	else if (e < 2.0 * t && (ly < 2.0 * t || lx < 2.0 * t)) col *= 1.08;
	if (op_hash(pc.id, ps + 349.0) < riv_p) {
		bool horiz = min(ly, ry) < min(lx, rx);
		float ed = horiz ? min(ly, ry) : min(lx, rx);
		float along = horiz ? p.x : p.y;
		if (ed > 3.0 * t && ed < 4.0 * t && mod(floor(along * texels_per_m), 6.0) < 1.0) col *= 1.22;
		else if (ed > 4.0 * t && ed < 5.0 * t && mod(floor(along * texels_per_m), 6.0) < 1.0) col *= 0.75;
	}
	return col;
}

void fragment() {
	OpCtx c = op_ctx(0.0);
	float W = wear;
	float ps = c.salt + (c.n.x + c.n.z > 0.0 ? 5.0 : 0.0) * 1.0; // per wagon side
	float near_k = 1.0 - smoothstep(1.0, 3.0, fwidth(c.p.x * texels_per_m) + fwidth(c.p.y * texels_per_m));
	float t = 1.0 / texels_per_m;
	// one family, a different tone per wagon: seed swings brightness and warmth a little
	float bs = c.sd - 0.5;
	vec3 paint = albedo_color.rgb * (1.0 + bs * 2.0 * tone_var * 0.5) * vec3(1.0 + bs * 2.0 * tone_var * 0.25, 1.0, 1.0 - bs * 2.0 * tone_var * 0.25);
	vec3 alb = paint;
	float lost = 0.0;
	float metal = 0.0;
	bool rusty_kind = false;

	if (kind == 0) {
		if (c.side) {
			alb = body_planks(c, paint, near_k, ps, true, lost, metal);
		} else {
			alb = paint * (0.85 + 0.3 * op_fbm(c.sp / 1.3, ps + 350.0));
		}
	} else if (kind == 1) {
		alb = body_sheets(c, paint, near_k, ps, vec2(sheet_w, sheet_h), vec2(0.35, 0.2), 0.4, 0.55, lost, metal);
		rusty_kind = true;
	} else if (kind == 2) {
		alb = body_sheets(c, paint, near_k, ps, vec2(sheet_w * 1.35, sheet_h * 1.2), vec2(0.14, 0.12), 0.3, 0.3, lost, metal);
		rusty_kind = true;
	} else if (kind == 3) {
		alb = body_sheets(c, paint, near_k, ps, vec2(sheet_w * 1.2, sheet_h * 0.9), vec2(0.4, 0.25), 0.5, 0.35, lost, metal);
		rusty_kind = true;
	} else if (kind == 5) {
		if (c.side) {
			alb = body_planks(c, paint, near_k, ps, false, lost, metal);
		} else {
			alb = paint * (0.85 + 0.3 * op_fbm(c.sp / 1.3, ps + 351.0));
		}
	} else if (kind == 6) {
		// the model's own painted picture (lettering, graffiti, door, planks), sampled once by UV, never repeated. Its round olive-brown rust
		// blotches (a dark core with a ring) are painted out with the plain plank colour: rust here comes as runs and scabs from the layers below.
		vec4 dt = texture(decal_tex, UV);
		float ratio = dt.g / max(dt.r, 0.01);
		bool blob = (dt.r > 0.25 && dt.r < 0.37 && ratio > 0.6 && ratio < 0.8) || length(dt.rgb - vec3(0.404, 0.227, 0.16)) < 0.035 || length(dt.rgb - vec3(0.38, 0.2, 0.14)) < 0.03 && ratio > 0.5 && dt.r > 0.37;
		vec3 plank6 = vec3(0.361, 0.204, 0.149) * (0.94 + 0.12 * op_hash(c.sp * texels_per_m, ps + 440.0));
		alb = (blob ? plank6 : dt.rgb) * albedo_color.rgb;
	} else if (kind == 7) {
		float s = (c.p.x + c.p.y * (c.side ? 1.0 : 0.6) + c.sd * 3.0) / 0.2;
		float sp = fract(s);
		float wob = op_hash(vec2(floor(s), 4.0), ps + 360.0);
		alb = sp < 0.5 ? yellow_col.rgb : black_col.rgb;
		alb *= 1.0 + (op_hash(c.sp * texels_per_m, ps + 361.0) - 0.5) * 0.12;
		float worn = op_q(smoothstep(0.55, 0.85, op_fbm(c.sp / 0.35, ps + 362.0)), c.sp, ps + 363.0) * W;
		alb = mix(alb, mix(bare_col.rgb, op_soot_col.rgb, 0.5), worn * 0.8);
		alb = mix(alb, op_rust_col.rgb, step(0.9, wob) * 0.3 * (sp < 0.5 ? 1.0 : 0.0));
	} else {
		alb = paint * (0.85 + 0.3 * op_fbm(c.sp / 1.3, ps + 352.0));
		alb *= 1.0 + (op_hash(c.sp * texels_per_m, ps + 353.0) - 0.5) * 0.08;
	}

	// ---- layers by the shape of the wagon (everything above is the material itself)
	// big lighter / darker stretches along the whole length, and faded paint
	alb *= 1.0 + (op_fbm(vec2(c.sp.x / 2.2, c.sp.y / 3.0), ps + 410.0) - 0.5) * 0.45 * W;
	float bg = op_big(c);
	alb *= (1.0 + bg * op_big_amount * 1.6 * W) * vec3(1.0 + bg * 0.04, 1.0, 1.0 - bg * 0.04);
	if (kind != 6 && kind != 7) {
		float lum0 = dot(alb, vec3(0.299, 0.587, 0.114));
		alb = mix(alb, mix(vec3(lum0), op_paint_col.rgb, 0.35), 0.1 * W);
	}

	vec4 ch = op_char(c);
	float roofed = ch.a * op_char_str;
	float sd_h = c.h - sill_h;
	// dirt runs in ragged tongues, every one with its own reach (rain and hands wash it unevenly), not in one even band
	float cf = 0.55 + 0.75 * op_vn(vec2(c.sp.x / 0.45, 4.5), ps + 421.0);
	OpCtx cd = c;
	cd.h = c.h / cf;
	cd.t = c.t / cf;
	// dirt is not the same along the whole wagon: some stretches are filthy, others hardly touched (rain washed, recently handled)
	int wst = wagon_state(c.sd);
	float sv = (0.5 + 1.0 * smoothstep(0.3, 0.7, op_vn(vec2(c.sp.x / 4.5, 0.5), ps + 420.0))) * (wst == 0 ? 0.65 : (wst == 1 ? 0.85 : 1.3)); // dirt level of this wagon
	float sootk = 0.5 + 1.0 * op_hash(vec2(c.sd * 77.0, 2.0), 3.0); // soot amount of this wagon

	// rust at the sill: a ragged band along the bottom of the body, long runs where water collects
	if (c.side && kind != 7) {
		float rl = 0.15 + 0.65 * op_fbm(vec2(c.sp.x / 1.7, 2.5), ps + 370.0);
		float rm = (1.0 - smoothstep(0.0, rl, sd_h)) * step(-0.08, sd_h);
		float rn = op_vn(vec2(c.sp.x / 0.25, c.sp.y / 0.4), ps + 371.0);
		rm = op_q(rm * smoothstep(0.25, 0.7, rn + 0.25), c.sp, ps + 372.0);
		vec3 rc = mix(op_rust_col.rgb, rust_hot.rgb, op_hash(c.sp * texels_per_m, ps + 373.0) * 0.5);
		alb = mix(alb, rc, rm * rust_amount * W * (kind == 6 ? 0.5 : 0.85));
	}

	// brake dust and grime rising from the rail, thicker around the bogies; oil near the foot
	float bog = 0.0;
	if (c.side) {
		float jt = (op_hash(vec2(c.sd * 50.0, 1.0), 9.0) - 0.5) * 0.06; // the dirt gathers where the bogies are, but each wagon's differs
		float a1 = (c.a - 0.5 - bog_a + jt) / 0.08;
		float a2 = (c.a - 0.5 + bog_a - jt) / 0.08;
		bog = max(exp(-a1 * a1), exp(-a2 * a2)) * smoothstep(5.0, 9.0, c.len) * (0.4 + 0.6 * op_vn(vec2(c.sp.x / 0.8, c.sd * 30.0), ps + 382.0));
	}
	float reach = (0.3 + 0.55 * bog) * (0.6 + 0.8 * op_fbm(vec2(c.sp.x / 1.4, 5.5), ps + 374.0));
	float bm = 1.0 - smoothstep(0.0, reach, cd.h);
	bm = op_q(bm * (0.6 + 0.4 * op_vn(vec2(c.sp.x / 0.5, c.sp.y / 0.3), ps + 375.0)), c.sp, ps + 376.0);
	vec3 brk = mix(bare_col.rgb * 0.8, op_oil_col.rgb * 2.0, 0.35 + 0.4 * bog);
	alb = dirty(alb, brk, bm * brake_str * W * sv);
	float gr = (op_grime_h * 1.5) * (0.6 + 0.8 * op_fbm(vec2(c.sp.x / 2.2, 1.5), ps + 430.0));
	vec2 gd = vec2(op_q(1.0 - smoothstep(0.0, gr, cd.h), c.sp, ps + 431.0), 0.0);
	alb = dirty(alb, op_soot_col.rgb, gd.x * op_grime_str * W * sv);
	// the foot: sill and frame grime splashed up by the wheels (ragged top, 0.2-0.5 m), brake dust thrown up around the bogies, oil at the axle boxes
	float fh = (0.2 + 0.3 * op_fbm(vec2(c.sp.x / 0.8, 7.5), ps + 432.0)) * (1.0 + 0.5 * bog);
	float foot_m = op_q(1.0 - smoothstep(fh * 0.4, fh, c.h), c.sp, ps + 433.0);
	alb = dirty(alb, mix(op_soot_col.rgb, op_oil_col.rgb, 0.4), foot_m * 0.85 * W);
	alb = dirty(alb, bare_col.rgb * 0.7, op_q(1.0 - smoothstep(fh, fh * 1.8, c.h), c.sp, ps + 434.0) * bog * 0.5 * W);
	alb = mix(alb, op_oil_col.rgb, step(0.55, op_vn(c.sp / vec2(0.3, 0.12), ps + 435.0)) * bog * (1.0 - smoothstep(0.1, 0.5, c.h)) * 0.7 * W);
	float oil = ch.g * op_char_str * (1.0 - smoothstep(0.1, 0.9, c.h));
	alb = mix(alb, op_oil_col.rgb, oil * 0.6 * step(0.4, op_vn(c.sp / 0.7, ps + 377.0)));

	// soot under the roof edge, rain streaks from it (roofed halls get none)
	float sm = op_soot(cd) * op_soot_str * (1.0 + ch.r * op_char_str * 1.5);
	alb = dirty(alb, op_soot_col.rgb, clamp(sm * sootk, 0.0, 0.8) * W);
	float rn2 = op_rain(c) * (1.0 - 0.85 * roofed);
	alb = mix(alb, mix(op_soot_col.rgb, op_rust_col.rgb, 0.45), rn2 * op_rain_str * 1.3 * W);

	// scrapes where loading happened: short pale dashes along the middle of the side, at hand and cart height
	if (c.side && c.len > 6.0 && kind != 7 && kind != 6) {
		float mid = exp(-pow((c.a - 0.5 - (op_hash(vec2(0.0, 1.0), ps + 378.0) - 0.5) * 0.2) / 0.16, 2.0));
		float hb = smoothstep(0.3, 0.9, sd_h) * (1.0 - smoothstep(1.5, 2.3, sd_h));
		float sc = op_vn(vec2(c.sp.x / 0.45, c.sp.y / 0.035), ps + 379.0);
		float sm2 = step(0.8, sc) * mid * hb * scrape_str * W;
		alb = mix(alb, mix(chalk_col.rgb, bare_col.rgb, 0.5) * 0.9, sm2 * near_k);
	}

	// corners and ends: dirt bleeding at the vertical edges
	alb = mix(alb, mix(op_soot_col.rgb, op_rust_col.rgb, 0.4), op_edge(c) * op_edge_str * W);
	// dust and soot on up-facing surfaces (roof, footplate), patchy
	if (c.up) {
		float dn = op_fbm(c.sp / 1.2, ps + 380.0);
		alb = mix(alb, op_dust_col.rgb * 0.7, clamp(0.3 * W * (0.6 + dn), 0.0, 0.7));
		alb = mix(alb, op_soot_col.rgb, smoothstep(0.55, 0.8, op_fbm(c.sp / 0.7, ps + 381.0)) * 0.25 * W);
	}
	// even dusty film
	alb = mix(alb, op_dust_col.rgb, clamp(op_dust * W, 0.0, 0.5));

	// roof edge: the gutter lip shades the top of the side and soot collects under it, ragged along the length
	if (c.side && kind <= 2) {
		float lip = 1.0 - smoothstep(0.1, 0.35 + 0.35 * op_fbm(vec2(c.sp.x / 0.9, 2.5), ps + 411.0), cd.t);
		alb = dirty(alb, op_soot_col.rgb, op_q(lip, c.sp, ps + 412.0) * 0.4 * W * sv);
	}

	// corner posts: where a plank / sheet side reaches the end of the wagon, a plain dark angle iron; it looks the same on every wagon
	if (c.side && !c.world && (kind <= 2) && c.e < 0.12) {
		float ph = op_hash(vec2(floor(c.p.y * texels_per_m), 3.0), 21.0);
		alb = vec3(0.3, 0.215, 0.185) * (0.9 + 0.2 * ph) * (0.75 + 0.25 * smoothstep(0.0, 1.5, c.h));
	}

	ALBEDO = alb;
	ROUGHNESS = roughness;
	METALLIC = 0.0;
	SPECULAR = specular;
}
