// Depot 6 rolling stock from photos (#699; before: code-painted wear #562). One shader for all of it, wagons and
// locomotives: every vehicle is its own mesh, so everything is laid out in ITS frame: +z along the
// vehicle, y up from the rail head, x across. Pictures (tools/bake_photo_rolling.py, 4 m each, 64 px/m) show the same paint in four
// states: base, pale, dirty, peeling; plus rust, dark rust, grime, oil. The shader picks one of them per hard pixel, so every pixel
// stays a palette colour and there are no soft gradients. Where:
//   sides and ends  rust from the bottom sill, under and beside seams, straps and rivets; water runs down from the roof edge; paint
//                   peels round the rust; sun-bleached areas higher up. Boards or sheets each start elsewhere in the picture: no repeat.
//   roof            soot and rust along the sheet joints
//   running gear    brake dust, rust and oil
//   sliding door    (#705, geometry in depot6_box_door.gd; UV2.y says which part) a ribbed steel leaf: rust runs down the valleys from the
//                   rail, grime at the guide shoes, bare steel round the lever; rollers, rails and lever are rusty steel
//   real shapes     (covered wagon, coach, open wagon, drawn by depot6_wagon_pen.gd) UV2.y says what a face is: 3 frame profile, 4 roof sheet, 5 running gear,
//                   6 the dark behind a hole, 7 bare planks, 8 a round face, 9 a window of the coach, 10 scrap in the open wagon; COLOR carries extra dirt, rivet flanges and worn edges
// The vehicle's place in the map seeds everything, so two wagons of one type never look the same. Numbers: data/rolling_photo.json.
shader_type spatial;

const float TEXELS = 64.0;
const float PIC_M = 4.0;
const int BASE = 0;
const int PALE = 1;
const int DIRTY = 2;
const int PEEL = 3;
const float RUST = 24.0;
const float RUST_DARK = 25.0;
const float GRIME = 26.0;
const float OIL = 27.0;

