// Surface wear, whole-object (#616): depot 6 concrete slabs, plaster, concrete fence, wood, steel plates, rust, painted loco / wagon
// steel, walkway grating, galvanised sheet and roofing felt. NO texture, no tile: every pattern is drawn here from the position in the
// world and the SHAPE of the object (CUSTOM2/3 frame or instance uniforms, see shaders/obj_proc.gdshaderinc for the kit).
// `fam` picks the material family (the pattern the object is made of):
//   0 concrete  poured slabs of unequal size, hairline joints, chipped arrises, a broken corner here and there, replaced slabs, tyre / oil stains
//   1 plaster   whitewash that has flaked off in plates (more at the foot, the top and the corners) showing raw render
//   2 fence     PRL concrete fence: stacked slabs between posts, rhombus relief that has worn off in places, moss and damp at the foot
//   3 wood      boards of different widths and lengths (along the long side of the object, vertical on walls), grain, knots, nails with rust runs
//   4 steel     welded / riveted plates with jittered seams, rivet rows, ribs (wagons), paint that peels to rust at seams, edges and the foot
//   5 rust      scaly orange-brown corroded sheet, bands of different age, wet runs
//   6 grating   real walkway grating (square mesh) in panels with frames, each panel with its own lattice phase, bent bars, rust at crossings
//   7 galvanised ducts: sheet plates with standing seams, spangles, white oxide, rust at the seams and the foot
//   8 felt      roofing felt: strips with laps, blisters, patched stretches
// On top, by the shape of the object and the place (op_* from obj_proc): big lighter / darker areas along the whole length, dirt and damp
// rising unevenly from the ground (tops: from their edges), soot under the top, rust and rain running DOWN, corner dirt, 1-2 long cracks,
// the place character map (soot / oil). Fine detail last. `wear` (0.5 / 1 / 1.6) scales every damage layer.
// Numbers: data/wear_layers.json "surfaceProc" via tools/surface_wear_tres.gd; colours are Palette names; a strength of 0 = layer off.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/obj_proc.gdshaderinc"

uniform int fam = 0;
uniform float wear = 1.0;
uniform float roughness = 0.9;
uniform float specular = 0.2;
uniform vec4 sf_c0 : source_color = vec4(0.56, 0.55, 0.52, 1.0);  // base colour (palette)
uniform vec4 sf_c1 : source_color = vec4(0.4, 0.4, 0.38, 1.0);    // second tone: raw render, weathered grey, bar colour, replaced plate
uniform vec4 sf_c2 : source_color = vec4(0.53, 0.32, 0.17, 1.0);  // accent: bright rust, hole shade
uniform float sf_amount = 0.12;     // calm tone swing of the base (3 octaves, wavelength sf_scale m)
uniform float sf_scale = 1.3;
uniform vec2 sf_cell = vec2(3.0, 2.2);  // slab / plate / board size in metres (along x, along y of the face), spread, row offsets
uniform vec2 sf_jit = vec2(0.4, 0.25);
uniform float sf_rowrand = 1.0;
uniform float sf_stagger = 0.0;
uniform float sf_joint = 0.2;       // depth of joint lines
uniform float sf_tonevar = 0.06;    // tone jitter per slab / plate / board
uniform float sf_repl = 0.0;        // share of slabs / plates that are a newer replacement
uniform float sf_rivet = 0.0;       // rivet rows on plates (0 off, spacing 0.14-0.2 m)
uniform float sf_rib = 0.0;         // vertical ribs every ~sf_rib m (wagon boxes)
uniform float sf_corr = 0.0;        // plates (fam 4): corrugated sheet, profile pitch in m (0 off): hard light / dark bands, own phase per sheet
uniform float sf_rust = 0.0;        // paint peels to rust at seams, edges, the foot (0 off)
uniform float sf_streak = 0.0;      // rust runs from rivets / nails
uniform float sf_crack = 0.0;       // long cracks (0 off, 1 as op_crack_str)
uniform float sf_patch = 0.0;       // dirty repair patches (cement smears / faded paint)
uniform float sf_moss = 0.0;        // moss at the foot (hard pixels)
uniform float sf_stain = 0.0;       // tyre / oil / damp stains on tops
uniform float sf_flake = 0.3;       // plaster: share flaked off
uniform float sf_relief = 0.6;      // fence: share of slabs with rhombus relief
uniform float sf_grime_rust = 0.0;  // 0 grime is soot, 1 it is brake dust / rust brown
uniform float sf_rain_rust = 0.3;   // share of rain streaks that are rust coloured
uniform float sf_objtone = 0.05;    // each object has its own tone
uniform float sf_detail = 0.0;      // how much the crispness of the surface changes along the object (0 = even): coats of limewash / paint hide the fine detail
uniform float sf_foot = 0.0;        // extra darkening of dirt at the foot / under the top (luminance), so dark steel still shows the dirt band
uniform float sf_chip = 0.15;
uniform float sf_paint = 0.0;       // steel: faded state paint (op_paint_col) left in stretches over the bare dark metal, flaked at edges and the foot (0 off)
uniform float sf_grain = 1.0;       // aggregate / paint grain strength       // chipped arrises along joints

// calm base: tone areas in 5 HARD steps with ragged texel edges (never a soft cloud), plus aggregate grain in 1 and 2 texel clumps and pale / dark specks
vec3 sf_plain(vec2 p, vec3 col, float amount, float scale, float salt) {
	vec2 tp = floor(p * texels_per_m) / texels_per_m;
	float fn = op_fbm(tp / scale, salt);
	fn = floor(clamp(fn + (op_hash(tp * texels_per_m, salt + 5.0) - 0.5) * 0.1, 0.0, 1.0) * 5.0) / 5.0;
	float g = op_hash(tp * texels_per_m, salt + 2.0);
	float g2 = op_hash(floor(tp * texels_per_m * 0.5), salt + 8.0);
	float sp0 = op_hash(tp * texels_per_m, salt + 9.0);
	float agg = ((g - 0.5) * 0.14 + (g2 - 0.5) * 0.1 + (sp0 < 0.05 ? (sp0 < 0.025 ? -0.16 : 0.12) : 0.0)) * sf_grain;
	return col * (1.0 + (fn - 0.5) * 2.0 * amount) * (1.0 + agg);
}

float sf_snap(float v, float s) {
	return floor(v * s + 0.5) / s;
}

