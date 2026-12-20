// obj_proc: the shared WHOLE-OBJECT procedural texture kit of depot 6 (#616). Every depot 6 surface shader #includes it.
// The rule (CLAUDE.md "Textures: never the old way"): no tile, no repeating sampler. A pattern is a function of the position in the
// world and of the SHAPE of the object (its bounding box), so bricks, planks and plates run across mesh joins, and dirt sits where it
// would in life (damp from the ground, soot under the eaves and above windows, rust at corners). Hard pixels: everything is evaluated
// on the texel grid (texels_per_m, 40) and masks are quantised, no blurry gradients.
//
// THE FRAME of an object (where lo / hi / seed come from; first one that is non-zero wins):
//   1. CUSTOM2 = (lo.xyz, seed 0..1), CUSTOM3 = (hi.xyz, tag): written by Depot6Merge on every vertex (world AABB of the whole OBJECT).
//   2. `instance uniform obj_lo_seed` (lo.xyz, seed) and `obj_hi_tag` (hi.xyz, tag): world AABB set per MeshInstance3D with
//      set_instance_shader_parameter, for meshes that Depot6Merge did not build (old glb models, shunter, ladders). See Depot6OldModels.
//   3. neither: "world mode", a virtual 16 m cell by world position with a hashed seed; edge layers are off, the pattern still never
//      repeats (the noise is by world position).
// Per-vertex window data (walls only): CUSTOM1 = (sill y, lintel y, window pitch m, centre of the first window along the wall, world m);
// pitch 0 = no windows.
//
// HOW TO USE (in the shader):
//   #include "res://shaders/obj_proc.gdshaderinc"            (it declares texels_per_m and its own uniforms: do NOT redeclare them)
//   void vertex() { vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; vec3 wn = normalize(mat3(MODEL_MATRIX) * NORMAL); OP_VERTEX(wp, wn) }
//   void fragment() { OpCtx c = op_ctx(top_override);  ...call the layers below and mix colours... }
//
// FUNCTIONS
//   op_hash(vec2 cell, float salt) -> 0..1      integer pcg hash, not periodic (cell = integer lattice point, salt = any float)
//   op_vn(p, salt), op_fbm(p, salt)             value noise / 3-octave fbm (the max for every layer), 0..1, p in lattice units
//   op_q(m, sp, salt)                           quantise a 0..1 mask to 4 hard levels with a texel-sized ragged edge
//   OP_VERTEX(world_pos, world_nrm)             macro for vertex(): fills the varyings from CUSTOM1/2/3 or the instance uniforms (plain variable names)
//   op_ctx(top_override) -> OpCtx               face coords of this fragment: p = (u metres along the face, y), sp snapped to texels,
//        h above object bottom, t below object top, e to nearest vertical edge, a position along 0..1, len, hgt, sd seed, ax face id
//   op_cut(x, size, jit, rowid, salt, ...)      1-D irregular cuts: cell boundaries (k + jitter) * size, snapped to texels
//   irregular_cells(p, cell, jit, stagger, row_rand, salt) -> OpCell
//        rows of height cell.y (jit.y spread), each row with its own offset and cells of cell.x (jit.x spread): id, local pos, lo, hi, joint
//        distance in metres. Use it for planks, plates, slabs, concrete panels.
//   op_brick(p, salt, sd, near, out joint)      brick bond with per-row offset, +-15 % brick length, crooked courses, occasional header
//        course, clusters of replaced bricks, chipped corners, recessed joints
//   op_plain(p, col, amount, scale, salt)       plaster / concrete base: 3-octave tone swing + pores
//   op_ground(c) -> vec2(grime, damp)           dirt / damp rising unevenly from the object bottom (splash zone, fingers)
//   op_soot(c) -> float                         soot under the object top (ragged, longer in places)
//   op_win(c, out sill_rain, out lintel_soot)   windows from CUSTOM1: soot plume above the lintel, rain run under the sill
//   op_rain(c) -> float                         streaks running down from the top: sparse, jittered, different lengths
//   op_edge(c) -> float                         dirt / rust bleeding at vertical edges and corners
//   op_crack(c) -> float                        1-2 long wandering cracks per object face (0 none, 0.5 lip, 1 dark)
//   op_big(c) -> float                          -1..1 big lighter / darker areas, wavelength scaled to the object length
//   op_patch(c, out kind, out edge) -> float    repair patches (rectangles placed by seed): kind 0 cement smear, 1 faded paint
//   op_char(c) -> vec4                          the place character map at this spot: R soot, G oil, B paint, A roofed (0 if off)
//   op_flake(c, scale, thr) -> vec2(mask, rim)  plaster flaking: big plates, more at the foot, the top and the corners
// All strengths are `op_*` uniforms (data/wear_layers.json "wallProc", written by tools/bake_js_bricks.gd); colours are palette names.


