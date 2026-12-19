// Depot 6 walls as ONE building (#501, #552, #616): brick / plaster / concrete drawn entirely in the shader from the position in the world
// and the SHAPE of the object (shaders/obj_proc.gdshaderinc has the kit and the full list of functions). No texture, no tile, no repeat:
//   kind 0 brick  : bond with a row offset of its own in every course, bricks +-15 % in length, crooked courses, a header course now and
//                   then, clusters of replaced bricks, chipped corners;
//   kind 1 plaster: whitewash with flaked plates (more at the foot, the top and the corners) showing the same brick bond under it;
//   kind 2 concrete: irregular formwork panels (every panel has its own width, board height, slope) with tie holes and joints.
// On top, by the shape of the object: big lighter / darker areas along the whole length, repair patches (cement smears, faded paint),
// damp and dirt rising unevenly from the ground, soot under the eaves and above windows (CUSTOM1), wet runs under sills, rain streaks from
// the top (less in roofed places), dirt and rust at the corners, 1-2 long cracks, oil near the ground where the place map says so.
// Per-vertex frame: CUSTOM2/3 (see obj_proc.gdshaderinc), UV2 = (wall top y, building seed 0..1). `wear` scales every strength.
// Numbers: data/wear_layers.json "wallProc", written into the materials by tools/bake_js_bricks.gd (scripts/wall_proc.gd).
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/obj_proc.gdshaderinc"

uniform int kind = 0; // 0 brick, 1 plaster, 2 concrete
uniform float wear = 1.0;
uniform float roughness = 0.9;
uniform float specular = 0.2;
uniform float building_tone = 0.05;
uniform float building_warm = 0.03;
uniform vec4 pb_plain : source_color = vec4(0.56, 0.55, 0.52, 1.0); // plaster / concrete base colour
uniform float pb_plain_amount = 0.12;
uniform float pb_plain_scale = 1.3;
uniform float flake_scale = 3.2;    // plaster: wavelength of the plates (m), share of the wall flaked, tone of the brick under it
uniform float flake_thr = 0.38;
uniform float flake_dark = 0.82;
uniform float panel_w = 1.8;        // concrete: form panel width / height (m), spread of both, board height (m), line strengths
uniform float panel_h = 1.05;
uniform float panel_jit = 0.35;
uniform float board_h = 0.175;
uniform float board_line = 0.05;
uniform float panel_line = 0.09;
uniform float board_skip = 0.2;
uniform float tie_str = 0.35;
uniform float detail_var = 0.92;   // how much the crispness of the surface changes along the wall (0 = even)

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
	OP_VERTEX(wp, wn)
}

