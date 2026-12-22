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
//   kind 6 side    : the box wagon .glb side (PKP Gags type): plain steel sheets between vertical stakes (irregular spacing and a tone per
//                    sheet, per wagon), heavier posts either side of the door, rust running down below the door's top rail; on top only the
//                    LETTERING decal (tools/bake_boxwagon_letters.gd: graffiti and stencil numbers, alpha; the old painted picture with planks,
//                    an X-braced door and rust rings is gone), sampled once by UV, never repeated
//   kind 8 door    : the sliding door assembly added by Depot6Shunter (leaf + steel hardware, model frame of the .glb): vertical trapezoid
//                    corrugation drawn as lit / shaded rib sides, one stiffener band at mid-height, rust running down the rib valleys from
//                    the top rail, oily grime at the bottom guide shoes, paint worn to steel at hand height round the lever. UV < 0 = hardware.
//   kind 9 plate   : a number plate of a .glb model (the shunter's "0417"): its own small picture, sampled once by UV, with the dirt layers
//   kind 7 hazard  : yellow / black diagonal warning stripes of the buffer beams, worn
// Dirt by the shape of the wagon: grime and brake dust rising from the rail (thicker around the bogies), oil, rust at the sill, soot and rain
// streaks from the roof edge, scrapes where loading happened (middle of the side), corner dirt, big lighter / darker stretches. Everything on the
// 40 px/m texel grid, masks in hard levels. Numbers: uniforms of materials/rolling/*.tres and data/wear_layers.json "rollingProc".
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/obj_proc.gdshaderinc"

uniform sampler2D decal_tex : source_color, filter_nearest_mipmap, repeat_disable;
uniform sampler2D decal_tex2 : source_color, filter_nearest_mipmap, repeat_disable;  // kind 8: the lettering of the model's +x side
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
uniform vec4 steel_col : source_color = vec4(0.169, 0.176, 0.153, 1.0);  // STEEL_DARK: door hardware (kind 8)
// kind 8 door assembly, model frame of the box wagon .glb (metres; set from data/wear_layers.json "rollingProc" "door")
uniform vec4 door_box = vec4(-0.95, 1.3, 0.95, 3.5);   // leaf: z0, y0, z1, y1
uniform float door_rib = 0.19;                          // corrugation pitch
uniform float door_band_y = 1.1;                        // stiffener band centre above the leaf foot
uniform vec2 door_handle = vec2(0.75, 2.3);             // lever (z, y): paint worn round it
uniform vec3 door_rail = vec3(-2.9, 1.0, 3.55);         // top rail z0, z1, underside y: rust runs down from it
uniform float door_shoe_z = 0.7;                        // bottom guide shoes at z = +-this: grime gathers there

varying vec3 v_m;  // model-space position: the box wagon side and door are laid out in the .glb's own frame (kinds 6 and 8 only)