uniform float texels_per_m = 40.0;
uniform vec4 pb_c0 : source_color = vec4(0.58, 0.33, 0.24, 1.0); // brick shades (palette colours)
uniform vec4 pb_c1 : source_color = vec4(0.45, 0.23, 0.17, 1.0);
uniform vec4 pb_c2 : source_color = vec4(0.66, 0.4, 0.28, 1.0);
uniform vec4 pb_c3 : source_color = vec4(0.58, 0.33, 0.24, 1.0);
uniform vec4 pb_repl : source_color = vec4(0.66, 0.4, 0.28, 1.0); // the replaced bricks (a lighter, newer batch)
uniform vec4 pb_mortar : source_color = vec4(0.45, 0.45, 0.43, 1.0);
uniform float pb_lift = 1.0;
uniform float pb_satur = 1.0;
uniform float pb_spread = 1.0;
uniform float op_brick_w = 0.55;     // brick length incl. head joint (m), height incl. bed joint, length spread (fraction), course wobble (m)
uniform float op_brick_h = 0.15;
uniform float op_brick_var = 0.3;
uniform float op_course_wobble = 0.05;
uniform float op_header_p = 0.12;    // share of header courses (bricks end-on: half length)
uniform float op_repl_scale = 2.6;   // clusters of replaced bricks: noise wavelength (m) and share of the wall
uniform float op_repl_amount = 0.12;
uniform float op_chip = 0.25;
uniform float op_brick_steps = 1.0;  // 1 = outlines step along brick courses (brick only); 0 = texel-ragged edges (plaster, concrete)
uniform float op_damp_lo = 0.4;     // rising damp reaches between these heights (m) along the wall
uniform float op_damp_hi = 1.5;
uniform float op_scuff = 0.0;       // roofed rooms: scuffs and dirt at hand / shoulder height and along the floor (strength)
uniform float op_bj_amp = 1.0;      // how strongly a stain varies brick by brick (small for concrete / plaster, which have no bricks)

uniform float op_grime_h = 0.9;      // damp / grime rises from the bottom: mean height (m), strengths
uniform float op_grime_str = 0.4;
uniform float op_damp_str = 0.15;
uniform float op_soot_h = 2.0;       // soot under the top: mean reach (m), strength
uniform float op_soot_str = 0.3;
uniform float op_win_soot = 0.3;     // plume above windows, rain under the sill, window width as a fraction of the pitch
uniform float op_win_frac = 0.5;
uniform float op_rain_chance = 0.4;  // share of cells with a streak, strength, cell width (m)
uniform float op_rain_str = 0.3;
uniform float op_rain_cell = 1.1;
uniform float op_edge_w = 0.45;      // corner dirt width (m), strength
uniform float op_edge_str = 0.3;
uniform float op_crack_str = 0.6;    // cracks: strength; chance of the first / second crack per face
uniform float op_crack_p_1 = 0.7;
uniform float op_crack_p_2 = 0.35;
uniform float op_big_amount = 0.1;   // big light / dark areas: tone swing, wavelength as a fraction of the object length
uniform float op_big_frac = 0.25;
uniform int op_patch_n = 5;          // repair patches tried per face, chance each, strength
uniform float op_patch_chance = 0.6;
uniform float op_patch_str = 1.0;
uniform float op_dust = 0.16;        // even dusty film over everything (more under the eaves)
uniform float op_char_str = 1.0;     // how much the place character map (soot / oil / roofed) counts
uniform vec4 op_soot_col : source_color = vec4(0.18, 0.16, 0.15, 1.0);
uniform vec4 op_damp_col : source_color = vec4(0.31, 0.35, 0.23, 1.0);
uniform vec4 op_rust_col : source_color = vec4(0.35, 0.23, 0.15, 1.0);
uniform vec4 op_cement_col : source_color = vec4(0.4, 0.39, 0.37, 1.0);
uniform vec4 op_paint_col : source_color = vec4(0.42, 0.45, 0.4, 1.0);
uniform vec4 op_dust_col : source_color = vec4(0.48, 0.47, 0.44, 1.0);
uniform vec4 op_oil_col : source_color = vec4(0.1, 0.09, 0.08, 1.0);

global uniform sampler2D place_char_map;
global uniform vec4 place_char_rect;
global uniform float place_char_on;
instance uniform vec4 obj_lo_seed = vec4(0.0);
instance uniform vec4 obj_hi_tag = vec4(0.0);

varying vec3 op_wp;
varying vec3 op_wn;
varying flat vec3 op_lo;
varying flat vec3 op_hi;
varying flat vec2 op_st;  // seed, tag (tag -1 = world mode)
varying flat vec4 op_wd;  // window data (CUSTOM1)

// ---------------------------------------------------------------- hash / noise (integer, non periodic)
float op_hash(vec2 cell, float salt) {
	uvec3 v = uvec3(uint(int(floor(cell.x))), uint(int(floor(cell.y))), floatBitsToUint(salt));
	v = v * 1664525u + 1013904223u;
	v.x += v.y * v.z;
	v.y += v.z * v.x;
	v.z += v.x * v.y;
	v ^= v >> 16u;
	v.x += v.y * v.z;
	v.y += v.z * v.x;
	v.z += v.x * v.y;
	return float(v.x >> 8u) / 16777216.0;
}

