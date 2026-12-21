// Depot 6 hall props, whole-object procedural (#616; replaces the hall_props.png atlas of #499). NO texture, no tile.
// Every part of a prop (drum side, lid, crate, cabinet, bench top...) says which PART it is and how big its face is; the shader draws
// that part's own features from the position on the face in metres, and the wear from the SHAPE of the whole prop (its frame, CUSTOM2/3
// from Depot6Merge begin_object: lo / hi / seed, see shaders/obj_proc.gdshaderinc). Every prop has its own seed, so two drums side by side
// are of one family and still clearly different (stencil place, dents, rust, tone).
// Per vertex (Depot6Merge prism_uv / extrude_uv):
//   UV      = (u, v) 0..1 on the part face: u to the viewer's right, v = 0 at the top edge, 1 at the floor side
//   CUSTOM0 = (part index, face width m, face height m, 1 = the face wraps round a cylinder: no left / right edge)
// Part index -> pattern (`part_kind`), palette colours (`part_c0..2`), material class (`part_mat` 0 paint, 1 raw steel, 2 wood) and the
// letter count of its stencil field (`part_txt`): set from data/obj_sheets.json by scripts/obj_sheets.gd (ObjSheets.material()).
// Patterns (part_kind): 0 steel_plain 1 wood_plain 2 steel_grime 3 drum_side 4 drum_lid 5 bench_top 6 painted_steel 7 shelf_upright
//   8 shelf_board 9 sandbox_top 10 jack_body 11 pallet_top 12 pallet_side 13 wheel_face 14 wheel_tread 15 bogie_side 16 trestle 17 cart_side
//   18 stepladder 19 trolley_side 20 sandbox_side 21 compressor_tank 22 compressor_motor 23 crate
// Wear by shape: dirt and rust rise from the floor in a ragged band, rust at the edges and runs DOWN from rims, rivets and nails, paint
// worn to bare steel where hands touch (hand height, top edges, handles), oil at the foot of machines, dust on top faces. Stencil text is
// a flat painted field with blocky 3x4-texel letters, eroded and a texel off true. Everything on the 40 px/m texel grid, masks in hard
// steps, few tones. Strengths: data/obj_sheets.json "wear"; 0 = layer off.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/obj_proc.gdshaderinc"

uniform int part_kind[32];
uniform int part_mat[32];
uniform int part_txt[32];
uniform vec4 part_c0[32] : source_color;   // palette colours (sRGB, like every other depot 6 shader)
uniform vec4 part_c1[32] : source_color;
uniform vec4 part_c2[32] : source_color;
uniform vec3 c_stencil : source_color = vec3(0.8, 0.74, 0.62);
uniform vec3 c_rust : source_color = vec3(0.1, 0.04, 0.02);
uniform vec3 c_rust_br : source_color = vec3(0.24, 0.09, 0.03);
uniform vec3 c_dust : source_color = vec3(0.22, 0.21, 0.19);
uniform vec3 c_oil : source_color = vec3(0.007, 0.008, 0.005);
uniform vec3 c_bare : source_color = vec3(0.26, 0.27, 0.27);
uniform vec3 c_plate : source_color = vec3(0.19, 0.19, 0.17);
uniform float roughness = 0.86;
uniform float specular = 0.2;
uniform float wear = 1.0;
uniform float tone_amt = 0.07;    // calm 3-step tone swing of the base
uniform float seed_tone = 0.1;    // per-object lighter / darker
uniform float foot_h = 0.16;      // ragged dirt / rust band from the floor: mean height (m), strength
uniform float foot_str = 0.6;
uniform float edge_rust = 0.5;    // rust bleeding at part edges (painted and raw steel)
uniform float chip = 0.3;         // paint chips to bare steel along edges
uniform float hand_lo = 0.75;     // hand-height band (m above the prop's floor) where paint is rubbed off
uniform float hand_hi = 1.15;
uniform float hand_str = 0.5;
uniform float streak_str = 0.45;  // rust runs down from rims, rivets and nails
uniform float stencil_str = 0.6;  // how solid the stencil paint still is
uniform float dust_str = 0.35;    // dust on top faces
uniform float oil_str = 0.6;      // oil at the foot of machines
uniform float char_str = 0.6;     // the place character map (soot / oil of this hall)

varying flat vec4 pf;
varying vec2 luv;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
	OP_VERTEX(wp, wn)
	pf = CUSTOM0;
	luv = UV;
}

float hz(vec2 p, float salt) { return op_hash(p, salt); }
float inr(float x, float a, float b) { return step(a, x) * step(x, b); }
float box2(vec2 m, vec2 lo, vec2 hi) { return inr(m.x, lo.x, hi.x) * inr(m.y, lo.y, hi.y); }

