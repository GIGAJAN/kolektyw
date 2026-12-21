// Hall floor (#488, #616): a poured concrete floor drawn entirely in the shader for the WHOLE hall (one object per hall cell: its
// bounds + seed come from Depot6Merge, see obj_proc.gdshaderinc). No texture, no tile, no repeat. By the shape of the hall and the place:
//   - bays of DIFFERENT sizes (irregular_cells: rows of unequal height, every row shifted), joints of three kinds per bay: hairline,
//     sawn, or cracked open and filled with tar; some bays are newer concrete (paler, cleaner);
//   - worn smooth lanes along the long axis of the hall (where people and carts walk): paler, polished, little pitting;
//   - oil soaked in big ragged stains along those lanes (where locos stand) and wherever the place character map says oil (G);
//   - damp patches with a pale tide ring in some bays (roof leaks, skylights), crude pothole repairs (darker cement, tar rim), tar blobs;
//   - 2-3 long cracks that run across many bays; dirt along the walls and in the corners; slow light / dark areas over the whole floor.
// Masks are quantised hard steps with ragged texel edges (40 px/m), fine detail comes last. `wear` (0.5 / 1 / 1.6) scales the dirt.
// Numbers: data/wear_layers.json "floor", written into materials/js/js_floor*.tres by tools/bake_js_ground.gd; colours are palette names.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/obj_proc.gdshaderinc"

uniform float wear = 1.0;
uniform float roughness = 0.9;
uniform float specular = 0.2;
uniform vec4 fl_base : source_color = vec4(0.37, 0.36, 0.34, 1.0);
uniform vec4 fl_new : source_color = vec4(0.56, 0.55, 0.52, 1.0);
uniform vec4 fl_tar : source_color = vec4(0.16, 0.16, 0.15, 1.0);
uniform vec4 fl_oil : source_color = vec4(0.1, 0.09, 0.08, 1.0);
uniform vec4 fl_damp : source_color = vec4(0.31, 0.35, 0.23, 1.0);
uniform vec4 fl_dust : source_color = vec4(0.48, 0.47, 0.44, 1.0);
uniform vec4 fl_soot : source_color = vec4(0.18, 0.16, 0.15, 1.0);
uniform vec4 fl_rust : source_color = vec4(0.35, 0.23, 0.15, 1.0);
uniform float bay_w = 5.6;        // bay size (m), spread of width / height
uniform float bay_h = 4.6;
uniform float bay_jit_w = 0.7;
uniform float bay_jit_h = 0.5;
uniform float bay_tone = 0.06;    // tone swing between bays
uniform float bay_new = 0.12;     // share of newer bays
uniform float joint_str = 0.2;    // darkening of a hairline joint
uniform float tar_joint = 0.28;   // share of bays whose joints are cracked open and tar-filled
uniform float lane_count = 3.0;   // worn lanes along the long axis
uniform float lane_w = 1.0;       // mean half width (m)
uniform float lane_str = 0.14;    // lighter, polished
uniform float oil_count = 6.0;    // big oil stains along the lanes
uniform float oil_r = 1.7;        // mean radius (m)
uniform float oil_str = 0.7;
uniform float damp_chance = 0.24; // share of bays with a damp patch (x wear)
uniform float damp_str = 0.5;
uniform float patch_chance = 0.2; // share of bays with a pothole repair (x wear)
uniform float crack_n = 3.0;      // long cracks across the hall
uniform float crack_str = 0.6;
uniform float edge_w = 1.3;       // dirt along walls (m)
uniform float edge_str = 0.45;
uniform float big_amount = 0.09;  // slow light / dark areas
uniform float grime_str = 0.3;    // overall mottled grime (dust drifts, soot)
uniform float pit = 0.012;        // share of texels that are pits

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
	OP_VERTEX(wp, wn)
}

float fl_vn(vec2 p, float s) { return op_vn(p, s); }