float op_vn(vec2 p, float salt) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(op_hash(i, salt), op_hash(i + vec2(1.0, 0.0), salt), f.x), mix(op_hash(i + vec2(0.0, 1.0), salt), op_hash(i + vec2(1.0), salt), f.x), f.y);
}

float op_fbm(vec2 p, float salt) {
	return 0.55 * op_vn(p, salt) + 0.3 * op_vn(p * 2.7 + vec2(17.3, 5.1), salt + 1.0) + 0.15 * op_vn(p * 7.3 + vec2(3.7, 29.9), salt + 2.0);
}

struct OpFrame {
	vec3 lo;
	vec3 hi;
	vec2 st;  // seed, tag (tag -1 = world mode)
};

OpFrame op_frame(vec3 world_pos, vec4 c2, vec4 c3) {
	OpFrame f;
	vec3 lo = c2.xyz;
	vec3 hi = c3.xyz;
	float sd = c2.w;
	float tg = c3.w;
	if (dot(abs(hi - lo), vec3(1.0)) < 0.01) {
		lo = obj_lo_seed.xyz;
		hi = obj_hi_tag.xyz;
		sd = obj_lo_seed.w;
		tg = obj_hi_tag.w;
	}
	if (dot(abs(hi - lo), vec3(1.0)) < 0.01) { // world mode: a virtual 16 m cell, ground at y 0, 6 m high
		vec3 cell = floor(world_pos / 16.0);
		lo = vec3(cell.x * 16.0, 0.0, cell.z * 16.0);
		hi = vec3(lo.x + 16.0, 6.0, lo.z + 16.0);
		sd = op_hash(cell.xz, 5.0);
		tg = -1.0;
	}
	f.lo = lo;
	f.hi = hi;
	f.st = vec2(sd, tg);
	return f;
}

// Godot does not let a function assign varyings, so this is a macro: call OP_VERTEX(world_pos_vec3, world_nrm_vec3) in vertex()
// with plain variable names (no commas inside the arguments).
#define OP_VERTEX(WPOS, WNRM) { OpFrame op_f = op_frame(WPOS, CUSTOM2, CUSTOM3); op_wp = WPOS; op_wn = WNRM; op_lo = op_f.lo; op_hi = op_f.hi; op_st = op_f.st; op_wd = CUSTOM1; }

// 0..1 mask -> 4 hard levels, the edge ragged by a texel hash (no soft gradient on a PS1 surface)
float op_q(float m, vec2 sp, float salt) {
	float j = (op_hash(sp * texels_per_m, salt) - 0.5) * 0.14;
	return floor(clamp(m + j, 0.0, 1.0) * 4.0 + 0.5) * 0.25;
}

// ---------------------------------------------------------------- context
struct OpCtx {
	vec2 p;      // face coords: u (m along the face), y (m, world); top faces: world x, z
	vec2 sp;     // p snapped to the texel grid
	float h;     // height above the object bottom
	float t;     // distance below the object top
	float e;     // distance to the nearest vertical edge of the object along the face
	float a;     // position along the face 0..1
	float len;   // object length along the face
	float hgt;   // object height
	float lo_u;
	float lo_y;
	float sd;    // seed 0..1
	float ax;    // face id: 0 normal along x, 1 along z, 2 up, 3 down
	float salt;  // seed + face, for hashes that differ per face
	bool side;
	bool up;
	bool down;
	bool world;  // world mode: no real object, edge layers off
	vec3 n;
	vec3 wp;
	vec4 wd;     // window data
};

OpCtx op_ctx(float top_override) {
	OpCtx c;
	c.n = normalize(op_wn);
	c.wp = op_wp;
	c.side = abs(c.n.y) < 0.7;
	c.up = c.n.y >= 0.7;
	c.down = c.n.y <= -0.7;
	c.world = op_st.y < -0.5;
	c.sd = op_st.x;
	float hi_u;
	float lo_u;
	if (c.side) {
		bool xn = abs(c.n.x) > abs(c.n.z);
		c.p = vec2(xn ? op_wp.z : op_wp.x, op_wp.y);
		lo_u = xn ? op_lo.z : op_lo.x;
		hi_u = xn ? op_hi.z : op_hi.x;
		c.ax = xn ? 0.0 : 1.0;
	} else {
		c.p = op_wp.xz;
		lo_u = op_lo.x;
		hi_u = op_hi.x;
		c.ax = c.up ? 2.0 : 3.0;
	}
	c.lo_u = lo_u;
	c.len = max(hi_u - lo_u, 0.5);
	c.sp = floor(c.p * texels_per_m) / texels_per_m;
	float topy = top_override > 0.1 ? top_override : op_hi.y;
	c.lo_y = op_lo.y;
	c.hgt = max(topy - op_lo.y, 0.5);
	float y = c.side ? op_wp.y : op_wp.y;
	c.h = y - op_lo.y;
	c.t = topy - y;
	c.a = (c.p.x - lo_u) / c.len;
	c.e = c.world ? 1000.0 : min(c.p.x - lo_u, hi_u - c.p.x);
	c.salt = c.sd * 977.0 + c.ax * 13.0;
	c.wd = op_wd;
	return c;
}

