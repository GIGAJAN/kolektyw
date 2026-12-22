// Overhead traction masts and wires of depot 6 (#767) from our own photo pictures, one material for everything, so a stretch of the line is
// one draw call. Every point knows WHERE ON ITS PART it lies (UV = metres round it, metres along it; a mast is counted from its foot), so
// the wear follows the whole mast: damp and moss at the foot, rust running down from the clamps, long cracks, bird droppings under the top
// and on everything that lies flat. Per hard pixel it picks one of the pictures or one palette colour: no soft gradients.
// Meshes: scripts/depot6/depot6_catenary.gd. Numbers: data/depot6/catenary.json "look". Plates: tools/bake_catenary_plates.py.
shader_type spatial;
render_mode cull_back;

const float TEXELS = 64.0;
// UV2.x: what it is made of; UV2.y: its own seed
const int CONCRETE = 0;
const int STEEL = 1;
const int PORCELAIN = 2;
const int CONTACT = 3;   // the contact wire: rubbed brighter underneath
const int CARRIER = 4;
const int PLATE = 5;     // UV = place in the plates picture
const int WEIGHT = 6;    // stack of concrete discs

uniform sampler2DArray cast : source_color, filter_nearest_mipmap, repeat_enable;   // base, pale, wet, grime (8 m)
uniform sampler2DArray metal : source_color, filter_nearest_mipmap, repeat_enable;  // steel: base, pale, dirty, peeling; rust: rust, dark, grime, oil (4 m)
uniform sampler2D plates : source_color, filter_nearest_mipmap;
uniform sampler2D masks : filter_linear_mipmap, repeat_enable;  // R stains, G streaks, B grain
uniform vec4 clamps;                // heights of the steel bands on a mast (m), rust runs down from them; w = height of the mast
uniform float disc_h = 0.13;
uniform float foot_m = 1.5;
uniform float moss_share = 0.34;
uniform float rust_run = 1.7;
uniform float rust_share = 0.5;
uniform float pale_share = 0.24;
uniform float grime_share = 0.36;
uniform float crack_share = 0.55;
uniform float droppings = 0.5;
uniform float steel_rust = 0.56;
uniform float far_calm = 1.2;
uniform vec3 c_moss : source_color;
uniform vec3 c_moss_light : source_color;
uniform vec3 c_crack : source_color;
uniform vec3 c_lime : source_color;
uniform vec3 c_lime_old : source_color;
uniform vec3 c_glaze : source_color;
uniform vec3 c_glaze_dark : source_color;
uniform vec3 c_copper : source_color;
uniform vec3 c_copper_dark : source_color;
uniform vec3 c_oxide : source_color;

varying vec3 n;
varying flat vec2 what;

void vertex() {
	n = NORMAL;
	what = UV2;
}

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

// k below 1 would read the masks finer than the texels: noise instead of stains
float stains(vec2 p, float k) {
	p.y *= 0.55;   // patches are longer along a part than round it
	vec2 q = vec2(p.x * 0.819 + p.y * 0.574, p.y * 0.819 - p.x * 0.574);
	float v = 0.6 * textureLod(masks, p / (7.0 * k), 1.0).r + 0.4 * textureLod(masks, q / (4.1 * k) + 0.37, 1.0).r;
	v = clamp((v - 0.1) / 0.8, 0.0, 1.0);
	return v * v * (3.0 - 2.0 * v);
}

