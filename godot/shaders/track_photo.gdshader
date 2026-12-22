// Depot 6 ballast, sleepers and rails from photos (#699). Meshes: scripts/depot6/depot6_track_mesh.gd (each point knows where on its
// track it lies: UV = along / across, UV2 = part and value). Pictures: tools/bake_photo_rolling.py, 10.7 m each and cut into ragged
// areas that start somewhere else in the picture, so nothing lines up. The wear follows the TRACK: oil dripped between the rails, rust
// dust beside them, weeds creeping in from the edge and over whole stretches; rusty plates with bolts under the rails; joints every
// 12.5 m. It picks, per hard pixel, one of the pictures: every pixel stays a palette colour, no soft gradients.
shader_type spatial;

const float TEXELS = 48.0;
const float PIC_M = 512.0 / 48.0;
const float BALLAST = 0.0;
const float OIL = 1.0;
const float RUSTY = 2.0;
const float WEEDS = 3.0;
const float RAIL = 4.0;
const float HEAD = 5.0;
const float WOOD = 6.0;
const float WOOD_DRY = 7.0;

uniform sampler2DArray pics : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D masks : filter_linear_mipmap, repeat_enable;  // R stains, G streaks, B grain; each value equally common
uniform float rail_c = 0.76;        // the rails lie this far from the middle (m)
uniform float oil_share = 0.55;     // how much of the middle is black with oil
uniform float rust_share = 0.55;    // rust dust beside the rails
uniform float weed_from = 1.15;     // weeds start this far from the middle (m)
uniform float weed_share = 0.5;
uniform float overgrown = 0.22;     // share of the track where weeds stand between the rails too
uniform float dry_sleepers = 0.35;  // share of the sleepers that are grey and dry instead of oily
uniform float joint_m = 12.5;       // rail length
uniform float hollow_y = 0.0;       // uneven ballast (#898): below this height (m) dirt and oil have gathered (on the side slope only its very foot); 0 = off
uniform float hump_y = 9.0;         // above this height the stones are rubbed clean
uniform float far_calm = 1.0;       // hard pixels grow with distance: 1 = one screen pixel, more = calmer

varying vec3 at;
varying vec3 n;
varying flat vec2 kind;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float stains(vec2 p, float k, float s) {
	vec2 q = vec2(p.x * 0.819 + p.y * 0.574, p.y * 0.819 - p.x * 0.574);
	float v = 0.6 * textureLod(masks, p / (13.0 * k) + s * 0.37, 0.0).r + 0.4 * textureLod(masks, q / (4.7 * k) + s * 0.71, 0.0).r;
	v = clamp((v - 0.1) / 0.8, 0.0, 1.0);
	return v * v * (3.0 - 2.0 * v);
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	n = NORMAL;
	kind = UV2;
}

