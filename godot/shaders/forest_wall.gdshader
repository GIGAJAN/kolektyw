// The forest that closes the view round depot 6 (#746): flat see-through tree cards, the thicket behind them, and what stands above the
// tree tops (chimney, pylons, far tree line, two lamps). One material and one sheet (tools/bake_forest_sheet.py) for all of it.
// COLOR: r = how light this tree is, g = haze (0 = the fog of the map, 1 = the sky just above the horizon), b = 1 a lamp, a = how dry.
// b from 0 to 0.5 = something at the very edge that you walk up to with a torch: at 0.5 its foot is not darkened at all (#1189, the allotments only).
// UV2 (#1189, only where dark_edge.gd builds a wood you can walk up to; elsewhere it is 0, 0 and nothing changes): x = 1: UV is on near_sheet,
// x = 2: real bark, UV in metres round and along the stem, COLOR.a 1 = birch, 0 = dark bark; y = above 0: so much less haze (what stands right
// at the edge), below 0: so much haze of its own at any distance (what stands deep, so that the trunks before it show as shapes at night).
// The fog is mixed here and not by the engine, because the engine would turn every tree into the same flat colour: here each tree
// keeps its own tone in the fog, and the foot of the wood stays darkest. Hard cut edges, hard steps. Numbers: data/depot6/surroundings.json.
shader_type spatial;
render_mode cull_disabled, fog_disabled;

uniform sampler2D sheet : source_color, filter_nearest_mipmap, repeat_disable;
uniform sampler2D near_sheet : source_color, filter_nearest_mipmap, repeat_disable;
uniform sampler2D bark : source_color, filter_nearest_mipmap, repeat_disable;  // left half birch, right half dark bark, 4 x 8 m each
uniform vec3 fog_color : source_color;  // these four come from the map's own Environment and sky
uniform vec3 sky_color : source_color;
uniform float fog_begin = 6.0;
uniform float fog_end = 49.0;
uniform vec3 dry_color : source_color;
uniform float cut = 0.4;
uniform float fog_most = 0.9;    // so much of a far tree is fog; the rest keeps its own dark bark and needles
uniform float tone_spread = 0.6; // difference between the darkest and the lightest tree
uniform float patch_m = 23.0;    // size of the darker and lighter parts of the wood
uniform float dry_most = 0.5;    // how brown the driest tree gets
uniform float foot_m = 5.0;      // the dark at the foot of the wood reaches this high
uniform float foot_dark = 0.4;
uniform float near_light = 0.0;  // ... and it is so much paler besides
uniform float fallback_light = 1.0; // OpenGL fallback only: it adds up the lamps after the gamma curve, so the same lamps look brighter

varying vec3 w_pos;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), f.x), mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Whole texels of 1/64 m, each distance its own size, so the two halves of the picture never bleed into each other.
vec4 stem(vec2 at, vec2 dx, vec2 dy, float birch) {
	float lod = clamp(floor(log2(max(max(length(dx), length(dy)) * 64.0 * 0.8, 1.0)) + 0.5), 0.0, 4.0);
	float cell = exp2(lod);
	vec2 px = (floor(at * 64.0 / cell) + 0.5) * cell;
	bool dark = birch < 0.5 || w_pos.y < 0.12 + 0.5 * vnoise(vec2(px.x * 0.13, w_pos.x * 3.0));  // the foot is wet and black, in tongues
	return vec4(textureLod(bark, vec2(mod(px.x, 256.0) + (dark ? 256.0 : 0.0), mod(px.y, 512.0)) / 512.0, lod).rgb, 1.0);
}

void fragment() {
	vec2 dx = dFdx(UV);
	vec2 dy = dFdy(UV);
	vec4 c;
	if (UV2.x > 1.5) {
		c = stem(UV, dx, dy, COLOR.a);
	} else if (UV2.x > 0.5) {
		c = textureGrad(near_sheet, UV, dx, dy);
	} else {
		c = textureGrad(sheet, UV, dx, dy);
	}
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = cut;
	ROUGHNESS = 0.95;
	METALLIC = 0.0;
	SPECULAR = 0.1;
	if (COLOR.b > 0.5) {
		ALBEDO = vec3(0.0);
		EMISSION = c.rgb * COLOR.r;
	} else {
		float wood = floor(vnoise(w_pos.xz / patch_m + 3.0) * 5.0 + 0.5) / 5.0;
		float tone = 1.0 + (COLOR.r * 0.6 + wood * 0.4 - 0.5) * 2.0 * tone_spread;
		float foot = mix(foot_dark, 1.0, clamp(floor(w_pos.y / foot_m * 4.0 + vnoise(w_pos.xz * 0.7) * 1.5) / 4.0, 0.0, 1.0));
		foot = mix(foot, 1.0, COLOR.b * 2.0);
		float light = dot(c.rgb, vec3(0.3, 0.6, 0.1));
		vec3 own = mix(c.rgb, dry_color * light * 9.0, (UV2.x > 1.5 ? 0.0 : COLOR.a) * dry_most);
		vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
		NORMAL = UV2.x > 1.5 ? normalize(NORMAL * (0.6 + 0.5 * COLOR.a) + VIEW + up * 0.6) : normalize(VIEW + up * 0.6);  // a tree is round: the card must not go black when the torch hits it from the side
		float f = smoothstep(fog_begin, fog_end, length(VERTEX)) * fog_most;
		f = clamp(f * (1.0 - max(UV2.y, 0.0)) + max(-UV2.y, 0.0), 0.0, fog_most);
		// The same mix as the engine's fog, but as less paint and a little glow and not as FOG: Godot's OpenGL fallback draws a surface
		// again for every lamp that casts a shadow and would add the whole FOG colour each time (the wood glowed there, #746).
		ALBEDO = own * tone * foot * (1.0 - f) * (1.0 + near_light * COLOR.b);
		SPECULAR = 0.1 * (1.0 - f);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		ALBEDO *= fallback_light;
#endif
		EMISSION = mix(fog_color, sky_color, COLOR.g) * tone * mix(foot, 1.0, COLOR.g) * f;
	}
}
