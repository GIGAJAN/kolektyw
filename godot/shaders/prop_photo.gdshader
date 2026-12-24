// Props of the depot 6 halls from photos (#499, #648): drums, benches, shelves, wheelsets, bogies, jacks, cans, beams...
// Every face knows which part it is (UV.x = place in data/obj_sheets.json "parts"), its prop's seed (UV.y), where on it a point lies
// (CUSTOM0 = metres from its lower left corner, width, height), how high above the floor its foot is (UV2.x) and its paint (UV2.y).
// Each paint has its picture in four states (base, pale, dirty, rusting through); wear laid out over the WHOLE prop from its seed picks
// one state per hard pixel: rust climbs from the floor and sits at edges and seams, dirt lies on top and runs down. So no two props
// are the same, nothing is a soft gradient and every pixel stays a palette colour. Code adds only joints, holes and gaps.
// Pictures: tools/bake_photo_props.py, bake_photo_rolling.py, bake_photo_gallery.py. Numbers: data/obj_sheets.json.
shader_type spatial;

const float PPM = 64.0;    // texels per metre
const float PIC_M = 4.0;   // one picture of the array
const float PX = 1.0 / 64.0;

const int DRAW_DRUM = 1;
const int DRAW_LID = 2;
const int DRAW_PLANKS = 3;
const int DRAW_SLOTS = 4;
const int DRAW_WHEEL = 5;
const int DRAW_TREAD = 6;
const int DRAW_BOGIE = 7;
const int DRAW_RACK = 8;
const int DRAW_TRESTLE = 9;
const int DRAW_CHEST = 10;
const int DRAW_DRAWERS = 11;
const int DRAW_TANK = 12;
const int DRAW_GRILLE = 13;
const int DRAW_CART = 14;
const int DRAW_LADDER = 15;
const int DRAW_PALLET = 16;
const int DRAW_BOTTLE = 17;
const int DRAW_CAN = 18;
const int DRAW_JUNK = 19;
const int DRAW_RIBS = 20;
const int DRAW_STAIN = 21;
const int DRAW_BEAM = 22;
const int DRAW_TRAY = 23;
const int DRAW_METAL = 24;       // everyday steel of the depot: the face's own size says if it is a big sheet, a bar or a small plate
const int DRAW_CONTAINER = 25;
const int DRAW_BOARD = 26;     // the store's racks and their goods (#869)
const int DRAW_CARTON = 27;
const int DRAW_COIL = 28;
const int DRAW_BEARING = 29;

// layers of the pictures that are used by name (data/obj_sheets.json "pictures", four states each)
const float STEEL = 0.0;       // base, pale (rubbed), dirty, rusting through
const float BLACK = 4.0;       // the same, blacker steel
const float RUST = 8.0;
const float RUST_DARK = 9.0;
const float GRIME = 10.0;
const float OIL = 11.0;
const float LITTER = 12.0;     // trodden floor
const float GRILLE = 13.0;     // sheet with square holes
const float DUSTY = 14.0;      // dusty grey plate
const float PAPER = 16.0;      // old white: stencils

uniform sampler2DArray pics : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D masks : filter_linear_mipmap, repeat_enable;       // wall_masks.png: R stains, G water runs, B grain
uniform sampler2D marks : filter_nearest, repeat_disable;            // props_marks.png: 2 x 4 words of 64 x 16 px
uniform vec4 part_a[64];           // per part: draw, picture, rust, dirt
uniform vec4 part_b[64];           // per part: stain size, more pale, whole
uniform float rust = 1.0;          // more = rustier
uniform float dirt = 0.0;          // more = dirtier
uniform float ragged = 0.4;        // how much the grain breaks up the edges
uniform float far_calm = 1.25;     // hard pixels grow with distance: 1 = one screen pixel, more = calmer
uniform float marked = 0.6;        // share of drums with a stencil

varying vec2 at_face;
varying flat vec2 face_size;  // flat: blended between corners it gets rounding noise, which moved the stains of long faces every frame (the transfer table's deck)
varying flat vec2 what;
varying flat vec2 foot;
varying flat vec3 n;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

// Stain shapes at two sizes and angles, every value 0..1 about equally common.
float stains(vec2 p, float size, float s) {
	vec2 q = vec2(p.x * 0.819 + p.y * 0.574, p.y * 0.819 - p.x * 0.574);
	float v = 0.6 * textureLod(masks, p / size + s * 0.37, 0.0).r + 0.4 * textureLod(masks, q / (size * 0.41) + s * 0.71, 0.0).r;
	v = clamp((v - 0.1) / 0.8, 0.0, 1.0);
	return v * v * (3.0 - 2.0 * v);
}

