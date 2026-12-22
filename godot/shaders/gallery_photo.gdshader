// The foreman's gallery of depot 6, its stairs, crane ladder and glass booth, from photos (#608, #648). One shader for the whole object:
// every face knows what it is (UV.x = place in data/gallery_photo.json "kinds"), its box's seed (UV.y) and where on it a point lies
// (CUSTOM0 = metres from its lower left corner, width, height). Each surface has its picture in several states of wear; stains laid out
// over the WHOLE gallery by position pick one state per hard pixel, so nothing big repeats and every pixel stays a palette colour.
//   deck    steel grating in panels: oil and rubbed bars along the line people walk, rust off it. Its CUSTOM0 is the WHOLE walkway
//           (metres from its corner, length along x and z) and UV.y how far that line lies off its middle
//   handrail, pipe, upright, toe   pipe railing (#896): the handrail rubbed to pale steel, old green paint, rust at welds and feet.
//           CUSTOM0 of a pipe = metres round it from its underside, metres along it, radius, length
//   paint   green oil paint on sheet steel: flaked down to rust and steel, hands beside the doors, dirt from the floor
// Pictures: tools/bake_photo_gallery.py. Numbers: data/gallery_photo.json "wear".
shader_type spatial;

const float PPM = 64.0;    // texels per metre
const float PIC_M = 4.0;   // one picture of the array
const float PX = 1.0 / 64.0;

const int KIND_DECK = 0;
const int KIND_TREAD = 1;
const int KIND_HANDRAIL = 2;
const int KIND_POST = 3;
const int KIND_PAINT = 4;
const int KIND_FRAME = 5;
const int KIND_ROOF = 6;
const int KIND_CABINET = 7;
const int KIND_WOOD = 8;
const int KIND_WOOD_DARK = 9;
const int KIND_PAPER = 10;
const int KIND_LADDER = 11;
const int KIND_LOCKER = 12;    // green lockers and cupboards of the workshops' service rooms (#606)
const int KIND_PIPE = 13;      // the lower pipe of a railing (#896)
const int KIND_UPRIGHT = 14;
const int KIND_TOE = 15;

// first layer of each file; + 0..3 = its four states
const float STEEL = 0.0;       // base, pale (rubbed), dirty, rusting through
const float BLACK = 4.0;       // the same, blacker steel
const float RUST = 8.0;
const float RUST_DARK = 9.0;
const float GRIME = 10.0;
const float OIL = 11.0;
const float GRATE = 12.0;      // rubbed, plain, oily, rusty
const float CABINET = 16.0;    // base, pale, dirty, chipped
const float WOOD = 20.0;       // veneer, worn, dirty, dusty
const float PAPER = 24.0;      // four sheets
const float GREEN = 28.0;      // dark green enamel on sheet steel: base, pale, dirty, rusting through

uniform sampler2DArray pics : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D paint[3] : source_color, filter_nearest_mipmap, repeat_enable;       // hall_paint: clean, worn, dirty (8 m)
uniform sampler2D masks : filter_linear_mipmap, repeat_enable;       // wall_masks.png: R stains, G water runs, B grain
uniform sampler2D hall_masks : filter_linear_mipmap, repeat_enable;  // hall_masks.png: R peeling
uniform vec4 booth = vec4(-68.0, 70.3, -58.0, 74.7);  // x0, z0, x1, z1
uniform float floor_y = 4.0;       // the deck
uniform vec2 door = vec2(72.3, 0.45);  // z of the middle of both doors, half width
uniform float panel_x = 1.25;      // size of one grating panel (m): whole rods and bars
uniform float panel_z = 2.5;
uniform float walk_half = 0.75;    // half width of the trodden line
uniform float rust = 1.0;          // more = rustier
uniform float deck_oil = 0.62;       // how much dirt it takes before a bit of the deck or a tread turns oily: more = cleaner, lighter
uniform float deck_rust = 0.52;      // the same for rust on the deck and the treads
uniform float peel = 0.30;         // share of the booth's paint that is gone
uniform float sheet_m = 2.5;       // sheets of the booth's walls
uniform float far_calm = 1.25;     // hard pixels grow with distance: 1 = one screen pixel, more = calmer
uniform vec2 bars_fade = vec2(0.6, 2.0);    // the grating's bars fade out between these sizes: log2 of texels per screen pixel
uniform vec2 rods_fade = vec2(1.4, 3.0);    // its cross rods
uniform vec2 frame_fade = vec2(1.6, 4.0);   // the flat bars round its panels
uniform float far_light = 1.2;      // and there it is this much lighter than its picture's average: small bright bars give more light than the average colour of the file
uniform float ragged = 0.4;        // how much the grain breaks up the edges