void fragment() {
	float topy = (UV2.x > op_lo.y + 0.5 && UV2.x <= op_hi.y + 0.01) ? UV2.x : 0.0;
	OpCtx c = op_ctx(topy);
	float W = wear;
	float bs = (UV2.y > 0.0 ? UV2.y : c.sd) - 0.5;
	float near_b = 1.0 - smoothstep(2.5, 6.0, max(fwidth(c.p.x * texels_per_m), fwidth(c.p.y * texels_per_m)));
	float near_k = 1.0 - smoothstep(1.0, 3.0, fwidth(c.p.x * texels_per_m) + fwidth(c.p.y * texels_per_m));
	vec3 alb;
	float joint = 0.0;
	if (!c.side) {
		// copings, ledges, undersides: calm base with dirt (they get no brick pattern: bricks only run on vertical faces)
		alb = (kind == 0 ? pb_mortar.rgb * pb_lift : pb_plain.rgb) * (0.85 + 0.3 * op_fbm(c.sp / 1.1, c.salt + 150.0));
		if (c.down) alb *= 0.6;
	} else if (kind == 0) {
		alb = op_brick(c.p, c.salt, c.sd, near_b, joint);
	} else if (kind == 1) {
		alb = op_plain(c.p, pb_plain.rgb, pb_plain_amount, pb_plain_scale, c.salt);
		vec2 fl = op_flake(c, flake_scale, flake_thr * W);
		vec3 br = op_brick(c.p, c.salt + 7.0, c.sd, near_b, joint) * flake_dark;
		alb = mix(alb, br, fl.x * (near_k + (1.0 - near_k) * 0.5));
		alb *= 1.0 - fl.y * 0.18; // the lip of plaster thickness, in shade
	} else {
		alb = op_plain(c.p, pb_plain.rgb, pb_plain_amount, pb_plain_scale, c.salt);
		OpCell pc = irregular_cells(c.p, vec2(panel_w, panel_h), vec2(panel_jit, 0.2), 0.0, 1.0, c.salt + 200.0);
		float pid = op_hash(pc.id, c.salt + 201.0);
		float t1 = 1.0 / texels_per_m;
		float ph = pc.hi.y - pc.lo.y;
		float pw = pc.hi.x - pc.lo.x;
		float bh = board_h * (1.0 + (op_hash(pc.id, c.salt + 202.0) - 0.5) * 0.6);
		float yy = pc.local.y + (op_hash(pc.id, c.salt + 203.0) - 0.5) * 0.04 * pc.local.x + (op_vn(vec2(c.sp.x / 1.7, 0.5), c.salt + 204.0) - 0.5) * 0.03;
		float brow = floor(yy / bh);
		float by = yy - brow * bh;
		float skip = step(op_hash(vec2(brow, pc.id.x), c.salt + 205.0), board_skip);
		float tone = (op_hash(vec2(brow, pc.id.x), c.salt + 206.0) - 0.5) * 0.05 + (pid - 0.5) * 0.1;
		float ln = (by < t1 ? board_line * (1.0 - skip) : 0.0) + (pc.local.x < t1 || pc.local.y < t1 ? panel_line : 0.0);
		alb *= 1.0 + (tone - ln) * near_k;
		// tie holes: dark dots where the form was bolted together, two rows per panel
		vec2 tp = vec2(min(abs(pc.local.x - 0.35), abs(pc.local.x - (pw - 0.35))), min(abs(pc.local.y - 0.3), abs(pc.local.y - (ph - 0.3))));
		if (pw > 1.1 && ph > 0.7 && max(tp.x, tp.y) < 1.5 * t1) {
			alb *= 1.0 - tie_str * near_k;
		}
	}
	// stretches where the bricks are hidden: a crude coat of limewash / cement render, or a thick film of old soot, with the bricks only
	// ghosting through. Big irregular areas (wavelength scaled to the wall length), 4 hard levels with ragged texel edges; the rest stays crisp.
	float dwl = clamp(c.len * 0.12, 3.0, 9.0);
	vec2 zp = vec2(c.sp.x * 0.7, c.sp.y * 1.4);
	zp += (vec2(op_vn(zp / (dwl * 0.7), c.salt + 144.0), op_vn(zp / (dwl * 0.7) + 7.0, c.salt + 145.0)) - 0.5) * dwl * 0.9; // warped: no straight lattice edges
	float zm = op_q(smoothstep(0.46, 0.64, op_fbm(zp / dwl, c.salt + 140.0)), c.sp, c.salt + 141.0) * detail_var * smoothstep(8.0, 24.0, c.len); // short walls get no big areas (they would read as camouflage)
	if (zm > 0.0 && c.side) {
		bool lime = op_fbm(zp / (dwl * 1.9), c.salt + 142.0) > 0.5;
		float avgl = dot(kind == 0 ? (pb_c0.rgb + pb_c1.rgb + pb_c2.rgb + pb_c3.rgb) * 0.25 * pb_lift : pb_plain.rgb, vec3(0.299, 0.587, 0.114));
		float ghost = pow(clamp(dot(alb, vec3(0.299, 0.587, 0.114)) / max(avgl, 0.05), 0.3, 2.0), 0.2);
		vec3 avgc = kind == 0 ? (pb_c0.rgb + pb_c1.rgb + pb_c2.rgb + pb_c3.rgb) * 0.25 * pb_lift : pb_plain.rgb;
		vec3 tgt = lime ? mix(op_cement_col.rgb, op_dust_col.rgb, 0.4) * (0.8 + 0.3 * op_vn(c.sp / 0.5, c.salt + 143.0)) : op_soot_col.rgb * 1.5;
		vec3 over = mix(avgc * 0.9, tgt, 0.55); // stays close to the wall's own colour: dirt and old paint, never a camouflage pattern
		alb = mix(alb, over * ghost, zm * 0.95);
	}
	// one tone for a whole building, a bit different between buildings
	alb *= (1.0 + bs * 2.0 * building_tone) * vec3(1.0 + bs * 2.0 * building_warm, 1.0, 1.0 - bs * 2.0 * building_warm);

	// big lighter / darker areas along the whole length (very low frequency, scaled to the object)
	float bg = op_big(c);
	alb *= (1.0 + bg * op_big_amount * W) * vec3(1.0 + bg * 0.04, 1.0, 1.0 - bg * 0.04);

	// repair patches: cement smears (brick still showing through here and there) and patches of faded paint
	float pk;
	float pe;
	float pm = op_patch(c, pk, pe) * op_patch_str;
	if (pm > 0.0) {
		float n1 = op_fbm(c.sp / 0.35, c.salt + 160.0);
		vec3 pc2 = pk < 0.5 ? op_cement_col.rgb * (0.82 + 0.3 * n1) : op_paint_col.rgb * (0.85 + 0.25 * n1);
		float hole = pk < 0.5 ? step(0.8, op_fbm(c.sp / 0.18, c.salt + 161.0)) : step(0.86, op_fbm(c.sp / 0.12, c.salt + 162.0));
		pc2 *= 1.0 - 0.3 * pe; // the dark rim where the cement ends
		alb = mix(alb, pc2, (1.0 - hole) * (0.85 + 0.15 * near_k));
	}

	// context of the place: soot / oil from the character map, roofed = no rain
	vec4 ch = op_char(c);
	float roofed = ch.a * op_char_str;

	// damp and dirt rising from the ground
	vec2 gd = op_ground(c);
	float dn = op_vn(c.sp / 0.5, c.salt + 170.0);
	alb = mix(alb, op_damp_col.rgb, gd.y * op_damp_str * W * smoothstep(0.35, 0.7, dn));
	alb = mix(alb, op_soot_col.rgb, gd.x * op_grime_str * W);
	float oil = ch.g * op_char_str * (1.0 - smoothstep(0.1, 0.7, c.h));
	alb = mix(alb, op_oil_col.rgb, oil * 0.7 * step(0.35, op_vn(c.sp / 0.6, c.salt + 171.0)));

	// soot under the top and above windows; more where the place map says so
	float sm = op_soot(c) * op_soot_str * (1.0 + ch.r * op_char_str * 1.5);
	float ls;
	float sill = op_win(c, ls);
	alb = mix(alb, op_soot_col.rgb, clamp(sm + ls * op_win_soot, 0.0, 0.85) * W);

	// rain: from the top and under the sills; brick streaks are soot, concrete rusts
	vec3 rcol = kind == 2 ? op_rust_col.rgb : mix(op_soot_col.rgb, op_rust_col.rgb, 0.2);
	float rn = max(op_rain(c), sill) * (1.0 - 0.85 * roofed);
	alb = mix(alb, rcol, rn * op_rain_str * W);

	// corners, cracks
	alb = mix(alb, mix(op_soot_col.rgb, op_rust_col.rgb, 0.5), op_edge(c) * op_edge_str * W);
	float ck = op_crack(c);
	alb *= 1.0 - step(0.9, ck) * op_crack_str * 0.6 * near_k;
	alb *= 1.0 + step(0.4, ck) * (1.0 - step(0.9, ck)) * 0.06;

	// dusty film, a bit more under the eaves
	float up = c.side ? 1.0 - smoothstep(0.0, 5.0, c.t) : 1.0;
	alb = mix(alb, op_dust_col.rgb, clamp(op_dust * W * (0.7 + 0.6 * up), 0.0, 0.6));

	ALBEDO = alb;
	ROUGHNESS = roughness - oil * 0.15;
	METALLIC = 0.0;
	SPECULAR = specular;
}