// 1 where word i of the stencils has paint; q = metres from the middle of the word, up and right.
float word(float i, vec2 q) {
	vec2 t = vec2(q.x, -q.y) * PPM + vec2(32.0, 8.0);
	if (t.x < 0.0 || t.y < 0.0 || t.x >= 64.0 || t.y >= 16.0) return 0.0;
	t += vec2(mod(i, 2.0) * 64.0, floor(i / 2.0) * 16.0);
	return textureLod(marks, (floor(t) + 0.5) / vec2(128.0, 64.0), 0.0).r;
}

void vertex() {
	at_face = CUSTOM0.xy;
	face_size = CUSTOM0.zw;
	what = UV;
	foot = UV2;
	n = mat3(MODEL_MATRIX) * NORMAL;
}

void fragment() {
	int k = int(what.x + 0.5);
	int draw = int(part_a[k].x + 0.5);
	float fam = (foot.y >= -0.5 ? floor(foot.y + 0.5) : part_a[k].y) * 4.0;
	float seed = what.y;
	bool lies = abs(n.y) > 0.7;
	vec2 full = face_size;
	vec2 dx = dFdx(at_face) * PPM;
	vec2 dy = dFdy(at_face) * PPM;
	float longest = max(length(dx), length(dy));
	float size = clamp(sqrt(abs(dx.x * dy.y - dx.y * dy.x)), longest / 4.0, longest) * far_calm;
	float lod = clamp(floor(log2(max(size, 1.0)) + 0.5), 0.0, 5.0);
	float cell = exp2(lod);
	vec2 f = clamp((floor(at_face * PPM / cell) + 0.5) * cell / PPM, vec2(0.0), full);   // the hard pixel on the face
	float line = max(PX, cell * PX);
	bool near = cell < 3.0;
	bool mid_near = cell < 5.0;
	// every face of every prop looks at another spot of the stains
	// (whole: face sizes to the millimetre, else the GPU's rounding noise in them draws hairlines across a face)
	float wide_mm = part_b[k].z > 0.5 ? floor(full.x * 1000.0 + 0.5) / 1000.0 : full.x;
	float side_no = hash(vec2(n.x * 3.0 + n.y * 7.0 + 11.0, n.z * 5.0 + wide_mm * 1.7 + foot.x * 3.1));
	if (draw == DRAW_DRUM || draw == DRAW_CAN || draw == DRAW_BOTTLE) side_no = 0.5;        // round: its facets are one face
	bool wound = !lies && (draw == DRAW_COIL || draw == DRAW_BEARING);
	if (wound) side_no = 0.5;
	vec2 o = f + vec2(fract(seed * 7.0 + side_no) * 31.0, fract(seed * 61.0 + side_no * 3.0) * 23.0);
	if (part_b[k].z > 0.5) o = f + floor((o - f) * PPM + 0.25) / PPM;
	float z = part_b[k].x;
	float g = (textureLod(masks, (o * PPM) / 512.0, 0.0).b - 0.5) * ragged / cell;
	float s1 = stains(o, 1.9 * z, 1.0);
	float s2 = stains(o, 3.7 * z, 5.0);
	float s3 = stains(o, 2.6 * z, 9.0);
	float run = 0.55 * textureLod(masks, vec2(o.x / 2.1, o.y / 8.0), 0.0).g + 0.45 * textureLod(masks, vec2(o.x / 0.9 + 0.3, o.y / 5.0 + 0.4), 0.0).g;
	float old = hash(vec2(seed * 91.0, 3.0)) - 0.5;               // some props are rustier, some dirtier than others
	float foul = hash(vec2(seed * 57.0, 8.0)) - 0.5;
	float up = foot.x + (lies ? 0.0 : f.y);                       // m above the floor
	float rim = min(min(f.x, full.x - f.x), min(f.y, full.y - f.y));
	bool round_face = draw == DRAW_DRUM || draw == DRAW_CAN || draw == DRAW_BOTTLE || draw == DRAW_TREAD;
	bool drum = foot.y < -1.5;                                    // depot metal that runs round a cylinder (tanks, barrels, pipes)
	if (drum) {
		side_no = 0.5;
		o = f + vec2(fract(seed * 7.0 + side_no) * 31.0, fract(seed * 61.0 + side_no * 3.0) * 23.0);
		round_face = true;
	}
	if (round_face || wound) rim = min(f.y, full.y - f.y);

	// ---- wear every painted or bare metal part has
	float low = lies ? 0.0 : 1.0 - up / 0.24;
	float edge = exp(-rim / 0.018);
	float r = max(low * 0.62, edge * 0.30) + (s1 - 0.5) * 1.0 + (run - 0.5) * (lies ? 0.0 : 0.7) + old * 0.55 + g;
	float d = max(low * 0.7, 0.0) + (s2 - 0.5) * 1.0 + foul * 0.6 + part_a[k].w + dirt + (lies && n.y > 0.0 ? 0.16 : 0.0) + (n.y < -0.7 ? 0.3 : 0.0) + g;
	float pale = s3 + part_b[k].y + g;
	r = (r + 0.05) * rust * part_a[k].z;
	vec2 uv = o / PIC_M;
	float layer = -1.0;                                           // -1 = the wear decides, at the end
	float body = fam;                                             // the paint under the wear
	bool open = false;                                            // a gap you can see through
	bool dark = false;                                            // a joint, a hole, a shadow

	if (draw == DRAW_DRUM) {
		dark = near && f.x < line && f.y < full.y - PX;           // the welded seam
		for (int i = 0; i < 2; i++) {                             // the hoops stand out: shadow and rust under them
			float under = full.y * (i == 0 ? 0.3 : 0.7) - f.y;
			if (under > 0.0 && under < line && mid_near) dark = true;
			if (under > 0.0) r += exp(-under / 0.05) * 0.22 * step(0.45, run);
		}
		float spill = full.y - f.y - (0.12 + s1 * 0.7) * step(0.60, run + g * 0.5);
		if (spill < 0.0 && foul > -0.2) layer = foul > 0.2 ? OIL : fam + 2.0;                // what ran over the lid
		if (hash(vec2(seed * 33.0, 1.0)) < marked && near) {
			float no = fam == 24.0 ? 2.0 : (fam == 0.0 || fam == 36.0 ? 0.0 : 1.0);
			for (int side = 0; side < 2; side++) {
				vec2 q = f - vec2(full.x * (0.25 + 0.5 * float(side)) + (seed - 0.5) * 0.2, full.y * 0.5);
				float w = no == 2.0 ? max(word(2.0, q - vec2(0.0, 0.07)), word(3.0, q + vec2(0.0, 0.07))) : word(no, q);
				if (w > 0.5 && s1 + g < 0.62 && r < 0.42) layer = PAPER + (s2 > 0.4 ? 2.0 : 3.0);
			}
		}
	} else if (draw == DRAW_LID) {
		vec2 c = f - full * 0.5;
		float a = fract(seed * 5.0) * 6.283;
		c = vec2(c.x * cos(a) + c.y * sin(a), c.y * cos(a) - c.x * sin(a)) / (full.x * 0.5);
		float rr = length(c);
		if (full.x > 0.45 && n.y > 0.0) {                         // lid of a drum: raised rim, two bungs, a dried puddle
			r += exp(-abs(rr - 0.84) / 0.06) * 0.25;
			float big = length(c - vec2(0.0, 0.5));
			float small = length(c + vec2(0.0, 0.58));
			if (big < 0.17) layer = near && big > 0.11 ? OIL : STEEL + 1.0;
			else if (small < 0.10) layer = STEEL + 2.0;
			else if (rr < 0.80 && length(c - vec2(0.15, 0.2)) + (s1 - 0.5) * 1.3 < 0.42 + foul * 0.6) layer = OIL;
			dark = mid_near && abs(rr - 0.84) < 0.5 * line / (full.x * 0.5);
		} else {                                                  // hub of a wheel: grease round the axle end
			if (rr < 0.55 + (s1 - 0.5) * 0.5) layer = OIL;
			else if (rr > 0.8) layer = r > 0.3 ? RUST_DARK : BLACK + 1.0;
		}
	} else if (draw == DRAW_PLANKS || draw == DRAW_PALLET && !lies) {
		// boards along the longer side; each one is its own piece of wood
		bool turn = full.y > full.x;
		vec2 q = turn ? f.yx : f;
		vec2 e = turn ? full.yx : full;
		float wide = e.y / max(1.0, floor(e.y / 0.115 + 0.5));
		float id = floor(q.y / wide);
		float luck = hash(vec2(id + 3.0, seed * 47.0 + side_no * 9.0));
		uv = vec2(q.y + id * 1.37, q.x + luck * 3.0) / PIC_M + seed;   // the grain runs upright in the picture
		d += (luck - 0.5) * 0.45;
		pale += (hash(vec2(id + 9.0, seed * 31.0)) - 0.5) * 0.5;
		float joint = q.y - id * wide;
		dark = mid_near && joint < line && id > 0.5 && e.y > 0.15;
		float tip = min(q.x, e.x - q.x);
		if (near && !dark && e.y > 0.15 && abs(tip - 0.045) < 0.5 * PX && abs(joint - wide * 0.5) < PX) layer = RUST_DARK;       // nails
		if (lies && n.y > 0.0 && s2 + foul * 0.3 + g > 0.72) layer = OIL;
		if (!lies && draw == DRAW_PALLET) {                       // three blocks between two boards
			float block = min(min(f.x, full.x - f.x), abs(f.x - full.x * 0.5));
			dark = mid_near && f.y > 0.03 && f.y < full.y - 0.03 && block > 0.07;
		}
		r = -1.0;
	} else if (draw == DRAW_SLOTS) {
		dark = near && abs(f.x - full.x * 0.5) < PX && mod(f.y + 0.02, 5.0 * PX) < PX;
		d += 0.1;
	} else if (draw == DRAW_WHEEL) {
		vec2 c = f - full * 0.5;
		float rr = length(c) / (full.x * 0.5);
		r += 0.12;
		body = STEEL;
		if (rr > 0.86) layer = r > 0.18 ? RUST : (r > -0.1 ? RUST_DARK : STEEL + 1.0);                           // the rim
		else if (rr > 0.66) layer = r > 0.52 ? RUST : (r > 0.05 ? RUST_DARK : BLACK + 2.0);                      // the tyre
		else {                                                    // the dished web: old oil, flung outwards from the hub
			body = BLACK;
			d += 0.35 - rr * 0.35;
			r -= 0.12;
		}
		dark = mid_near && (abs(rr - 0.85) < 0.5 * line / (full.x * 0.5) || abs(rr - 0.66) < 0.5 * line / (full.x * 0.5));
	} else if (draw == DRAW_TREAD) {
		float m = abs(f.y - full.y * 0.5) / full.y;
		layer = m < 0.30 && s1 + old * 0.5 + g < 0.55 ? STEEL + 1.0 : (r > 0.25 ? RUST : RUST_DARK);
	} else if (draw == DRAW_BOGIE) {
		float top = full.y - f.y;
		float half_x = abs(f.x - full.x * 0.5);
		float rib = abs(half_x - full.x * 0.21);
		if (top < 0.05) layer = r > 0.42 ? RUST_DARK : (s2 + g > 0.55 ? BLACK + 1.0 : DUSTY);                      // the flange, dust on it
		else if (top < 0.05 + line) dark = true;
		else if (rib < 0.02) layer = BLACK + 1.0;
		else if (rib < 0.02 + line && mid_near) dark = true;
		else if (half_x < full.x * 0.21 && f.y < full.y * 0.62 - half_x * 0.18 && f.y > 0.05) layer = s1 > 0.6 ? BLACK + 2.0 : OIL;   // the recess behind the springs
		r += exp(-abs(half_x - (full.x * 0.5 - 0.5)) / 0.12) * 0.25 * step(f.y, full.y * 0.5);                     // over the axle boxes
	} else if (draw == DRAW_RACK) {
		float c = abs(f.x - full.x * 0.5);
		if (c < 0.05) {                                           // the toothed rack, greasy
			layer = mod(f.y, 0.0625) < 0.0313 && near ? STEEL + (s1 > 0.6 ? 2.0 : 1.0) : OIL;
		} else if (c < 0.05 + line && mid_near) dark = true;
		if (near && word(6.0, f - vec2(full.x * 0.5, full.y * 0.62)) > 0.5 && s1 + g < 0.66) layer = PAPER + 2.0;
	} else if (draw == DRAW_TRESTLE) {
		float s = min(f.x, full.x - f.x);
		float bar = abs(f.y - full.y * 0.35);
		if (full.x > 0.2) {
			open = s > 0.055 && bar > 0.03 && full.y - f.y > 0.06;
			dark = near && s > 0.055 - line && s <= 0.055 && !open && bar < 0.03;
		}
	} else if (draw == DRAW_CHEST) {
		dark = mid_near && abs(rim - 0.055) < 0.5 * line;
		if (near && rim < 0.05 && mod(f.x + f.y, 0.125) < PX && abs(rim - 0.03) < 0.5 * PX) layer = RUST_DARK;   // rivets of the corner irons
		if (near && !lies && full.x > 0.8 && word(4.0, f - vec2(full.x * 0.5 + (seed - 0.5) * 0.2, full.y * 0.66)) > 0.5 && s1 + g < 0.62) layer = PAPER + 2.0;
	} else if (draw == DRAW_DRAWERS) {
		float drawer = fract((up - 0.24) / 0.18) * 0.18;
		dark = mid_near && (abs(rim - 0.032) < 0.5 * line || rim > 0.032 && full.x > 0.6 && up > 0.2 && drawer < line);
		if (mid_near && full.x > 0.6 && up > 0.25 && abs(f.x - full.x * 0.5) < 0.10 && abs(drawer - 0.105) < PX) layer = drawer > 0.105 ? STEEL + 1.0 : OIL;   // the handles
		float hands = full.x > 0.6 ? exp(-pow((f.x - full.x * 0.5) / 0.13, 2.0)) : 0.0;
		d += hands * 0.35;
	} else if (draw == DRAW_TANK) {
		float end = min(f.x, full.x - f.x);
		dark = mid_near && abs(end - 0.12) < 0.5 * line;
		r += exp(-abs(end - 0.12) / 0.03) * 0.2;
		vec2 q = f - vec2(full.x * 0.5, full.y * 0.55);
		if (abs(q.x) < 0.34 && abs(q.y) < 0.11 && mid_near) {
			layer = STEEL + (s2 > 0.5 ? 2.0 : 0.0);
			if (near && word(7.0, q) > 0.5 && s1 + g < 0.72) layer = PAPER + 2.0;
		}
	} else if (draw == DRAW_GRILLE) {
		if (rim < 0.045) body = 36.0;
		else {
			layer = s1 + g > 0.70 ? GRIME : GRILLE;
			uv = f / PIC_M;
		}
	} else if (draw == DRAW_CART) {
		if (full.x > 0.3 && full.y > 0.6) {                       // two posts, a sheet with the writing, a bar on top
			float s = min(f.x, full.x - f.x);
			bool plate = f.y > 0.20 && f.y < 0.62;
			open = s > 0.05 && !plate && full.y - f.y > 0.05;
			dark = mid_near && plate && (abs(s - 0.05) < 0.5 * line || f.y < 0.20 + line);
			if (near && word(5.0, f - vec2(full.x * 0.5, 0.44)) > 0.5 && s1 + g < 0.66) layer = PAPER + 2.0;
		}
	} else if (draw == DRAW_LADDER) {
		if (full.x > 0.2) {
			float s = min(f.x, full.x - f.x);
			float rung = abs(mod(f.y - 0.17, 0.3) - 0.15);
			open = s > 0.05 && rung > 0.03 && full.y - f.y > 0.05;
			uv = vec2(s < 0.05 ? o.x : o.y, s < 0.05 ? o.y : o.x) / PIC_M;
		}
		if (s3 + g > 0.70 && s1 > 0.5) layer = PAPER + 2.0;       // splashes of whitewash
		r = -1.0;
	} else if (draw == DRAW_BOTTLE) {
		float top = full.y - f.y;
		if (!lies && top < 0.16) body = 36.0;
		dark = mid_near && !lies && abs(top - 0.16) < 0.5 * line;
		d += 0.1;
	} else if (draw == DRAW_CAN) {
		// a tin: bare sheet, paint of its colour on the lid and in runs down the side
		float paint = 0.02 + run * 0.16 * step(0.35, run) + s1 * 0.03;
		body = lies || full.y - f.y < paint ? fam : STEEL;
		if (!lies && f.y < line) dark = true;
		if (lies && near && length(f - full * 0.5) > 0.062) body = STEEL + 0.0;
		r = r * 0.8 - 0.05;
	} else if (draw == DRAW_JUNK) {
		float c = fract(seed * 13.0);
		body = c < 0.3 ? 28.0 : (c < 0.5 ? BLACK : (c < 0.65 ? 24.0 : (c < 0.8 ? 32.0 : STEEL)));
		if (c > 0.42 && c < 0.5 && rim > 0.03) layer = GRILLE;
		if (lies && s2 + g > 0.55) layer = LITTER;
		r += 0.14;
		dark = mid_near && !lies && full.y > 0.25 && abs(f.y - full.y * 0.55) < 0.5 * line;                          // bent sheets lie on each other
	} else if (draw == DRAW_RIBS) {
		if (near && mod(f.x, 0.0625) < PX) layer = OIL;
	} else if (draw == DRAW_STAIN) {
		vec2 c = (f - full * 0.5) / (full * 0.5);
		open = !lies || length(c) + (s1 - 0.5) * 0.9 > 0.75;
		layer = s2 + g > 0.55 ? GRIME : OIL;
	} else if (draw == DRAW_BEAM) {
		bool along_x = full.x >= full.y;
		float a = along_x ? f.x : f.y;
		float b = along_x ? full.y - f.y : min(f.x, full.x - f.x);
		float c = along_x ? full.y : full.x;
		if (max(full.x, full.y) > 1.5 && c > 0.15) {
			float joint = abs(fract(a / 6.0 + seed) - 0.5) * 6.0;    // spliced every 6 m with a riveted plate
			dark = mid_near && (abs(joint - 0.22) < 0.5 * line || c > 0.35 && !lies && min(b, c - b) > 0.05 && min(b, c - b) < 0.05 + line);
			if (joint < 0.22) {
				r += 0.10;
				if (near && mod(a, 0.125) < PX && abs(min(b, c - b) - 0.04) < 0.5 * PX) layer = STEEL + 1.0;
			}
		}
		d += lies ? 0.0 : 0.06;
	} else if (draw == DRAW_TRAY) {
		body = STEEL;
		if (s3 + g > 0.42) layer = DUSTY;
		if (s2 + foul * 0.3 + g > 0.66) layer = LITTER;
		if (s1 + foul * 0.4 + g > 0.80) layer = OIL;
	} else if (draw == DRAW_METAL) {
		float shortest = min(full.x, full.y);
		float longest_m = max(full.x, full.y);
		bool wide = full.x >= full.y;
		vec2 q = wide ? f : f.yx;                                 // x along the piece
		vec2 e = wide ? full : full.yx;
		if (shortest > 0.7 && longest_m > 1.3) {
			// ---- big sheet: plates about 1.25 x 2 m, welded or riveted; rust starts at the joints and runs down from them
			vec2 n_pl = max(vec2(1.0), floor(full / vec2(1.25, 2.0) + 0.5));
			vec2 plate = full / n_pl;
			vec2 id = floor(f / plate);
			vec2 in_p = f - id * plate;
			vec2 to = min(in_p, plate - in_p);
			bool edge_x = in_p.x < plate.x * 0.5 ? id.x < 0.5 && !drum : id.x > n_pl.x - 1.5 && !drum;
			bool edge_y = in_p.y < plate.y * 0.5 ? id.y < 0.5 : id.y > n_pl.y - 1.5;
			float jx = edge_x ? 9.0 : to.x;
			float jy = edge_y ? 9.0 : to.y;
			float luck = hash(id + vec2(seed * 41.0, side_no * 17.0)) - 0.5;    // one plate is older than the next
			r += luck * 0.22 + exp(-min(jx, jy) / 0.03) * 0.22;
			d += luck * 0.25;
			pale += (hash(id + vec2(side_no * 23.0, seed * 19.0)) - 0.5) * 0.3;
			if (!lies) {
				float top = full.y - f.y;
				r += exp(-top / 0.30) * 0.30 * smoothstep(0.35, 0.65, run) + (1.0 - smoothstep(0.0, 0.55, up)) * 0.22;
				float under = plate.y - in_p.y;                       // water stands on the joint above and carries rust down
				if (!edge_y || in_p.y < plate.y * 0.5) r += id.y < n_pl.y - 1.5 ? exp(-under / 0.35) * 0.28 * step(0.52, run) : 0.0;
			}
			dark = mid_near && min(jx, jy) < 0.5 * line;
			if (near && !dark && (abs(jx - 0.045) < 0.5 * PX && mod(f.y, 0.125) < PX || abs(jy - 0.045) < 0.5 * PX && mod(f.x, 0.125) < PX)) layer = r > 0.42 ? RUST_DARK : body + 1.0;
		} else if (e.y > 0.12 && e.x > 1.5 && !drum) {
			// ---- a beam or a long narrow plate: rolled edges, now and then a bolted joint
			float flange = min(q.y, e.y - q.y);
			dark = mid_near && e.y > 0.25 && !lies && abs(flange - 0.045) < 0.5 * line;
			float joint = abs(fract(q.x / 5.0 + seed) - 0.5) * 5.0;
			if (e.x > 3.0 && joint < 0.16) {
				r += 0.14;
				if (joint > 0.16 - line && mid_near) dark = true;
				else if (near && mod(q.x, 0.125) < PX && abs(flange - 0.04) < 0.5 * PX) layer = STEEL + 1.0;
			}
		} else if (shortest > 0.25 && !lies && !drum && near) {
			dark = abs(rim - 0.03) < 0.5 * line;                      // a small box: folded edge of its sheet
		}
	} else if (draw == DRAW_CONTAINER) {
		// ---- steel container or scrap skip: ribbed sides, frame of angle iron, doors on the short end; the paint is old and chalky
		float c = fract(seed * 13.0);
		body = c < 0.40 ? 24.0 : (c < 0.72 ? 36.0 : 20.0);
		float top = full.y - f.y;
		float frame = min(min(f.x, full.x - f.x), lies ? min(f.y, top) : 9.0);
		bool rail_bar = !lies && (top < 0.09 || f.y < 0.11);
		bool doors = !lies && n.z > 0.5 && full.y > 1.9 && full.x > 2.0;
		r += lies ? 0.10 : exp(-f.y / 0.28) * 0.42 + exp(-top / 0.22) * 0.30 + smoothstep(0.50, 0.72, run) * exp(-top / 1.1) * 0.40;
		pale += (lies ? 0.1 : smoothstep(0.2, 1.0, f.y / full.y) * 0.12) - (body == 24.0 ? 0.14 : body == 36.0 ? 0.24 : 0.0);   // bleached where the sun gets; green less, or it turns mint, grey less, its pale state is nearly plain
		if (frame > 0.09 && !rail_bar) {
			if (doors) {
				float half_x = abs(f.x - full.x * 0.5);
				float rod = min(abs(half_x - full.x * 0.13), abs(half_x - full.x * 0.35));
				if (half_x < line && mid_near) dark = true;
				else if (rod < 0.022) {
					layer = s1 + g > 0.55 ? RUST_DARK : (abs(f.y - 1.1) < 0.35 + s2 * 0.2 ? STEEL + 1.0 : STEEL + 2.0);
					r -= 0.2;
				} else if (rod < 0.022 + line && mid_near) dark = true;
				else if (abs(f.y - 1.1) < 0.03 && rod < 0.24 && half_x > full.x * 0.05) layer = STEEL + (s3 > 0.5 ? 1.0 : 0.0);      // the handles
				r += exp(-rod / 0.05) * 0.16;
			} else {
				float rib = mod(lies ? f.y : f.x, 0.25);                  // 16 px: outer face, slope in light, recess, slope in shade
				if (cell < 6.0) {
					if (rib < 2.0 * PX) dark = true;
					else if (rib < 8.0 * PX) d += 0.16;
					else if (rib < 10.0 * PX) pale += 0.45;
				}
				r += rib < 8.0 * PX ? 0.05 : 0.0;
			}
		} else if (mid_near && (abs(frame - 0.09) < 0.5 * line || !lies && (abs(top - 0.09) < 0.5 * line || abs(f.y - 0.11) < 0.5 * line))) dark = true;
		else r += 0.10;
	} else if (draw == DRAW_BOARD) {
		// shelf of a rack: dust and litter lie on it, goods rub it bare along the edges; the lips keep chipped paint
		if (lies && n.y > 0.0) {
			layer = body + 2.0;
			if (s3 + g > 0.40) layer = DUSTY;
			if (s2 + foul * 0.3 + g > 0.62) layer = LITTER;
			if (s1 + foul * 0.4 + g > 0.78) layer = OIL;
			if (rim < 0.05 && s1 + g < 0.55) layer = r > 0.2 ? RUST_DARK : STEEL;
		} else if (r > 0.36) layer = r > 0.62 && s3 > 0.5 ? RUST_DARK : body + 3.0;            // never the bright rust: it glows in the torch
	} else if (draw == DRAW_CARTON) {
		// cardboard: a taped lid whose tape hangs down the ends, crushed pale corners, a damp foot, a goods label off the middle
		vec2 c = f - full * 0.5;
		bool end = !lies && full.x < 0.43;
		float torn = s2 + g;
		if (s1 + g + foul * 0.5 > 0.74) layer = body + 3.0;                                   // old damp stains
		if (rim < 0.02 && s3 + g > 0.42) layer = body + 1.0;
		if (!lies && f.y < 0.02 + s1 * 0.09) layer = body + 3.0;
		if (lies || end && full.y - f.y < 0.11) {
			float off = abs(lies ? c.y : c.x);
			if (off < 0.032 && torn < 0.80) layer = PAPER + 2.0;                                 // the tape
			if (lies && off < 0.5 * line * (torn < 0.80 ? 1.0 : 3.0)) dark = true;               // the flaps gape where it came off
		}
		if (end && hash(vec2(seed * 71.0, 4.0)) < 0.65) {
			vec2 q = f - vec2(full.x * (0.30 + 0.4 * hash(vec2(seed * 23.0, 6.0))), full.y * 0.42);
			if (abs(q.x) < 0.055 && abs(q.y) < 0.040 && torn < 0.72) {
				layer = PAPER + (s1 > 0.5 ? 2.0 : 3.0);
				if (near && abs(q.x) < 0.040 && mod(q.y + 0.040, 0.032) < PX && hash(floor(f * PPM)) < 0.75) layer = OIL;   // print, too worn to read
			}
		}
		r = -1.0;
	} else if (draw == DRAW_COIL) {
		// wound copper wire: turn on turn with black gaps between, brown with age, bare only where it was rubbed; two cloth ties
		vec2 c = f - full * 0.5;
		float way = lies ? length(c) : f.y + floor(fract(f.x / full.x + seed) * 3.0) * PX;    // the turns climb round the coil
		float turn = mod(floor(way / line), 3.0);
		float hole = lies ? length(c) / (full.x * 0.5) : 1.0;
		if (s3 + g > 0.66 && turn > 1.5) layer = body + 1.0;
		if (s2 + g > 0.76) layer = body + 3.0;
		if (mid_near && turn < 0.5) dark = true;
		float tie = lies ? abs(c.x) : abs(abs(fract(f.x / full.x + 0.13) - 0.5) - 0.25) * full.x;
		if (tie < 0.016) {
			layer = PAPER + 2.0;
			dark = false;
		}
		if (hole < 0.42) {
			layer = OIL;
			dark = true;
		}
		r = -1.0;
	} else if (draw == DRAW_BEARING) {
		// ball bearing in old grease: outer ring, black cage with the balls showing, inner ring, bore
		vec2 c = f - full * 0.5;
		float rr = length(c) / (full.x * 0.5);
		if (lies) {
			if (rr < 0.30) layer = OIL;
			else if (rr < 0.52) layer = s1 + g > 0.45 ? BLACK + 1.0 : STEEL;
			else if (rr < 0.76) layer = fract(atan(c.y, c.x) / 6.283 * 8.0 + seed) < 0.45 ? STEEL + 1.0 : OIL;
			else layer = s1 + g > 0.45 ? BLACK + 1.0 : STEEL;
			if (rr > 0.52 && s2 + g > 0.66) layer = GRIME;                                       // grease and dust over it
		} else {
			layer = f.y > full.y - PX && s1 + g > 0.4 ? STEEL + 1.0 : (s2 + g > 0.5 ? BLACK + 2.0 : BLACK + 1.0);
			dark = f.y < line;
		}
		r = r * 0.8;
	}

	if (open) discard;
	if (layer < 0.0) {
		layer = body;
		if (pale > 0.74) layer = body + 1.0;
		if (d > 0.34) layer = body + 2.0;
		if (r > 0.36) layer = body + 3.0;
		if (r > 0.56) layer = RUST;
		if (r > 0.78) layer = RUST_DARK;
		if (d > 0.86 && r < 0.56) layer = OIL;
	} else if (r > 0.70 && draw != DRAW_WHEEL && draw != DRAW_TREAD) layer = RUST_DARK;
	if (dark) layer = r > 0.42 ? RUST_DARK : OIL;

	uv = (floor(uv * 256.0 / cell) + 0.5) * cell / 256.0;
	ALBEDO = textureLod(pics, vec3(uv, layer), lod).rgb;
	ROUGHNESS = layer == OIL ? 0.72 : 0.88;
	METALLIC = 0.0;
	SPECULAR = 0.18;
}
