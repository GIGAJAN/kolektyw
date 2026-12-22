// Depot 6 rolling stock from photos (#699; before: code-painted wear #562). One shader for the glb models (box wagons, shunter) and the
// built ones (coaches, open wagons, the VL10): every vehicle is its own mesh, so everything is laid out in ITS frame: +z along the
// vehicle, y up from the rail head, x across. Pictures (tools/bake_photo_rolling.py, 4 m each, 64 px/m) show the same paint in four
// states: base, pale, dirty, peeling; plus rust, dark rust, grime, oil. The shader picks one of them per hard pixel, so every pixel
// stays a palette colour and there are no soft gradients. Where:
//   sides and ends  rust from the bottom sill, under and beside seams, straps and rivets; water runs down from the roof edge; paint
//                   peels round the rust; sun-bleached areas higher up. Boards or sheets each start elsewhere in the picture: no repeat.
//   roof            soot and rust along the sheet joints
//   running gear    brake dust, rust and oil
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
uniform float paint = -1.0;        // paint family 0..5; -1 = each point says it itself (UV2.x)
// the vehicle (m, above the rail head)
uniform float body_half = 6.0;     // half length of the body
uniform float body_floor = 1.3;    // the sill
uniform float body_eave = 4.2;     // where the roof starts
uniform float body_eave2 = 4.2;    // a second, higher roof edge (the cab of the shunter)
uniform float board_m = 0.0;       // height of a board, 0 = steel sheets
uniform float post_m = 1.5;        // steel straps on boards / joints between sheets every so many metres
uniform float door_half = 0.0;     // no straps across the door in the middle
// wear
uniform float age = 1.0;           // more = rustier
uniform float sill_m = 0.7;        // how high the rust climbs from the sill
uniform float seam_rust = 0.8;
uniform float run_amount = 0.9;    // water runs under the roof edge
uniform float peel_share = 0.30;
uniform float pale_share = 0.34;
uniform float dirt_share = 0.30;
uniform float ragged = 0.5;        // how much grain breaks up the edges
uniform float far_calm = 1.0;      // hard pixels grow with distance: 1 = one screen pixel, more = calmer

varying vec3 at;
varying vec3 n;
varying flat vec2 fam;
varying flat float seed;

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

void vertex() {
	at = VERTEX;
	n = NORMAL;
	fam = UV2;
	vec2 o = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xz;
	seed = hash(floor(o * 2.0));
}

void fragment() {
	bool flat_face = abs(n.y) > 0.7;
	bool side = !flat_face && abs(n.x) > 0.6;
	vec2 p = flat_face ? vec2(at.z, at.x) : vec2(side ? at.z + (n.x > 0.0 ? 40.0 : 0.0) : at.x + (n.z > 0.0 ? 80.0 : 120.0), at.y);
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
	bool strap = false;     // steel strap bolted over the boards
	float rust;
	float dirt;
	float peel = s3 + (s1 - 0.5) * 0.25;
	float pale = s2 * 0.8 + 0.2 * s1;
	float strength = 1.0;

	if (at.y < body_floor - 0.02 && !(flat_face && n.y > 0.0 && at.y > body_floor - 0.1)) {
		// ---- running gear and frame: brake dust from the rail up, rust, oil
		rust = s1 * 0.75 + (run - 0.5) * 0.3 + 0.02;
		dirt = 0.62 + (s2 - 0.5) * 0.9 - 0.25 * at.y;
		if (s3 + g > 0.74) dirt = 2.0;
		peel = 0.0;
		pale *= 0.6;
		shift = vec2(hash(floor(w / 0.9)), hash(floor(w / 0.9) + 7.0));
	} else if (flat_face) {
		// ---- roof: soot along the middle, rust from the sheet joints and the edges
		float j = abs(fract(w.x / 1.15 + 0.5) - 0.5) * 1.15;
		rust = exp(-j / 0.10) * 0.55 + (s1 - 0.35) * 0.95;
		dirt = 0.42 + (s2 - 0.5) * 1.2 + 0.25 * (1.0 - abs(w.y) / 1.5);
		groove = j < 0.5 * cell / TEXELS && cell < 5.0;
		shift = vec2(hash(vec2(floor(w.x / 1.15), 3.0)), hash(vec2(floor(w.x / 1.15), 8.0)));
	} else {
		// ---- sides and ends
		float eave = at.y > body_eave ? body_eave2 : body_eave;
		float up = w.y - body_floor;
		float below = eave - w.y;
		float high = max(eave - body_floor, 0.5);
		float post = abs(fract(along / post_m + 0.5) - 0.5) * post_m;    // m to the nearest strap or joint
		float bay = floor(along / post_m);
		rust = (1.0 - up / sill_m) * 0.62 + (s1 - 0.5) * 0.85 + (run - 0.5) * 0.45;
		float seam = exp(-post / 0.07) * seam_rust;
		if (board_m > 0.0) {
			float row = floor(w.y / board_m);
			float in_row = w.y - row * board_m;
			groove = in_row < cell / TEXELS && cell < 3.0;
			strap = post < 0.045 && abs(along) > door_half;
			if (abs(along) < door_half) seam = 0.0;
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
		} else {
			vec2 plate = vec2(bay, side ? 0.0 : 1.0);
			shift = vec2(hash(plate + seed), hash(plate + 17.0));
			groove = post < 0.5 * cell / TEXELS && cell < 5.0;
			float level = min(abs(w.y - body_floor - 0.42), abs(eave - 0.30 - w.y));
			bool rivets = (abs(post - 0.047) < 0.013 && fract(w.y * 8.0) < 0.25) || (level < 0.013 && fract(w.x * 8.0) < 0.25);
			if (rivets && cell < 2.0) groove = true;
			seam = max(seam, exp(-level / 0.05) * 0.45 * seam_rust);
		}
		// water carries the rust of a seam down with it
		rust = max(rust, seam + (s1 - 0.5) * 0.9 + (run - 0.5) * 0.5);
		float reach = high * (0.15 + 1.0 * textureLod(masks, vec2(w.x / 5.0 + seed, 0.37), 0.0).r);
		float drop = smoothstep(0.54, 0.70, run) * (1.0 - smoothstep(0.45, 1.0, below / reach)) * run_amount;
		dirt = max(0.75 * (1.0 - below / 0.45) + (s2 - 0.5) * 0.7, drop * 0.95);
		rust = max(rust, drop * (0.45 + 0.55 * s2));
		dirt = max(dirt, (1.0 - up / 0.35) * 0.8 + (s2 - 0.5) * 0.8);
		pale += 0.12 * up / high;
		peel += 0.25 * clamp(rust, 0.0, 1.0);
	}
	rust = rust * old + g * 0.6;
	dirt += g * 0.6;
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
	vec2 uv = w / PIC_M + floor(shift * 64.0) / 64.0;
	vec4 mark = vec4(0.0);
	if (has_marks && layer != RUST && layer != RUST_DARK && !(strap && s1 > 0.6)) {
		mark = textureLod(marks, UV, max(lod - 1.0, 0.0));
		if (fract(layer / 4.0) > 0.7 && layer < 24.0 && g > 0.0) mark.a = 0.0;  // spray comes off with the paint
	}
	if (groove) layer = layer == RUST ? RUST_DARK : OIL;
	ALBEDO = mark.a > 0.5 ? mark.rgb : textureLod(pics, vec3(uv, layer), lod).rgb;
	ROUGHNESS = 0.92;
	METALLIC = 0.0;
	SPECULAR = 0.18;
}