uniform sampler2DArray pics : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D masks : filter_linear_mipmap, repeat_enable;  // R stains, G streaks, B grain; each value equally common
uniform sampler2D marks : source_color, filter_nearest_mipmap, repeat_disable;  // graffiti, numbers, door lines on the model's UVs
uniform bool has_marks = false;
uniform bool marks_clean = false;  // a number plate: somebody wipes it, so no rust or peeling over the digits
uniform float paint = -1.0;        // paint family 0..5; -1 = each point says it itself (UV2.x)
// the vehicle (m, above the rail head)
uniform float body_half = 6.0;     // half length of the body
uniform float body_floor = 1.3;    // the sill
uniform float body_eave = 4.2;     // where the roof starts
uniform float body_eave2 = 4.2;    // a second, higher roof edge (the cab of the shunter)
uniform float cab_z0 = 0.0;        // z0 < z1: between them stands a cab that is tall from the footplate up (depot6_tgm.gd): its soot and its
uniform float cab_z1 = 0.0;        //   water come from body_eave2 all the way down, not from the edge of the lower hood next to it
uniform float smooth_sheets = 0.0; // > 0: one smooth welded body: no joints and no rows of rivets are painted on it
uniform float board_m = 0.0;       // height of a board, 0 = steel sheets
uniform float post_m = 1.5;        // steel straps on boards / joints between sheets every so many metres
uniform float stake_w = 0.0;       // steel sheets between stakes this wide (m), 0 = the sheets just meet
uniform float post_from = 0.0;     // > 0: the vehicle has REAL posts (depot6_box_wagon.gd): the first so far from the middle, then every post_m; none is painted
uniform float end_post = 0.0;      // the two real posts of an end wall at x = +-this
uniform float roof_sheet = 0.0;    // > 0: the REAL seams of the roof (or of the open wagon's floor) stand every so many metres; none is painted
uniform float no_welds = 0.0;      // > 0: the sheets between real posts have a real relief, no weld is painted across them
uniform vec4 windows = vec4(0.0);  // the coach (depot6_coach.gd): step of the windows along the side, half width, foot, head (m); 0 = no real windows
uniform sampler2D panes : source_color, filter_nearest_mipmap, repeat_disable;  // what stands behind the glass
uniform float door_half = 0.0;     // no straps across the door in the middle
uniform float door_post = 0.0;     // width of the steel posts beside the door, 0 = none
// the sliding door (depot6_box_door.gd sets the places, all in the vehicle's frame, m)
uniform sampler2D marks2 : source_color, filter_nearest_mipmap, repeat_disable;  // lettering of the leaf on the +x side
uniform vec4 door_box = vec4(0.0); // the leaf: z0, y0, z1, y1
uniform vec3 door_rail = vec3(0.0);  // the top rail: z0, z1, y of its underside
uniform vec2 door_lever = vec2(0.0); // z, y
uniform float door_shoe = 0.7;     // rollers and guide shoes at z = +-this
uniform float rib_m = 0.1875;      // one rib of the leaf (12 hard pixels)
uniform float rib_tilt = 0.7;      // how steep the flanks of a rib take the light
uniform float band_y = 1.33;       // the flat band across the leaf, above its foot
uniform float rail_rust = 0.9;     // rust the rail lets down on the leaf and the side
// wear
uniform float age = 1.0;           // more = rustier
uniform float sill_m = 0.7;        // how high the rust climbs from the sill
uniform float seam_rust = 0.8;
uniform float run_amount = 0.9;    // water runs under the roof edge
uniform float peel_share = 0.30;
uniform float pale_share = 0.34;
uniform float dirt_share = 0.30;
uniform float ragged = 0.5;        // how much grain breaks up the edges
uniform float stretch = 0.5;        // some metres of a side are washed out, others filthy (#705): 0 = even all along
uniform float eave_soot = 0.45;    // m of soot under the roof edge
uniform float barrel_r = 0.0;       // > 0: the body is a lying barrel of this radius (tank wagon): the wear lies on it unrolled, body_eave = body_floor + half its girth
uniform float barrel_y = 0.0;      // height of its axis
uniform float marks_fresh = 0.0;   // > 0: what the marks show (oil, rust runs) came after the rust and the peeling; oily points (COLOR.r) do not rust
uniform float bare_planks = 0.0;   // > 0: this vehicle has unpainted planks instead of painted boards and faded white instead of yellow (layers after OIL)
uniform float far_calm = 1.0;      // hard pixels grow with distance: 1 = one screen pixel, more = calmer

varying vec3 at;
varying vec3 n;
varying flat vec2 fam;
varying flat float seed;
varying vec3 tone;                 // extra dirt, across a riveted flange (0 = none), worn to steel; 0 on meshes without COLOR

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

// Stain shapes at two sizes and angles, every value 0..1 about equally common.
float stains(vec2 p, float k, float s) {
	vec2 q = vec2(p.x * 0.819 + p.y * 0.574, p.y * 0.819 - p.x * 0.574);
	float v = 0.6 * textureLod(masks, p / (9.0 * k) + vec2(s * 0.37, seed * 3.1), 0.0).r + 0.4 * textureLod(masks, q / (3.7 * k) + vec2(seed * 5.3, s * 0.71), 0.0).r;
	v = clamp((v - 0.1) / 0.8, 0.0, 1.0);
	return v * v * (3.0 - 2.0 * v);
}

float streaks(vec2 p) {
	return 0.55 * textureLod(masks, vec2(p.x / 4.3 + seed * 5.7, p.y / 11.0), 0.0).g + 0.45 * textureLod(masks, vec2(p.x / 1.7 + seed * 2.9, p.y / 7.0 + 0.4), 0.0).g;
}

// Rust coming down from the top rail of the door, 0..1, at z, y (m).
float from_rail(vec2 zy, float run) {
	if (zy.x < door_rail.x || zy.x > door_rail.y || zy.y > door_rail.z) return 0.0;
	float reach = 0.25 + 1.5 * textureLod(masks, vec2(zy.x / 2.3 + seed * 3.7, 0.61), 0.0).r;
	return smoothstep(0.42, 0.62, run) * (1.0 - smoothstep(0.35, 1.0, (door_rail.z - zy.y) / reach)) * rail_rust;
}