void fragment() {
	OpCtx c = op_ctx(0.0);
	float W = wear;
	float S = c.sd * 977.0;
	vec2 p = op_wp.xz;
	vec2 sp = floor(p * texels_per_m) / texels_per_m;
	float t1 = 1.0 / texels_per_m;
	float near_k = 1.0 - smoothstep(1.0, 3.0, fwidth(p.x * texels_per_m) + fwidth(p.y * texels_per_m));
	vec3 alb = fl_base.rgb;
	float rough = roughness;
	if (!c.up) { // the thin edge of the slab: base only
		ALBEDO = alb * 0.8;
		ROUGHNESS = roughness;
		METALLIC = 0.0;
		SPECULAR = specular;
	} else {
	vec2 lo = op_lo.xz;
	vec2 hi = op_hi.xz;
	bool lx = (hi.x - lo.x) >= (hi.y - lo.y); // long axis of the hall is x
	float along = lx ? sp.x : sp.y;
	float across = lx ? sp.y : sp.x;
	float lo_al = lx ? lo.x : lo.y;
	float lo_ac = lx ? lo.y : lo.x;
	float len_al = lx ? hi.x - lo.x : hi.y - lo.y;
	float len_ac = lx ? hi.y - lo.y : hi.x - lo.x;
	vec4 ch = op_char(c);

	// base concrete: slow big light / dark areas over the whole floor, a calm 3-octave swing
	float wl = clamp(len_al * 0.18, 4.0, 16.0);
	float big = (op_fbm(sp / wl, S + 1.0) - 0.5) * 2.0;
	alb *= 1.0 + big * big_amount * W;
	alb *= 1.0 + (op_fbm(sp / 1.4, S + 2.0) - 0.5) * 0.05;

	// bays
	OpCell bc = irregular_cells(p, vec2(bay_w, bay_h), vec2(bay_jit_w, bay_jit_h), 0.0, 1.0, S + 20.0);
	float bh = op_hash(bc.id, S + 21.0);
	float bh2 = op_hash(bc.id, S + 22.0);
	float bh3 = op_hash(bc.id, S + 23.0);
	float bh4 = op_hash(bc.id, S + 24.0);
	bool newer = bh < bay_new;
	alb *= 1.0 + (bh2 - 0.5) * 2.0 * bay_tone;
	if (newer) alb = mix(alb, fl_new.rgb * (0.9 + 0.2 * bh2), 0.3);
	float clean = newer ? 0.45 : 1.0; // newer concrete holds less dirt

	// worn smooth lanes along the hall, a few, wandering, broken
	float lane = 0.0;
	float lane_oil_ac = 0.0;
	for (int i = 0; i < 5; i++) {
		if (float(i) >= lane_count) break;
		float fi = float(i);
		float cf = (fi + 0.15 + 0.7 * op_hash(vec2(fi, 1.0), S + 30.0)) / lane_count;
		float wob = (op_vn(vec2(along / 11.0, fi), S + 31.0) - 0.5) * 3.0 + (op_vn(vec2(along / 2.6, fi), S + 32.0) - 0.5) * 0.4;
		float cc = lo_ac + cf * len_ac + wob;
		float hw = lane_w * (0.6 + 0.9 * op_hash(vec2(fi, 2.0), S + 30.0));
		float rag = (op_fbm(sp / 0.7, S + 33.0 + fi) - 0.5) * 0.7;
		float broke = smoothstep(0.25, 0.5, op_vn(vec2(along / 8.0, fi * 3.0), S + 34.0));
		float m = (1.0 - smoothstep(hw - 0.15, hw + 0.15, abs(across - cc) + rag)) * broke;
		lane = max(lane, m);
	}
	lane = op_q(lane, sp, S + 35.0);
	alb = mix(alb, fl_new.rgb * 0.88, lane * lane_str * 3.0);
	rough -= lane * 0.12;

	// patches of newer concrete / pothole repairs: darker crude cement, tar rim, in some bays, outline from the bay
	float pm = 0.0;
	float prim = 0.0;
	if (bh3 < patch_chance * W) {
		vec2 bsz = bc.hi - bc.lo;
		vec2 pc0 = bc.lo + bsz * (0.25 + 0.5 * vec2(op_hash(bc.id, S + 40.0), op_hash(bc.id, S + 41.0)));
		vec2 ps = vec2(0.5 + 1.1 * op_hash(bc.id, S + 42.0), 0.4 + 0.9 * op_hash(bc.id, S + 43.0));
		vec2 q = (sp - pc0) / ps;
		float d = max(abs(q.x), abs(q.y)) + (op_fbm(sp / 0.5, S + 44.0) - 0.5) * 0.5;
		pm = 1.0 - step(1.0, d);
		prim = (1.0 - step(1.0, d)) * step(0.86, d);
		vec3 pcol = fl_base.rgb * (0.75 + 0.2 * op_vn(sp / 0.3, S + 45.0));
		alb = mix(alb, pcol, pm * 0.7);
		alb = mix(alb, fl_tar.rgb, prim * 0.5);
	}

	// dust drifts and soot (character map R), mottled, not even
	float dn = op_fbm(sp / 3.0, S + 50.0);
	float dm = op_q(smoothstep(0.5, 0.68, dn), sp, S + 51.0);
	alb = mix(alb, fl_dust.rgb * 0.8, dm * grime_str * W * clean * (1.0 - 0.6 * lane));
	float sm = op_q(smoothstep(0.55, 0.75, op_fbm(sp / 4.0, S + 52.0)) * (0.3 + 0.7 * ch.r), sp, S + 53.0);
	alb = mix(alb, fl_soot.rgb, sm * 0.5 * W * clean);

	// damp patch with a pale tide ring in some bays
	float damp = 0.0;
	float tide = 0.0;
	if (bh4 < damp_chance * W) {
		vec2 bsz = bc.hi - bc.lo;
		vec2 dc0 = bc.lo + bsz * (0.3 + 0.4 * vec2(op_hash(bc.id, S + 60.0), op_hash(bc.id, S + 61.0)));
		float r = (0.3 + 0.18 * op_hash(bc.id, S + 62.0)) * min(bsz.x, bsz.y);
		vec2 q = (sp - dc0) / vec2(r * (0.8 + 0.6 * op_hash(bc.id, S + 63.0)), r);
		float d = length(q) + (op_fbm(sp / 0.9, S + 64.0) - 0.5) * 0.7;
		damp = op_q(clamp((1.0 - d) * 3.0, 0.0, 1.0), sp, S + 67.0);
		tide = step(1.0, d) * (1.0 - step(1.1 + 0.08 * op_hash(sp * texels_per_m, S + 65.0), d));
		damp *= 0.7 + 0.3 * op_vn(sp / 0.3, S + 66.0); // mottled, not a flat stamp
	}
	alb = mix(alb, fl_damp.rgb * 0.7, damp * damp_str * 0.6);
	alb *= 1.0 - damp * 0.2;
	alb = mix(alb, fl_dust.rgb, tide * 0.35);
	rough -= damp * 0.15;

	// oil soaked in: big ragged stains on the lanes (where locos stand) plus wherever the place map says oil
	float oil = 0.0;
	for (int i = 0; i < 12; i++) {
		if (float(i) >= oil_count) break;
		float fi = float(i);
		float oa = lo_al + (0.05 + 0.9 * op_hash(vec2(fi, 1.0), S + 70.0)) * len_al;
		float oc = lo_ac + (0.1 + 0.8 * op_hash(vec2(fi, 2.0), S + 70.0)) * len_ac;
		float r = oil_r * (0.4 + 1.3 * op_hash(vec2(fi, 3.0), S + 70.0));
		float asp = 0.5 + 0.9 * op_hash(vec2(fi, 4.0), S + 70.0);
		vec2 q = vec2((along - oa) / (r * (1.0 + asp)), (across - oc) / r);
		float d = length(q) + (op_fbm(sp / 0.8, S + 71.0 + fi) - 0.5) * 0.8;
		oil = max(oil, clamp((1.0 - d) * 2.2, 0.0, 1.0));
	}
	oil = max(oil, ch.g * op_char_str * smoothstep(0.38, 0.55, op_fbm(sp / 1.5, S + 72.0)));
	oil = op_q(oil, sp, S + 73.0) * (0.7 + 0.3 * op_vn(sp / 0.35, S + 74.0));
	alb = mix(alb, fl_oil.rgb * (0.8 + 0.5 * op_vn(sp / 0.5, S + 75.0)), oil * oil_str * min(W, 1.3));
	rough -= oil * 0.2;

	// dirt along the walls and in the corners: ragged band, stronger where two walls meet
	float ex = min(p.x - lo.x, hi.x - p.x);
	float ez = min(p.y - lo.y, hi.y - p.y);
	float ew = edge_w * (0.4 + 1.2 * op_vn(vec2(along / 1.3, 4.0), S + 80.0));
	float em = max(1.0 - smoothstep(0.0, ew, min(ex, ez)), (1.0 - smoothstep(0.0, 2.6, ex)) * (1.0 - smoothstep(0.0, 2.6, ez)));
	em = op_q(em * (0.55 + 0.45 * op_vn(vec2(across / 1.1, along / 1.7), S + 81.0)), sp, S + 82.0);
	alb = mix(alb, mix(fl_soot.rgb, fl_dust.rgb, 0.25), em * edge_str * W);

	// joints: hairline, sawn, or open and filled with tar (per bay)
	float jt = op_hash(bc.id, S + 90.0);
	// the row joints (long, along x) are cut / open only in some bays and run out in others: broken lines, not a grid
	float wob = (op_vn(vec2(p.x / 1.6, bc.id.y), S + 96.0) - 0.5) * 0.36; // crooked cut: the line wanders a few texels
	float jy = min(p.y + wob - bc.lo.y, bc.hi.y - p.y - wob);
	float jxx = min(p.x - bc.lo.x, bc.hi.x - p.x);
	float yon = step(0.5, op_vn(vec2(p.x / 1.1, bc.id.y * 3.0), S + 95.0)) * step(op_hash(bc.id, S + 94.0), 0.5); // row joints silt up and show only in stretches
	float j = yon > 0.5 ? min(jxx, jy) : jxx;
	if (jt < tar_joint) {
		float wd = (1.2 + 2.0 * op_vn(vec2(along / 0.9, across / 0.9), S + 91.0)) * t1;
		if (j < wd) alb = mix(alb, fl_tar.rgb * (1.0 + 0.4 * op_hash(sp * texels_per_m, S + 92.0)), 0.7);
		else if (j < wd + 2.0 * t1) alb *= 0.88;
	} else if (jt < 0.6) { // sawn: one crisp texel
		if (j < t1) alb *= 1.0 - 0.2 * near_k;
	} else if (j < t1) {
		alb *= 1.0 - joint_str * near_k * (0.5 + 0.5 * op_hash(sp * texels_per_m, S + 93.0));
	}
	// pale lip along the new-concrete edge of a patch stays dirty: dirt layers above already ran over it

	// long cracks running across many bays
	float ck = 0.0;
	for (int i = 0; i < 4; i++) {
		if (float(i) >= crack_n) break;
		float fi = float(i);
		bool ca = op_hash(vec2(fi, 1.0), S + 100.0) < 0.6; // runs along the hall, else across
		float s = ca ? along : across;
		float perp = ca ? across : along;
		float slo = ca ? lo_al : lo_ac;
		float slen = ca ? len_al : len_ac;
		float plo = ca ? lo_ac : lo_al;
		float plen = ca ? len_ac : len_al;
		float s0 = slo + (0.05 + 0.3 * op_hash(vec2(fi, 2.0), S + 100.0)) * slen;
		float s1 = s0 + (0.3 + 0.55 * op_hash(vec2(fi, 3.0), S + 100.0)) * slen;
		if (s < s0 || s > s1) continue;
		float pc1 = plo + (0.1 + 0.8 * op_hash(vec2(fi, 4.0), S + 100.0)) * plen;
		float slope = (op_hash(vec2(fi, 5.0), S + 100.0) - 0.5) * 0.12;
		float xc = pc1 + slope * (s - s0) + (op_vn(vec2(s / 5.0, fi), S + 101.0) - 0.5) * 2.4 + (op_vn(vec2(s / 0.6, fi), S + 102.0) - 0.5) * 0.18;
		float d = (perp - xc) * texels_per_m;
		float w = step(0.5, op_hash(vec2(floor(s * 3.0), fi), S + 103.0)) * 0.6;
		if (abs(d) < 0.5 + w) ck = max(ck, 1.0);
		else if (d > 0.0 && d < 1.6 && s > s0 + 0.3) ck = max(ck, 0.5);
	}
	alb *= 1.0 - step(0.9, ck) * crack_str * 0.6 * near_k;
	alb *= 1.0 + step(0.4, ck) * (1.0 - step(0.9, ck)) * 0.05;
	alb = mix(alb, fl_rust.rgb, step(0.9, ck) * damp * 0.5);

	// fine: aggregate speckle, pits (fewer on the polished lane and the new patch)
	float h = op_hash(sp * texels_per_m, S + 110.0);
	alb *= 1.0 + (h - 0.5) * 0.09 * (1.0 - 0.5 * lane) * near_k + (h < pit * (1.0 - 0.6 * lane) * W ? -0.18 : 0.0);
	float h2 = op_hash(sp * texels_per_m, S + 111.0);
	alb *= 1.0 + (h2 > 0.992 ? 0.1 : 0.0);

	ALBEDO = alb;
	ROUGHNESS = clamp(rough, 0.55, 1.0);
	METALLIC = 0.0;
	SPECULAR = specular;
	}
}