// ---------------------------------------------------------------- irregular cells
// index of the cell of x between boundaries (k + (hash - 0.5) * jit) * size, snapped to texels; b0 / b1 = its two boundaries
float op_cut(float x, float size, float jit, float rowid, float salt, out float b0, out float b1) {
	float k = floor(x / size);
	float t1 = floor(((k + 1.0 + (op_hash(vec2(k + 1.0, rowid), salt) - 0.5) * jit) * size) * texels_per_m + 0.5) / texels_per_m;
	float t0 = floor(((k + (op_hash(vec2(k, rowid), salt) - 0.5) * jit) * size) * texels_per_m + 0.5) / texels_per_m;
	float idx = x >= t1 ? k + 1.0 : (x >= t0 ? k : k - 1.0);
	b0 = floor(((idx + (op_hash(vec2(idx, rowid), salt) - 0.5) * jit) * size) * texels_per_m + 0.5) / texels_per_m;
	b1 = floor(((idx + 1.0 + (op_hash(vec2(idx + 1.0, rowid), salt) - 0.5) * jit) * size) * texels_per_m + 0.5) / texels_per_m;
	return idx;
}

struct OpCell {
	vec2 id;     // (column, row)
	vec2 local;  // metres from the cell's lower-left corner
	vec2 lo;     // cell corner (world metres in face coords)
	vec2 hi;
	float joint; // distance in metres to the nearest side of the cell
};

// Rows of height cell.y (spread jit.y), every row shifted by its own offset (stagger 0..1 half cells + row_rand fraction of random), cells of
// width cell.x (spread jit.x). jit < 1. p = face coords in metres.
OpCell irregular_cells(vec2 p, vec2 cell, vec2 jit, float stagger, float row_rand, float salt) {
	OpCell c;
	float y0;
	float y1;
	float r = op_cut(p.y, cell.y, jit.y, 0.0, salt + 3.1, y0, y1);
	float off = (mod(r, 2.0) * 0.5 * stagger + (op_hash(vec2(r, 7.0), salt) - 0.5) * row_rand) * cell.x;
	off = floor(off * texels_per_m + 0.5) / texels_per_m;
	float x0;
	float x1;
	float k = op_cut(p.x - off, cell.x, jit.x, r, salt + 11.0, x0, x1);
	c.id = vec2(k, r);
	c.local = vec2(p.x - off - x0, p.y - y0);
	c.lo = vec2(x0 + off, y0);
	c.hi = vec2(x1 + off, y1);
	c.joint = min(min(c.local.x, x1 - (p.x - off)), min(c.local.y, y1 - p.y));
	return c;
}