// dirt that keeps the structure underneath: the dirt colour is scaled by the pixel's own brightness (boards, seams and rivets show through)
vec3 dirty(vec3 alb, vec3 dirt, float k) {
	return mix(alb, dirt * (0.4 + 2.2 * dot(alb, vec3(0.299, 0.587, 0.114))), clamp(k, 0.0, 1.0));
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
	OP_VERTEX(wp, wn)
	v_m = VERTEX;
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

// A real wagon is a few LARGE panels between vertical stiffeners / posts, one coat of paint, not a patchwork. style 0 = covered wagon (401K /
// Gags: steel body panels, a sliding door with its rail, stencil field), 1 = open wagon (412W: big side panels between stanchions, a stiffened
// rim), 2 = bare wooden floor boards laid post to post, 3 = smooth sheet (coach, shunter hood, bogie steel): a few seams, sparse rivets, on a
// shunter hood two louvre grilles. Wear comes from the shape: paint chips at stiffener and panel edges, rust running from the roof edge and
// the door rail, the foot dirt is added in fragment(). paint = the wagon's coat. lost = bare steel showing (0..1), metal = stiffener pixel.
vec3 state_paint(vec3 paint, int st) {
	if (st == 0) return mix(paint, vec3(0.62, 0.42, 0.38), 0.4) * 1.12;      // old, faded pinkish
	if (st == 1) return paint * 0.78;                                        // freshly repainted, darker
	return mix(paint, op_rust_col.rgb * 1.3, 0.3);                           // heavily rusted
}

// dm = (z, y) in the box wagon's model frame for kind 6 (the door sits at z = 0), dm.x = 1e6 = no door
vec3 body_panels(OpCtx c, vec3 paint, float near, float ps, int style, vec2 dm, out float lost, out float metal) {
	float t = 1.0 / texels_per_m;
	vec2 p = c.p;
	metal = 0.0;
	lost = 0.0;
	int st = wagon_state(c.sd);
	float lossk = st == 0 ? 0.8 : (st == 1 ? 0.35 : 1.6);
	float rustk = st == 0 ? 0.7 : (st == 1 ? 0.5 : 1.4);
	if (style <= 1) paint = state_paint(paint, st);
	bool has_door = dm.x < 1e5;
	float body_h = max(c.hgt - sill_h, 0.5);
	float pitch = (style == 0 ? 1.5 : (style == 1 ? 1.9 : (style == 3 ? 3.3 : 1.5))) * (0.85 + 0.3 * op_hash(vec2(c.sd * 61.0, 1.0), 4.0));
	float b0;
	float b1;
	float bi = op_cut(p.x, pitch, 0.9, 0.0, ps + 500.0, b0, b1);
	float ph = op_hash(vec2(bi, 2.0), ps + 501.0);
	vec3 col = style == 2 ? mix(wood_col.rgb * 0.8, bare_col.rgb, 0.4 + 0.3 * ph) : paint;
	// every bay is one steel sheet of its own tone (a touch lighter or darker, a touch warmer), not a mosaic
	col *= 1.0 + (ph - 0.5) * (style == 2 ? 0.05 : 0.16);
	if (style <= 1) {
		col *= vec3(1.0 + (ph - 0.5) * 0.08, 1.0, 1.0 - (ph - 0.5) * 0.08);
		// soft dents: broad, shallow, in three hard levels (no fine speckle)
		float dn = floor(op_vn(vec2(p.x / 0.9, p.y / 0.7), ps + 514.0) * 3.0) - 1.0;
		col *= 1.0 + dn * 0.035;
		// at most one straight welded seam across the bay, at its own height, a dark texel and a lit one
		if (op_hash(vec2(bi, 4.0), ps + 515.0) < 0.5) {
			float wy = c.lo_y + sill_h + body_h * (0.35 + 0.35 * op_hash(vec2(bi, 5.0), ps + 516.0));
			float dy = p.y - wy;
			if (dy > 0.0 && dy < t) col *= 0.8;
			else if (dy >= t && dy < 2.0 * t) col *= 1.08;
		}
	}
	float ds0 = abs(p.x - b0);
	float ds1 = abs(p.x - b1);
	float ds = min(ds0, ds1);
	float bx = ds0 < ds1 ? b0 : b1;
	// stiffeners / posts: a strip a bit darker, a lit edge and a shadow edge, rivets in a row
	float sw = style == 3 ? 0.012 : 0.05;
	if (has_door && abs(dm.x) < 1.25) ds = 1.0;  // no stake behind or right beside the door: the door posts stand there
	if (ds < sw) {
		float sh = op_hash(vec2(floor(bx * 20.0), 5.0), ps + 505.0);
		col = col * (style == 3 ? 0.85 : 0.8);
		float side_e = (p.x - bx);
		if (ds > sw - t) col *= side_e < 0.0 ? 1.1 : 0.82;
		if (style != 3) {
			float ry = floor((p.y + sh * 0.9) * texels_per_m);
			bool riv = ds < 0.012 && mod(ry, 9.0) < 2.0 && op_hash(vec2(floor(ry / 9.0), floor(bx * 20.0)), ps + 506.0) > 0.12;
			bool rsh = ds < 0.012 && mod(ry - 1.0, 9.0) < 2.0 && !riv;
			if (riv) col *= 1.22;
			if (rsh) col *= 0.75;
		} else if (mod(floor(p.y * texels_per_m), 12.0) < 1.0 && op_hash(vec2(bi, 7.0), ps + 507.0) < 0.5) {
			col *= 1.2;
		}
		metal = 1.0;
	}
	// top rim and the sill beam: horizontal rails, darker
	if (style <= 1) {
		if (c.t < 0.1) col *= 0.9;
		float sdv = c.h - sill_h;
		if (sdv > -0.03 && sdv < 0.1) col *= 0.8 + 0.24 * op_hash(vec2(bi, 6.0), ps + 517.0);  // the sill beam: each sheet's stretch its own shade
		if (style == 1 && abs(sdv - body_h * 0.55) < 0.04) col *= 0.85; // an open wagon's side has a stiffening bar
	}
	float side_s = c.n.x + c.n.z > 0.0 ? 1.0 : 0.0;
	// box wagon (kind 6): the heavy posts either side of the door opening (the leaf and its rails are geometry, kind 8), and rust
	// running down the sheets from the top rail where the leaf slides along it
	if (has_door) {
		float pd = abs(dm.x) - door_box.z - 0.03;
		if (pd > 0.0 && pd < 0.11 && dm.y > door_box.y - 0.1 && dm.y < door_rail.z + 0.1) {
			col = paint * 0.78;
			if (pd < t) col *= 1.12;
			else if (pd > 0.11 - t) col *= 0.75;
			metal = 1.0;
		}
		if (dm.x > door_rail.x && dm.x < door_rail.y && dm.y < door_rail.z) {
			float k0;
			float k1;
			float ki = op_cut(dm.x, 0.35, 0.8, 1.0, ps + 508.0, k0, k1);
			float hk = op_hash(vec2(ki, 9.0), ps + 509.0);
			float len = 0.2 + 1.1 * hk * hk;
			float fall = (door_rail.z - dm.y) / len;
			if (hk < 0.6 && abs(dm.x - (k0 + k1) * 0.5) < 0.02 + 0.02 * hk && fall < 1.0)
				col = mix(col, op_rust_col.rgb, floor((1.0 - fall) * 3.0 + 0.5) / 3.0 * 0.7 * rust_amount * rustk);
		}
	}
	// stencil field (merged covered wagon only; the .glb sides carry their own stencil numbers): a dark repainted rectangle with marks
	if (style == 0 && !has_door && kind == 0 && c.len > 6.0 && op_hash(vec2(side_s, 9.0), ps + 322.0) < stencil_p) {
		float pw = 1.5 + 0.8 * op_hash(vec2(side_s, 11.0), ps + 324.0);
		float py0 = c.lo_y + sill_h + 0.5 + 0.9 * op_hash(vec2(side_s, 12.0), ps + 325.0);
		float px = c.lo_u + c.len * (0.12 + 0.62 * op_hash(vec2(side_s, 10.0), ps + 323.0));
		if (p.x > px && p.x < px + pw && p.y > py0 && p.y < py0 + 0.6) {
			col = mix(col, black_col.rgb * 1.1, 0.8);
			if (op_hash(vec2(side_s, 13.0), ps + 326.0) < 0.65) {
				vec2 lp = p - vec2(px + 0.1, py0 + 0.11);
				float g = max(glyph(lp, ps + 327.0), glyph(lp - vec2(0.0, 0.24), ps + 328.0));
				col = mix(col, chalk_col.rgb * 0.85, g * 0.7 * near);
			}
		}
	}
	// shunter hood: two louvre grilles (dark slats in a frame)
	if (style == 3 && kind == 2 && c.len > 6.0 && c.len < 16.0) {
		for (int g = 0; g < 2; g++) {
			float gx = c.lo_u + c.len * (0.18 + 0.4 * float(g) + 0.08 * op_hash(vec2(float(g), side_s), ps + 510.0));
			float gy = c.lo_y + sill_h + body_h * 0.3;
			vec2 q = p - vec2(gx, gy);
			if (q.x > 0.0 && q.x < 1.3 && q.y > 0.0 && q.y < 0.85) {
				float fr = min(min(q.x, 1.3 - q.x), min(q.y, 0.85 - q.y));
				if (fr < 0.05) col *= 0.7;
				else if (mod(q.y, 0.07) < 0.03) col *= 0.35;
				else col *= 0.9;
			}
		}
	}
	// paint chips only where hands and knocks land: along the stiffener edges and the panel foot, in coarse hard blocks
	float edge_c = c.h - sill_h < 0.25 && c.h - sill_h > -0.05 ? 1.0 : 0.0;
	float chip_p = (ds > sw - 0.01 && ds < sw + 0.05 ? 0.35 : 0.0) + edge_c * 0.12;
	vec2 cb = floor(c.sp * texels_per_m / 2.0);
	if (style != 2 && op_vn(c.sp / 0.5, ps + 512.0) > 0.45 && op_hash(cb, ps + 511.0) < chip_p * lossk * loss_amount * 1.6 * wear) {
		lost = 1.0;
		col = mix(col, op_rust_col.rgb * 0.75, 0.85);
	}
	// rust runs down in a few wide vertical streaks, from the top rim and from the bottom edge of the bay, one or two per bay
	if (style <= 1) {
		for (int k = 0; k < 2; k++) {
			float hk = op_hash(vec2(bi, 30.0 + float(k)), ps + 520.0);
			if (hk < 0.55) {
				float sx = b0 + (b1 - b0) * (0.15 + 0.7 * op_hash(vec2(bi, 40.0 + float(k)), ps + 521.0));
				float w = (2.0 + 2.0 * op_hash(vec2(bi, 50.0 + float(k)), ps + 522.0)) * t;
				float ln = (0.3 + 0.9 * op_hash(vec2(bi, 60.0 + float(k)), ps + 523.0)) * body_h * 0.5;
				bool from_top = k == 0;
				float dd = from_top ? c.t : (c.h - sill_h);
				float fall = 1.0 - clamp(dd / ln, 0.0, 1.0);
				if (abs(p.x - sx) < w * 0.5 && dd > -0.02 && dd < ln && fall > 0.2 + 0.3 * op_hash(floor(vec2(sx, dd) * texels_per_m / 3.0), ps + 524.0))
					col = mix(col, op_rust_col.rgb * 0.9, 0.5 * rustk * rust_amount * (0.5 + fall));
			}
		}
	}
	return col;
}

// The sliding door assembly (kind 8), in the .glb's model frame (v_m). Hardware (UV < 0): dark steel with rust at the edges. The leaf:
// a PKP Gags door is pressed steel with vertical trapezoid ribs; each rib reads as a lit flank, a crest, a shaded flank and a valley
// (hard texel steps, no gradient), a flat stiffener band crosses it at mid-height, a flat frame runs round the edge.
vec3 door_leaf(OpCtx c, vec3 paint, float ps, float near, vec2 uv) {
	float t = 1.0 / texels_per_m;
	int st = wagon_state(c.sd);
	float rustk = st == 0 ? 0.7 : (st == 1 ? 0.5 : 1.4);
	float lossk = st == 0 ? 0.8 : (st == 1 ? 0.35 : 1.6);
	vec2 q = floor(v_m.zy * texels_per_m) / texels_per_m;
	if (uv.x < -0.5) {
		vec3 sc = steel_col.rgb * (0.9 + 0.2 * op_hash(floor(q * texels_per_m / 2.0), ps + 600.0));
		float rr = step(0.55, op_vn(q / 0.12, ps + 601.0)) * rust_amount * rustk;
		return mix(sc, op_rust_col.rgb * 0.85, clamp(rr, 0.0, 0.8));
	}
	// a door is often replaced or repainted on its own: a shade off the body
	float dh = op_hash(vec2(c.sd * 91.0, 8.0), 17.0);
	vec3 col = state_paint(paint, st) * (0.92 + 0.14 * dh) * vec3(1.0 + (dh - 0.5) * 0.06, 1.0, 1.0);
	float lx = q.x - door_box.x;
	float ly = q.y - door_box.y;
	float lw = door_box.z - door_box.x;
	float lh = door_box.w - door_box.y;
	float edge = min(min(lx, lw - lx), min(ly, lh - ly));
	float band = ly - (door_band_y - 0.06);
	float shade = 1.0;
	if (edge < 0.06) {
		shade = edge < t ? 0.72 : 1.0;                    // flat frame round the leaf, a dark texel at its rim
	} else if (band >= 0.0 && band < 0.12) {
		shade = band < t ? 0.7 : (band > 0.12 - t ? 1.15 : 0.97);  // stiffener: shadow under it, a lit top
	} else {
		float rk = floor(lx / door_rib);
		float r = floor((lx - rk * door_rib) * texels_per_m);   // texel within the rib, 0..7
		shade = r < 1.0 ? 1.16 : (r < 3.0 ? 1.04 : (r < 4.0 ? 0.7 : 0.9));
	}
	col *= shade;
	// rust runs down the rib valleys from the top rail, each its own length
	float rk2 = floor(lx / door_rib);
	float vr = floor((lx - rk2 * door_rib) * texels_per_m);
	float hk = op_hash(vec2(rk2, 3.0), ps + 610.0);
	float rl = 0.15 + 1.3 * hk * hk;
	float fall = (lh - ly) / rl;
	if (vr >= 3.0 && vr < 6.0 && hk < 0.7 && fall < 1.0 && edge >= 0.06)
		col = mix(col, op_rust_col.rgb * 0.9, floor((1.0 - fall) * 3.0 + 0.5) / 3.0 * 0.7 * rust_amount * rustk);
	// oily grime splashed round the bottom guide shoes
	float shoe = min(abs(q.x - door_shoe_z), abs(q.x + door_shoe_z));
	float gm = (1.0 - smoothstep(0.0, 0.3 + 0.2 * op_vn(vec2(q.x / 0.2, 1.0), ps + 611.0), ly)) * (1.0 - smoothstep(0.1, 0.4, shoe));
	col = mix(col, op_oil_col.rgb * 1.4, op_q(gm, q, ps + 612.0) * 0.8);
	// the lettering painted across the door: the ribs show through it
	vec4 dt = v_m.x > 0.0 ? texture(decal_tex2, uv) : texture(decal_tex, uv);
	if (dt.a > 0.5) col = dt.rgb * shade;
	// paint worn through to dark steel where hands grab the lever, scuffed darker round it
	float hd = length((q - door_handle) / vec2(0.35, 0.3));
	vec2 cb = floor(q * texels_per_m / 2.0);
	if (hd < 1.0) col *= 0.85 + 0.15 * hd;
	if (op_hash(cb, ps + 613.0) < (1.0 - hd) * 1.2 * lossk * loss_amount * wear) col = mix(steel_col.rgb, op_rust_col.rgb, 0.3 * op_hash(cb, ps + 614.0));
	// knocks along the lower edge (pallets, forklift forks): chips in 2-texel blocks
	if (ly < 0.45 && op_hash(cb, ps + 615.0) < (0.45 - ly) * 0.35 * lossk * loss_amount * wear) col = mix(col, op_rust_col.rgb * 0.75, 0.85);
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

	if (kind == 0 || kind == 1 || kind == 2 || kind == 3 || kind == 5) {
		if (c.side) {
			alb = body_panels(c, paint, near_k, ps, kind == 0 ? 0 : (kind == 1 ? 1 : (kind == 5 ? 2 : 3)), vec2(1e6, 0.0), lost, metal);
		} else {
			alb = paint * (0.93 + 0.14 * op_fbm(c.sp / 2.0, ps + 350.0));
		}
	} else if (kind == 6) {
		// the box wagon side: sheets between stakes in its own paint (the material's albedo is white: the paint is decal_paint), then the
		// lettering on top, hard alpha. Paint loss and dirt from the layers below run over the letters too.
		vec3 p6 = decal_paint.rgb * (paint / max(albedo_color.rgb, vec3(0.01)));
		alb = c.side ? body_panels(c, p6, near_k, ps, 0, v_m.zy, lost, metal) : p6;
		vec4 dt = texture(decal_tex, UV);
		if (dt.a > 0.5 && lost < 0.5) alb = dt.rgb * (metal > 0.5 ? 0.85 : 1.0);
	} else if (kind == 8) {
		alb = door_leaf(c, paint, ps, near_k, UV);
	} else if (kind == 9) {
		alb = texture(decal_tex, UV).rgb;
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
	alb *= 1.0 + (op_fbm(vec2(c.sp.x / 2.2, c.sp.y / 3.0), ps + 410.0) - 0.5) * 0.2 * W;
	float bg = op_big(c);
	alb *= (1.0 + bg * op_big_amount * 1.6 * W) * vec3(1.0 + bg * 0.04, 1.0, 1.0 - bg * 0.04);
	if (kind != 7) {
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
		// in patches where water stood, each with its own height; between them the sill is sound (a repainted wagon has fewer)
		float r0;
		float r1;
		float ri = op_cut(c.sp.x, 0.55, 0.9, 3.0, ps + 374.5, r0, r1);
		float rh = op_hash(vec2(ri, 1.0), ps + 375.5);
		float rkeep = wagon_state(c.sd) == 1 ? 0.2 : 0.3;
		float rl = (0.15 + 0.65 * op_fbm(vec2(c.sp.x / 1.7, 2.5), ps + 370.0)) * (0.4 + 0.9 * op_hash(vec2(ri, 2.0), ps + 376.5)) * step(rh, rkeep);
		float rm = (1.0 - smoothstep(0.0, max(rl, 0.001), sd_h)) * step(-0.08, sd_h) * step(0.001, rl);
		float rn = op_vn(vec2(c.sp.x / 0.25, c.sp.y / 0.4), ps + 371.0);
		rm = op_q(rm * smoothstep(0.25, 0.7, rn + 0.25), c.sp, ps + 372.0);
		vec3 rc = mix(op_rust_col.rgb, rust_hot.rgb, op_hash(c.sp * texels_per_m, ps + 373.0) * 0.5);
		alb = mix(alb, rc, rm * rust_amount * W * 0.85);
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
	// thrown up by the wheels in fingers a hand or two wide, each with its own reach and thickness (rain washes some almost clean)
	float f0;
	float f1;
	float fi = op_cut(c.sp.x, 0.28, 0.9, 7.0, ps + 436.0, f0, f1);
	float fk = op_hash(vec2(fi, 1.0), ps + 437.0);
	alb = dirty(alb, brk, bm * brake_str * W * sv * (0.5 + 0.7 * fk));
	float gr = (op_grime_h * 1.5) * (0.6 + 0.8 * op_fbm(vec2(c.sp.x / 2.2, 1.5), ps + 430.0));
	vec2 gd = vec2(op_q(1.0 - smoothstep(0.0, gr, cd.h), c.sp, ps + 431.0), 0.0);
	alb = dirty(alb, op_soot_col.rgb, gd.x * op_grime_str * W * sv);
	// the foot: sill and frame grime splashed up by the wheels (ragged top, 0.2-0.5 m), brake dust thrown up around the bogies, oil at the axle boxes
	float fh = (0.2 + 0.3 * op_fbm(vec2(c.sp.x / 0.8, 7.5), ps + 432.0)) * (1.0 + 0.5 * bog);
	fh *= 0.45 + 1.0 * op_hash(vec2(fi, 2.0), ps + 438.0);
	float foot_m = op_q(1.0 - smoothstep(fh * 0.4, fh, c.h), c.sp, ps + 433.0);
	alb = dirty(alb, mix(op_soot_col.rgb, op_oil_col.rgb, 0.4), foot_m * (0.3 + 0.6 * fk) * clamp(sv, 0.42, 1.0) * W);
	alb = dirty(alb, bare_col.rgb * 0.7, op_q(1.0 - smoothstep(fh, fh * 1.8, c.h), c.sp, ps + 434.0) * bog * 0.5 * W);
	alb = mix(alb, op_oil_col.rgb, step(0.55, op_vn(c.sp / vec2(0.3, 0.12), ps + 435.0)) * bog * (1.0 - smoothstep(0.1, 0.5, c.h)) * 0.7 * W);
	float oil = ch.g * op_char_str * (1.0 - smoothstep(0.1, 0.9, c.h));
	alb = mix(alb, op_oil_col.rgb, oil * 0.6 * step(0.4, op_vn(c.sp / 0.7, ps + 377.0)));

	// soot under the roof edge, rain streaks from it (roofed halls get none)
	float sm = op_soot(cd) * op_soot_str * (1.0 + ch.r * op_char_str * 1.5);
	alb = dirty(alb, op_soot_col.rgb, clamp(sm * sootk, 0.0, 0.8) * W);
	float rn2 = op_rain(c) * (1.0 - 0.85 * roofed);
	alb = mix(alb, mix(op_soot_col.rgb, op_rust_col.rgb, 0.45), rn2 * op_rain_str * (kind <= 1 || kind >= 6 ? 0.5 : 1.3) * W);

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
	if (c.side && (kind <= 2 || kind == 6)) {
		float lip = 1.0 - smoothstep(0.1, 0.35 + 0.35 * op_fbm(vec2(c.sp.x / 0.9, 2.5), ps + 411.0), cd.t);
		alb = dirty(alb, op_soot_col.rgb, op_q(lip, c.sp, ps + 412.0) * 0.4 * W * sv);
	}

	// corner posts: where a plank / sheet side reaches the end of the wagon, an angle iron in the darker shade of its own coat (#616: a fixed pale colour here came back every 13 m)
	if (c.side && !c.world && (kind <= 2) && c.e < 0.08) {
		float ph = op_hash(vec2(floor(c.p.y * texels_per_m), 3.0), 21.0);
		alb = state_paint(paint, wagon_state(c.sd)) * 0.72 * (0.9 + 0.2 * ph) * (0.75 + 0.25 * smoothstep(0.0, 1.5, c.h));
	}

	ALBEDO = alb;
	ROUGHNESS = roughness;
	METALLIC = 0.0;
	SPECULAR = specular;
}