void fragment() {
	int kind = int(what.x + 0.5);
	float seed = what.y;
	ROUGHNESS = 0.9;
	METALLIC = 0.0;
	SPECULAR = 0.18;
	vec2 dx = dFdx(UV) * TEXELS;
	vec2 dy = dFdy(UV) * TEXELS;
	if (kind == PLATE) {
		vec4 t = texture(plates, UV);
		if (t.a < 0.5) discard;
		ALBEDO = t.rgb;
	} else {
		float longest = max(length(dx), length(dy));
		float size = clamp(sqrt(abs(dx.x * dy.y - dx.y * dy.x)), longest / 6.0, longest) * far_calm;
		float lod = clamp(floor(log2(max(size, 1.0)) + 0.5), 0.0, 5.0);
		float cell = exp2(lod);
		vec2 w = (floor(UV * TEXELS / cell) + 0.5) * cell / TEXELS;
		vec2 off = floor(vec2(hash(vec2(seed * 97.0, 1.0)), hash(vec2(seed * 61.0, 2.0))) * 512.0) / 64.0;
		vec2 sp = w + off * 5.0;
		float g = (textureLod(masks, (w + off) * TEXELS / 512.0, 0.0).b - 0.5) / cell;
		float s1 = stains(sp, 1.0);
		float s2 = stains(sp + 9.0, 2.0);
		float s3 = stains(sp + 23.0, 1.4);
		float run = textureLod(masks, vec2(sp.x / 6.0, sp.y / 26.0), 0.0).g;   // streaks down the part
		vec3 col;
		if (kind == CONCRETE || kind == WEIGHT) {
			int state = 0;
			float h = w.y;
			float damp = kind == CONCRETE ? smoothstep(foot_m, 0.0, h + (s1 - 0.5) * 1.5 + (run - 0.5) * 0.9) : 0.12;
			// rust from the clamps: a few streaks, each with its own length
			float rust = 0.0;
			if (kind == CONCRETE) {
				float col_id = floor(w.x * TEXELS / 3.0);
				for (int i = 0; i < 3; i++) {
					float under = clamps[i] - h;
					float len = rust_run * (0.15 + 0.85 * hash(vec2(col_id + float(i) * 31.0, seed * 91.0)));
					float on = step(1.0 - rust_share, hash(vec2(col_id * 1.7 + float(i) * 13.0, seed * 37.0)) + (run - 0.5) * 0.3);
					if (under > -0.05) rust = max(rust, on * (1.0 - under / len));
				}
			}
			float calm = g * 0.16;   // ragged edges, but whole patches: more grain than this looks like camouflage
			if (damp + (s2 - 0.5) * 0.5 + calm > 0.74) state = 2;
			else if (damp * 0.45 + s2 * 0.45 + (run - 0.4) * 0.8 + calm > 1.0 - grime_share) state = 3;
			else if (s3 * 0.7 + s2 * 0.3 + calm > 1.0 - pale_share) state = 1;
			// the boards of the picture run along the mast, like the staves of its mould
			col = textureLod(cast, vec3((w.yx + off) * TEXELS / 512.0, float(state)), lod).rgb;
			if (rust > 0.0 && rust + g * 0.35 > 0.12) col = textureLod(metal, vec3((w.yx + off) / 4.0, rust > 0.75 ? 5.0 : (rust > 0.35 ? 4.0 : 6.0)), lod).rgb;
			if (kind == CONCRETE) {
				if (damp * 0.7 + s3 * 0.6 + g * 0.3 > 1.32 - moss_share * 0.8 && h < foot_m) col = g > 0.1 ? c_moss_light : c_moss;
				// long cracks: thin dark lines that wander, here and there broken off
				float at = 0.35 + 0.9 * hash(vec2(seed * 53.0, 5.0)) + 0.07 * sin(h * 1.9 + seed * 40.0) + 0.05 * sin(h * 5.3 + seed * 9.0) + (textureLod(masks, vec2(h / 1.1, seed), 0.0).b - 0.5) * 0.06;
				float len = textureLod(masks, vec2(seed * 7.0, h / 9.0), 0.0).r;
				if (abs(w.x - at) < 0.6 * cell / TEXELS && len > 1.0 - crack_share && cell < 3.0) col = c_crack;
				// spalled corner: a chip down to darker concrete with the wire showing
				float chip = s1 * 0.75 + s3 * 0.25 + calm;
				if (chip > 0.94) col = textureLod(metal, vec3((w.yx + off) / 4.0, 6.0), lod).rgb;
				// droppings: streaks from the top and from the arm
				float dcol = floor(w.x * TEXELS / 2.0);
				float from_top = min(clamps.w - h, clamps.x - h > -0.1 ? clamps.x - h + 0.25 : 99.0);
				if (from_top >= 0.0 && hash(vec2(dcol, seed * 71.0)) > 1.0 - droppings * 0.34 && from_top + g * 0.3 < 0.2 + 1.7 * hash(vec2(dcol, seed * 29.0)) * droppings * 1.6) col = g > -0.12 ? c_lime : c_lime_old;
			} else {
				float in_disc = fract(w.y / disc_h) * disc_h;   // the gaps between the discs of the stack
				if (in_disc < 1.2 / TEXELS && cell < 5.0) col = c_crack;
				else if (hash(vec2(floor(w.y / disc_h), seed * 19.0)) > 0.72) col = textureLod(cast, vec3((w.yx + off) * TEXELS / 512.0, 3.0), lod).rgb;
			}
		} else if (kind == STEEL) {
			float r = s1 * 0.55 + s2 * 0.45 + (run - 0.5) * 0.35 + (hash(vec2(seed * 33.0, 7.0)) - 0.5) * 0.3 + g * 0.6;
			float layer;
			if (r > 1.28 - steel_rust) layer = 5.0;
			else if (r > 1.02 - steel_rust) layer = 4.0;
			else if (r > 0.88 - steel_rust) layer = 3.0;
			else layer = s3 + g > 0.55 ? 2.0 : 0.0;
			col = textureLod(metal, vec3((w.yx + off) / 4.0, layer), lod).rgb;
			float dropped = hash(floor(sp * TEXELS / vec2(3.0, 4.0))) * 0.25 + s3 * 0.75;
			if (n.y > 0.35 && dropped + g * 0.5 > 1.08 - droppings * 0.62) col = g > -0.1 ? c_lime : c_lime_old;
			else if (abs(n.y) <= 0.35 && dropped + g * 0.4 > 1.16 - droppings * 0.5) col = c_lime_old;
		} else if (kind == PORCELAIN) {
			float d = s1 * 0.6 + s2 * 0.4 + g * 0.7 + (n.y < -0.1 ? 0.25 : 0.0);
			col = d > 0.72 ? c_glaze_dark : (d > 0.40 ? c_lime_old : c_glaze);
			if (hash(vec2(seed * 83.0, floor(w.x * 12.0))) > 0.93) col = c_oxide;   // a chipped rim
			ROUGHNESS = 0.6;
		} else {
			float o = s1 * 0.6 + s2 * 0.4 + g * 0.8;
			col = o > 0.52 ? c_crack : (o > 0.22 ? c_oxide : c_copper_dark);
			if (kind == CONTACT && n.y < -0.3) col = o > 0.74 ? c_copper : (o > 0.30 ? c_copper_dark : c_oxide);   // only a few rubbed spots shine
		}
		ALBEDO = col;
	}
}