void vertex() {
	at = VERTEX;
	n = NORMAL;
	fam = UV2;
	tone = vec3(1.0) - COLOR.rgb;
	vec2 o = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xz;
	seed = hash(floor(o * 2.0));
}

void fragment() {
	int part = int(fam.y + 0.5);   // 1 = the leaf of the sliding door, 2 = its hardware, more: see the top
	bool framed = post_from > 0.0;
	bool round_body = barrel_r > 0.0 && part == 0 && abs(n.z) < 0.5;
	bool flat_face = !round_body && (part == 4 || abs(n.y) > 0.7);
	bool side = round_body || !flat_face && abs(n.x) > 0.6;
	vec2 p = flat_face ? vec2(at.z, part == 4 ? UV.x : at.x) : vec2(side ? at.z + (n.x > 0.0 ? 40.0 : 0.0) : at.x + (n.z > 0.0 ? 80.0 : 120.0), at.y);
	if (round_body) p = vec2(at.z, atan(at.x, at.y - barrel_y) * barrel_r);   // 0 on the crown: no seam where anybody sees it
	float along = side ? at.z : at.x;
	vec2 dx = dFdx(p) * TEXELS;
	vec2 dy = dFdy(p) * TEXELS;
	float longest = max(length(dx), length(dy));
	float size = clamp(sqrt(abs(dx.x * dy.y - dx.y * dy.x)), longest / 4.0, longest) * far_calm;
	float lod = clamp(floor(log2(max(size, 1.0)) + 0.5), 0.0, 5.0);
	float cell = exp2(lod);
	vec2 w = (floor(p * TEXELS / cell) + 0.5) * cell / TEXELS;
	float g = (textureLod(masks, w * TEXELS / 512.0, 0.0).b - 0.5) * ragged / cell;
	float s1 = stains(w, 0.45, 1.0);
	float s2 = stains(w, 1.0, 5.0);
	float s3 = stains(w, 0.8, 9.0);
	float run = streaks(w);
	float old = age * (0.85 + 0.3 * hash(vec2(seed, 3.0)));

	float family = paint >= 0.0 ? paint : floor(fam.x + 0.5);
	vec2 shift = vec2(0.0);
	bool groove = false;    // a dark joint, one hard pixel wide
	int stake = 0;          // 1 = the lit edge of a stake between steel sheets, 2 = the rest of it
	bool strap = false;     // steel strap bolted over the boards
	float rust;
	float dirt;
	float peel = s3 + (s1 - 0.5) * 0.25;
	float pale = s2 * 0.8 + 0.2 * s1;
	bool bare = false;             // worn to the steel
	vec3 tilt = vec3(0.0);         // added to the normal (vehicle frame)
	float z = side && !round_body ? w.x - (n.x > 0.0 ? 40.0 : 0.0) : at.z;

	if (part == 2) {
		// ---- rails, rollers, shoes, edge bars, lever: thin steel, rusty, oiled where it slides, bright where hands go
		float roller = 1.0 - smoothstep(0.08, 0.28, abs(abs(z) - door_shoe));
		float hand = 1.0 - smoothstep(0.10, 0.32, length(vec2((z - door_lever.x) * 0.7, w.y - door_lever.y)));
		rust = 0.26 + (s1 - 0.5) * 1.1 + (run - 0.5) * 0.4 + (w.y > door_box.w - 0.02 ? 0.10 + 0.30 * roller : 0.0) - 0.7 * hand;
		dirt = 0.30 + (s2 - 0.5) * 0.9 + (w.y < door_box.y ? 0.35 : 0.0) + 0.25 * roller;
		peel = 0.0;
		pale += w.y > door_rail.z ? 0.30 : 0.0;                              // the rollers keep the rail bright
		bare = hand + g > 0.60;
		shift = vec2(hash(floor(w / 0.7)), hash(floor(w / 0.7) + 7.0));
	} else if (part == 1 && side) {
		// ---- the leaf: pressed steel, a rib every rib_m, a flat rim and a flat band
		vec2 l = vec2(z - door_box.x, w.y - door_box.y);
		vec2 far_edge = door_box.zw - door_box.xy - l;
		float rim = min(min(l.x, far_edge.x), min(l.y, far_edge.y));
		float band = l.y - band_y + 0.0625;
		float px = floor(fract(l.x / rib_m) * 12.0);                         // 0-3 crest, 4-5 flank, 6-9 valley, 10-11 flank
		float rib = floor(l.x / rib_m);
		bool ribs = rim > 0.0625 && (band < 0.0 || band > 0.125) && cell < 5.0;
		bool valley = ribs && px > 5.0 && px < 10.0;
		float own = hash(vec2(seed * 7.0, n.x > 0.0 ? 1.0 : 2.0));           // a door is often painted on its own
		pale += (own - 0.5) * 0.5;
		rust = (1.0 - l.y / sill_m) * 0.5 + (s1 - 0.5) * 0.85 + (run - 0.5) * 0.45;
		dirt = 0.06 + (s2 - 0.5) * 0.9;
		if (ribs) {
			if (px > 3.0 && px < 6.0) tilt.z = rib_tilt;
			else if (px > 9.0) tilt.z = -rib_tilt;
			else if (px < 4.0) { pale += 0.18; peel += 0.08; }
			if (cell < 3.0 && px == 5.0) groove = s3 < 0.7;                  // the shadow at the foot of the rib
		} else if (cell < 3.0) {
			groove = rim < 0.0156 || (band >= 0.0 && band < 0.0156);
			if (band > 0.1094 && band < 0.125) tilt.y = rib_tilt;
		}
		float luck = hash(vec2(rib, seed * 31.0));
		float fall = far_edge.y / (0.2 + 1.7 * luck * luck);
		if (valley) {
			dirt += 0.20;
			if (luck > 0.25) rust = max(rust, (1.0 - fall) * 0.95 + (s1 - 0.4) * 0.5);
		}
		rust = max(rust, from_rail(vec2(z, w.y), run) * (0.5 + 0.5 * s2));
		float shoe = 1.0 - smoothstep(0.10, 0.45, abs(abs(z) - door_shoe));
		dirt = max(dirt, (1.0 - l.y / 0.5) * (0.35 + 0.65 * shoe) + (s2 - 0.5) * 0.6);
		if (l.y < 0.5) peel += (0.5 - l.y) * 0.7;                            // pallets and forks knock it
		float hand = length((vec2(z, w.y) - door_lever) / vec2(0.30, 0.34));
		dirt = max(dirt, (1.25 - hand) * 0.8 + (s1 - 0.5) * 0.5);
		bare = hand + (s1 - 0.5) * 0.9 + g < 0.36;
		peel += 0.35 * clamp(1.4 - hand, 0.0, 1.0);
		shift = vec2(own, hash(vec2(own, 5.0)));
	} else if (part == 3) {
		// ---- pressed steel of the frame: rust climbs from the sill and sits in the corners, rivets on the flanges, chips on the edges
		float up = w.y - body_floor;
		float below = (at.z > cab_z0 && at.z < cab_z1 ? body_eave2 : body_eave) - w.y;
		rust = (1.0 - up / (sill_m * 0.8)) * 0.6 + (s1 - 0.5) * 0.6 + (run - 0.5) * 0.3;
		float reach = 0.3 + 1.6 * textureLod(masks, vec2(w.x / 2.9 + seed, 0.83), 0.0).r;
		float drop = smoothstep(0.5, 0.7, run) * (1.0 - smoothstep(0.4, 1.0, below / reach)) * run_amount;
		rust = max(rust, drop * (0.25 + 0.6 * s2));
		dirt = max(0.04 + (s2 - 0.5) * 0.8, 0.9 * (1.0 - below / eave_soot) + (s1 - 0.5) * 0.5);
		peel += 0.10 + 0.2 * clamp(rust, 0.0, 1.0);
		pale += 0.16;
		if (tone.g > 0.6 && tone.g < 0.99) {
			rust += 0.16;                                                    // water stands along the flange
			if (cell < 3.0 && tone.g > 0.72 && tone.g < 0.9 && fract(w.y * 4.0) < 0.10) groove = true;   // rivet
		}
		shift = vec2(hash(vec2(floor(p.x / 0.6), 3.0)), hash(vec2(floor(p.x / 0.6), 9.0)));
	} else if (part == 9) {
		// ---- window glass: the picture behind it, dust in the corners and grey runs from the frame above
		rust = 0.0;
		dirt = 0.18 + (s1 - 0.5) * 0.7 + (s2 - 0.5) * 0.5;
		peel = 0.0;
	} else if (part == 10) {
		// ---- scrap: bare rust in patches, old paint of what it was
		rust = 0.50 + (s1 - 0.5) * 1.2 + (s2 - 0.5) * 0.5 - tone.r * 0.3;
		dirt = 0.10 + (s2 - 0.5) * 0.9;
		pale += 0.2;
		peel += 0.25;
	} else if (part == 7) {
		// ---- bare planks: grey, rained on, muddy where feet go
		rust = 0.0;
		dirt = 0.38 + (s2 - 0.5) * 0.8;
		peel = 0.55 + (s1 - 0.5) * 0.9;
		shift = vec2(hash(vec2(floor(at.x / 0.19 + 0.5), floor(at.z / 4.1))), 0.3);
	} else if (part == 5 || part == 8 || at.y < body_floor - 0.02 && !(flat_face && n.y > 0.0 && at.y > body_floor - 0.1)) {
		// ---- running gear and frame: brake dust from the rail up, rust, oil
		rust = s1 * 0.75 + (run - 0.5) * 0.3 + 0.02;
		dirt = 0.62 + (s2 - 0.5) * 0.9 - 0.25 * at.y;
		if (s3 + g > 0.74) dirt = 2.0;
		peel = 0.0;
		pale *= 0.6;
		if (part == 5 || part == 8) {                                                     // real castings: one coat of brown dust, rust only where it holds water
			rust = (s2 - 0.5) * 0.7 + (s1 - 0.5) * 0.5 + (part == 8 ? 0.10 : 0.22);
			dirt = 0.42 + (s1 - 0.5) * 0.7 + (s2 - 0.5) * 0.5;
			if (n.y > 0.35) { dirt = 0.0; rust *= 0.5; pale = 1.0; family = part == 5 ? 3.0 : family; }  // ballast dust lies on everything that faces up: it draws the shape
		}
		shift = vec2(hash(floor(w / 0.9)), hash(floor(w / 0.9) + 7.0));
		if (part == 8) {
			// a round face, UV = m from its middle: buffer plates rubbed bright inside a ring of old grease, bolts round an axle cover
			vec2 c = (floor(UV * TEXELS / cell) + 0.5) * cell / TEXELS;
			float far = length(c);
			if (family == 3.0) {
				bare = far + (s1 - 0.5) * 0.10 < 0.10;
				if (!bare && far + g * 0.05 < 0.155) dirt = 2.0;
			} else {
				float a = atan(c.y, c.x) / 6.2832 * 6.0;
				groove = cell < 3.0 && (abs(far - 0.115) < 0.010 && abs(fract(a) - 0.5) < 0.16 || far < 0.016);
			}
		} else {
			bare = tone.b * 1.1 > s1 + 0.25 * s2;
		}
	} else if (flat_face) {
		// ---- roof: soot along the middle, rust from the sheet joints and the edges
		bool seamed = framed || roof_sheet > 0.0;
		float sheet = roof_sheet > 0.0 ? roof_sheet : (framed ? 1.61 : 1.15);   // the real roof of the covered wagon has its seams every 1.61 m
		float j = abs(fract(w.x / sheet + 0.5) - 0.5) * sheet;
		rust = exp(-j / 0.10) * 0.55 + (s1 - 0.35) * 0.95;
		dirt = 0.42 + (s2 - 0.5) * 1.2 + 0.25 * (1.0 - abs(w.y) / 1.5);
		groove = !seamed && j < 0.5 * cell / TEXELS && cell < 5.0;
		if (seamed) {
			float coat = hash(vec2(floor(w.x / sheet), seed * 60.0));            // every sheet has lain there for another number of years
			rust = exp(-j / 0.07) * 0.35 + (s2 - 0.5) * 0.9 + (s1 - 0.5) * 0.45 + 0.2 + (coat - 0.45) * 0.6 + smoothstep(0.55, 0.75, textureLod(masks, vec2(w.x / 2.7 + seed, w.y / 9.0), 0.0).g) * 0.4 * smoothstep(0.2, 1.3, abs(w.y));  // rain runs down the arch
			dirt -= 0.12;
			pale += 0.15;
		}
		shift = vec2(hash(vec2(floor(w.x / sheet), 3.0)), hash(vec2(floor(w.x / sheet), 8.0)));
	} else {
		// ---- sides and ends
		float tall = round_body ? body_eave - abs(w.y) : w.y;
		float eave = at.y > body_eave || at.z > cab_z0 && at.z < cab_z1 ? body_eave2 : body_eave;
		float up = tall - body_floor;
		float below = eave - tall;
		float high = max(eave - body_floor, 0.5);
		float post = abs(fract(along / post_m + 0.5) - 0.5) * post_m;    // m to the nearest strap or joint
		float bay = floor(along / post_m);
		float edge = 9.0;                                                // m to the flange of the nearest real post
		if (smooth_sheets > 0.0) { post = 9.0; bay = 0.0; }
		if (framed) {
			float a = side ? abs(along) - post_from : abs(abs(along) - end_post);
			post = side ? abs(fract(a / post_m + 0.5) - 0.5) * post_m : a;
			bay = side ? (a < 0.0 ? 9.0 : floor(a / post_m) + (along > 0.0 ? 20.0 : 0.0)) : (abs(along) < end_post ? 40.0 : 41.0 + sign(along));
			if (round_body && a < -0.7) post = 9.0;                              // no strap over the middle of the barrel
			edge = max(post - 0.10, 0.0);
		}
		rust = (1.0 - up / sill_m) * 0.62 + (s1 - 0.5) * 0.85 + (run - 0.5) * 0.45;
		float seam = exp(-(framed ? edge : post) / 0.07) * seam_rust;
		float big = clamp((textureLod(masks, vec2(w.x / 21.0 + seed * 4.3, seed * 7.7), 2.0).r - 0.5) * 1.6, -0.6, 0.6);  // along the whole side
		if (board_m > 0.0) {
			float row = floor(w.y / board_m);
			float in_row = w.y - row * board_m;
			groove = in_row < cell / TEXELS && cell < 3.0;
			float beside = abs(along) - door_half;                           // the posts the door slides past
			bool post_here = door_post > 0.0 && side && beside > 0.0 && beside < door_post;
			strap = !framed && (post < 0.045 && beside > 0.0 || post_here);
			if (abs(along) < door_half && !framed) seam = 0.0;
			vec2 piece = vec2(row, floor((along + hash(vec2(row, seed)) * 6.0) / (post_m * 2.0)));  // one length of board
			shift = vec2(hash(piece + seed), hash(piece + 17.0));
			float luck = hash(piece + 29.0 + seed * 50.0);
			if (luck < 0.10) peel += 0.55;                                   // this board has lost its paint
			else if (luck < 0.18) pale += 0.5;
			else if (luck > 0.93) dirt += 0.4;
			if (strap) {
				groove = false;
				family = 1.0;
				seam = 0.45;
				if (abs(in_row - 0.5 * board_m) < 0.018 && post < 0.018 && cell < 3.0) groove = true;  // bolt
			}
		} else if (stake_w > 0.0) {
			// big flat sheets between stakes (#705): every sheet its own coat, a stake catches the light on one edge and throws a shadow
			float a = side ? z : w.x - (n.z > 0.0 ? 80.0 : 120.0);
			float to = (fract(a / post_m + 0.5) - 0.5) * post_m;                 // m from the nearest stake, signed
			float half_w = stake_w * 0.5;
			float beside = abs(a) - door_half;
			if (side && beside < stake_w) to = beside < 0.0 ? 9.0 : (beside - half_w) * sign(a);  // the opening, and the posts beside it
			if (framed) to = 9.0;
			vec2 sheet = vec2(framed ? bay : floor(a / post_m), round_body ? 1.0 : n.x + 3.0 * n.z);
			float coat = hash(sheet + seed * 40.0);
			shift = vec2(hash(sheet + seed), hash(sheet + 17.0));
			if (coat < 0.22) pale += 0.30;                                       // sun-bleached
			else if (coat > 0.80) { pale -= 0.6; peel -= 0.35; dirt = 0.0; }     // painted again not long ago
			strap = abs(to) < half_w;
			float weld = body_floor + high * (0.38 + 0.3 * hash(sheet + 5.0));   // some sheets are two pieces, welded across
			bool welded = hash(sheet + 9.0 + seed * 11.0) < 0.55 && !strap && no_welds == 0.0;
			seam = exp(-(framed ? edge : max(abs(to) - half_w, 0.0)) / 0.05) * seam_rust * 0.8;
			if (strap) {
				seam *= 0.2;
				stake = to < -half_w + 0.0157 * cell && cell < 5.0 ? 1 : 2;
				if (cell < 3.0 && abs(to) < 0.016 && fract(w.y * 4.0) < 0.19) groove = true;    // rivet
				if (cell < 5.0 && abs(to) > half_w - 0.0157 * cell) tilt.z = sign(to) * 0.8;
			} else {
				if (cell < 5.0 && to > half_w && to < half_w + max(0.032, 0.0157 * cell)) groove = true;     // its shadow on the sheet
				if (welded) {
					seam = max(seam, exp(-abs(w.y - weld) / 0.035) * 0.55 * seam_rust);
					if (cell < 3.0 && abs(w.y - weld) < 0.0079 * cell) groove = true;
				}
			}
		} else if (windows.x > 0.0) {
			// the coach: smooth welded sheets, everything that stands out is real. Rust eats up from the skirt, stands in the corners under
			// the windows and runs down from there; hands and brooms never reached the belt above them
			float off = abs(fract(along / windows.x + 0.5) - 0.5) * windows.x;       // m from the middle of the nearest window
			bay = floor(along / windows.x + 0.5);
			shift = vec2(hash(vec2(bay + n.x * 40.0, seed)), hash(vec2(bay, seed + 17.0 + n.x)));
			seam = 0.0;
			if (side) {
				float under = windows.z - w.y;
				float corner = abs(off - windows.y);
				float len = 0.15 + 1.1 * hash(vec2(floor(along / windows.x * 2.0), seed * 23.0 + n.x));
				if (under > -0.06) seam = (1.0 - smoothstep(0.02, 0.09 + 0.05 * s1, corner)) * (1.0 - smoothstep(0.3, 1.0, under / len)) * seam_rust;
				if (under > -0.06 && under < 0.05 && off < windows.y) seam = max(seam, 0.35);
				if (w.y > windows.w) pale += 0.10;
			}
			peel += tone.b * 0.35;                                               // the crowns of the ribs are knocked bare
		} else {
			vec2 plate = vec2(bay, side ? 0.0 : 1.0);
			shift = vec2(hash(plate + seed), hash(plate + 17.0));
			groove = post < 0.5 * cell / TEXELS && cell < 5.0;
			float level = smooth_sheets > 0.0 ? 9.0 : min(abs(w.y - body_floor - 0.42), abs(eave - 0.30 - w.y));
			bool rivets = (abs(post - 0.047) < 0.013 && fract(w.y * 8.0) < 0.25) || (level < 0.013 && fract(w.x * 8.0) < 0.25);
			if (rivets && cell < 2.0) groove = true;
			seam = max(seam, exp(-level / 0.05) * 0.45 * seam_rust);
		}
		// water carries the rust of a seam down with it
		rust = max(rust, seam + (s1 - 0.5) * 0.9 + (run - 0.5) * 0.5);
		float reach = high * (0.15 + 1.0 * textureLod(masks, vec2(w.x / 5.0 + seed, 0.37), 0.0).r);
		float drop = smoothstep(0.54, 0.70, run) * (1.0 - smoothstep(0.45, 1.0, below / reach)) * run_amount;
		dirt = max(1.25 * (1.0 - below / eave_soot) + (s2 - 0.5) * 0.7, drop * 0.95);
		rust = max(rust, drop * (0.45 + 0.55 * s2));
		if (side) rust = max(rust, from_rail(vec2(z, w.y), run) * (0.5 + 0.5 * s2));
		dirt = max(dirt, (1.0 - up / 0.35) * 0.8 + (s2 - 0.5) * 0.8);
		pale += 0.12 * up / high + big * stretch;
		dirt = max(dirt, 0.10 + (s1 - 0.5) * 0.5 - big * stretch * 1.8);
		if (framed && !round_body) dirt = max(dirt, edge < 0.055 ? 1.0 + (s1 - 0.5) * 0.4 : 0.0);   // muck in the corner beside a post
		peel += 0.25 * clamp(rust, 0.0, 1.0);
	}
	if (marks_fresh > 0.0 && part == 0) rust -= tone.r * marks_fresh;
	rust = rust * old + g * 0.6;
	dirt += g * 0.6 + tone.r;
	peel = peel * (0.6 + 0.4 * old) + g * 0.6;
	pale += (hash(vec2(seed, 11.0)) - 0.5) * 0.35 + g * 0.6;

	float layer = family * 4.0 + float(BASE);
	if (rust > 0.92) layer = RUST_DARK;
	else if (rust > 0.62) layer = RUST;
	else if (dirt > 1.05) layer = OIL;
	else if (dirt > 0.80) layer = GRIME;
	else if (peel > 1.0 - peel_share) layer = family * 4.0 + float(PEEL);
	else if (dirt > 0.72 - dirt_share) layer = family * 4.0 + float(DIRTY);
	else if (pale > 1.0 - pale_share) layer = family * 4.0 + float(PALE);
	if (part == 4 && layer == RUST && s1 + s2 > 0.85) layer = RUST_DARK;     // old roof rust is brown, not orange
	if (stake == 1 && layer != RUST_DARK) layer = family * 4.0 + float(PALE);
	else if (stake == 2 && layer == family * 4.0 + float(BASE)) layer = family * 4.0 + float(DIRTY);
	else if (stake == 2 && layer == family * 4.0 + float(PALE)) layer = family * 4.0 + float(BASE);
	if (bare) layer = 3.0 * 4.0 + float(part == 2 || s2 > 0.7 ? PALE : BASE);
	vec2 uv = w / PIC_M + floor(shift * 64.0) / 64.0;
	vec4 mark = vec4(0.0);
	if (has_marks && part != 2 && part < 4 && !bare && (marks_fresh > 0.0 || layer != RUST && layer != RUST_DARK) && !(strap && s1 > 0.6)) {
		mark = (framed ? at.x > 0.0 : part == 1 && n.x > 0.0) ? textureLod(marks2, UV, max(lod - 1.0, 0.0)) : textureLod(marks, UV, max(lod - 1.0, 0.0));
		if (fract(layer / 4.0) > 0.7 && layer < 24.0 && g > 0.0 && marks_fresh == 0.0) mark.a = 0.0;  // spray comes off with the paint
	}
	if (marks_clean) mark = textureLod(marks, UV, max(lod - 2.0, 0.0));
	if (part == 6) layer = 4.0 * 4.0 + float(s1 > 0.6 ? BASE : DIRTY);
	if (part == 9 && layer != GRIME && layer != OIL) mark = textureLod(panes, UV, min(max(lod, 0.0), 3.0));
	if (groove) layer = layer == RUST ? RUST_DARK : OIL;
	if (bare_planks > 0.0 && layer < 24.0) layer += layer < 4.0 ? 28.0 : layer >= 20.0 ? 12.0 : 0.0;
	ALBEDO = mark.a > 0.5 ? mark.rgb : textureLod(pics, vec3(uv, layer), lod).rgb;
	if (tilt != vec3(0.0)) NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(tilt, 0.0)).xyz);
	ROUGHNESS = 0.92;
	METALLIC = 0.0;
	SPECULAR = 0.18;
}