// ---------------------------------------------------------------- brick
// p = face coords (u, y) in metres, near 0..1 fades the joint detail out when a brick is under a pixel (no moire).
vec3 op_brick(vec2 p, float salt, float sd, float near, out float joint) {
	vec2 sp = floor(p * texels_per_m) / texels_per_m;
	// crooked courses: the joints drift up and down by up to op_course_wobble over ~9 m (two slow noises, never in phase)
	float wob = (op_vn(vec2(sp.x / 9.0, 0.5), salt + 40.0) - 0.5) * 2.0 * op_course_wobble + (op_vn(vec2(sp.x / 1.7, 1.5 + sp.y / 2.5), salt + 41.0) - 0.5) * 0.06;
	float yy = floor((sp.y + wob) * texels_per_m) / texels_per_m;
	float row = floor(yy / op_brick_h);
	bool header = op_hash(vec2(row, 3.0), salt) < op_header_p;
	float bw = header ? op_brick_w * 0.5 : op_brick_w;
	OpCell c = irregular_cells(vec2(sp.x, yy), vec2(bw, op_brick_h), vec2(op_brick_var, 0.0), 0.5, 1.0, salt);
	vec2 id = c.id + sd * 131.0;
	float t = 1.0 / texels_per_m;
	// joint widths: head joint 1 or 2 texels per brick, bed joint 2 texels (1 in a few rows)
	float jx = op_hash(id, salt + 21.0) < 0.35 ? 1.0 : 2.0;
	float jy = op_hash(vec2(c.id.y, 5.0), salt + 22.0) < 0.2 ? 1.0 : 2.0;
	vec3 mean = (pb_c0.rgb + pb_c1.rgb + pb_c2.rgb + pb_c3.rgb) * 0.25;
	float pick = op_hash(id, salt + 13.0);
	vec3 col = pick < 0.25 ? pb_c0.rgb : (pick < 0.5 ? pb_c1.rgb : (pick < 0.75 ? pb_c2.rgb : pb_c3.rgb));
	col = mix(mean, col, pb_spread);
	// a cluster of replaced bricks: a newer, lighter batch laid in a patch of the wall
	vec2 bc = (c.lo + c.hi) * 0.5;
	float cl = op_vn(bc / op_repl_scale, salt + 5.0);
	bool repl = cl > 1.0 - op_repl_amount && op_hash(id, salt + 6.0) < 0.8;
	if (repl) {
		col = pb_repl.rgb;
	}
	float gl = dot(col, vec3(0.2126, 0.7152, 0.0722));
	col = mix(vec3(gl), col, pb_satur) * pb_lift * (1.0 + (op_hash(id, salt + 7.0) - 0.5) * 0.26);
	// mortar: its own tone drifts over metres (cement mixed in batches); newer mortar next to replaced bricks
	vec3 mortar = pb_mortar.rgb * pb_lift * 1.2 * (0.85 + 0.3 * op_vn(sp / 3.0, salt + 9.0)) * (repl ? 1.12 : 1.0);
	mortar *= 0.9 + (op_hash(sp * texels_per_m, salt + 3.0) - 0.5) * 0.3;
	vec3 o;
	float lx = c.local.x + 0.001;
	float ly = c.local.y + 0.001;
	float bw_m = c.hi.x - c.lo.x;
	float bh_m = c.hi.y - c.lo.y;
	if (lx < jx * t || ly < jy * t) {
		o = mortar;
		joint = 1.0;
		if (lx < t || ly < t) o *= 0.8; // recessed outer pixel
	} else {
		joint = 0.0;
		float fx = lx - jx * t;
		float fw = bw_m - jx * t;
		float fh = bh_m - jy * t;
		float fy = bh_m - ly; // distance from the brick top
		o = col * (1.0 + (op_hash(sp * texels_per_m, salt + 17.0) - 0.5) * 0.22); // coarse grain like fired clay
		if (fy < t) o *= 1.03;
		else if (ly < jy * t + t) o *= 0.97;
		if (op_hash(id, salt + 31.0) < op_chip) { // chipped corner: dark break + lighter fresh rim
			float dx = op_hash(id, salt + 33.0) < 0.5 ? (fw - fx) : fx;
			float dy = op_hash(id, salt + 35.0) < 0.5 ? fy : (fh - (ly - jy * t));
			float dd = (dx + dy) * texels_per_m;
			if (dd < 2.0) o = mortar * 0.7;
			else if (dd < 3.0) o *= 1.12;
		}
		if ((fx < t || fx >= fw - t || fy < t || ly < jy * t + t) && op_hash(sp * texels_per_m, salt + 41.0) < 0.12) o = mix(o, mortar * 0.85, 0.65);
	}
	vec3 avg = col * 0.82 + mortar * 0.18;
	return mix(avg, o, near);
}

// plaster / concrete base: calm 3-octave tone swing (amount, wavelength scale in m) and a few pores / pale specks
vec3 op_plain(vec2 p, vec3 col, float amount, float scale, float salt) {
	vec2 tp = floor(p * texels_per_m) / texels_per_m;
	float fn = op_fbm(tp / scale, salt);
	float sp0 = op_hash(tp * texels_per_m, salt + 9.0);
	return col * (1.0 + (fn - 0.5) * 2.0 * amount) * (1.0 + (op_hash(tp * texels_per_m, salt + 2.0) - 0.5) * 0.05 + (sp0 < 0.04 ? (sp0 < 0.02 ? -0.1 : 0.08) : 0.0));
}

// ---------------------------------------------------------------- macro layers (all by the shape of the object)
// A brick-sized random 0..1 (the courses of op_brick, close enough): a stain stops and varies brick by brick instead of making a smooth edge
float op_bj(OpCtx c) {
	if (op_brick_steps < 0.5) return 0.5 + (op_hash(c.sp * texels_per_m, c.salt + 34.0) - 0.5) * op_bj_amp;
	float r = floor(c.sp.y / op_brick_h);
	float k = floor(c.sp.x / op_brick_w + 0.5 * mod(r, 2.0));
	return 0.5 + (op_hash(vec2(k, r), c.salt + 33.0) - 0.5) * op_bj_amp;
}

