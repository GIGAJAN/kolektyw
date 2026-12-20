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
uniform float lime_thr = 0.7;      // limewash flakes: threshold on the slow pattern (higher = less) and strength
uniform float lime_amount = 0.75;
uniform float lofi_steps = 4.0;     // lo-fi (#616): wash strengths (damp, soot, rain, corners, big areas) snap to this many steps; 0 = smooth
uniform float lofi_grain = 0.07;    // brick face grain swing (was 0.22 per texel); now one tone per 4x2 texel block
uniform vec4 yellow_paint : source_color = vec4(0.7, 0.6, 0.29, 1.0); // plaster: faded yellow paint patches (second kind, next to the green)
uniform float peel_block = 3.0;     // plaster: peel edges move in blocks of this many texels
uniform float peel_dim = 1.0;       // plaster: share of the generic dark layers (damp colour, oil) that still count

// lo-fi helpers: a wash strength snaps to a few steps (flat colour steps, no soft gradients)
float lq(float x) {
	return lofi_steps > 0.5 ? floor(x * lofi_steps + 0.5) / lofi_steps : x;
}

// op_brick (obj_proc.gdshaderinc) copied and made chunkier: one tone per brick plus a faint block grain (4x2 texels), flat mortar with
// a few slow steps, fewer chips, no speckle on the joint edges. The layout (courses, offsets, replaced clusters) is the same.
vec3 wall_brick(vec2 p, float salt, float sd, float near, out float joint) {
	vec2 sp = floor(p * texels_per_m) / texels_per_m;
	float wob = (op_vn(vec2(sp.x / 9.0, 0.5), salt + 40.0) - 0.5) * 2.0 * op_course_wobble + (op_vn(vec2(sp.x / 1.7, 1.5 + sp.y / 2.5), salt + 41.0) - 0.5) * 0.06;
	float yy = floor((sp.y + wob) * texels_per_m) / texels_per_m;
	float row = floor(yy / op_brick_h);
	bool header = op_hash(vec2(row, 3.0), salt) < op_header_p;
	float bw = header ? op_brick_w * 0.5 : op_brick_w;
	OpCell c = irregular_cells(vec2(sp.x, yy), vec2(bw, op_brick_h), vec2(op_brick_var, 0.0), 0.5, 1.0, salt);
	vec2 id = c.id + sd * 131.0;
	float t = 1.0 / texels_per_m;
	float jx = 2.0;
	float jy = 2.0;
	vec3 mean = (pb_c0.rgb + pb_c1.rgb + pb_c2.rgb + pb_c3.rgb) * 0.25;
	float pick = op_hash(id, salt + 13.0);
	vec3 col = pick < 0.25 ? pb_c0.rgb : (pick < 0.5 ? pb_c1.rgb : (pick < 0.75 ? pb_c2.rgb : pb_c3.rgb));
	col = mix(mean, col, pb_spread);
	vec2 bc = (c.lo + c.hi) * 0.5;
	float cl = op_vn(bc / op_repl_scale, salt + 5.0);
	bool repl = cl > 1.0 - op_repl_amount && op_hash(id, salt + 6.0) < 0.8;
	if (repl) {
		col = pb_repl.rgb;
	}
	float gl = dot(col, vec3(0.2126, 0.7152, 0.0722));
	float bt = floor((op_hash(id, salt + 7.0) - 0.5) * 3.0 + 0.5) / 3.0; // three tone steps per brick: darker, as is, lighter
	col = mix(vec3(gl), col, pb_satur) * pb_lift * (1.0 + bt * 0.2);
	vec3 mortar = pb_mortar.rgb * pb_lift * 1.2 * (0.9 + 0.2 * floor(op_vn(sp / 3.0, salt + 9.0) * 3.0) / 2.0) * (repl ? 1.1 : 1.0);
	vec3 o;
	float lx = c.local.x + 0.001;
	float ly = c.local.y + 0.001;
	float bw_m = c.hi.x - c.lo.x;
	float bh_m = c.hi.y - c.lo.y;
	if (lx < jx * t || ly < jy * t) {
		o = mortar;
		joint = 1.0;
	} else {
		joint = 0.0;
		float fx = lx - jx * t;
		float fw = bw_m - jx * t;
		float fh = bh_m - jy * t;
		float fy = bh_m - ly;
		float gr = op_hash(floor(sp * texels_per_m / vec2(4.0, 2.0)), salt + 17.0);
		o = col * (1.0 + (gr < 0.25 ? -lofi_grain : (gr > 0.75 ? lofi_grain : 0.0)));
		if (op_hash(id, salt + 31.0) < op_chip * 0.5) { // a chipped corner: one dark notch, 3 texels
			float dx = op_hash(id, salt + 33.0) < 0.5 ? (fw - fx) : fx;
			float dy = op_hash(id, salt + 35.0) < 0.5 ? fy : (fh - (ly - jy * t));
			if ((dx + dy) * texels_per_m < 3.0) o = mortar * 0.75;
		}
	}
	vec3 avg = col * 0.82 + mortar * 0.18;
	return mix(avg, o, near);
}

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
		alb = wall_brick(c.p, c.salt, c.sd, near_b, joint);
	} else if (kind == 1) {
		// whitewash: one calm light tone, drifting in blocks of 4 texels (0.1 m), no speckle
		vec2 tp = floor(c.p * texels_per_m / 4.0) * 4.0 / texels_per_m;
		float fn = lq(op_fbm(tp / pb_plain_scale, c.salt));
		alb = pb_plain.rgb * (1.0 + (fn - 0.5) * 2.0 * pb_plain_amount);
		// peeled patches: big slow blotches, edges in blocks of peel_block texels; more at the foot (water, boots), near the corners and
		// at hand height; the brick bond shows through, with the crumbling lip of the plaster as one dark block row
		vec2 bp = floor(c.sp * texels_per_m / peel_block) * peel_block / texels_per_m;
		float pn = op_fbm(vec2(bp.x, bp.y * 1.3) / flake_scale, c.salt + 130.0);
		float hand = smoothstep(0.7, 0.95, c.h) * (1.0 - smoothstep(1.2, 1.5, c.h));
		float bias = 0.12 * (1.0 - smoothstep(0.0, 1.4, c.h)) + 0.04 * hand + (c.world ? 0.0 : 0.08 * (1.0 - smoothstep(0.0, 0.6, c.e)));
		float lim = flake_thr * W + bias;
		float peeled = step(pn, lim);
		float lip = (1.0 - peeled) * step(pn, lim + 0.03);
		vec3 br = wall_brick(c.p, c.salt + 7.0, c.sd, near_b, joint) * flake_dark;
		alb = mix(alb, br, peeled);
		alb *= 1.0 - lip * 0.15;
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
	// flakes of old limewash / render left on the wall: a big slow pattern says where there is more of it, then every BRICK gets its own
	// coverage and each texel is ragged, so the bricks show through everywhere and the flakes never form a smooth blob
	if (c.side) {
		float lw = op_fbm(vec2(c.sp.x * 0.8, c.sp.y * 1.5) / clamp(c.len * 0.1, 2.5, 7.0), c.salt + 140.0);
		// coherent flakes: per-brick coverage, ragged in clusters of 3x3 texels (never single texels), favouring the mortar and the lower bricks
		float cl = op_hash(floor(c.sp * texels_per_m / 5.0), c.salt + 141.0) - 0.5;
		float lowb = 1.0 - smoothstep(0.0, 2.5, c.h);
		float fl = step(lime_thr, lw + (op_bj(c) - 0.5) * 0.7 + cl * 0.12 + lowb * 0.12) * lime_amount;
		if (fl > 0.0) {
			vec3 lime = mix(op_cement_col.rgb * 1.9, op_dust_col.rgb * 1.15, 0.5) * (0.85 + 0.3 * op_vn(c.sp / 0.4, c.salt + 143.0));
			float lum = dot(alb, vec3(0.299, 0.587, 0.114)) / max(dot(op_dust_col.rgb, vec3(0.299, 0.587, 0.114)), 0.05);
			alb = mix(alb, lime * pow(clamp(lum, 0.4, 1.6), 0.9), fl);
		}
	}
	// one tone for a whole building, a bit different between buildings
	alb *= (1.0 + bs * 2.0 * building_tone) * vec3(1.0 + bs * 2.0 * building_warm, 1.0, 1.0 - bs * 2.0 * building_warm);

	// big lighter / darker areas along the whole length (very low frequency, scaled to the object)
	float bg = c.side ? lq(op_big(c)) : 0.0;
	alb *= (1.0 + bg * op_big_amount * W) * vec3(1.0 + bg * 0.04, 1.0, 1.0 - bg * 0.04);

	// repair patches: cement smears (brick still showing through here and there) and patches of faded paint
	float pk;
	float pe;
	float pm = op_patch(c, pk, pe) * op_patch_str;
	if (pm > 0.0) {
		float n1 = floor(op_fbm(c.sp / 0.5, c.salt + 160.0) * 3.0) / 3.0; // three flat tones, no fine mottling
		vec3 paint = (kind == 1 && op_vn(vec2(c.sp.x, c.sp.y * 0.3) / 4.0, c.salt + 163.0) > 0.5) ? yellow_paint.rgb : op_paint_col.rgb;
		vec3 pc2 = pk < 0.5 ? op_cement_col.rgb * (0.88 + 0.2 * n1) : paint * (0.9 + 0.2 * n1);
		float hole = pk < 0.5 ? step(0.82, op_fbm(floor(c.sp * 10.0) / 10.0 / 0.3, c.salt + 161.0)) : 0.0;
		pc2 *= 1.0 - 0.15 * pe; // the dark rim where the cement ends
		alb = mix(alb, pc2, (1.0 - hole) * (0.85 + 0.15 * near_k));
	}

	// context of the place: soot / oil from the character map, roofed = no rain
	vec4 ch = op_char(c);
	float roofed = ch.a * op_char_str;

	// damp and dirt rising from the ground
	// lo-fi: the stain layers see the wall in blocks of 3 texels, so their ragged edges are chunky, not single-texel dither
	OpCtx cb = c;
	cb.sp = floor(c.sp * texels_per_m / 3.0) * 3.0 / texels_per_m;
	vec3 gd = c.side ? op_ground(cb) : vec3(0.0);
	gd.y *= 1.0 - 0.5 * roofed; // indoors the damp is weaker
	float dn = op_vn(c.sp / 0.5, c.salt + 170.0);
	// plaster: the damp is a darker whitewash, not moss (it keeps main's light, calm tone)
	vec3 dcol = kind == 1 ? mix(alb, pb_plain.rgb * 0.72, peel_dim) : op_damp_col.rgb;
	alb = mix(alb, dcol, lq(gd.y * op_damp_str * W) * (0.45 + 0.55 * step(0.35, dn)));
	alb = mix(alb, op_soot_col.rgb, lq(gd.x * op_grime_str * W));
	alb = mix(alb, op_dust_col.rgb * 1.35, lq(gd.z * 0.55)); // pale salt line at the top of the damp
	float oil = ch.g * op_char_str * (1.0 - smoothstep(0.1, 0.7, c.h));
	alb = mix(alb, op_oil_col.rgb, oil * (kind == 1 ? 0.25 : 0.7) * step(0.35, op_vn(c.sp / 0.6, c.salt + 171.0)));

	// soot under the top and above windows; more where the place map says so
	float sm = (c.side ? op_soot(cb) : 0.0) * op_soot_str * (1.0 + ch.r * op_char_str * 1.5) * (1.0 - 0.7 * roofed); // no sky soot indoors
	float ls;
	float sill = op_win(c, ls);
	alb = mix(alb, op_soot_col.rgb, lq(clamp(sm + ls * op_win_soot, 0.0, 0.85)) * W);

	// indoors: scuffs where hands and shoulders rub (0.8-1.6 m), a dirty run along the floor, and the mop line
	if (c.side && roofed > 0.0 && op_scuff > 0.0) {
		float hs = smoothstep(0.7, 0.95, c.h) * (1.0 - smoothstep(1.4, 1.7, c.h));
		float nz = op_fbm(vec2(c.sp.x / 1.3, c.sp.y / 0.5), c.salt + 180.0);
		float scuff = op_q(hs * smoothstep(0.5, 0.75, nz) + (1.0 - smoothstep(0.1, 0.3, c.h)) * 0.6 * (0.5 + 0.5 * nz), c.sp, c.salt + 181.0);
		alb = mix(alb, op_soot_col.rgb, scuff * op_scuff * roofed);
	}
	// rain: from the top and under the sills; brick streaks are soot, concrete rusts
	vec3 rcol = kind == 2 ? op_rust_col.rgb : mix(op_soot_col.rgb, op_rust_col.rgb, 0.2);
	float rn = max(op_rain(cb), sill) * (1.0 - 0.85 * roofed);
	alb = mix(alb, rcol, lq(rn) * op_rain_str * W);

	// corners, cracks
	alb = mix(alb, mix(op_soot_col.rgb, op_rust_col.rgb, 0.5), lq(c.side ? op_edge(c) : 0.0) * op_edge_str * W);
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