// rivet rows 2 texels wide just inside the edges of a plate: 1 light texel, 1 dark texel. returns +1 light, -1 dark, 0 none.
float sf_rivets(OpCell pc, vec2 qs, float spc, float inset, float salt) {
	float t = 1.0 / texels_per_m;
	vec2 lo = pc.local;
	vec2 hi = vec2(pc.hi.x - qs.x, pc.hi.y - qs.y);
	float cw = pc.hi.x - pc.lo.x;
	float chh = pc.hi.y - pc.lo.y;
	if (cw < 0.45 || chh < 0.35) return 0.0;
	float r = 0.0;
	if (lo.x > inset && hi.x > inset) {
		float ax = mod(lo.x - inset, spc);
		if (ax < 2.0 * t) {
			float dyb = lo.y - inset;
			float dyt = hi.y - inset;
			if (dyb >= 0.0 && dyb < 2.0 * t) r = (dyb < t && ax < t) ? 1.0 : -1.0;
			if (dyt >= 0.0 && dyt < 2.0 * t) r = (dyt >= t && ax < t) ? 1.0 : -1.0;
		}
	}
	if (lo.y > inset && hi.y > inset) {
		float ay = mod(lo.y - inset, spc);
		if (ay < 2.0 * t) {
			float dxl = lo.x - inset;
			float dxr = hi.x - inset;
			if (dxl >= 0.0 && dxl < 2.0 * t) r = (dxl < t && ay < t) ? 1.0 : -1.0;
			if (dxr >= 0.0 && dxr < 2.0 * t) r = (dxr >= t && ay < t) ? 1.0 : -1.0;
		}
	}
	// a few rivets missing (lost, ground off)
	if (r != 0.0 && op_hash(floor(qs * texels_per_m / 6.0), salt) < 0.07) r = 0.0;
	return r;
}

// long cracks across the whole TOP of an object: from one end, wandering, 1-2 of them
float sf_crack_top(OpCtx c) {
	bool zl = (op_hi.z - op_lo.z) > (op_hi.x - op_lo.x);
	float al = zl ? c.p.y : c.p.x;
	float ac = zl ? c.p.x : c.p.y;
	float lo_al = zl ? op_lo.z : op_lo.x;
	float len_al = zl ? op_hi.z - op_lo.z : op_hi.x - op_lo.x;
	float lo_ac = zl ? op_lo.x : op_lo.z;
	float len_ac = zl ? op_hi.x - op_lo.x : op_hi.z - op_lo.z;
	if (len_al < 1.2 || c.world) return 0.0;
	float res = 0.0;
	for (int i = 0; i < 2; i++) {
		float fi = float(i);
		if (op_hash(vec2(fi, 1.0), c.salt + 400.0) > (i == 0 ? op_crack_p_1 : op_crack_p_2)) continue;
		float s0 = lo_al + 0.25 * op_hash(vec2(fi, 2.0), c.salt + 400.0) * len_al;
		float ext = (0.3 + 0.6 * op_hash(vec2(fi, 3.0), c.salt + 400.0)) * len_al;
		float k = al - s0;
		if (k < 0.0 || k > ext) continue;
		float ac0 = lo_ac + (0.1 + 0.8 * op_hash(vec2(fi, 4.0), c.salt + 400.0)) * len_ac;
		float slope = (op_hash(vec2(fi, 5.0), c.salt + 400.0) - 0.5) * min(0.7, len_ac * 0.5 / max(ext, 0.5));
		float xc = ac0 + slope * k + (op_vn(vec2(k / 1.4, fi), c.salt + 401.0) - 0.5) * min(0.9, len_ac * 0.4) + (op_vn(vec2(k / 0.3, fi), c.salt + 402.0) - 0.5) * 0.12;
		float d = (ac - xc) * texels_per_m;
		float taper = k > ext * 0.8 ? 0.0 : 1.0;
		if (abs(d) < 0.5 + 0.6 * taper * step(0.5, op_hash(vec2(floor(k * 8.0), fi), c.salt + 403.0))) res = max(res, 1.0);
		else if (d > 0.0 && d < 1.6) res = max(res, 0.5);
	}
	return res;
}


// ---------------------------------------------------------------- whole-object layouts (#616, rework 2)
// calm base: tone areas in 6 hard steps (3 octaves, ragged texel edge); the grain is only a faint 2-texel clump and a few pale / dark specks,
// so a slab or a plate seen from 1 m is quiet (the old fine noise read as cobble)
vec3 sf_calm(vec2 p, vec3 col, float amount, float scale, float salt) {
	vec2 tp = floor(p * texels_per_m) / texels_per_m;
	float fn = op_fbm(tp / scale, salt);
	fn = floor(clamp(fn + (op_hash(tp * texels_per_m, salt + 5.0) - 0.5) * 0.06, 0.0, 1.0) * 6.0) / 6.0;
	float g = op_hash(floor(tp * texels_per_m * 0.5), salt + 8.0);
	float sp0 = op_hash(tp * texels_per_m, salt + 9.0);
	float agg = (g - 0.5) * 0.04 + (sp0 < 0.012 ? -0.07 : 0.0);
	return col * (1.0 + (fn - 0.5) * 2.0 * amount) * (1.0 + agg * sf_grain);
}

// the face of the WHOLE object in face coords (walls: u, y; tops: world x, z)
void sf_rect(OpCtx c, out vec2 lo, out vec2 hi) {
	if (c.world) {
		lo = floor(c.p / 16.0) * 16.0;
		hi = lo + 16.0;
	} else if (c.side) {
		lo = vec2(c.lo_u, c.lo_y);
		hi = vec2(c.lo_u + c.len, c.lo_y + c.hgt);
	} else {
		lo = op_lo.xz;
		hi = op_hi.xz;
	}
}

// metres to the real edge of the object: its two ends and (tops) all four sides; on a wall the ground end does not count
float sf_edge_dist(OpCtx c) {
	if (c.world) return 9.0;
	vec2 lo;
	vec2 hi;
	sf_rect(c, lo, hi);
	float d = min(c.sp.x - lo.x, hi.x - c.sp.x);
	d = min(d, hi.y - c.sp.y);
	if (!c.side) d = min(d, c.sp.y - lo.y);
	return d;
}

// Slabs / plates laid out by the OBJECT: the face is cut in two again and again (the cut at 28-72 %, along the relatively longer side), every
// part stops at its own size (target .. 1 + spread times target), so there are a few big pours or plates and some small ones, no rows, no grid.
// jd = metres to the nearest INTERNAL joint (the object's own edge is not a joint); jl = distance to the low-side joint per axis (9 = none).
struct SfCell {
	vec2 lo;
	vec2 hi;
	float id;
	float jd;
	vec2 jl;
};

SfCell sf_bsp(vec2 p, vec2 rlo, vec2 rhi, vec2 target, float spread, float salt) {
	vec2 a = rlo;
	vec2 b = rhi;
	float id = 0.5;
	for (int i = 0; i < 12; i++) {
		vec2 sz = b - a;
		float key = floor(id * 65536.0);
		float lim = 1.0 + spread * op_hash(vec2(key, float(i)), salt);
		vec2 r = sz / (target * lim);
		if (max(r.x, r.y) < 1.0) break;
		bool sx = r.x > r.y;
		float f = 0.28 + 0.44 * op_hash(vec2(key, 31.0 + float(i)), salt + 1.0);
		float pos = sx ? a.x + sz.x * f : a.y + sz.y * f;
		pos = floor(pos * texels_per_m + 0.5) / texels_per_m;
		bool hs = (sx ? p.x : p.y) >= pos;
		if (sx) { if (hs) a.x = pos; else b.x = pos; }
		else { if (hs) a.y = pos; else b.y = pos; }
		id = op_hash(vec2(key, hs ? 1.0 : 0.0), salt + 2.0 + float(i));
	}
	SfCell c;
	c.lo = a;
	c.hi = b;
	c.id = id;
	c.jl = vec2(a.x > rlo.x + 0.01 ? p.x - a.x : 9.0, a.y > rlo.y + 0.01 ? p.y - a.y : 9.0);
	float jd = min(c.jl.x, c.jl.y);
	if (b.x < rhi.x - 0.01) jd = min(jd, b.x - p.x);
	if (b.y < rhi.y - 0.01) jd = min(jd, b.y - p.y);
	c.jd = jd;
	return c;
}