// rising damp: (x splash dirt, y damp, z salt tide-line). The damp edge wanders 0.4..1.5 m along the wall, steps course by course with
// per-brick jitter, a pale salt line crusts its top in places, and the foot is darkest (splash)
vec3 op_ground(OpCtx c) {
	float bj = op_bj(c) - 0.5;
	float slow = op_vn(vec2(c.sp.x / max(c.len * 0.07, 2.0), 0.5), c.salt + 50.0);
	float mid = op_vn(vec2(c.sp.x / 0.9, 1.5), c.salt + 51.0);
	float edge = mix(op_damp_lo, op_damp_hi, slow * 0.75 + mid * 0.25);
	float hc = op_brick_steps > 0.5 ? floor(c.h / op_brick_h) * op_brick_h : c.h; // follows the courses: a toothed top edge
	float d = 1.0 - smoothstep(edge - 0.3, edge, hc);
	d = op_q(d + bj * 0.5, c.sp, c.salt + 54.0) * step(0.01, d + bj * 0.5 + 0.05);
	float g = 1.0 - smoothstep(0.0, 0.45 + 0.35 * mid, c.h);
	g = op_q(g + bj * 0.3, c.sp, c.salt + 53.0);
	float tide = step(0.5, op_vn(vec2(c.sp.x / 1.9, 4.0), c.salt + 52.0));
	float sstep = op_brick_steps > 0.5 ? op_brick_h : 0.04;
	float salt = tide * step(edge, hc + sstep) * (1.0 - step(edge + sstep * (1.0 + step(0.6, bj + 0.5)), hc + sstep * 0.5)) * step(0.35, bj + 0.5);
	return vec3(g, d, salt);
}

// soot from the top of the object: a thin dark band at the eaves and vertical TONGUES running down (cells of unequal width, each its
// own length, leaning with the wind), the stain stopping brick by brick
float op_soot(OpCtx c) {
	float b0;
	float b1;
	float ci = op_cut(c.sp.x, 1.7, 0.95, 0.0, c.salt + 60.0, b0, b1);
	float hh = op_hash(vec2(ci, 1.0), c.salt + 61.0);
	float reach = op_soot_h * (0.15 + 1.2 * hh * hh * hh);
	float ft = clamp(c.t / reach, 0.0, 1.0);
	float lean = 0.12 * c.t; // the wind pushes the smoke sideways
	float cx = (b0 + b1) * 0.5 + (op_hash(vec2(ci, 2.0), c.salt + 61.0) - 0.5) * (b1 - b0) * 0.4;
	float hw = (b1 - b0) * 0.5 * (0.15 + 0.4 * op_hash(vec2(ci, 3.0), c.salt + 61.0)) * (1.0 - 0.6 * ft);
	float rag = (op_vn(vec2(c.sp.y / 0.5, ci), c.salt + 63.0) - 0.5) * 0.25;
	float tongue = (1.0 - smoothstep(hw * 0.5, hw, abs(c.sp.x - cx - lean + rag))) * (1.0 - ft);
	float band = 1.0 - smoothstep(0.0, 0.7 + 0.5 * hh, c.t);
	float bj = op_bj(c) - 0.5;
	return op_q(max(band * 0.8, tongue) + bj * 0.55 * step(0.05, max(band, tongue)), c.sp, c.salt + 62.0);
}

// windows (CUSTOM1: sill y, lintel y, pitch, centre of the first window): soot plume above the lintel, wet run under the sill
float op_win(OpCtx c, out float lintel_soot) {
	lintel_soot = 0.0;
	float rain = 0.0;
	if (!c.side || c.wd.z < 0.3) return 0.0;
	float pitch = c.wd.z;
	float hw = min(pitch * op_win_frac * 0.5, 1.2);
	float wn = floor((c.sp.x - c.wd.w) / pitch + 0.5);
	float cx = c.wd.w + wn * pitch;
	if (cx < c.lo_u || cx > c.lo_u + c.len) return 0.0;
	float dx = c.sp.x - cx;
	float wid = op_hash(vec2(wn, 2.0), c.salt + 70.0);
	// plume above the lintel, wider with height, ragged
	float dy = c.sp.y - c.wd.y;
	if (dy > 0.0 && dy < 1.6) {
		float w = hw * (0.75 - 0.25 * dy) * (0.7 + 0.5 * wid);
		dx -= 0.1 * dy; // wind lean
		float edge = 1.0 - smoothstep(w * 0.6, w, abs(dx) + (op_vn(vec2(c.sp.y / 0.3, wn), c.salt + 71.0) - 0.5) * 0.25);
		lintel_soot = op_q(edge * (1.0 - dy / 1.6) * (0.5 + 0.5 * wid) + (op_bj(c) - 0.5) * 0.5 * step(0.05, edge), c.sp, c.salt + 72.0);
	}
	// rain run under the sill: two ragged streaks from its ends, a thin wet film between
	float ds = c.wd.x - c.sp.y;
	if (ds > 0.0 && ds < 2.2) {
		float len = mix(0.5, 2.2, op_hash(vec2(wn, 4.0), c.salt + 73.0));
		float wob = (op_vn(vec2(c.sp.y / 0.6, wn), c.salt + 74.0) - 0.5) * 0.12;
		float s1 = 1.0 - smoothstep(0.05, 0.12, abs(abs(dx + wob) - (hw - 0.08)));
		float film = (1.0 - smoothstep(hw * 0.6, hw, abs(dx))) * 0.3;
		rain = max(s1, film) * (1.0 - ds / len) * step(ds, len);
		rain = op_q(rain + (op_bj(c) - 0.5) * 0.4 * step(0.05, rain), c.sp, c.salt + 75.0);
	}
	return rain;
}