// 3-step calm tone, -0.5..0.5
float tone3(vec2 p, float scale, float salt) {
	return floor(clamp(op_fbm(p / scale, salt), 0.0, 0.999) * 3.0) * 0.5 - 0.5;
}

// Boards running along `a`, stacked across `x` (metres). Returns the board colour; gap = 1 on a joint texel, nail = 1 on a nail head.
vec3 boards(float a, float x, float bw, vec3 c0, vec3 c1, float salt, float tx, out float gap, out float nail, out float bid) {
	float b0;
	float b1;
	bid = op_cut(x, bw, 0.7, 0.0, salt, b0, b1);
	float off = hz(vec2(bid, 1.0), salt) * 3.0;
	float j0;
	float j1;
	float seg = op_cut(a + off, 1.1, 0.8, bid, salt + 3.0, j0, j1);
	gap = max(step(x - b0, tx * 0.99) * step(0.001, b0), step(a + off - j0, tx * 0.99));
	float tn = hz(vec2(bid, seg), salt + 5.0);
	vec3 c = tn < 0.3 ? mix(c0, c1, 0.35) : (tn > 0.85 ? c0 * 1.1 : c0);  // a darker, older board, now and then a fresher one
	float g = op_vn(vec2(a * 1.6, floor(x / tx) * 0.9), salt + 7.0 + bid);  // grain: broken 1-texel streaks along the board
	c *= g > 0.74 ? 0.86 : (g < 0.12 ? 1.06 : 1.0);
	float mid = (b0 + b1) * 0.5;
	float na = a + off - j0;
	float nb = j1 - (a + off);
	nail = step(abs(x - mid), tx * 0.5) * max(inr(na, tx, tx * 2.0), inr(nb, tx, tx * 2.0)) * step(0.05, b1 - b0);
	return c;
}

// Blocky stencil letters inside a field: n letters of 3x4 texels with 1 texel spacing, picked by seed from a set of letter shapes
// (O I L E T H P A S K N R J C 6 5); a space now and then. A one-texel step every ~9 texels: never perfectly level. Returns 1 on paint.
const int GLYPHS[16] = int[](3951, 1170, 3657, 3679, 1175, 2941, 1007, 3050, 1950, 2781, 3069, 2795, 3940, 3663, 3961, 1823);
float stencil(vec2 m, vec2 o, float n, float tx, float salt) {
	vec2 q = (m - o) / tx;
	q.y -= floor(q.x / 9.0);
	if (q.x < 0.0 || q.y < 0.0 || q.y >= 4.0 || q.x >= n * 4.0) return 0.0;
	float li = floor(q.x / 4.0);
	int cx = int(mod(q.x, 4.0));
	if (cx > 2) return 0.0;
	if (li > 0.5 && hz(vec2(li, 9.0), salt) < 0.1) return 0.0;  // a space
	int g = GLYPHS[int(hz(vec2(li, 1.0), salt) * 15.99)];
	int bit = int(q.y) * 3 + cx;
	return float((g >> bit) & 1);
}

// Paint wear at the stencil: worn in small clusters, not texel by texel
float stencil_keep(vec2 m, float salt) {
	return step(0.3, op_vn(m * 14.0, salt + 77.0)) * stencil_str;
}