varying vec3 at;
varying vec3 n;
varying vec4 face;
varying flat vec2 what;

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
float runs(vec2 p) {
	return 0.55 * textureLod(masks, vec2(p.x / 4.3, p.y / 11.0), 0.0).g + 0.45 * textureLod(masks, vec2(p.x / 1.7 + 0.3, p.y / 7.0 + 0.4), 0.0).g;
}
float flakes(vec2 p) {
	return 0.6 * textureLod(hall_masks, p / 2.3, 0.0).r + 0.4 * textureLod(hall_masks, vec2(p.y, -p.x) / 5.1 + 0.21, 0.0).r;
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	n = normalize(mat3(MODEL_MATRIX) * NORMAL);
	face = CUSTOM0;
	what = UV;
}

void fragment() {
	int kind = int(what.x + 0.5);
	float seed = what.y;
	bool lies = abs(n.y) > 0.7;
	bool faces_x = !lies && abs(n.x) > 0.5;
	bool piped = kind == KIND_HANDRAIL || kind == KIND_PIPE || kind == KIND_UPRIGHT;
	vec2 p = piped ? face.xy : lies ? at.xz : vec2(faces_x ? at.z : at.x, at.y);
	vec2 dx = dFdx(p) * PPM;
	vec2 dy = dFdy(p) * PPM;
	float longest = max(length(dx), length(dy));
	float size = clamp(sqrt(abs(dx.x * dy.y - dx.y * dy.x)), longest / 4.0, longest) * far_calm;
	float lod = clamp(floor(log2(max(size, 1.0)) + 0.5), 0.0, 5.0);
	float cell = exp2(lod);
	vec2 w = (floor(p * PPM / cell) + 0.5) * cell / PPM;
	vec2 f = clamp(face.xy + (w - p), vec2(0.0), face.zw);        // the same hard pixel, on the face
	if (kind == KIND_LADDER) f = face.xy;                         // may be turned: its face does not run along the map's axes
	vec2 o = w + (lies ? vec2(0.0) : (faces_x ? vec2(40.0, 0.0) : vec2(n.z > 0.0 ? 13.0 : 0.0, 0.0)));   // other sides, other stains
	if (piped) o = w + vec2(seed * 37.0, seed * 53.0);            // every stretch of pipe has its own
	float g = (textureLod(masks, (piped ? o : w) * PPM / 512.0, 0.0).b - 0.5) * ragged / cell;
	float s1 = stains(o, 3.9, 1.0);
	float s2 = stains(o, 8.7, 5.0);
	float s3 = stains(o, 6.1, 9.0);
	float run = runs(o);
	float rim = min(min(f.x, face.z - f.x), min(f.y, face.w - f.y));   // m to the nearest edge of the face
	float side = min(f.x, face.z - f.x);
	bool near = cell < 3.0;
	float line = max(PX, cell * PX);                              // one hard pixel

	vec2 uv = w / PIC_M;
	float layer = STEEL;
	float under = -1.0;                                           // grating: the layer whose average it fades to far away
	vec2 uv_bars = uv;
	int coat = -1;                                                // 0..2 = a picture of the green paint instead of a layer

	if (kind == KIND_DECK && lies || kind == KIND_TREAD && lies) {
		// ---- steel grating: bars along the walk, rods across
		vec2 q;                                                   // x along the bars, y across them
		vec2 full;                                                // size of the panel
		vec2 id;
		float fine = min(cell, 2.0);                              // bars are 4 texels apart: coarser pixels cannot show them, so they fade instead (below)
		vec2 to_fine = (floor(p * PPM / fine) + 0.5) * fine / PPM - w;
		float off_line = 9.0;                                     // m from the edge of the trodden line
		if (kind == KIND_DECK) {
			q = face.xy + (w - p);
			bool along_x = face.z >= face.w;
			float broad = along_x ? face.w : face.z;
			off_line = abs((along_x ? q.y : q.x) - broad * 0.5 - what.y) - min(walk_half, broad * 0.3);
			full = vec2(panel_x, panel_z);                        // a narrow walkway: whole panels across it, no strip left over
			if (!along_x) full.x = broad / max(1.0, floor(broad / panel_x + 0.5));
			else if (broad < 4.0) full.y = broad / max(1.0, floor(broad / panel_z + 0.5));
			id = floor(q / full);
			q -= id * full;
			id += floor((p - face.xy - vec2(booth.x, 0.0)) / vec2(panel_x, panel_z) + 0.5);
		} else {                                                  // a tread is one panel; its bars lie along it
			q = (floor(face.xy * PPM / cell) + 0.5) * cell / PPM;
			to_fine = (floor(face.xy * PPM / fine) + 0.5) * fine / PPM - q;
			full = face.zw;
			if (full.y > full.x) {
				q = q.yx;
				to_fine = to_fine.yx;
				full = full.yx;
			}
			id = vec2(floor(seed * 97.0), 3.0);
		}
		vec2 shift = vec2(floor(hash(id + 3.0) * 64.0) * 4.0, floor(hash(id + 11.0) * 16.0) * 16.0) / 256.0;
		uv = q.yx / PIC_M + shift;
		uv_bars = uv + to_fine.yx / PIC_M;
		vec2 qf = q + to_fine;
		float edge = min(min(abs(qf.x), abs(full.x - qf.x)), min(abs(qf.y), abs(full.y - qf.y)));
		float luck = hash(id + 23.0) - 0.5;                       // some panels are older than others
		bool inside = at.x > booth.x && at.x < booth.z && at.z > booth.y && at.z < booth.w && abs(at.y - floor_y) < 0.5;
		float walk = 1.0 - smoothstep(-0.35, 0.55, off_line + (s2 - 0.5) * 1.1);
		if (kind == KIND_TREAD) walk = 1.0 - smoothstep(0.25, 0.65, abs(q.x - full.x * 0.5) + (s2 - 0.5) * 0.4);
		if (n.y < 0.0) {                                          // from below: dark, rusting, the panels lie on beams
			float r = (s1 - 0.5) * 1.1 + luck * 0.5 + g;
			layer = GRATE + (r * rust > 0.22 ? 3.0 : (s3 + g > 0.45 ? 2.0 : 1.0));
			under = layer;
			if (edge < 0.06) layer = r > 0.1 ? RUST_DARK : BLACK + 2.0;
		} else {
			float oily = walk * 0.55 + (s1 - 0.5) * 1.0 + luck * 0.35 + (inside ? 0.12 : 0.0) + g;
			float rubbed = walk * 0.62 + (s3 - 0.5) * 0.9 - luck * 0.3 + g;
			float rusty = (1.0 - walk) * 0.42 + (stains(o + 31.0, 5.2, 3.0) - 0.5) * 1.2 + luck * 0.6 - (inside ? 0.25 : 0.0) + g;
			layer = GRATE + 1.0;
			if (rubbed > 0.55) layer = GRATE;
			if (rusty * rust > deck_rust) layer = GRATE + 3.0;
			if (oily > deck_oil) layer = GRATE + 2.0;
			if (oily > deck_oil + 0.36) layer = OIL;                  // clogged: holes full of dirt
			under = layer;
			// the flat bar round a panel, a dark gap to the next one
			if (edge < 3.0 * PX) layer = oily > deck_oil - 0.07 ? BLACK + 2.0 : (rusty * rust > deck_rust - 0.07 ? RUST_DARK : (walk > 0.5 ? STEEL + 1.0 : STEEL));
			if (edge < PX && kind == KIND_DECK && near) layer = OIL;
		}
	} else if (piped) {
		// ---- pipe railing: old green paint, gone where hands slide along the handrail, rust where a pipe is welded and at the foot
		float ends = min(face.y, face.w - face.y);
		float fresh = stains(o, 0.9, 3.0);
		float r = exp(-ends / 0.05) * 0.42 + (s1 - 0.5) * 0.8 + (fresh - 0.5) * 0.5 + 0.06 + g;
		float bare = flakes(o * 1.7) + (s2 - 0.5) * 0.5 + exp(-ends / 0.06) * 0.15 + g * 0.5;
		float hands = -1.0;
		if (kind == KIND_HANDRAIL) {
			hands = n.y * 0.42 + (s1 - 0.5) * 0.55 + (fresh - 0.5) * 0.35 + 0.16 + g;
			r -= 0.16 + max(n.y, 0.0) * 0.22;
		} else if (kind == KIND_UPRIGHT) {
			r += exp(-face.y / 0.10) * 0.55 + exp(-abs(face.y - 0.55) / 0.04) * 0.22;    // water stands at its foot; the middle pipe is welded on
			hands = (1.0 - (face.w - face.y) / 0.28) * 0.35 + (s1 - 0.5) * 0.5;
		}
		layer = GREEN + (s3 + g > 0.50 ? 2.0 : 0.0);
		if (bare > 0.58) layer = bare > 0.68 ? STEEL + 2.0 : RUST_DARK;
		if (r * rust > 0.34) layer = GREEN + 3.0;
		if (hands > 0.12) layer = STEEL + (hands > 0.24 ? 1.0 : 0.0);
		if (r * rust > 0.50) layer = RUST_DARK;
		if (r * rust > 0.78) layer = RUST;
		uv += vec2(seed, fract(seed * 7.0));
	} else if (kind == KIND_TOE) {
		// ---- toe plate: boots scrape it, dirt and rust along the deck
		float r = (1.0 - f.y / 0.07) * 0.45 + (s1 - 0.5) * 0.9 + exp(-side / 0.02) * 0.2 + g;
		layer = GREEN + (s2 + g > 0.42 ? 2.0 : 0.0);
		if (s3 + g > 0.60 && f.y > 0.03) layer = STEEL + (s3 > 0.72 ? 1.0 : 2.0);
		if (r * rust > 0.30) layer = GREEN + 3.0;
		if (r * rust > 0.46) layer = RUST_DARK;
		if (r * rust > 0.74) layer = RUST;
		uv += vec2(seed, fract(seed * 7.0));
	} else if (kind == KIND_PAINT) {
		// ---- green oil paint on sheet steel
		float up = w.y - floor_y;
		float below = face.w - f.y;
		float to_door = abs(at.z - door.x) - door.y;               // m from the door gap (short walls)
		bool short_wall = faces_x || (abs(n.z) > 0.5 && min(abs(at.x - booth.x), abs(at.x - booth.z)) < 0.25);
		float hands = short_wall ? smoothstep(0.55, 0.0, to_door + (s1 - 0.5) * 0.4) * exp(-pow((up - 1.15) / 0.42, 2.0)) : 0.0;
		float low = 1.0 - up / 0.55;
		float sheet = faces_x ? 9.0 : abs(fract((w.x - booth.x) / sheet_m + 0.5) - 0.5) * sheet_m;
		float luck = stains(o + 71.0, 11.0, 2.0) - 0.5;
		vec2 a = o * vec2(1.0, 0.9);
		float base = luck * 0.7 + smoothstep(0.0, 1.0, low) * 0.20 + exp(-rim / 0.03) * 0.30 + exp(-sheet / 0.04) * 0.16 + hands * 0.10 - (1.0 - peel) + 0.02;
		float bare = flakes(a) + base + g * 0.5;
		float above = flakes(a + vec2(0.0, 1.5 * PX)) + base + g * 0.5;
		float grime = max(max(low * 1.8 + (s1 - 0.5) * 2.0, hands * 2.4 + (s2 - 0.5) * 0.8), (s2 - 0.45) * 2.4);
		grime = max(grime, smoothstep(0.58, 0.72, run) * (1.3 - below / (0.35 + s1)) * 1.3);   // water that ran down from the glass
		grime = max(grime, up > 1.9 ? (up - 1.9) * 1.6 + (s3 - 0.5) * 2.0 : 0.0);             // smoke under the roof
		if (lies) grime = 1.2 + (s1 - 0.5) * 1.6;
		coat = int(clamp(floor(grime + 0.95 + g), 0.0, 2.0));
		if (bare > 0.0) {
			coat = -1;
			layer = bare < 0.05 ? RUST_DARK : (bare < 0.13 ? RUST : (s1 + g > 0.55 ? STEEL + 3.0 : STEEL + 2.0));
			if (above <= 0.0 && near) layer = OIL;                // shadow of the paint's thick edge
			if (hands > 0.35 && bare > 0.05) layer = STEEL + 1.0;  // rubbed clean by hands
		} else if (sheet < 0.5 * line && !lies && cell < 5.0) {
			coat = -1;
			layer = s2 > 0.55 ? RUST_DARK : OIL;                  // the joint of two sheets
		}
	} else if (kind == KIND_ROOF) {
		float joint = abs(fract((w.x - booth.x) / panel_x) - 0.5) * panel_x;
		float r = exp(-joint / 0.10) * 0.40 + (s1 - 0.35) * 0.85 + exp(-rim / 0.05) * 0.18 + g;
		layer = BLACK + 1.0;
		if (n.y > 0.0) {
			if (s2 + g > 0.45) layer = STEEL + 2.0;
			if (r * rust > 0.52) layer = STEEL + 3.0;
			if (r * rust > 0.68) layer = RUST_DARK;
		} else {                                                  // the ceiling: smoke, a little rust along the joints
			layer = STEEL;
			if (s2 + g > 0.40) layer = STEEL + 2.0;
			if (s3 + g > 0.72) layer = OIL;
			if (r * rust > 0.66) layer = STEEL + 3.0;
			if (r * rust > 0.84) layer = RUST_DARK;
		}
		if (joint < 0.5 * line && cell < 5.0) layer = OIL;
		uv += vec2(hash(vec2(floor((w.x - booth.x) / panel_x + 0.5), 4.0)), 0.0);
	} else if (kind == KIND_CABINET) {
		// ---- grey sheet cupboard: two doors, slots, a handle, dirt from hands and from the floor
		g *= 0.5;                                                  // sheet stains in patches, not in speckles
		bool front = !lies && face.z > 0.6;
		float mid = abs(f.x - face.z * 0.5);
		float low = 1.0 - f.y / 0.30;
		float hands = front ? exp(-pow(mid / 0.16, 2.0) - pow((f.y - 1.0) / 0.22, 2.0)) : 0.0;
		float d = max(low * 0.9, hands * 0.9) + (s1 - 0.5) * 1.1 + (run - 0.5) * 0.7 + g;
		float chip = flakes(o * 1.3 + seed * 7.0) + exp(-rim / 0.02) * 0.22 + max(low, 0.0) * 0.12 + hands * 0.05 + g * 0.5;
		layer = CABINET + (s2 + g > 0.70 ? 1.0 : (s3 + g > 0.62 ? 3.0 : 0.0));
		if (d > 0.42 || lies && s1 + g > 0.35) layer = CABINET + 2.0;
		if (chip > 0.80) layer = chip > 0.87 ? STEEL + 2.0 : RUST_DARK;
		if (front && cell < 5.0) {
			bool slot = abs(mid - face.z * 0.25) < 0.10 && (abs(face.w - f.y - 0.20) < 0.5 * PX || abs(face.w - f.y - 0.25) < 0.5 * PX || abs(face.w - f.y - 0.30) < 0.5 * PX);
			if (mid < 0.5 * line || abs(rim - 0.047) < 0.5 * line || slot && near) layer = OIL;
			if (near && abs(f.x - face.z * 0.5 - 0.055) < PX && abs(f.y - 1.0) < 0.06) layer = abs(f.y - 1.0) < 0.045 ? STEEL + 1.0 : OIL;
		}
		uv += vec2(seed, fract(seed * 7.0));
	} else if (kind == KIND_LOCKER) {
		// ---- dark green lockers: whole sheets, so they read as furniture in front of the flaking wall; rust only at the foot and edges
		g *= 0.5;
		bool front = !lies && face.w > 1.0 && face.z > 0.3;
		float mid = abs(f.x - face.z * 0.5);
		float low = 1.0 - f.y / 0.22;
		float hands = front ? exp(-pow((mid - 0.10) / 0.12, 2.0) - pow((f.y - 1.0) / 0.25, 2.0)) : 0.0;
		float d = max(low * 0.8, 0.0) + (s1 - 0.5) * 0.9 + (run - 0.5) * 0.4 + g;
		float r = max(low, 0.0) * 0.55 + exp(-rim / 0.03) * 0.22 + (s2 - 0.5) * 0.9 + g;
		layer = GREEN + (s3 + hands * 0.5 + g > 0.62 ? 1.0 : 0.0);
		if (d > 0.50) layer = GREEN + 2.0;
		if (r > 0.48) layer = GREEN + 3.0;
		if (front && cell < 5.0) {
			float high = face.w - f.y;
			bool slot = mid < 0.09 && (abs(high - 0.20) < 0.5 * PX || abs(high - 0.25) < 0.5 * PX || abs(high - 0.30) < 0.5 * PX);
			if (side < line || high < line || slot && near || face.z > 0.7 && mid < 0.5 * line) layer = OIL;
			if (near && abs(mid - 0.12) < PX && f.x > face.z * 0.5 && abs(f.y - 1.0) < 0.06) layer = abs(f.y - 1.0) < 0.045 ? STEEL + 1.0 : OIL;
		}
		uv += vec2(seed, fract(seed * 7.0));
	} else if (kind == KIND_WOOD || kind == KIND_WOOD_DARK) {
		// ---- brown veneer: worn edges, trodden feet, a dusty top with rings and stains
		if (face.z > face.w) uv = uv.yx;                          // the grain runs along the board
		float worn = exp(-rim / 0.02) * 0.45 + s1 * 0.8 + g;
		float d = (s2 - 0.5) * 1.1 + (kind == KIND_WOOD_DARK ? 0.22 : 0.0) + (lies ? 0.0 : (1.0 - f.y / 0.20) * 0.35) + g;
		layer = WOOD;
		if (lies && n.y > 0.0) layer = WOOD + (s3 + g > 0.45 ? 3.0 : 1.0);
		if (d > 0.22) layer = WOOD + 2.0;
		if (worn > 0.86) layer = WOOD + 1.0;
		if (!lies && face.z > 1.5 && face.w > 0.5 && cell < 5.0) {       // the plan chest: wide shallow drawers
			float drawer = face.w / 6.0;
			float in_d = mod(f.y, drawer);
			if (in_d < line || side < line) layer = OIL;
			else if (near && abs(abs(f.x - face.z * 0.5) - face.z * 0.27) < 0.05 && abs(in_d - drawer * 0.55) < PX) layer = in_d < drawer * 0.55 ? OIL : STEEL + 1.0;
		}
		uv += vec2(seed, fract(seed * 5.0));
	} else if (kind == KIND_PAPER) {
		layer = PAPER + floor(seed * 3.99);
		uv = f / PIC_M + vec2(seed, fract(seed * 9.0));
		float d = exp(-rim / 0.02) * 0.35 + s1 * 0.7 + g;
		if (d > 0.62) layer = PAPER + 2.0;
		if (near && abs(f.x - face.z * (0.42 + 0.2 * seed)) < 0.5 * PX) layer = PAPER + 2.0;    // a fold
		if (f.x + f.y < 0.05 + 0.05 * seed && near) layer = GRIME;                              // a torn corner
	} else {
		// ---- plain steel: posts, mullions, door posts, ladder, edges of the deck and of the treads
		float ends = kind == KIND_POST ? f.y / 0.55 : f.y / 0.18;
		float top = face.w - f.y;
		float r = max((1.0 - ends) * 0.55, (1.0 - top / 0.12) * 0.30) + (s1 - 0.5) * 0.95 + (run - 0.5) * 0.45 + exp(-side / 0.015) * 0.10 + g;
		float d = (1.0 - f.y / 0.9) * 0.35 + (s2 - 0.5) * 1.0 + g;
		float family = kind == KIND_FRAME || kind == KIND_LADDER ? BLACK : STEEL;
		if (kind == KIND_DECK || kind == KIND_TREAD) r = (s1 - 0.5) * 1.0 + exp(-f.y / 0.03) * 0.35 + 0.12 + g;
		r *= rust;
		layer = family + (s3 + g > 0.66 ? 1.0 : 0.0);
		if (d > 0.30) layer = family + 2.0;
		if (r > 0.40) layer = family + 3.0;
		if (r > 0.58) layer = RUST;
		if (r > 0.80) layer = RUST_DARK;
		if (kind == KIND_LADDER) {
			bool rung = face.z > 0.3 && face.w < 0.1 || face.w > 0.3 && face.w < 0.6;
			float middle = abs(face.x - face.z * 0.5);
			if (rung) layer = middle < 0.13 + (s1 - 0.5) * 0.1 ? STEEL + 1.0 : (s1 > 0.4 ? RUST_DARK : BLACK + 2.0);
		}
		if (kind == KIND_FRAME && !lies && abs(f.y - 1.15) < 0.30 + (s1 - 0.5) * 0.3 && face.w > 1.9 && s2 + g > 0.3) layer = STEEL + 1.0;   // door posts, where hands hold on
		if (kind == KIND_TREAD && abs(f.x - face.z * 0.5) < 0.45 && f.y > 0.03 && r < 0.45 && s3 + g > 0.45) layer = STEEL + 1.0;                              // the nose of a step
		if (kind == KIND_DECK && abs(fract((w.x - booth.x) / sheet_m) - 0.5) * sheet_m < 0.5 * line && cell < 5.0) layer = OIL;
		uv += vec2(seed, fract(seed * 7.0));
	}

	vec3 c;
	if (coat >= 0) {
		vec2 u2 = vec2(o.x, -w.y) * PPM / 512.0;
		c = coat == 0 ? textureLod(paint[0], u2, lod).rgb : (coat == 1 ? textureLod(paint[1], u2, lod).rgb : textureLod(paint[2], u2, lod).rgb);
	} else {
		if (layer < GRATE || layer >= CABINET) uv = (floor(uv * 256.0 / cell) + 0.5) * cell / 256.0;
		c = textureLod(pics, vec3(uv, layer), lod).rgb;
		if (under >= 0.0) {
			// Far away the grating calms down to its own average colour: first the bars, then the rods, then the frames of the panels.
			// By how small they are on the screen, slowly and without steps, so no line runs ahead of the player and nothing sparkles.
			float far = log2(max(size, 1.0));
			vec3 bars = textureLod(pics, vec3(uv_bars, under), min(lod, 1.0)).rgb;
			vec3 rods = textureLod(pics, vec3(uv_bars, under), 2.0).rgb * far_light;
			vec3 calm = textureLod(pics, vec3(uv_bars, under), 4.0).rgb * far_light;
			vec3 grating = mix(mix(bars, rods, smoothstep(bars_fade.x, bars_fade.y, far)), calm, smoothstep(rods_fade.x, rods_fade.y, far));
			c = layer == under ? grating : mix(c, grating, smoothstep(frame_fade.x, frame_fade.y, far));
		}
	}
	ALBEDO = c;
	ROUGHNESS = coat >= 0 ? 0.82 : 0.88;
	METALLIC = 0.0;
	SPECULAR = 0.18;
}