// Boards: along-the-object rows of unequal width; each row (board) has its own typical length (some run the whole object, some are
// short offcuts) and its own butt joints. q = (along, across).
OpCell sf_planks(vec2 q, vec2 cell, vec2 jit, float salt) {
	OpCell c;
	float y0;
	float y1;
	float r = op_cut(q.y, cell.y, jit.y, 0.0, salt + 3.1, y0, y1);
	float hl = op_hash(vec2(r, 5.0), salt + 7.0);
	float lenk = hl < 0.18 ? 4.5 : mix(0.3, 1.7, hl);
	float len = cell.x * lenk;
	float off = floor(op_hash(vec2(r, 7.0), salt) * len * texels_per_m) / texels_per_m;
	float x0;
	float x1;
	float k = op_cut(q.x - off, len, jit.x, r, salt + 11.0, x0, x1);
	c.id = vec2(k, r);
	c.local = vec2(q.x - off - x0, q.y - y0);
	c.lo = vec2(x0 + off, y0);
	c.hi = vec2(x1 + off, y1);
	c.joint = min(min(c.local.x, x1 - (q.x - off)), min(c.local.y, y1 - q.y));
	return c;
}

void fragment() {
	OpCtx c = op_ctx(0.0);
	float W = wear;
	float t1 = 1.0 / texels_per_m;
	float S = c.salt;
	float crisp = 1.0 - sf_detail * (1.0 - op_q(smoothstep(0.35, 0.65, op_vn(vec2(c.sp.x / 5.0, c.sp.y / 3.5), S + 370.0)), c.sp, S + 371.0));
	float near0 = 1.0 - smoothstep(1.0, 3.0, fwidth(c.p.x * texels_per_m) + fwidth(c.p.y * texels_per_m));
	float near = near0 * mix(0.2, 1.0, crisp);
	float jnear = mix(0.65, 1.0, near0); // joints stay readable from 10-20 m

	// ---- face coordinates of the pattern: boards run along the long side (vertical on walls), the rest uses (u, y) / world (x, z)
	vec2 q = c.p;
	bool zlong = (op_hi.z - op_lo.z) > (op_hi.x - op_lo.x);
	if (fam == 3 && (c.side || !zlong)) q = vec2(c.p.y, c.p.x); // walls: vertical boards; decks: boards run across the short side
	vec2 qs = floor(q * texels_per_m) / texels_per_m;

	vec3 alb = sf_c0.rgb;
	float cj = 9.0;        // metres to the nearest joint / seam of the cell
	float pid = 0.5;       // random number of the cell
	float dtop = 9.0;      // metres below the top seam of the plate
	float rivet = 0.0;
	float oilp = 0.0;      // tyre / oil patch strength from the base (concrete tops)
	vec2 cl_local = vec2(0.0);
	vec2 cl_size = vec2(1.0);
	bool has_cells = fam != 1 && fam != 5;
	OpCell pc = OpCell(vec2(0.0), vec2(0.0), vec2(0.0), vec2(1.0), 9.0);
	vec2 jl = vec2(9.0);   // metres to the low-side joint per axis (internal joints only, for slabs / plates)
	bool bsp = fam == 0 || (fam == 4 && sf_rib <= 0.0);
	if (has_cells) {
		if (bsp) {
			vec2 rlo;
			vec2 rhi;
			sf_rect(c, rlo, rhi);
			SfCell bc = sf_bsp(qs, rlo, rhi, sf_cell * 1.5, 1.1, S + 300.0 + float(fam));
			pc = OpCell(vec2(floor(bc.id * 65536.0), 7.0), qs - bc.lo, bc.lo, bc.hi, bc.jd);
			jl = bc.jl;
		} else if (fam == 3) {
			pc = sf_planks(qs, sf_cell, sf_jit, S + 300.0 + float(fam));
			jl = pc.local;
		} else {
			pc = irregular_cells(qs, sf_cell, sf_jit, sf_stagger, sf_rowrand, S + 300.0 + float(fam));
			jl = pc.local;
		}
		pid = op_hash(pc.id, S + 301.0);
		cj = pc.joint;
		cl_local = pc.local;
		cl_size = pc.hi - pc.lo;
		dtop = pc.hi.y - qs.y;
	}
	if (has_cells && c.side && (fam == 7 || (fam == 4 && sf_rib > 0.0))) {
		// real sheet cladding: sheets of jittered width run the FULL height (no brick bond), one or two horizontal seams at uneven heights
		float b0;
		float b1;
		float ci = op_cut(qs.x, sf_cell.x, sf_jit.x, 0.0, S + 330.0, b0, b1);
		float hg = c.hgt;
		float ylo = c.lo_y;
		float yhi = c.lo_y + hg;
		float r = 0.0;
		float y1 = sf_snap(c.lo_y + hg * (0.3 + 0.22 * op_hash(vec2(0.0, 1.0), S + 331.0)) + (op_hash(vec2(ci, 3.0), S + 332.0) < 0.4 ? (op_hash(vec2(ci, 4.0), S + 332.0) - 0.5) * 0.5 : 0.0), texels_per_m);
		float y2 = sf_snap(c.lo_y + hg * (0.68 + 0.2 * op_hash(vec2(0.0, 2.0), S + 331.0)) + (op_hash(vec2(ci, 5.0), S + 332.0) < 0.4 ? (op_hash(vec2(ci, 6.0), S + 332.0) - 0.5) * 0.5 : 0.0), texels_per_m);
		if (hg > sf_cell.y * 1.9) {
			if (qs.y >= y2) { ylo = y2; r = 2.0; } else if (qs.y >= y1) { ylo = y1; yhi = y2; r = 1.0; } else { yhi = y1; }
		} else if (hg > sf_cell.y * 0.8) {
			if (qs.y >= y1) { ylo = y1; r = 1.0; } else { yhi = y1; }
		}
		pc = OpCell(vec2(ci, r), vec2(qs.x - b0, qs.y - ylo), vec2(b0, ylo), vec2(b1, yhi), min(min(qs.x - b0, b1 - qs.x), min(qs.y - ylo, yhi - qs.y)));
		jl = pc.local;
		pid = op_hash(pc.id, S + 301.0);
		cj = pc.joint;
		cl_local = pc.local;
		cl_size = pc.hi - pc.lo;
		dtop = pc.hi.y - qs.y;
	}
	float pid2 = op_hash(pc.id, S + 302.0);
	float pid3 = op_hash(pc.id, S + 303.0);
	float joint_dark = 0.0;

	if (fam == 0) {
		// concrete: a few big pours of unequal size (cut again and again from the whole object's face), joints only where two pours meet
		alb = sf_calm(qs, sf_c0.rgb, sf_amount, sf_scale, S);
		bool repl = pid3 < sf_repl;
		alb *= 1.0 + (pid - 0.5) * 2.0 * sf_tonevar;
		if (repl) alb = sf_calm(qs, sf_c1.rgb * 0.8, sf_amount, sf_scale, S + 304.0) * 0.95; // a newer, differently mixed pour laid into the old
		alb *= 1.0 + ((cl_local.x / cl_size.x - 0.5) * (pid2 - 0.5) + (cl_local.y / cl_size.y - 0.5) * (pid - 0.5)) * 0.14; // each pour dishes a bit
		// joints: tar-sealed (black, 2 texels), open and chipped (3 texels, ragged), or a plain hairline
		float jk = op_hash(pc.id, S + 305.0);
		float lx = jl.x;
		float ly = jl.y;
		float jh = op_hash(qs * texels_per_m, S + 373.0);
		if (jk < 0.4) {
			if (lx < 2.0 * t1 || ly < 2.0 * t1) { alb *= 1.0 - 0.62 * sf_joint * 2.0 * jnear; joint_dark = 1.0; }
		} else if (jk < 0.65) {
			float w = jh < 0.4 ? 3.0 : 2.0;
			if (lx < w * t1 || ly < w * t1) { alb *= 1.0 - 0.55 * jnear * (jh < 0.15 ? 0.6 : 1.0); joint_dark = 1.0; }
			else if (lx < (w + 1.0) * t1 && jh < 0.3) alb *= 1.12;
		} else {
			if (lx < t1 || ly < t1) { alb *= 1.0 - sf_joint * 1.4 * (0.6 + 0.8 * jk) * jnear; joint_dark = 1.0; }
			else if (lx < 2.0 * t1 || ly < 2.0 * t1) alb *= 1.0 + 0.05 * near;
		}
		// chipped arrises along the joints
		if (pc.joint < 3.0 * t1 && joint_dark < 0.5) {
			float h = op_hash(qs * texels_per_m, S + 306.0);
			if (h < sf_chip * (0.4 + 1.2 * pid2)) alb *= h < sf_chip * 0.5 * (0.4 + 1.2 * pid2) ? 0.76 : 1.1;
		}
		// worn object edges: ragged width, chipped pale (aggregate showing) and dark (the lump gone)
		float de = sf_edge_dist(c);
		if (de < 5.0 * t1) {
			float ew = 1.0 + 3.5 * op_vn(vec2((qs.x + qs.y) / 0.5, 2.0), S + 380.0);
			float h = op_hash(qs * texels_per_m, S + 381.0);
			if (de < ew * t1) alb *= h < 0.4 ? 0.72 : (h < 0.62 ? 1.12 : 0.95);
		}
		// a broken-off corner on some pours: the lump gone, dark cement under it, a crack running to it
		if (pid2 < 0.18 && cl_size.x > 0.8 && cl_size.y > 0.8) {
			vec2 cc = vec2(pid3 < 0.5 ? cl_local.x : cl_size.x - cl_local.x, pid < 0.5 ? cl_local.y : cl_size.y - cl_local.y);
			float A = 0.22 + 0.5 * op_hash(pc.id, S + 307.0);
			float B = 0.22 + 0.5 * op_hash(pc.id, S + 308.0);
			float ln = B * (1.0 - cc.x / A) + (op_vn(vec2(cc.x / 0.15, pid), S + 309.0) - 0.5) * 0.06;
			if (cc.x < A && cc.y < ln - t1) alb = mix(alb * 0.62, alb * 0.5, op_hash(qs * texels_per_m, S + 310.0));
			else if (cc.x < A && abs(cc.y - ln) < t1 * 0.8) alb *= 0.45;
		}
		// where something stood: a rust ring (barrel, drum) on a few pours of a top, with gaps
		if (c.up && pid2 > 0.84 && cl_size.x > 1.2 && cl_size.y > 1.2) {
			vec2 rc0 = pc.lo + cl_size * (0.3 + 0.4 * vec2(pid, pid3));
			float rr = 0.26 + 0.14 * pid;
			float dd = length(qs - rc0) - rr;
			float ang = atan(qs.y - rc0.y, qs.x - rc0.x);
			if (abs(dd) < 1.5 * t1 && op_hash(vec2(floor(ang * 5.0), pid3), S + 382.0) > 0.3) alb = mix(alb, op_rust_col.rgb, 0.55);
			else if (dd < 0.0 && dd > -0.04) alb *= 0.9;
		}
	} else if (fam == 1) {
		// plaster
		alb = sf_plain(qs, sf_c0.rgb, sf_amount, sf_scale, S);
		if (c.side) {
			vec2 fl = op_flake(c, 3.2, sf_flake * W);
			vec3 under = sf_c1.rgb * (0.88 + 0.24 * op_vn(qs / 0.3, S + 311.0));
			alb = mix(alb, under, fl.x);
			alb *= 1.0 - fl.y * 0.18;
		}
	} else if (fam == 2) {
		// concrete fence: stacked slabs between posts
		alb = sf_plain(qs, sf_c0.rgb, sf_amount, sf_scale, S);
		alb *= 1.0 + (pid - 0.5) * 2.0 * sf_tonevar;
		// slab bed and the slot of the post: dark, 2 texels, readable from afar
		if (cl_local.y < 2.0 * t1) alb *= 1.0 - sf_joint * 1.6 * jnear;
		else if (cl_local.y < 3.0 * t1) alb *= 1.0 + 0.07 * near;
		if (cl_local.x < 2.0 * t1 || (cl_local.x < 4.0 * t1 && pid3 < 0.5)) alb *= 1.0 - sf_joint * 1.6 * jnear;
		if (c.side && sf_relief > 0.0) { // sf_relief 0: the geometry has the relief (PO-2 panels, #616), the shader draws no slabs of its own
			// every slab has its own relief: rhombus (40 %), vertical ribs (35 %) or flat; eroded where the weather got it
			float worn = step(0.28 + 0.2 * (W - 1.0), op_fbm(qs / 0.55, S + 312.0));
			float inner = min(cl_local.y, cl_size.y - cl_local.y);
			if (inner > 3.0 * t1 && cl_local.x > 4.0 * t1 && cl_size.x - cl_local.x > 4.0 * t1) {
				float g = 9.0;
				if (pid3 < 0.4) {
					float pitch = 0.26 + 0.1 * pid2;
					g = min(mod(cl_local.x + cl_local.y + pid * 3.0, pitch), mod(cl_local.x - cl_local.y + 30.0 + pid2 * 3.0, pitch));
				} else if (pid3 < 0.75) {
					g = mod(cl_local.x + pid * 0.3, 0.09 + 0.05 * pid2);
				}
				if (g < 2.0 * t1) alb *= 1.0 - (g < t1 ? 0.55 : 0.35) * jnear * worn;
				else if (g < 3.0 * t1) alb *= 1.0 + 0.2 * jnear * worn;
			}
			// a broken corner showing the rebar rusting in the break
			if (pid < 0.22) {
				vec2 cc = vec2(pid2 < 0.5 ? cl_local.x : cl_size.x - cl_local.x, pid3 < 0.5 ? cl_local.y : cl_size.y - cl_local.y);
				float A = 0.18 + 0.4 * pid3;
				float B = 0.12 + 0.2 * pid2;
				float ln = B * (1.0 - cc.x / A);
				if (cc.x < A && cc.y < ln) alb = mix(alb * 0.55, op_rust_col.rgb, 0.5 * step(0.5, op_hash(qs * texels_per_m, S + 379.0)));
				else if (cc.x < A && cc.y < ln + 2.0 * t1) alb *= 0.7;
				if (cc.x < A * 1.6 && abs(cc.y - B * 0.45) < t1 * 0.6 && cc.y < ln + 0.3) alb = op_rust_col.rgb * 1.1; // bare rebar
			}
		}
		if (pc.joint < 3.0 * t1 && op_hash(qs * texels_per_m, S + 313.0) < sf_chip * 0.7) alb *= 0.8;
	} else if (fam == 3) {
		// wood: boards of unequal width, each with its own length and butt joints. q = (along, across)
		float wk = pid3;                                   // a few single boards are newer (paler) or old silver-grey
		float zn = op_vn(vec2(qs.y / 1.9, qs.x / 7.0 + 3.0), S + 395.0);   // a stretch of neighbouring boards was replaced / weathered together
		vec3 wc = mix(sf_c0.rgb, sf_c1.rgb, (c.up ? 0.4 : 0.14) * pid2);   // the weather greys the top faces
		if (zn > 0.7) wc = sf_c0.rgb * vec3(1.2, 1.15, 1.06);
		else if (zn < 0.28) wc = mix(wc, sf_c1.rgb, 0.55);
		if (wk < 0.05) wc = sf_c0.rgb * vec3(1.22, 1.17, 1.07);
		else if (wk < 0.1) wc = mix(sf_c0.rgb, sf_c1.rgb, 0.7);
		alb = wc * (1.0 + (pid - 0.5) * 2.0 * sf_tonevar);
		// darker near the ground: wet wood (walls) or the foot of the object
		float wetw = c.side ? 1.0 - smoothstep(0.0, 0.5 + 0.9 * op_vn(vec2(qs.y / 1.0 + qs.x * 0.0, qs.x / 3.0), S + 383.0), c.h) : 0.0;
		alb *= 1.0 - 0.28 * wetw * (0.5 + 0.5 * pid2);
		float grain = op_hash(vec2(floor(cl_local.y * texels_per_m), pc.id.x + pc.id.y * 17.0), S + 314.0);
		float gl = op_vn(vec2(qs.x / 0.8, floor(cl_local.y * texels_per_m) * 0.37 + pid * 9.0), S + 315.0);
		alb *= 1.0 + (grain - 0.5) * 0.08 + (gl - 0.5) * 0.14;
		if (grain < 0.1) alb *= 0.9;
		// knot
		if (pid3 > 0.6) {
			float bw = cl_size.y;
			vec2 kc = vec2((0.15 + 0.7 * pid2) * cl_size.x, bw * (0.3 + 0.4 * pid));
			vec2 kd = (cl_local - kc) / vec2(0.07, max(bw * 0.18, 0.02));
			float kr = dot(kd, kd);
			if (kr < 1.0) alb *= kr < 0.4 ? 0.55 : 0.75;
		}
		// worn board ends: grey, frayed, dark where water got in (3-6 texels, ragged)
		float endd = min(cl_local.x, cl_size.x - cl_local.x);
		float fray = 2.0 + 4.0 * op_hash(vec2(floor(cl_local.y * texels_per_m), pc.id.x), S + 384.0);
		if (endd < fray * t1 && cl_size.x < 60.0) alb *= 0.86 + 0.1 * op_hash(qs * texels_per_m, S + 385.0);
		// board gap (through to the dark) and butt joint
		if (cl_local.y < t1) alb *= 0.5;
		else if (cl_local.x < t1) alb *= 0.5;
		// nails near the butt ends
		float nx = min(cl_local.x - 0.035, (cl_size.x - cl_local.x) - 0.035);
		float ny = abs(cl_local.y - cl_size.y * 0.5);
		if (nx > -t1 && nx < t1 && ny < t1 && cl_size.y > 0.08) alb = mix(alb, op_rust_col.rgb, 0.7);
		joint_dark = (cl_local.y < t1 || cl_local.x < t1) ? 1.0 : 0.0;
	} else if (fam == 4 || fam == 7 || fam == 8) {
		// plates / sheets / felt strips
		float rep = op_hash(pc.id, S + 316.0);
		alb = (fam == 4 ? sf_calm(qs, sf_c0.rgb, sf_amount, sf_scale, S) : sf_plain(qs, sf_c0.rgb, sf_amount, sf_scale, S));
		alb *= 1.0 + (pid - 0.5) * 2.0 * sf_tonevar;
		if (rep < sf_repl) alb = mix(alb, sf_c1.rgb * (0.9 + 0.2 * op_vn(qs / 0.6, S + 317.0)), 0.8); // a replaced plate, other paint batch
		if (fam == 7) { // spangles and white oxide
			float sp = op_hash(floor(qs * texels_per_m / 3.0), S + 318.0);
			alb *= 1.0 + (sp - 0.5) * 0.16;
			float ox = step(0.66, op_fbm(qs / 0.7, S + 319.0));
			alb = mix(alb, sf_c1.rgb, ox * 0.28);
		}
		if (fam == 8) { // blisters and a lighter weathered stretch
			float bl = step(0.7, op_vn(qs / 0.4, S + 320.0));
			alb = mix(alb, sf_c1.rgb, bl * 0.4);
		}
		// seams (only where two plates meet, never along the object's own edge)
		if (jl.x < t1 || jl.y < t1) {
			alb *= 1.0 - sf_joint * jnear;
			joint_dark = 1.0;
		} else if (jl.x < 2.0 * t1 || jl.y < 2.0 * t1) {
			alb *= 1.0 + 0.08 * jnear;
		}
		// a repair: a small patch plate welded over a big one, other paint batch, own dark outline and rivets
		if (bsp && fam == 4 && pid2 < 0.38 && cl_size.x > 1.3 && cl_size.y > 1.0) {
			vec2 psz = vec2(0.45 + 0.9 * pid3, 0.35 + 0.6 * pid) * min(vec2(1.0), cl_size * 0.5);
			vec2 plo = cl_size * (0.12 + 0.5 * vec2(pid, pid3));
			plo = min(plo, cl_size - psz - vec2(0.1));
			plo = floor(plo * texels_per_m) / texels_per_m;
			vec2 pl = cl_local - plo;
			if (pl.x >= 0.0 && pl.y >= 0.0 && pl.x < psz.x && pl.y < psz.y) {
				float pe = min(min(pl.x, psz.x - pl.x), min(pl.y, psz.y - pl.y));
				alb = mix(alb, sf_c1.rgb * (0.85 + 0.25 * op_vn(qs / 0.5, S + 386.0)), 0.75);
				if (pe < t1) { alb *= 0.45; joint_dark = 1.0; }
				else if (pe < 2.0 * t1) alb *= 1.12;
				else if (pe >= 3.0 * t1 && pe < 4.0 * t1 && mod(pl.x + pl.y, 0.12) < t1 * 1.5) alb *= 1.2; // rivets
			}
		}
		if (fam == 7) { // standing seam: a raised 2 texel rib along the plate side
			float ds = min(cl_local.x - 3.0 * t1, (cl_size.x - cl_local.x) - 3.0 * t1);
			if (ds > -t1 && ds < t1) alb *= 1.09; else if (ds >= t1 && ds < 2.0 * t1) alb *= 0.9;
		}
		if (fam == 4 && c.side && pid3 < 0.55) { // a dent: shaded like a dish, lit from above left, 4 hard steps
			vec2 dc = vec2(cl_size.x * (0.2 + 0.6 * pid), cl_size.y * (0.2 + 0.6 * pid2));
			vec2 dd = (cl_local - dc) / vec2(0.1 + 0.25 * pid2, 0.08 + 0.2 * pid);
			float dr = dot(dd, dd);
			if (dr < 1.0) alb *= 1.0 + floor((dd.x * -0.5 + dd.y * -0.5 + (op_hash(qs * texels_per_m, S + 374.0) - 0.5) * 0.3) * 2.0) * 0.045 * near;
		}
		if (sf_rivet > 0.0) {
			float spc = sf_snap(mix(0.14, 0.2, pid2), texels_per_m);
			rivet = sf_rivets(pc, qs, spc, 3.0 * t1, S + 321.0);
			alb *= 1.0 + rivet * 0.3 * jnear * sf_rivet;
			if (rivet > 0.5 && op_hash(qs * texels_per_m, S + 387.0) < 0.45) alb = mix(alb, op_rust_col.rgb, 0.6); // rust blooms round some rivets
		}
		if (sf_rib > 0.0 && c.side) {
			float rb0;
			float rb1;
			op_cut(qs.x, sf_rib, 0.35, 0.0, S + 322.0, rb0, rb1);
			float dr = qs.x - rb0;
			if (dr < t1) alb *= 0.78; else if (dr < 2.0 * t1) alb *= 1.1;
		}
		if (sf_corr > 0.0) {
			// corrugated sheet (#616): the profile is drawn as hard bands, whole texels (crest lit, flank, trough, flank), never a picture.
			// Walls: the ribs run up and down; tops: down the slope, i.e. the bands change along the longer side of the object.
			// Every sheet starts its profile at its own texel, so a lapped or replaced sheet does not line up with its neighbour.
			float cu = c.side ? qs.x : (zlong ? qs.y : qs.x);
			float pt = max(2.0, floor(sf_corr * texels_per_m + 0.5));
			float ti = mod(floor(cu * texels_per_m + 0.5) + floor(pid * pt), pt) / pt;
			float prof = ti < 0.25 ? 0.12 : (ti < 0.5 ? 0.0 : (ti < 0.75 ? -0.18 : -0.06));
			alb *= 1.0 + prof * mix(0.25, 1.0, near0);  // far away the bands melt into one tone instead of shimmering
		}
	} else if (fam == 5) {
		// painted sheet that has rusted by the SHAPE of the object: heaviest at the foot, along the edges and where water runs down from the
		// top; sound paint (sf_c1) elsewhere. Rust grows in hard-step zones whose noise is stretched along the run, never round blobs.
		vec3 paint = sf_calm(qs, mix(sf_c1.rgb, sf_c0.rgb, 0.25), 0.09, 1.8, S);
		float stretch = c.side ? 6.0 : 1.4;
		float nz = op_vn(vec2(qs.x / 0.5, qs.y / (0.5 * stretch)), S + 323.0) * 0.6 + op_vn(vec2(qs.x / 1.3, qs.y / (1.3 * stretch)) + 7.0, S + 324.0) * 0.4;
		float de5 = sf_edge_dist(c);
		float zone;
		if (c.side) {
			float foot5 = 1.0 - smoothstep(0.0, 0.35 + 0.9 * op_vn(vec2(qs.x / 2.2, 1.0), S + 388.0), c.h);
			float edge5 = c.world ? 0.0 : 1.0 - smoothstep(0.0, 0.25 + 0.3 * op_vn(vec2(qs.y / 0.8, 2.0), S + 389.0), de5);
			float cb0;
			float cb1;
			float ci5 = op_cut(qs.x, 1.4, 0.95, 0.0, S + 390.0, cb0, cb1);
			float len5 = c.hgt * (0.1 + 0.9 * pow(op_hash(vec2(ci5, 1.0), S + 391.0), 2.0)) * step(op_hash(vec2(ci5, 2.0), S + 391.0), 0.5);
			float runw = (cb1 - cb0) * 0.22;
			float runcx = cb0 + (cb1 - cb0) * (0.2 + 0.6 * op_hash(vec2(ci5, 3.0), S + 391.0));
			float run5 = (1.0 - smoothstep(0.0, runw, abs(qs.x - runcx))) * (1.0 - clamp(c.t / max(len5, 0.2), 0.0, 1.0)) * step(0.0, len5 - c.t);
			zone = max(max(foot5, edge5 * 0.85), run5 * 0.9);
		} else {
			float edge5 = c.world ? 0.0 : 1.0 - smoothstep(0.0, 0.5 + 0.5 * op_vn(qs / 1.5, S + 389.0), de5);
			zone = edge5;
		}
		float cover = floor(clamp(zone * 1.15 + (nz - 0.5) * 0.7 + (c.side ? 0.12 : 0.0) + (op_hash(qs * texels_per_m, S + 393.0) - 0.5) * 0.08, 0.0, 1.0) * 4.0) / 4.0;
		vec3 dark = sf_c0.rgb * 0.75;
		vec3 bright = mix(sf_c0.rgb, sf_c2.rgb, 0.6);
		vec3 rustc = cover < 0.5 ? bright : (cover < 0.75 ? sf_c0.rgb : dark);   // fresh orange at the front of the rust, old brown inside
		alb = cover < 0.25 ? paint : mix(paint, rustc, cover < 0.5 ? 0.7 : 0.95);
		float fb = op_hash(floor(qs * texels_per_m / 2.0), S + 326.0);
		if (cover >= 0.5 && fb < 0.06) alb *= 0.8;                                   // flakes of scale only inside the rust
		} else if (fam == 6) {
		// walkway grating: lattice of bars; every panel has its own phase; the frame is a heavier angle iron
		float pitch = 5.0 * t1;
		float bw = t1;
		vec2 gl2 = qs;   // one lattice for the whole object: the bars are regular, panels only add frames
		// a bent bar: a short run displaced by a texel
		float bi = floor(gl2.x / pitch);
		float bj = floor(gl2.y / pitch);
		float bent = step(0.992, op_hash(vec2(bi, floor(gl2.y / 0.6)), S + 327.0 + pid * 7.0)) * t1;
		float bent2 = step(0.992, op_hash(vec2(bj, floor(gl2.x / 0.6)), S + 328.0 + pid * 7.0)) * t1;
		float mx = mod(gl2.x + bent, pitch);
		float my = mod(gl2.y + bent2, pitch);
		bool barx = mx < bw;
		bool bary = my < bw;
		float fr = min(min(cl_local.x, cl_size.x - cl_local.x), min(cl_local.y, cl_size.y - cl_local.y));
		bool frame = fr < 2.0 * t1;
		vec3 bar = sf_c1.rgb * (1.0 + (pid - 0.5) * 2.0 * sf_tonevar) * (1.0 + (op_hash(qs * texels_per_m, S + 329.0) - 0.5) * 0.1);
		vec3 hole = sf_c2.rgb;
		if (frame) {
			alb = bar * 1.08;
			if (fr < t1) alb *= 0.82;
		} else if (barx || bary) {
			alb = bar;
			if (barx && bary) alb *= 1.1; // crossing, welded
			else if (mx < t1 || my < t1) alb *= 1.06;
		} else {
			alb = hole * (mx < bw + t1 || my < bw + t1 ? 0.8 : 1.0) * (0.9 + 0.2 * op_hash(floor(qs * texels_per_m / 5.0), S + 330.0));
		}
		joint_dark = frame ? 1.0 : 0.0;
		oilp = (barx || bary || frame) ? 1.0 : 0.0; // marks "metal" for the rust mask
	}

	if (sf_paint > 0.0 && fam == 4) {
		// the paint that is left: vertical stretches (it flakes in runs), gone near the object's edges, at the foot and in small chips
		float pn = op_vn(vec2(qs.x / 0.3, qs.y / 1.6), S + 402.0) * 0.6 + op_vn(vec2(qs.x / 0.9, qs.y / 0.5) + 3.0, S + 403.0) * 0.4;
		float de7 = sf_edge_dist(c);
		float gone = 0.0;
		if (!c.world) gone += (1.0 - smoothstep(0.0, 0.05 + 0.05 * op_hash(floor(qs * texels_per_m / 2.0), S + 404.0), de7)) * 0.5;
		if (c.side) gone += (1.0 - smoothstep(0.0, 0.5, c.h)) * 0.5;
		float keep = step(0.36 + gone, pn + (op_hash(qs * texels_per_m, S + 405.0) - 0.5) * 0.1);
		vec3 pcol7 = op_paint_col.rgb * (0.9 + 0.2 * op_vn(vec2(qs.x / 0.2, qs.y / 1.0), S + 406.0));
		alb = mix(alb, pcol7, keep * sf_paint);
	}

	alb = mix(alb, sf_c0.rgb, (1.0 - crisp) * 0.45); // a coat of paint / limewash over the detail

	// each object has its own tone, big lighter / darker areas along its whole length
	alb *= (1.0 + (c.sd - 0.5) * 2.0 * sf_objtone) * vec3(1.0 + (c.sd - 0.5) * 0.06, 1.0, 1.0 - (c.sd - 0.5) * 0.06);
	float bg = op_big(c);
	bg = floor(clamp(bg * 0.5 + 0.5 + (op_hash(c.sp * texels_per_m, S + 372.0) - 0.5) * 0.1, 0.0, 1.0) * 4.0) / 4.0 * 2.0 - 1.0; // hard steps, ragged
	alb *= (1.0 + bg * op_big_amount * W) * vec3(1.0 + bg * 0.04, 1.0, 1.0 - bg * 0.04);

	// the place around: character map, shared noise
	vec4 ch = op_char(c);
	float roofed = ch.a * op_char_str;
	float nA = op_fbm(c.sp / 1.1, S + 340.0);

	// dirty repairs: cement smears (concrete, fence, plaster) or faded paint (steel), with the dirt layers going over them
	if (sf_patch > 0.0 && c.side) {
		float pk;
		float pe;
		float pm = op_patch(c, pk, pe) * op_patch_str * sf_patch;
		if (pm > 0.0) {
			float n1 = op_fbm(c.sp / 0.35, S + 341.0);
			vec3 pcol = mix(alb, op_cement_col.rgb * (0.7 + 0.25 * n1), 0.3) * (0.9 + 0.12 * n1);
			float hole = step(0.8, op_fbm(c.sp / 0.18, S + 342.0));
			pcol *= 1.0 - 0.3 * pe;
			alb = mix(alb, pcol, (1.0 - hole) * 0.85);
		}
	}

	// paint peels to rust at seams, plate edges, object edges and the foot; bright rust for fresh, dark for old
	if (sf_rust > 0.0) {
		float seam = (fam == 4 || fam == 7) ? 1.0 - smoothstep(0.0, 0.12, cj) : 0.0;
		float foot = c.side ? 1.0 - smoothstep(0.0, 0.5 * (0.4 + 1.2 * nA), c.h) : 0.0;
		float oe = c.side ? (c.world ? 0.0 : 1.0 - smoothstep(0.0, 0.18, c.e)) : 0.0;
		float m = max(seam * 0.5, max(foot * 0.95, oe * 0.6));
		float thr = seam > 0.5 ? 0.55 : 0.32;
		if (!c.side) {
			// tops: rust creeps in from the edges, and whole panels / plates are worse than their neighbours (water pools, paint went first)
			float tpe = sf_edge_dist(c);
			float te = c.world ? 0.0 : 1.0 - smoothstep(0.0, 0.5 * (0.4 + 1.2 * nA), tpe);
			if (fam == 6) {
				// long rusty stretches along the walls (long edges) and in the walking line down the middle, noise stretched along the run
				bool zl6 = (op_hi.z - op_lo.z) > (op_hi.x - op_lo.x);
				float al6 = zl6 ? c.sp.y : c.sp.x;
				float ac6 = zl6 ? c.sp.x : c.sp.y;
				float lo6 = zl6 ? op_lo.x : op_lo.z;
				float wd6 = max(zl6 ? op_hi.x - op_lo.x : op_hi.z - op_lo.z, 0.5);
				float de6 = c.world ? 9.0 : min(ac6 - lo6, lo6 + wd6 - ac6);
				float wall6 = 1.0 - smoothstep(0.0, 0.9 + 1.2 * op_vn(vec2(al6 / 2.2, 1.0), S + 396.0), de6);
				float cen6 = lo6 + wd6 * (0.5 + (op_vn(vec2(al6 / 6.0, 2.0), S + 397.0) - 0.5) * 0.3);
				float walk6 = (1.0 - smoothstep(0.3, 0.55 + 0.3 * op_vn(vec2(al6 / 1.7, 3.0), S + 398.0), abs(ac6 - cen6))) * step(0.12, op_vn(vec2(al6 / 5.0, 4.0), S + 399.0));
				float bulk6 = smoothstep(0.42, 0.58, op_vn(vec2(al6 / 7.0, ac6 / 1.1), S + 402.5)) * 0.85;
				m = max(max(wall6, walk6 * 0.9), bulk6) * (0.6 + 0.4 * smoothstep(0.1, 0.3, op_vn(vec2(al6 / 3.0, ac6 / 0.7), S + 400.0) * 0.75 + 0.25 * op_vn(vec2(al6 / 0.9, ac6 / 0.2), S + 401.0)));
				thr = -1.0;
			} else {
				// a plate whose paint went first rusts inward from its own seams; the others only at seams and the object's edge
				float inward = step(0.8, pid2) * (1.0 - smoothstep(0.0, 0.25 + 0.5 * pid3, cj));
				m = max(max(te * 0.9, seam * 0.5), inward * 0.9);
				thr = 0.2;
			}
		}
		if (thr > 0.0 || c.side || fam != 6) m *= smoothstep(thr, thr + (seam > 0.5 ? 0.2 : 0.28), nA + (op_hash(c.sp * texels_per_m, S + 360.0) - 0.5) * 0.05);
		float rm = op_q(m, c.sp, S + 343.0) * sf_rust * W;
		float bright = step(0.5, op_vn(c.sp / 0.14, S + 344.0));
		vec3 rc = mix(op_rust_col.rgb, sf_c2.rgb, bright * 0.8);
		if (fam == 6) {
			rc = op_rust_col.rgb * mix(1.0, 1.7, bright);   // grating: its c2 is the dark of the holes, the rust is the palette rust, brighter in the fresh spots
			rm *= oilp;
		}
		alb = mix(alb, rc, clamp(rm, 0.0, 0.9));
	}

	// rust runs from the rivet rows of plates (and the nails of boards) straight down
	if (sf_streak > 0.0 && c.side) {
		float sm = 0.0;
		if (fam == 4 || fam == 7) {
			float spc = sf_snap(mix(0.14, 0.2, pid2), texels_per_m);
			float inset = 3.0 * t1;
			float ri = floor((cl_local.x - inset) / spc);
			float cx = inset + ri * spc;
			float dd = cl_local.x - cx;
			float on = op_hash(vec2(ri, pc.id.x + pc.id.y * 31.0), S + 345.0);
			if (ri >= 0.0 && dd >= 0.0 && dd < t1 && on < 0.3 * sf_streak && dtop > inset) {
				float len = (0.12 + 1.1 * pow(op_hash(vec2(ri, pc.id.y), S + 346.0), 2.0)) * (0.6 + 0.8 * pid);
				float f = 1.0 - (dtop - inset) / len;
				if (f > 0.0) sm = floor(f * 3.0 + 1.0) / 4.0;
			}
		} else if (fam == 3) {
			float d = (pc.hi.x - 0.035) - qs.x;
			float lenw = (0.15 + 0.7 * pid3) * sf_streak;
			if (d >= 0.0 && d < lenw && abs(cl_local.y - cl_size.y * 0.5) < t1 * 0.6 && cl_size.y > 0.08) sm = floor((1.0 - d / lenw) * 3.0 + 1.0) / 4.0;
		}
		alb = mix(alb, op_rust_col.rgb * 0.9, sm * 0.8);
	}

	// dirt and damp: rising from the ground on walls, creeping in from the edges on tops
	vec3 gd = vec3(0.0);
	if (c.side) {
		gd = op_ground(c);
	} else {
		float pe2 = c.world ? 1000.0 : min(min(op_wp.x - op_lo.x, op_hi.x - op_wp.x), min(op_wp.z - op_lo.z, op_hi.z - op_wp.z));
		float wl = min(0.35, 0.3 * min(op_hi.x - op_lo.x, op_hi.z - op_lo.z)) * (0.4 + 1.3 * op_vn(c.sp / 0.7, S + 347.0));
		float g = c.up ? 1.0 - smoothstep(0.0, max(wl, 0.04), pe2) : 1.0;
		gd = vec3(op_q(g * 0.8, c.sp, S + 348.0), op_q(g * 0.5, c.sp, S + 349.0), 0.0);
	}
	float dn = op_vn(c.sp / 0.5, S + 350.0);
	alb = mix(alb, op_damp_col.rgb, gd.y * op_damp_str * W * smoothstep(0.35, 0.7, dn));
	vec3 gcol = mix(op_soot_col.rgb, op_rust_col.rgb * 1.1, sf_grime_rust);
	alb = mix(alb, gcol, gd.x * op_grime_str * W);
	alb *= 1.0 - gd.x * sf_foot * W;
	// moss at the foot: hard pixels, thicker low down
	if (sf_moss > 0.0 && c.side) {
		float mt = 0.35 * (0.4 + 1.2 * nA);
		if (c.h < mt) {
			float f = 1.0 - c.h / mt;
			float r = op_hash(c.sp * texels_per_m, S + 351.0);
			if (r < 0.45 * f + 0.08) alb = mix(alb, r < 0.2 * f ? mix(op_damp_col.rgb, sf_c2.rgb, 0.3) * 1.3 : op_damp_col.rgb, 0.55 * sf_moss);
		}
	}
	// oil / tyre marks: where the place map says oil, plus blotches on tops
	float oil = ch.g * op_char_str * (c.side ? (1.0 - smoothstep(0.1, 0.7, c.h)) : 1.0);
	if (sf_stain > 0.0 && c.up) oil = max(oil, step(0.72 + (op_hash(c.sp * texels_per_m, S + 361.0) - 0.5) * 0.06, op_fbm(c.sp / 1.9, S + 352.0)) * sf_stain * 0.9);
	alb = mix(alb, op_oil_col.rgb, oil * 0.7 * step(0.35, op_vn(c.sp / 0.6, S + 353.0)));

	// soot under the top of the object, more where the place says so
	float sm2 = c.side ? op_soot(c) : 0.0;
	sm2 = sm2 * op_soot_str * (1.0 + ch.r * op_char_str * 1.5) + (c.up ? ch.r * op_char_str * 0.25 : 0.0);
	alb = mix(alb, op_soot_col.rgb, clamp(sm2, 0.0, 0.85) * W);
	alb *= 1.0 - clamp(sm2, 0.0, 0.85) * sf_foot * W;

	// rain running down from the top (less in roofed places): soot, or rust where the object is steel
	if (c.side) {
		float rn = op_rain(c) * (1.0 - 0.85 * roofed);
		vec3 rcol = mix(op_soot_col.rgb, op_rust_col.rgb, sf_rain_rust);
		alb = mix(alb, rcol, rn * op_rain_str * W);
		alb = mix(alb, mix(op_soot_col.rgb, op_rust_col.rgb, 0.5), op_edge(c) * op_edge_str * W);
	}

	// cracks
	if (sf_crack > 0.0) {
		float ck = c.side ? op_crack(c) : sf_crack_top(c);
		alb *= 1.0 - step(0.9, ck) * op_crack_str * sf_crack * 0.6 * near;
		alb *= 1.0 + step(0.4, ck) * (1.0 - step(0.9, ck)) * 0.06;
	}

	if (c.down) alb *= 0.6;
	float up = c.side ? 1.0 - smoothstep(0.0, 5.0, c.t) : 1.0;
	alb = mix(alb, op_dust_col.rgb, clamp(op_dust * W * (0.7 + 0.6 * up), 0.0, 0.6));

	float spk = op_hash(c.sp * texels_per_m, S + 71.0);
	alb *= 1.0 + (spk < 0.12 ? (op_hash(c.sp * texels_per_m, S + 3.0) - 0.5) * 0.12 : 0.0);

	ALBEDO = alb;
	ROUGHNESS = clamp(roughness - oil * 0.15, 0.3, 1.0);
	METALLIC = 0.0;
	SPECULAR = specular;
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
	OP_VERTEX(wp, wn)
}
