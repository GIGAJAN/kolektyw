// Depot 6 concrete fence, its posts and the gate posts, from our own photos (#692). Pictures: tools/bake_photo_ground.py (fence_*.png, 10.7 m
// at 48 px/m), materials: scripts/depot6/depot6_sheds.gd, numbers: data/depot6/sheds.json "fencePhoto". Two parts:
// 1. calm poured concrete; every panel starts somewhere else in the picture, so no two are the same;
// 2. wear by the panel's own ends, top and foot: rust running down from the steel loops that hold the panel to its posts, dirt and
//    splashes from the ground, black water runs from the top rail, moss low on the north (+Z) side, places where the skin has come off;
//    big old grime runs on from panel to panel by world position. It picks, per hard pixel, one of seven pictures of the same concrete
//    in different states: every pixel is a palette colour, no soft gradients.
// Per-vertex data from Depot6Merge: CUSTOM0 = the panel's or post's rect (x0, z0, x1, z1), UV2.x = its top (m).
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

const float TEXELS = 48.0;
const float CLEAN = 0.0;
const float GRIME = 1.0;     // and 2 = black
const float DAMP = 3.0;
const float MOSS = 4.0;
const float RUST = 5.0;
const float BARE = 6.0;

uniform sampler2DArray pics : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D masks : filter_linear_mipmap, repeat_enable;  // the ground masks: R stains, G cracks, B grain
uniform bool post = false;
uniform float stain_m = 9.0;      // size of the stain picture (m), twice
uniform float stain2_m = 3.7;
uniform float ragged = 0.5;       // how much grain breaks up the edges
uniform float dirt_h = 0.55;      // dirt and splashes: how far up (m)
uniform float streak_len = 1.5;   // water runs from the top rail: how far down (m)
uniform float old_grime = 0.85;   // big dark areas running along the fence
uniform float moss_h = 0.8;
uniform float fix_low = 0.45;     // heights of the steel loops at the panel ends (m)
uniform float fix_high = 1.8;
uniform float rust_len = 1.0;     // rust under a loop: how far down at most (m)
uniform float bare_share = 0.07;  // concrete with its skin gone

varying vec3 w_pos;
varying vec3 w_n;
varying flat vec4 w_rect;
varying flat float w_top;

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	w_rect = CUSTOM0;
	w_top = UV2.x;
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float stains(vec2 p, float k, float seed) {
	vec2 q = vec2(p.x * 0.906 + p.y * 0.423, p.y * 0.906 - p.x * 0.423);
	return 0.6 * textureLod(masks, p / (stain_m * k) + seed * 0.37, 0.0).r + 0.4 * textureLod(masks, q / (stain2_m * k) + seed * 0.71, 0.0).r;
}

// Thin water runs: the stain picture squeezed sideways and pulled long.
float runs(float along, float y, float seed) {
	return 0.6 * textureLod(masks, vec2(along / 1.9 + seed, y / 17.0 + seed * 3.0), 0.0).r + 0.4 * textureLod(masks, vec2(along / 0.8 + seed * 5.0, y / 11.0), 0.0).r;
}