// rain streaks running down from the top: a cell column holds at most one, jittered, different length and width, soot at the top
float op_rain(OpCtx c) {
	float b0;
	float b1;
	float ci = op_cut(c.sp.x, op_rain_cell, 0.95, 0.0, c.salt + 79.0, b0, b1); // cells of unequal width: no 1.1 m rhythm
	float h0 = op_hash(vec2(ci, 1.0), c.salt + 80.0);
	if (h0 >= op_rain_chance || !c.side) return 0.0;
	float cx = b0 + (0.1 + 0.8 * op_hash(vec2(ci, 2.0), c.salt + 80.0)) * (b1 - b0);
	float len = mix(0.8, 4.5, pow(op_hash(vec2(ci, 3.0), c.salt + 80.0), 2.0)) * min(1.0, c.hgt / 4.0);
	float wd = mix(0.07, 0.2, op_hash(vec2(ci, 4.0), c.salt + 80.0));
	float wob = (op_vn(vec2(c.sp.y / 1.1, ci * 0.37), c.salt + 81.0) - 0.5) * 0.1;
	float ft = 1.0 - c.t / len;
	if (ft <= 0.0 || c.t < 0.0) return 0.0;
	float s = 1.0 - smoothstep(0.0, wd, abs(c.sp.x - cx - wob)); // a graded edge: soft like running water, still 4 hard levels
	return op_q(s * (0.4 + 0.6 * ft) * smoothstep(0.0, 0.25, c.t) + (op_bj(c) - 0.5) * 0.4 * step(0.05, s), c.sp, c.salt + 82.0);
}

// dirt / rust bleeding at the vertical edges and corners of the object, broken up along the height
float op_edge(OpCtx c) {
	if (c.world) return 0.0;
	float w = op_edge_w * (0.4 + 1.2 * op_vn(vec2(c.sp.y / 0.7, c.sp.x * 0.0 + c.ax), c.salt + 90.0));
	float m = 1.0 - smoothstep(0.0, w, c.e);
	return op_q(m * (0.5 + 0.5 * op_vn(vec2(c.sp.y / 2.0, 3.0), c.salt + 91.0)), c.sp, c.salt + 92.0);
}

// one or two long cracks per face: a wandering polyline from the top of the face downwards (slanted), drawn in texel steps
float op_crack(OpCtx c) {
	if (!c.side || c.world) return 0.0;
	float res = 0.0;
	for (int i = 0; i < 2; i++) {
		float fi = float(i);
		float on = op_hash(vec2(fi, 1.0), c.salt + 100.0);
		if (on > (i == 0 ? op_crack_p_1 : op_crack_p_2)) continue;
		float u0 = c.lo_u + (0.08 + 0.84 * op_hash(vec2(fi, 2.0), c.salt + 100.0)) * c.len;
		float slope = (op_hash(vec2(fi, 3.0), c.salt + 100.0) - 0.5) * 0.7;
		float ext = (0.35 + 0.6 * op_hash(vec2(fi, 4.0), c.salt + 100.0)) * c.hgt;
		float y = c.sp.y;
		float k = c.t;
		if (k < 0.0 || k > ext) continue;
		float xc = u0 + slope * k + (op_vn(vec2(k / 1.4, fi), c.salt + 101.0) - 0.5) * 0.9 + (op_vn(vec2(k / 0.3, fi), c.salt + 102.0) - 0.5) * 0.12;
		float d = (c.sp.x - xc) * texels_per_m;
		float taper = k > ext * 0.8 ? 0.0 : 1.0; // thins out towards the end
		if (abs(d) < 0.5 + 0.6 * taper * step(0.5, op_hash(vec2(floor(k * 8.0), fi), c.salt + 103.0))) res = max(res, 1.0);
		else if (d > 0.0 && d < 1.6) res = max(res, 0.5);
	}
	return res;
}

// big lighter / darker areas along the whole length: wavelength is a fraction of the object length (min 2.5 m, max 18 m)
float op_big(OpCtx c) {
	float wl = clamp(c.len * op_big_frac, 2.5, 18.0);
	float a = op_vn(vec2(c.sp.x, c.sp.y * 0.6) / wl, c.salt + 110.0);
	float b = op_vn(vec2(c.sp.x, c.sp.y * 0.6) / (wl * 0.37) + 4.0, c.salt + 111.0);
	return (a * 0.7 + b * 0.3 - 0.5) * 2.0;
}

