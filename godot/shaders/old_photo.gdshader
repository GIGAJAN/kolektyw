// Old parts of depot 6 from photos (#713): the signal box inside and its felt roof, platform benches and lamp posts, the weigher's hut,
// the stacks in the wagon graveyard. One material for a whole building: every point says what it is made of. Every flat piece (a board,
// a sheet, a pane, a floor) knows its own size, so the wear follows the piece: paint chips and dirt gathers at its edges, glass is
// smeared in the corners, felt grows moss along the eaves, floorboards are walked pale in the middle. The shader picks one of four
// pictures of the same thing (base, pale, dirty, broken) per hard pixel: every pixel stays a palette colour, no soft gradients.
// Meshes: scripts/depot6/depot6_old_skin.gd. Pictures: tools/bake_photo_old.py, bake_photo_rolling.py. Numbers: data/old_photo.json.
shader_type spatial;
render_mode cull_back;

const float TEXELS = 64.0;
const float PIC_M = 4.0;
// what a piece is made of (UV2.x); four pictures each
const int RUST = 4;      // rust, dark rust, grime, oil
const int FLOOR = 5;
const int TIMBER = 6;
const int CREAM = 7;     // painted frames
const int FELT = 8;
const int GLASS = 9;
const int HOLE = 10;     // the black inside of a wagon behind an open door: coal dust and grease, no pictures of its own

uniform sampler2DArray pics : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D masks : filter_linear_mipmap, repeat_enable;  // R stains, G streaks, B grain; each value equally common
uniform float dirt = 0.42;         // how dirty on average
uniform float pale_share = 0.26;
uniform float broken_share = 0.20; // rotten, peeled, torn
uniform float rust_share = 0.34;   // of bare or painted steel
uniform float edge_m = 0.05;       // chipped and dirty strip along the edges of a piece
uniform float moss_m = 0.55;       // moss along the edges of a felt roof
uniform float lap_m = 1.0;         // width of a strip of felt
uniform float ragged = 0.5;
uniform float far_calm = 1.25;

varying vec3 n;
varying flat vec4 piece;           // width, height (m), seed, 1 = its grain runs upwards

void vertex() {
	n = NORMAL;
	piece = CUSTOM0;
}

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float stains(vec2 p, float k) {
	vec2 q = vec2(p.x * 0.819 + p.y * 0.574, p.y * 0.819 - p.x * 0.574);
	float v = 0.6 * textureLod(masks, p / (7.0 * k), 0.0).r + 0.4 * textureLod(masks, q / (2.9 * k) + 0.37, 0.0).r;
	v = clamp((v - 0.1) / 0.8, 0.0, 1.0);
	return v * v * (3.0 - 2.0 * v);
}

