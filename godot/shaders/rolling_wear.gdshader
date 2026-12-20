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

// vertical boards (the old PKP / PRL covered wagons: boards stand on end, held by horizontal steel belts), kind 0; also the wood of kind 5.
// paint = the wagon's paint tone. lost = paint gone (0..1), metal = belt / rivet pixel. Cell space: x = along the board (up), y = across.
vec3 body_planks(OpCtx c, vec3 paint, float near, float ps, bool painted, out float lost, out float metal) {
	float t = 1.0 / texels_per_m;
	vec2 p = c.p;
	metal = 0.0;
	OpCell pc = irregular_cells(vec2(p.y, p.x), vec2(painted ? 1.9 : 1.6, plank_h), vec2(0.8, 0.22), 0.0, 1.0, ps + 310.0);
	float idr = op_hash(pc.id, ps + 311.0);
	float idr2 = op_hash(pc.id, ps + 312.0);
	// how crisp the surface is changes along the wagon: weathered, contrasty stretches next to smooth repainted ones
	float crisp = 0.08 + 2.2 * smoothstep(0.3, 0.7, op_vn(vec2(p.x / 8.0, 0.5), ps + 400.0));
	vec2 bc = vec2((pc.lo.y + pc.hi.y) * 0.5, (pc.lo.x + pc.hi.x) * 0.5); // board centre (x, y) in face coords
	// replaced boards: a fresh greyer batch, mostly in clusters (one bay got a repair)
	float clus = op_vn(bc / vec2(1.7, 3.1), ps + 313.0);
	bool fresh = painted && idr < 0.03 + 0.3 * smoothstep(0.62, 0.8, clus);
	vec3 col = paint * (1.0 + (idr - 0.5) * 0.14 * crisp);
	// repainted stretches: whole boards in a stretch of the wagon painted over in another shade (own tin), the edges follow the boards
	float zb0;
	float zb1;
	float zk = op_cut(p.x + (op_hash(vec2(pc.id.y, 3.0), ps + 314.0) - 0.5) * 0.5, 3.4, 0.5, 0.0, ps + 315.0, zb0, zb1);
	float zr = op_hash(vec2(zk, 1.0), ps + 316.0);
	if (painted) col *= 0.7 + 0.6 * op_hash(vec2(zk, 7.0), ps + 319.5);
	float ztop = c.lo_y + sill_h + 0.2 + op_hash(vec2(zk, 2.0), ps + 317.0) * 1.6;
	if (painted && zr < repaint_p && pc.lo.x < ztop) {
		bool dark = op_hash(vec2(zk, 3.0), ps + 318.0) < 0.55;
		vec3 rp = dark ? paint * vec3(0.68, 0.66, 0.68) : mix(paint, op_paint_col.rgb * 0.8, 0.55);
		col = rp * (1.0 + (idr2 - 0.5) * 0.1 * crisp);
	}
	// grain: long fine streaks along the board
	float grain = op_vn(vec2(p.x / 0.014, p.y / 0.5), ps + 319.0);
	// paint loss: streaky along the boards, more at board edges, the foot of the wagon and near the ends
	float edge_d = min(pc.local.y, pc.hi.y - p.x);
	float ln = op_fbm(vec2(p.x / 0.16, p.y / 0.55), ps + 320.0);
	float foot = 1.0 - smoothstep(0.0, 1.0, c.h - sill_h);
	float lm = ln * 0.7 + (edge_d < 0.03 ? 0.18 : 0.0) + foot * 0.08 + (min(pc.local.x, pc.hi.x - p.y) < 0.06 ? 0.12 : 0.0) + (idr - 0.5) * 0.15 + (1.0 - smoothstep(0.0, 1.5, min(c.p.x - c.lo_u, c.lo_u + c.len - c.p.x))) * 0.15;
	lost = op_q(smoothstep(0.62 - loss_amount * 0.35, 0.95 - loss_amount * 0.35, lm), c.sp, ps + 321.0) * wear;
	vec3 wood = mix(bare_col.rgb, wood_col.rgb, 0.5) * (1.0 + (grain - 0.5) * 0.8 * crisp);
	if (!painted) {
		col = mix(wood_col.rgb * 0.8, bare_col.rgb, 0.4 + 0.4 * idr) * (0.75 + 0.5 * grain) * (1.0 + (idr2 - 0.5) * 0.3);
		lost = 0.0;
	} else if (fresh) {
		col = mix(wood_col.rgb, op_dust_col.rgb, 0.3 + 0.3 * idr2) * (0.55 + 0.35 * grain);
		lost *= 0.15;
	}
	col = mix(col, wood, lost * min(crisp, 1.2));
	col *= 1.0 + (op_hash(c.sp * texels_per_m, ps + 401.0) - 0.5) * 0.14 * crisp;
	// stencil panel: a dark repainted rectangle whose edges are board edges and butts, with number-like marks
	float side_s = c.n.x + c.n.z > 0.0 ? 1.0 : 0.0;
	if (painted && c.len > 6.0 && op_hash(vec2(side_s, 9.0), ps + 322.0) < stencil_p) {
		float px = c.lo_u + c.len * (0.12 + 0.62 * op_hash(vec2(side_s, 10.0), ps + 323.0));
		float pw = 1.7 + 0.8 * op_hash(vec2(side_s, 11.0), ps + 324.0);
		float py0 = c.lo_y + sill_h + 0.5 + 0.9 * op_hash(vec2(side_s, 12.0), ps + 325.0);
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
	if (pc.local.y < t || pc.hi.y - p.x < t) col *= 1.0 - 0.45 * min(crisp, 1.0);
	if (pc.local.x < t) col *= 1.0 - 0.4 * min(crisp, 1.0);
	else if (pc.hi.x - p.y < t) col *= 1.0 + 0.07 * crisp;
	// horizontal steel belts with rivets: irregular heights, some missing
	float b0;
	float b1;
	float bi = op_cut(p.y, strap_pitch, 0.6, 0.0, ps + 330.0, b0, b1);
	float d0 = abs(p.y - b0);
	float d1 = abs(p.y - b1);
	float by = d0 < d1 ? b0 : b1;
	float bk = d0 < d1 ? bi : bi + 1.0;
	float ds = min(d0, d1);
	if (op_hash(vec2(bk, 8.0), ps + 334.0) > 0.6) ds = 1.0; // a belt missing here
	if (painted && ds < 0.04) {
		float sh = op_hash(vec2(floor(by * 20.0), 5.0), ps + 331.0);
		vec3 sc = paint * mix(vec3(0.95), vec3(0.72, 0.7, 0.72), min(crisp, 1.0)) * (0.9 + 0.2 * sh);
		sc = mix(sc, bare_col.rgb * 0.5, lost * 0.7);
		float rp = 7.0 + floor(sh * 7.0); // rivet pitch in texels: its own for every belt
		float rx = floor((p.x + sh * 0.7) * texels_per_m);
		float rk = floor(rx / rp);
		bool rv_on = op_hash(vec2(rk, floor(by * 20.0)), ps + 336.0) > 0.18;
		bool riv = rv_on && ds < 0.014 && mod(rx, rp) < 2.0;
		bool rsh = rv_on && ds < 0.014 && mod(rx - 1.0, rp) < 2.0 && !riv;
		if (ds > 0.034) sc *= 0.75;
		if (riv) sc *= 1.0 + 0.25 * min(crisp, 1.0);
		if (rsh) sc *= 1.0 - 0.3 * min(crisp, 1.0);
		col = sc;
		metal = 1.0;
	}
	// rust running down from the rivets of the belt above this point: a thin streak of random length
	{
		float sh2 = op_hash(vec2(floor(b1 * 20.0), 5.0), ps + 331.0);
		float rp2 = 7.0 + floor(sh2 * 7.0);
		float rx2 = floor((p.x + sh2 * 0.7) * texels_per_m);
		float rk2 = floor(rx2 / rp2);
		float hk = op_hash(vec2(rk2, floor(b1 * 20.0) + 3.0), ps + 333.0);
		float below = b1 - p.y;
		if (painted && op_hash(vec2(bi + 1.0, 8.0), ps + 334.0) <= 0.6 && mod(rx2, rp2) < 2.0 && hk < 0.55 && op_hash(vec2(rk2, floor(b1 * 20.0)), ps + 336.0) > 0.18) {
			float len = 0.15 + hk * 0.9;
			if (below >= 0.03 && below < len) {
				col = mix(col, op_rust_col.rgb, 0.7 * (1.0 - below / len) * rust_amount * 1.6);
			}
		}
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
		alb = texture(decal_tex, UV).rgb * albedo_color.rgb;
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
	alb *= 1.0 + (op_fbm(vec2(c.sp.x / 2.2, c.sp.y / 3.0), ps + 410.0) - 0.5) * 0.9 * W;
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
	float cf = 0.2 + 2.7 * op_vn(vec2(c.sp.x / 0.38, 4.5), ps + 421.0) * op_vn(vec2(c.sp.x / 1.7, 6.5), ps + 422.0);
	OpCtx cd = c;
	cd.h = c.h / cf;
	cd.t = c.t / cf;
	// dirt is not the same along the whole wagon: some stretches are filthy, others hardly touched (rain washed, recently handled)
	float sv = 0.2 + 1.6 * smoothstep(0.3, 0.7, op_vn(vec2(c.sp.x / 4.5, 0.5), ps + 420.0));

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
	float reach = (0.55 + 0.8 * bog) * (0.5 + 1.0 * op_fbm(vec2(c.sp.x / 1.4, 5.5), ps + 374.0));
	float bm = 1.0 - smoothstep(0.0, reach, cd.h);
	bm = op_q(bm * (0.6 + 0.4 * op_vn(vec2(c.sp.x / 0.5, c.sp.y / 0.3), ps + 375.0)), c.sp, ps + 376.0);
	vec3 brk = mix(bare_col.rgb * 0.8, op_oil_col.rgb * 2.0, 0.35 + 0.4 * bog);
	alb = dirty(alb, brk, bm * brake_str * W * sv);
	vec2 gd = op_ground(cd);
	alb = dirty(alb, op_soot_col.rgb, gd.x * op_grime_str * W * sv);
	float oil = ch.g * op_char_str * (1.0 - smoothstep(0.1, 0.9, c.h));
	alb = mix(alb, op_oil_col.rgb, oil * 0.6 * step(0.4, op_vn(c.sp / 0.7, ps + 377.0)));

	// soot under the roof edge, rain streaks from it (roofed halls get none)
	float sm = op_soot(cd) * op_soot_str * (1.0 + ch.r * op_char_str * 1.5);
	alb = dirty(alb, op_soot_col.rgb, clamp(sm, 0.0, 0.8) * W * sv);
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
		alb = dirty(alb, op_soot_col.rgb, op_q(lip, c.sp, ps + 412.0) * 0.7 * W * sv);
	}

	// corner posts: where a plank / sheet side reaches the end of the wagon, a plain dark angle iron; it looks the same on every wagon
	if (c.side && !c.world && (kind <= 2) && c.e < 0.12) {
		float ph = op_hash(vec2(floor(c.p.y * texels_per_m), 3.0), 21.0);
		alb = mix(albedo_color.rgb * 0.72, op_soot_col.rgb, 0.15) * (0.9 + 0.2 * ph) * (0.7 + 0.3 * smoothstep(0.0, 1.5, c.h));
	}

	ALBEDO = alb;
	ROUGHNESS = roughness;
	METALLIC = 0.0;
	SPECULAR = specular;
}