void fragment() {
	bool run_x = w_rect.z - w_rect.x > w_rect.w - w_rect.y;  // the panel runs along X
	if (post || abs(w_n.y) > 0.8) run_x = abs(w_n.z) > abs(w_n.x);
	bool on_top = w_n.y > 0.8;
	float along = run_x ? w_pos.x : w_pos.z;
	vec2 p = on_top ? w_pos.xz : vec2(along + (run_x ? 0.0 : 3.7), w_pos.y);
	vec2 dx = dFdx(p) * TEXELS;
	vec2 dy = dFdy(p) * TEXELS;
	float longest = max(length(dx), length(dy));
	float size = clamp(sqrt(abs(dx.x * dy.y - dx.y * dy.x)), longest / 6.0, longest);
	float lod = clamp(floor(log2(max(size, 1.0)) + 0.5), 0.0, 5.0);
	float cell = exp2(lod);
	vec2 w = (floor(p * TEXELS / cell) + 0.5) * cell / TEXELS;  // hard pixels
	float g = (textureLod(masks, w * TEXELS / 512.0, 0.0).b - 0.5) * 2.0 * ragged / cell;

	vec2 id = floor(w_rect.xy * 2.0 + 0.5) + floor(w_rect.zw * 2.0 + 0.5) * 0.37;
	float seed = hash12(id);
	float seed2 = hash12(id + 7.0);
	float side = (run_x ? w_n.z : w_n.x) > 0.0 ? 0.0 : 0.5;     // the two faces of a panel are not mirror pictures
	vec2 far = vec2(w.x, w.y + side * 21.0);
	float h0 = run_x ? w_rect.x : w_rect.y;
	float h1 = run_x ? w_rect.z : w_rect.w;
	float u = w.x - (run_x ? 0.0 : 3.7);
	float to_end = max(min(u - h0, h1 - u), 0.0);
	float y = w.y;
	float below = w_top - y;

	float s1 = stains(far, 1.0, 1.0);
	float s2 = stains(far, 0.45, 5.0);
	float run = runs(far.x, y, side + 0.1);
	float layer = CLEAN;

	// old grime along the fence, and black runs from the top rail, each one ends somewhere else
	float dark = smoothstep(0.52, 0.78, s1 + (run - 0.5) * 0.35 + (seed - 0.5) * 0.22) * old_grime;
	float reach = streak_len * (0.2 + 1.1 * textureLod(masks, vec2(far.x / 2.7, 0.37 + side), 0.0).r);
	dark = max(dark, smoothstep(0.50, 0.66, run) * (1.0 - smoothstep(0.35, 1.0, below / reach)));
	dark = max(dark, (1.0 - smoothstep(0.0, 0.16, below)) * step(0.45, s2) * 0.6);
	float d = dark * 2.0 + g;
	if (d > 0.5) layer = d > 1.5 ? GRIME + 1.0 : GRIME;

	// the skin has come off: more at the foot and at the panel ends
	float bare = s2 + 0.16 * (1.0 - smoothstep(0.0, 0.35, y)) + 0.10 * (1.0 - smoothstep(0.0, 0.2, to_end)) + g * 0.08;
	if (post) bare = s2 + 0.12 * (1.0 - smoothstep(0.0, 0.25, below)) + g * 0.08;
	bool skin_off = bare > 0.93 - bare_share * 2.5;

	// dirt splashed from the ground, moss above it on the north side
	float wet = 1.0 - y / dirt_h + (s2 - 0.5) * 1.5 + (run - 0.5) * 0.6;
	if (wet * 1.6 + g > 0.6) layer = DAMP;
	float north = run_x && w_n.z > 0.0 ? 1.0 : 0.35;
	if (stains(far, 0.3, 9.0) + g * 0.12 > 1.02 - 0.5 * north * (1.0 - smoothstep(0.2, moss_h, y))) layer = MOSS;
	if (skin_off) layer = BARE;

	// rust: from the steel loops at both ends of a panel, down the concrete; on a post from the loop, on both sides
	for (int i = 0; i < 2; i++) {
		float from = i == 0 ? fix_low : fix_high;
		float k = hash12(id + vec2(float(i) * 13.0, u - h0 < h1 - u ? 3.0 : 29.0));
		float len = rust_len * (0.15 + 0.85 * k);
		float fall = (from - y) / len;                           // 0 at the loop, 1 where the stain ends
		float wide = (post ? 0.085 : 0.17) * (1.0 - 0.8 * clamp(fall, 0.0, 1.0));
		float off = post ? abs(u - (h0 + h1) * 0.5 + (k - 0.5) * 0.08) : to_end;
		if (k > 0.3 && fall > -0.04 && fall < 1.0 && off < wide * (0.2 + 1.5 * run) + g * 0.05 * (0.4 + fall)) layer = fall < 0.0 ? GRIME + 1.0 : RUST;
	}
	// the reinforcement shows as a rusty line where the skin is gone
	if (bare > 1.0 - bare_share * 2.5 && abs(fract(y / 0.45 + seed) - 0.5) < 0.035 && run + g * 0.2 > 0.42) layer = RUST;
	// lorries scrape the gate posts (the only posts this wide)
	if (post && h1 - h0 > 0.3 && y > 0.55 && y < 1.15 && s2 + (seed2 - 0.5) * 0.3 + g * 0.2 > 0.52) layer = y < 0.7 ? RUST : BARE;
	// a crack across some panels
	if (seed2 > 0.45 && textureLod(masks, far / 7.0 + seed, lod).g > 0.4) layer = GRIME + 1.0;
	if (on_top) layer = s2 + g * 0.1 > 0.56 ? MOSS : (s1 > 0.5 ? DAMP : GRIME);

	vec2 from_px = floor(vec2(seed, seed2) * 512.0) / 512.0 + side;
	vec2 uv = p * TEXELS / 512.0;
	ALBEDO = textureLod(pics, vec3(uv.x + from_px.x, from_px.y - uv.y, layer), lod).rgb;
	ROUGHNESS = 0.95;
	METALLIC = 0.0;
	SPECULAR = 0.1;
}