void fragment() {
	OpCtx c = op_ctx(0.0);
	int id = clamp(int(pf.x + 0.5), 0, 31);
	int k = part_kind[id];
	int mat = part_mat[id];
	vec3 c0 = part_c0[id].rgb;
	vec3 c1 = part_c1[id].rgb;
	vec3 c2 = part_c2[id].rgb;
	float T = texels_per_m;
	float tx = 1.0 / T;
	vec2 sz = max(pf.yz, vec2(tx));
	bool wrap = pf.w > 0.5;
	vec2 m = (floor(clamp(luv, vec2(0.0), vec2(0.9999)) * sz * T) + 0.5) / T;  // texel centre, metres from the face's top-left
	float sd = c.sd;
	float salt = sd * 911.0 + float(id) * 7.0;
	float hs = (floor((c.wp.y - op_lo.y) * T) + 0.5) / T;  // height above the prop's floor, snapped
	vec2 tex = floor(m * T);
	float ex = wrap ? 99.0 : min(m.x, sz.x - m.x);
	float ey = min(m.y, sz.y - m.y);
	float ed = min(ex, ey);
	vec2 np = wrap ? vec2(m.x, -hs) : (c.up || c.down ? c.sp : vec2(c.sp.x, c.sp.y));  // noise position: continuous over the prop
	float grit = hz(tex + vec2(sd * 517.0, float(id) * 31.0), salt + 2.0);

	vec3 col = c0;
	float paint = mat == 0 ? 1.0 : 0.0;  // where paint can chip
	float streak_src = 0.0;              // 1 under a rim / rivet / nail: a rust run starts here
	float oil_foot = 0.0;
	float bare_hand = 0.0;               // extra rubbing (handles, hasps)
	float flat_face = 0.0;               // 1 on a stencil field / plate: no tone noise there

	// ------------------------------------------------------------------ part features
	if (k == 0) {  // steel_plain: plain painted steel
		col = c0;
	} else if (k == 1 || k == 23) {  // wood_plain / crate: boards along the long side of the face
		bool along_u = sz.x >= sz.y;
		float gap;
		float nail;
		float bid;
		float bw = k == 23 ? 0.1 : 0.12;
		col = boards(along_u ? m.x : m.y, along_u ? m.y : m.x, bw, c0, c1, salt, tx, gap, nail, bid);
		if (k == 23) {  // crate: battens at both ends and a top band, nails where boards cross them
			float bt = 0.05 + floor(hz(vec2(3.0, 1.0), salt) * 2.0) * tx;
			float bat = (along_u ? step(min(m.x, sz.x - m.x), bt) : step(min(m.y, sz.y - m.y), bt));
			if (bat > 0.5 && sz.y > 0.15 && sz.x > 0.15) {
				col = mix(c0, c1, 0.2) * (hz(vec2(along_u ? step(sz.x * 0.5, m.x) : step(sz.y * 0.5, m.y), 2.0), salt) < 0.5 ? 0.92 : 1.04);
				gap = step(abs((along_u ? min(m.x, sz.x - m.x) : min(m.y, sz.y - m.y)) - bt), tx * 0.6);
				float cb0;
				float cb1;
				float cbi = op_cut(along_u ? m.y : m.x, bw, 0.7, 0.0, salt, cb0, cb1);
				nail = step(abs((along_u ? m.y : m.x) - (cb0 + cb1) * 0.5), tx * 0.5) * step(abs((along_u ? min(m.x, sz.x - m.x) : min(m.y, sz.y - m.y)) - bt * 0.5), tx * 0.5);
			}
			// a stencil field on some crates
			float nl = float(part_txt[id]);
			if (nl > 0.5 && hz(vec2(7.0, 7.0), salt) < 0.6 && c.side) {
				vec2 o = vec2(bt + 2.0 * tx + floor(hz(vec2(1.0, 8.0), salt) * 4.0) * tx, floor(sz.y * 0.35 * T) * tx);
				col = mix(col, c_stencil * 0.7, stencil(m, o, min(nl, floor((sz.x - 2.0 * bt) / (4.0 * tx)) - 1.0), tx, salt) * stencil_keep(m, salt));
			}
		}
		col = mix(col, c1 * 0.55, gap);
		col = mix(col, c_oil * 3.0, nail);
		streak_src = nail;
	} else if (k == 2) {  // steel_grime: dark steel, oil patches
		float o = op_fbm(np * 2.2, salt + 11.0);
		col = o > 0.62 ? mix(c0, c1, 0.7) : (o > 0.52 ? mix(c0, c1, 0.35) : c0);
	} else if (k == 3) {  // drum_side: chimes, rolled ribs by the hoops, a stencil field, dents
		float H = sz.y;
		float top = m.y;
		float bot = H - m.y;
		if (top < 2.0 * tx) { col = mix(c1, c_bare, top < tx ? 0.55 : 0.0); paint = 0.0; streak_src = 1.0; }
		else if (bot < 2.0 * tx) { col = c1; paint = 0.0; }
		for (int r = 0; r < 2; r++) {
			float yr = H * (r == 0 ? 0.7 : 0.3);  // from the top: the hoops sit at 0.3 and 0.7 of the height from the floor
			float yh = H - yr - 0.05;
			if (inr(m.y, H - yr, H - yr + tx) > 0.5) col *= 0.62;  // shadow under the hoop
			if (inr(m.y, yh - tx, yh) > 0.5) { col *= 1.12; streak_src = 1.0; }  // light on the rolled rib above it
		}
		// stencil field: the drum's front, its own place round the drum per drum
		float nl = float(part_txt[id]);
		if (nl > 0.5) {
			float nd = min(nl, 6.0);
			float fw = nd * 4.0 * tx + 3.0 * tx;
			float u0 = floor(hz(vec2(2.0, 3.0), salt) * max(sz.x - fw, tx) * T) * tx;
			float v0 = floor(H * 0.42 * T) * tx;
			float field = box2(m, vec2(u0, v0 - 2.0 * tx), vec2(u0 + fw, v0 + 6.0 * tx));
			if (field > 0.5) { col = mix(col, c0 * 0.88, 1.0); flat_face = 1.0; }  // the painted-over panel behind the letters
			float s = stencil(m, vec2(u0 + 2.0 * tx, v0), nd, tx, salt);
			col = mix(col, c_stencil * 0.62, s * stencil_keep(m, salt));
		}
		// dents: one or two dark hard-edged patches per drum
		for (int i = 0; i < 2; i++) {
			if (hz(vec2(float(i), 11.0), salt) < 0.55) {
				vec2 dc = vec2(hz(vec2(float(i), 12.0), salt) * sz.x, (0.2 + 0.6 * hz(vec2(float(i), 13.0), salt)) * H);
				vec2 dd = (m - dc) / vec2(0.09, 0.06);
				float r2 = dot(dd, dd);
				if (r2 < 1.0) col *= dd.y < 0.0 ? 0.8 : 1.06;  // lit from above: the top of a dent is in shade
			}
		}
	} else if (k == 4 || k == 13) {  // drum_lid / wheel_face: round, drawn from the centre
		vec2 ctr = sz * 0.5;
		vec2 d = m - ctr;
		float R = min(sz.x, sz.y) * 0.5;
		float r = length(d);
		paint = 0.0;
		if (k == 4) {
			col = c0;
			if (r > R - 2.0 * tx) col = mix(c0, c_bare, 0.35);  // the rolled rim, rubbed bright
			else if (r > R - 3.0 * tx) col = c0 * 0.6;
			float ang = hz(vec2(4.0, 4.0), salt) * 6.283;
			vec2 bdir = vec2(cos(ang), sin(ang));
			vec2 b1 = ctr + bdir * R * 0.55;
			vec2 b2 = ctr - bdir.yx * vec2(-1.0, 1.0) * R * 0.25;
			float bl = length(m - b1);
			float bs = length(m - b2);
			if (bl < 2.5 * tx) col = bl < 1.5 * tx ? c2 * 0.8 : c_bare * 0.8;  // big bung
			if (bs < 1.6 * tx) col = bs < 0.8 * tx ? c2 * 0.8 : c_bare * 0.8;  // small bung
			float ring = abs(length(m - ctr - bdir.yx * R * 0.2) - R * (0.35 + 0.2 * hz(vec2(5.0, 1.0), salt)));
			if (ring < tx * 0.8 && grit < 0.8) col = mix(col, c2, 0.6);  // an oil ring where a can stood
			float rs = op_fbm(m * 6.0, salt + 8.0);
			if (rs > 0.66 && r < R - 3.0 * tx) col = mix(col, c1, 0.55);  // rust spots where water stood
		} else {
			col = c0;
			if (r > R * 0.84) { col = r > R - tx ? c1 * 0.8 : c1; }  // tyre
			else if (r > R * 0.8) col = c0 * 0.65;
			else if (r < R * 0.3) {  // hub, bolt circle, axle end
				col = c1 * 1.1;
				float a = atan(d.y, d.x);
				float bi = floor((a + 3.1416) / 6.2832 * 6.0 + 0.5);
				float ba = bi / 6.0 * 6.2832 - 3.1416;
				vec2 bp = ctr + vec2(cos(ba), sin(ba)) * R * 0.2;
				if (length(m - bp) < 1.2 * tx) col = c_oil * 3.0;
				if (r < R * 0.09) col = c_oil * 2.0;
			}
			float rs = op_fbm(m * 5.0, salt + 8.0) + (m.y / sz.y) * 0.25;
			if (rs > 0.72 && r <= R * 0.84) col = mix(col, c2, 0.7);  // rust gathers low on the web
		}
	} else if (k == 5 || k == 8) {  // bench_top / shelf_board: planks or sheet along the long side, rings, stains, scratches
		bool along_u = sz.x >= sz.y;
		float a = along_u ? m.x : m.y;
		float x = along_u ? m.y : m.x;
		if (k == 5 || mat == 2) {
			float gap;
			float nail;
			float bid;
			col = boards(a, x, k == 5 ? 0.14 : 0.2, c0, mix(c0, c1, 0.6), salt, tx, gap, nail, bid);
			col = mix(col, c1 * 0.6, gap);
		} else {
			col = c0;
			if (abs(x - sz.y * 0.5) < tx * 0.5 && !along_u) col *= 0.8;
		}
		for (int i = 0; i < 4; i++) {  // rings and blots where tins and parts stood
			vec2 rc = vec2(hz(vec2(float(i), 21.0), salt) * sz.x, hz(vec2(float(i), 22.0), salt) * sz.y);
			float rr = (k == 5 ? 0.06 : 0.07) + hz(vec2(float(i), 23.0), salt) * 0.04;
			float dl = length(m - rc);
			if (hz(vec2(float(i), 24.0), salt) < 0.5) { if (abs(dl - rr) < tx * 0.7) col = mix(col, c2, 0.7); }
			else if (dl < rr * 0.8 && op_vn(m * 30.0, salt + float(i)) > 0.35) col = mix(col, c2, 0.55);
		}
		float sc = hz(vec2(floor(x / tx), floor(a / 0.25)), salt + 30.0);  // scratches along the work direction
		if (sc > 0.96 && grit > 0.3) col *= 1.16;
	} else if (k == 6 || k == 16) {  // painted_steel (bench legs) / trestle legs: frame + a cross brace drawn on the wide face
		col = c0;
		if (k == 16) {
			float bw = 0.05;
			bool inner = ex > bw && ey > bw;
			if (inner) {
				col = c0 * 0.5;  // the open space between the legs reads as shadow
				float u = (m.x - bw) / max(sz.x - 2.0 * bw, tx);
				float v = (m.y - bw) / max(sz.y - 2.0 * bw, tx);
				if (abs(u - v) * (sz.y - 2.0 * bw) < 0.025 + tx * 0.5) col = c0;  // diagonal brace
				else if (abs(u - (1.0 - v)) * (sz.y - 2.0 * bw) < tx) col = c1 * 0.6;
			} else if (abs(ex - bw) < tx * 0.6 || abs(ey - bw) < tx * 0.6) col = c0 * 0.7;
		}
	} else if (k == 7) {  // shelf_upright: slotted angle, a row of slots up the middle
		col = c0;
		float cu = floor(sz.x * 0.5 * T) * tx + tx * 0.5;
		float sy = mod(floor(m.y * T), 3.0);
		if (abs(m.x - cu) < tx * 0.6 && sy < 1.5) { col = c_oil * 4.0; streak_src = 1.0; }
	} else if (k == 9) {  // sandbox_top: lid sheet with a hinge line at one side and X stiffening beads
		col = c0;
		vec2 t = m / sz;
		if (m.y < 2.0 * tx) col = c1;
		float dx = abs(t.x - t.y) * sz.y;
		float dy = abs(t.x - (1.0 - t.y)) * sz.y;
		if (dx < tx * 0.6 || dy < tx * 0.6) col = mix(c0, c_bare, 0.25);
		else if ((dx < tx * 1.6 && t.x > t.y) || (dy < tx * 1.6 && t.x > 1.0 - t.y)) col = c0 * 0.75;
		float sand = op_fbm(m * 9.0, salt + 6.0);
		if (sand > 0.68) col = mix(col, c_dust * 1.6, 0.5);  // spilt sand
	} else if (k == 10) {  // jack_body: oxide column, grease runs from the top, a stencil plate
		col = c0;
		float gc = floor(m.x / 0.05);
		float gl = hz(vec2(gc, 1.0), salt) * 0.6;
		if (hz(vec2(gc, 2.0), salt) < 0.35 && m.y < gl && mod(floor(m.x * T), 2.0) < 1.0) col = mix(col, c1, 0.75);
		float nl = float(part_txt[id]);
		if (nl > 0.5 && sz.x > 0.2) {
			vec2 o = vec2(floor(sz.x * 0.25 * T) * tx, floor(0.3 * T) * tx);
			float s = stencil(m, o, nl, tx, salt);
			col = mix(col, c_stencil * 0.65, s * stencil_keep(m, salt));
		}
	} else if (k == 11) {  // pallet_top: deck boards with real gaps, nails over the three stringers
		bool along_u = sz.x >= sz.y;
		float a = along_u ? m.x : m.y;
		float x = along_u ? m.y : m.x;
		float xs = along_u ? sz.y : sz.x;
		float as_ = along_u ? sz.x : sz.y;
		float pitch = xs / 5.0;
		float bi = floor(x / pitch);
		float lx = x - bi * pitch;
		float bw = pitch - 0.035 - floor(hz(vec2(bi, 1.0), salt) * 2.0) * tx;
		col = c0 * (hz(vec2(bi, 2.0), salt) < 0.3 ? 0.82 : (hz(vec2(bi, 2.0), salt) > 0.85 ? 1.1 : 1.0));
		float g = op_vn(vec2(a * 1.6, floor(x / tx)), salt + 7.0);
		col *= g > 0.74 ? 0.86 : 1.0;
		if (lx > bw) col = c2;
		for (int s = 0; s < 3; s++) {
			float sa = (float(s) * 0.5) * (as_ - 0.1) + 0.05;
			if (abs(a - sa) < tx * 0.6 && (abs(lx - bw * 0.3) < tx * 0.6 || abs(lx - bw * 0.7) < tx * 0.6) && lx < bw) { col = c_oil * 3.0; }
		}
	} else if (k == 12) {  // pallet_side: deck board, blocks with the fork openings between, bottom board
		col = c0;
		float H = sz.y;
		if (m.y < 0.025) col = c0 * 1.05;
		else if (H - m.y < 0.025) col = mix(c0, c1, 0.3);
		else {
			float bl = 0.1;
			float mid = sz.x * 0.5;
			bool block = m.x < bl || sz.x - m.x < bl || abs(m.x - mid) < bl * 0.5;
			col = block ? mix(c0, c1, 0.25) : c2;
		}
		if (abs(m.y - 0.025) < tx * 0.5 || abs(H - m.y - 0.025) < tx * 0.5) col *= 0.7;
		paint = 0.0;
	} else if (k == 14) {  // wheel_tread: a bright running band, a dark flange edge, rust round the rest
		float v = m.y / sz.y;
		col = v < 0.3 ? c0 * 0.8 : (v < 0.75 ? mix(c1, c0, 0.35) : c0);
		float rs = op_fbm(vec2(m.x * 4.0, m.y * 10.0), salt + 4.0);
		if (rs > 0.64) col = mix(col, c2, 0.7);
		paint = 0.0;
	} else if (k == 15) {  // bogie_side: grey frame plate, rivet rows, axle boxes near both ends with oil running down
		col = c0;
		float rx = abs(m.x - (floor(m.x / 0.1) + 0.5) * 0.1);
		if (rx < tx * 0.5 && (abs(m.y - 0.03) < tx * 0.5 || abs(sz.y - m.y - 0.03) < tx * 0.5)) { col = c1 * 2.0; streak_src = 1.0; }
		for (int s = 0; s < 2; s++) {
			float ac = s == 0 ? 0.5 : sz.x - 0.5;
			if (abs(m.x - ac) < 0.12) {
				col = mix(c1, c0, 0.25);
				if (mod(floor(m.y * T), 3.0) < 1.0 && abs(m.x - ac) < 0.09) col = c1;  // spring coils
				oil_foot = 1.0;
			} else if (abs(abs(m.x - ac) - 0.12) < tx * 0.6) col = c1;
		}
		paint = 0.6;
	} else if (k == 17) {  // cart_side: frame panel, a gas-green band with the stencil, a bottle chain bar
		col = c0;
		float band = 0.16;
		if (m.y < band) {
			col = c1;
			float nl = float(part_txt[id]);
			if (nl > 0.5) {
				vec2 o = vec2(0.06 + floor(hz(vec2(1.0, 4.0), salt) * 3.0) * tx, floor((band * 0.5 - 2.0 * tx) * T) * tx);
				col = mix(col, c_stencil * 0.62, stencil(m, o, min(nl, floor((sz.x - 0.1) / (4.0 * tx))), tx, salt) * stencil_keep(m, salt));
			}
		}
		if (abs(m.y - band) < tx * 0.6) col *= 0.6;
		if (ex < 0.035 && ex > 0.035 - tx) col *= 0.7;  // frame tube outline
		if (abs(m.y - sz.y * 0.55) < tx * 0.6) { col = c_bare * 0.8; streak_src = 1.0; }  // chain bar
	} else if (k == 18) {  // stepladder frame side: two stiles, treads, paint splashes of the paint shop
		float sw = 0.06;
		bool stile = ex < sw;
		float ry = mod(hs - 0.3, 0.3);
		bool tread = ry < 0.04 && hs > 0.28;
		col = stile || tread ? c0 * (stile && m.x > sz.x * 0.5 ? 0.92 : 1.0) : c1 * 0.45;
		if ((stile || tread) && op_vn(vec2(m.x * 3.0, floor(m.y * T) * 0.7), salt) > 0.75) col *= 0.86;
		float sp = op_vn(m * 22.0, salt + 9.0);
		if ((stile || tread) && sp > 0.78 - 0.1 * (1.0 - hs / max(c.hgt, 0.5))) col = mix(col, c2, 0.85);  // lime / paint splashes
		paint = 0.0;
	} else if (k == 19) {  // trolley_side: a cabinet. Long faces: drawers with seams and painted handles; narrow faces: a door
		col = c0;
		bool doorf = sz.x < 0.5;
		if (doorf) {
			if (abs(m.x - floor(sz.x * 0.5 * T) * tx) < tx * 0.5) col = c1;
			float hu = floor(sz.x * 0.5 * T) * tx + 2.0 * tx;
			if (inr(m.x, hu, hu + tx) > 0.5 && abs(hs - 0.62) < 0.05) { col = c_bare; bare_hand = 1.0; }
			if (abs(m.x - hu - 0.5 * tx) < 0.05 && abs(hs - 0.62) < 0.08) bare_hand = 1.0;
		} else {
			for (int i = 0; i < 4; i++) {
				float sy = 0.22 + 0.18 * float(i);
				if (abs(hs - sy) < tx * 0.5) col = c1;
			}
			float di = floor((hs - 0.22) / 0.18);
			if (di >= 0.0 && di < 3.0) {
				float hy = 0.22 + 0.18 * di + 0.1;
				float hc = sz.x * 0.5 + (hz(vec2(di, 4.0), salt) - 0.5) * 0.04;
				if (abs(hs - hy) < tx * 0.5 && abs(m.x - hc) < 0.06) { col = c_bare; }
				else if (abs(hs - hy + tx) < tx * 0.5 && abs(m.x - hc) < 0.06) col = c1;
				if (abs(hs - hy) < 0.03 && abs(m.x - hc) < 0.08) bare_hand = 1.0;  // rubbed round the handle
			}
		}
		if (ex < tx) col = c1 * 1.2;
	} else if (k == 20) {  // sandbox_side: chest with a lid line, corner seams, stencil field, a hasp rubbed bare
		col = c0;
		if (abs(m.y - 0.06) < tx * 0.5) { col = c1; streak_src = 1.0; }
		if (ex < 1.5 * tx && ex > 0.5 * tx) col *= 0.75;
		float nl = float(part_txt[id]);
		if (nl > 0.5 && sz.x > 0.5) {
			float fw = nl * 4.0 * tx;
			vec2 o = vec2(floor((sz.x * 0.5 - fw * 0.5 + (hz(vec2(1.0, 5.0), salt) - 0.5) * 0.1) * T) * tx, floor(0.16 * T) * tx);
			col = mix(col, c_stencil * 0.6, stencil(m, o, nl, tx, salt) * stencil_keep(m, salt));
		}
		if (abs(m.x - sz.x * 0.5) < 0.12 && abs(hs - c.hgt * 0.4) < 0.05) bare_hand = 1.0;
	} else if (k == 21) {  // compressor_tank: welded ring seams near both ends, a pressure plate, oil from the valve
		col = c0;
		if (abs(ex - 0.1) < tx * 0.6) col = c0 * 0.7;
		if (abs(ex - 0.1 - tx) < tx * 0.6) col = c0 * 1.1;
		vec2 po = vec2(floor(sz.x * 0.3 * T) * tx, floor(sz.y * 0.3 * T) * tx);
		vec2 ps = vec2(0.2, 0.09);
		if (box2(m, po, po + ps) > 0.5) {
			col = c_plate;
			flat_face = 1.0;
			paint = 0.0;
			if (abs(m.x - po.x) < tx * 0.6 || abs(m.x - po.x - ps.x) < tx * 0.6 || abs(m.y - po.y) < tx * 0.6 || abs(m.y - po.y - ps.y) < tx * 0.6) col = c_plate * 0.7;
			float nl = float(part_txt[id]);
			col = mix(col, c1, stencil(m, po + vec2(2.0 * tx, 0.025), min(nl, 4.0), tx, salt));
		}
		float vc = po.x + ps.x + 0.12;
		if (abs(m.x - vc) < tx && m.y > 0.05 && m.y < 0.05 + 0.3 * hz(vec2(1.0, 1.0), salt) + 0.1) col = mix(col, c_oil * 3.0, 0.8);  // oil run
		oil_foot = 1.0;
	} else if (k == 22) {  // compressor_motor: cooling fins, a few broken or clogged
		float fy = mod(floor(m.y * T), 2.0);
		col = fy < 1.0 ? c0 : c1;
		if (fy < 1.0 && hz(vec2(floor(m.y * T), floor(m.x / 0.08)), salt) < 0.08) col = c1;
		if (ex < 0.03) col = c0 * 0.85;
		paint = 0.0;
		oil_foot = 1.0;
	}

	// ------------------------------------------------------------------ the whole object: tone, wear by shape
	float tn = flat_face > 0.5 ? 0.0 : tone3(np, 0.7, salt + 40.0);
	col *= 1.0 + tn * tone_amt * 2.0 + (sd - 0.5) * seed_tone;

	// paint: chips to bare steel along edges (blocks of 3x2 texels), worn patches at hand height and round handles
	vec2 blk = floor(tex / vec2(3.0, 2.0));
	float thin = clamp(min(sz.x, sz.y) / 0.2, 0.2, 1.0);  // thin legs, hoops and rims would be all edge: chip and rust them less
	if (paint > 0.0 && mat != 2) {
		float edge_ch = step(ed, 1.5 * tx) * step(hz(blk, salt + 49.0), chip * wear * thin);
		float patchy = op_vn(np * 7.0, salt + 50.0);
		float hand = inr(hs, hand_lo, hand_hi) * step(min(ey, ex), 0.1) * step(1.0 - hand_str * wear * 0.8, patchy);
		float rub = bare_hand * step(0.55 - 0.3 * hand_str * wear, patchy);
		float b = max(edge_ch, max(hand, rub) * (patchy > 0.8 ? 1.0 : 0.6)) * paint;
		vec3 bare = mix(c_bare, c1, 0.45) * (hz(blk, salt + 52.0) < 0.5 ? 0.85 : 1.0);  // bare steel under the paint, dull
		col = mix(col, bare, b);
	}
	// rust at edges (steel only): a ragged 1-2 texel bleed, mostly low down
	if (mat != 2) {
		float er = step(ed, (1.0 + floor(hz(floor(tex / 3.0), salt + 60.0) * 2.0)) * tx) * step(hz(floor(tex / 3.0), salt + 61.0), edge_rust * wear * thin * (hs < 0.3 ? 1.0 : 0.35));
		col = mix(col, c_rust, er * 0.85);
	}
	// rust runs DOWN from the top edge, rims, rivets and nails: sparse, one texel wide, of different lengths
	if (c.side && streak_str > 0.0 && mat != 2) {
		float cell = floor(m.x / (3.0 * tx));
		float ch = hz(vec2(cell, 70.0), salt);
		float start = ch < 0.14 * wear ? 0.0 : -1.0;
		if (k == 3 || k == 15 || k == 20 || k == 17) start = ch < 0.22 * wear ? floor(hz(vec2(cell, 72.0), salt) * 3.0) * floor(sz.y * 0.3 * T) * tx : -1.0;
		float len = (0.05 + 0.3 * hz(vec2(cell, 71.0), salt)) * wear;
		float xin = mod(floor(m.x * T), 3.0);
		if (start >= 0.0 && xin == floor(hz(vec2(cell, 74.0), salt) * 3.0) && m.y > start && m.y < start + len) {
			float f = (m.y - start) / len;
			col = mix(col, f < 0.3 ? c_rust_br : c_rust, streak_str * (f < 0.6 ? 0.8 : 0.5));
		}
	}
	// dirt / rust band rising unevenly from the floor
	if (c.side) {
		float fh = foot_h * (0.45 + 1.1 * op_fbm(vec2(np.x * 3.0, 0.5), salt + 80.0)) * wear;
		float band = hs < fh ? (hs < fh * 0.5 ? 1.0 : 0.6) : 0.0;
		vec3 fc = mat == 2 ? mix(c_oil * 4.0, c_dust, 0.3) : (mat == 1 ? c_rust : mix(c_rust, c_rust_br, step(fh * 0.5, hs)));
		col = mix(col, fc, band * foot_str);
		// oil at the foot of machines
		float ol = oil_foot * step(hs, 0.12 + 0.1 * op_vn(vec2(np.x * 4.0, 1.0), salt + 82.0)) * step(0.45, op_vn(np * 5.0, salt + 83.0));
		col = mix(col, c_oil * 2.0, ol * oil_str);
	}
	// dust on top faces, thicker away from the edges
	if (c.up) {
		float du = step(0.48, op_fbm(np * 3.0, salt + 90.0)) * step(2.0 * tx, ed);
		col = mix(col, c_dust, du * dust_str);
	}
	// the hall's soot / oil
	vec4 chm = op_char(c);
	col = mix(col, op_soot_col.rgb, clamp(chm.r * 0.35 * char_str, 0.0, 0.5));

	ALBEDO = clamp(col, vec3(0.0), vec3(0.75));
	ROUGHNESS = roughness;
	SPECULAR = specular;
	METALLIC = 0.0;
}