void fragment() {
	int kind = int(UV2.x + 0.5);
	vec2 dx = dFdx(UV) * TEXELS;
	vec2 dy = dFdy(UV) * TEXELS;
	float longest = max(length(dx), length(dy));
	float size = clamp(sqrt(abs(dx.x * dy.y - dx.y * dy.x)), longest / 6.0, longest) * far_calm;
	float lod = clamp(floor(log2(max(size, 1.0)) + 0.5), 0.0, 5.0);
	float cell = exp2(lod);
	vec2 w = (floor(UV * TEXELS / cell) + 0.5) * cell / TEXELS;
	vec2 off = floor(vec2(hash(vec2(piece.z * 97.0, 1.0)), hash(vec2(piece.z * 61.0, 2.0))) * 512.0) / 64.0;
	vec2 sp = w + off * 5.0;
	float g = (textureLod(masks, (w + off) * TEXELS / 512.0, 0.0).b - 0.5) * ragged / cell;
	float s1 = stains(sp, 0.35);
	float s2 = stains(sp + 9.0, 0.8);
	float s3 = stains(sp + 23.0, 0.6);
	bool lies = abs(n.y) > 0.7;
	float run = lies ? 0.5 : textureLod(masks, vec2(sp.x / 2.1, sp.y / 7.0), 0.0).g;
	vec2 e = min(w, piece.xy - w);
	float edge = max(min(e.x, e.y), 0.0);
	float luck = hash(vec2(piece.z * 33.0, 7.0)) - 0.5;    // some pieces fared worse

	float grime = dirt + (s2 - 0.5) * 0.9 + (run - 0.5) * 0.5 + luck * 0.25;
	float broken = s3 + (s1 - 0.5) * 0.3 + luck * 0.25;
	float pale = s2 * 0.4 + s1 * 0.6 - luck * 0.2;
	float rim = exp(-edge / min(edge_m, 0.12 * min(piece.x, piece.y) + 0.001));
	bool groove = false;
	int state = 0;
	int layer;
	if (kind == HOLE) {
		layer = s1 * 0.6 + s2 * 0.4 + g > 0.62 ? RUST * 4 + 3 : GLASS * 4 + 3;
	} else if (kind <= RUST) {
		// ---- steel: rust from the edges and seams, black with hands and grease in between
		float rust = s1 * 0.8 + rim * 0.35 + (run - 0.5) * 0.4 + luck * 0.3 + g * 0.6 + (kind == RUST ? 0.45 : 0.0);
		if (rust > 1.42 - rust_share) layer = RUST * 4 + 1;
		else if (rust > 1.14 - rust_share) layer = RUST * 4;
		else if (grime + g * 0.6 > 0.80) layer = RUST * 4 + 2;
		else {
			if (broken + rim * 0.25 + g * 0.6 > 1.0 - broken_share) state = 3;
			else if (grime + g * 0.6 > 0.55) state = 2;
			else if (pale + g * 0.6 > 1.0 - pale_share) state = 1;
			layer = min(kind, RUST - 1) * 4 + state;
		}
	} else {
		if (kind == FLOOR) {
			grime += exp(-edge / 0.22) * 0.45 - smoothstep(0.7, 1.7, edge) * 0.12;   // swept into the corners
			pale += smoothstep(0.6, 1.6, edge) * 0.10;
			broken -= 0.04;
		} else if (kind == TIMBER) {
			grime += rim * 0.3;
			broken += lies ? 0.0 : exp(-w.y / 0.35) * 0.12;                          // it rots from the foot
			pale += lies ? 0.06 : 0.0;
		} else if (kind == CREAM) {
			broken += rim * 0.40;
			grime += exp(-edge / 0.10) * 0.25 - 0.10;
		} else if (kind == FELT) {
			if (lies) {
				float lap = fract((w.x + 0.12 * (s2 - 0.5)) / lap_m);
				float strip = floor(w.x / lap_m);
				groove = lap * lap_m < 1.2 * cell / TEXELS && cell < 5.0;
				grime = smoothstep(moss_m, 0.0, edge + (s1 - 0.5) * 1.1) * 0.75 + (s2 - 0.42) * 0.55;   // moss: wet edges, a few spots
				broken = s3 * 0.8 + (hash(vec2(strip, piece.z * 40.0)) - 0.5) * 0.5 + 0.12;             // a newer strip, a puddle
				pale = s1 * 0.6 + 0.4 * hash(vec2(strip + 9.0, piece.z * 70.0));
			} else {
				broken += 0.25;
			}
		} else {
			// ---- glass: streaks down the pane, dirt in the corners, here and there wiped with a sleeve
			grime = 0.30 + exp(-edge / 0.07) * 0.45 + (s1 - 0.5) * 0.5 + (run - 0.5) * 0.7;
			broken = s3 * 0.9 - exp(-edge / 0.08) * 0.5 + luck * 0.3;
			pale = s2 * 0.5 + run * 0.5;
		}
		if (broken + g * 0.6 > 1.0 - broken_share) state = 3;
		else if (grime + g * 0.6 > 0.62) state = 2;
		else if (pale + g * 0.6 > 1.0 - pale_share) state = 1;
		layer = kind * 4 + state;
		if (groove) layer = RUST * 4 + 3;
	}
	vec2 t = kind != GLASS && piece.w > 0.5 ? w.yx : w;
	ALBEDO = textureLod(pics, vec3((t + off) / PIC_M, float(layer)), lod).rgb;
	ROUGHNESS = kind == GLASS ? 0.6 : 0.92;
	METALLIC = 0.0;
	SPECULAR = 0.18;
}