// Repair patches of dirty cement, placed where repairs happen: low on the wall, at the ends / corners, beside windows, rarely mid-wall.
// The outline is stepped along the brick courses (half-brick teeth). Returns the mask; kind is always 0, edge 0..1 near the rim.
float op_patch(OpCtx c, out float kind, out float edge) {
	kind = 0.0;
	edge = 0.0;
	if (!c.side || op_patch_str <= 0.0) return 0.0;
	vec2 qs = op_brick_steps > 0.5 ? vec2(op_brick_w * 0.5, op_brick_h) : vec2(0.06, 0.06); // brick courses, or a fine ragged grid
	vec2 q = floor(c.sp / qs) * qs;
	bool win = c.wd.z > 0.3;
	for (int i = 0; i < 8; i++) {
		if (i >= op_patch_n) break;
		float fi = float(i);
		if (op_hash(vec2(fi, 1.0), c.salt + 120.0) > op_patch_chance) continue;
		float mode = op_hash(vec2(fi, 7.0), c.salt + 120.0);
		float slot = (fi + 0.15 + 0.7 * op_hash(vec2(fi, 16.0), c.salt + 120.0)) / float(op_patch_n); // one slot along the wall per patch: they never stack
		float h2 = op_hash(vec2(fi, 3.0), c.salt + 120.0);
		float cu;
		float cy;
		if (mode < 0.35) { // low on the wall (knocks, damp repairs)
			cu = c.lo_u + slot * c.len;
			cy = c.lo_y + 0.25 + 1.1 * h2 * h2;
		} else if (mode < 0.6) { // at the ends / corners of the wall
			float side = op_hash(vec2(fi, 8.0), c.salt + 120.0) < 0.5 ? 0.0 : 1.0;
			cu = c.lo_u + mix(0.5 + 0.8 * h2, c.len - 0.5 - 0.8 * h2, side);
			cy = c.lo_y + (0.3 + 0.5 * op_hash(vec2(fi, 9.0), c.salt + 120.0)) * c.hgt;
		} else if (mode < 0.85 && win) { // beside a window: reveals and sills get patched
			float wi = clamp(floor((slot * c.len - (c.wd.w - c.lo_u)) / c.wd.z + 0.5), 0.0, 40.0);
			float hw = min(c.wd.z * op_win_frac * 0.5, 1.2);
			cu = c.wd.w + wi * c.wd.z + (op_hash(vec2(fi, 11.0), c.salt + 120.0) < 0.5 ? -hw : hw);
			cy = c.wd.x + (op_hash(vec2(fi, 12.0), c.salt + 120.0) - 0.4) * 1.2;
		} else { // anywhere else: rare, a flat bit of repair
			cu = c.lo_u + slot * c.len;
			cy = c.lo_y + (0.15 + 0.6 * h2) * c.hgt;
		}
		float w = mix(0.55, 1.9, op_hash(vec2(fi, 4.0), c.salt + 120.0));
		float hh = min(mix(0.4, 1.1, op_hash(vec2(fi, 5.0), c.salt + 120.0)), c.hgt * 0.4);
		if (op_hash(vec2(fi, 13.0), c.salt + 120.0) < 0.3) { // a big repair: a whole bay patched with render
			w = mix(2.5, 5.5, op_hash(vec2(fi, 14.0), c.salt + 120.0));
			hh = min(mix(1.0, 2.2, op_hash(vec2(fi, 15.0), c.salt + 120.0)), c.hgt * 0.45);
		}
		float dx = abs(q.x + qs.x * 0.5 - cu) - w * 0.5;
		float dy = abs(q.y + qs.y * 0.5 - cy) - hh * 0.5;
		// a ragged but brick-stepped outline: whole half-bricks flip in and out near the rim
		float jig = (op_hash(q * 40.0, c.salt + 121.0) - 0.5) * 0.3;
		if (max(dx, dy) + jig * (op_brick_steps > 0.5 ? 0.5 : 0.12) < 0.0) {
			edge = 1.0 - smoothstep(0.0, 0.12, -max(dx, dy));
			return 1.0;
		}
	}
	return 0.0;
}

// the place character map (depot6_character.gd): R soot, G oil, B paint overspray, A roofed; zero when it is off or off the map
vec4 op_char(OpCtx c) {
	if (place_char_on < 0.5) return vec4(0.0);
	vec2 sp = c.wp.xz + (c.side ? c.n.xz * 0.5 : vec2(0.0));
	vec2 q = (sp - place_char_rect.xy) * place_char_rect.zw;
	if (q.x <= 0.0 || q.y <= 0.0 || q.x >= 1.0 || q.y >= 1.0) return vec4(0.0);
	return textureLod(place_char_map, q, 0.0);
}

// plaster flaking: (mask 1 = bare, rim 1 = the lip of plaster next to a bare patch). scale = wavelength of the plates (m), thr = share.
// More flaking at the foot (damp), under the top and at corners (rain, frost).
vec2 op_flake(OpCtx c, float scale, float thr) {
	float n = op_fbm(vec2(c.sp.x, c.sp.y * 1.3) / scale, c.salt + 130.0);
	n += (op_hash(c.sp * texels_per_m, c.salt + 131.0) - 0.5) * 0.03;
	float bias = 0.12 * (1.0 - smoothstep(0.0, 1.4, c.h)) + 0.06 * (1.0 - smoothstep(0.0, 0.8, c.t)) + (c.world ? 0.0 : 0.08 * (1.0 - smoothstep(0.0, 0.6, c.e)));
	float lim = thr + bias;
	return vec2(step(n, lim), (1.0 - step(n, lim)) * step(n, lim + 0.025));
}