void fragment() {
	int part = int(kind.x + 0.5);
	bool top = n.y > 0.7;
	// where the pictures are read (m): flat things by world position, a sleeper by its own length, a rail along itself
	vec2 p = part == 0 ? at.xz : (part == 1 ? vec2(UV.x, top ? UV.y : at.y) : vec2(UV.y, top ? UV.x : at.y));
	if (part == 0 && !top) p.y += at.y;
	vec2 dx = dFdx(p) * TEXELS;
	vec2 dy = dFdy(p) * TEXELS;
	float longest = max(length(dx), length(dy));
	float size = clamp(sqrt(abs(dx.x * dy.y - dx.y * dy.x)), longest / 8.0, longest) * far_calm;
	float lod = clamp(floor(log2(max(size, 1.0)) + 0.5), 0.0, 5.0);
	float cell = exp2(lod);
	vec2 sn = (floor(p * TEXELS / cell) + 0.5) * cell / TEXELS;
	vec2 world = (floor(at.xz * TEXELS / cell) + 0.5) * cell / TEXELS;
	float g = (textureLod(masks, sn * TEXELS / 512.0, 0.0).b - 0.5) / cell;
	float c = abs(UV.y);
	float layer;
	vec2 shift;
	if (part == 0) {
		float s1 = stains(world, 0.35, 1.0);
		float s2 = stains(world, 1.0, 5.0);
		layer = BALLAST;
		float near = exp(-pow((c - rail_c) / 0.26, 2.0));
		if (near * 0.8 + (s1 - 0.5) * 0.9 + g * 0.5 > 1.0 - rust_share) layer = RUSTY;
		float drip = 1.0 - smoothstep(0.1, 0.75, c);
		if (drip * 0.8 + (s2 - 0.5) * 1.1 + g * 0.4 > 1.05 - oil_share) layer = OIL;
		float wild = stains(world, 1.4, 9.0);
		float weed = smoothstep(weed_from, 1.7, c) * 0.9 + (s1 - 0.5) * 0.9 + g * 0.5;
		if (weed > 1.0 - weed_share) layer = WEEDS;
		if (wild + (s1 - 0.5) * 0.35 + g * 0.2 > 1.0 - overgrown && near < 0.75) layer = WEEDS;
		float rough = (s1 - 0.5) * 0.02 + g * 0.015;
		if (at.y + rough < hollow_y - 0.075 * step(1.33, c)) layer = OIL;
		else if (at.y + rough > hump_y && (layer == OIL || layer == WEEDS)) layer = c < rail_c ? BALLAST : (layer == OIL ? RUSTY : BALLAST);
		if (kind.y > 1.5) layer = BALLAST;                              // a loose stone
		vec2 area = floor((world + 1.3 * vec2(stains(world, 0.4, 3.0), stains(world, 0.4, 7.0))) / 7.0);
		shift = vec2(hash(area), hash(area + 31.0));
	} else if (part == 1) {
		float s1 = stains(vec2(sn.x, UV.y * 9.0), 0.3, 2.0);
		float inner = UV.y - sign(UV.y) * rail_c;                        // across the head
		float joint = abs(fract(sn.x / joint_m + 0.5) - 0.5) * joint_m;
		layer = RAIL;
		if (top && abs(inner) < 0.028 && kind.y > 0.5 && s1 + g < 0.86) layer = HEAD;
		if (top && kind.y < 0.5 && s1 + g > 0.80) layer = HEAD;         // an unused rail shines through its rust only here and there
		if (!top && at.y < 0.17) layer = OIL;                           // grease and dirt on the foot
		if (joint < 0.012) layer = OIL;
		else if (!top && joint < 0.36) layer = fract(joint / 0.12) < 0.35 && at.y > 0.18 && at.y < 0.225 ? OIL : HEAD;  // fishplate with bolts
		shift = vec2(hash(vec2(floor(UV.x / joint_m + 0.5), sign(UV.y))), 0.37 * kind.y);
	} else {
		float seed = kind.y;
		float s1 = stains(world, 0.3, 4.0);
		layer = fract(seed * 7.3) < dry_sleepers ? WOOD_DRY : WOOD;
		if (c < 0.6 && s1 + g * 0.5 > 0.35) layer = WOOD;                // oil soaked in between the rails
		if (c > 1.0 && s1 + g * 0.5 + (c - 1.0) > 0.75) layer = WOOD_DRY;
		float from_rail = abs(c - rail_c);
		if (from_rail < 0.3 && s1 + g * 0.6 > 0.3 + from_rail * 2.6) layer = RUSTY;  // rust washed off the plate
		if (from_rail < 0.15 && abs(UV.x) < 0.10) {                     // the plate and its bolts
			layer = RAIL;
			if (top && abs(from_rail - 0.10) < 0.021 && abs(abs(UV.x) - 0.055) < 0.021) layer = OIL;
		}
		if (top && abs(UV.x) > 0.13 - 0.02 * cell && hash(vec2(floor(sn.x * 6.0), seed * 91.0)) < 0.5) layer = OIL;  // broken edges
		shift = vec2(fract(seed * 13.7), fract(seed * 5.1));
	}
	vec2 uv = p / PIC_M + floor(shift * 32.0) / 32.0;
	ALBEDO = textureLod(pics, vec3(uv, layer), lod).rgb;
	ROUGHNESS = layer == OIL ? 0.8 : 0.92;
	METALLIC = 0.0;
	SPECULAR = 0.15;
}
