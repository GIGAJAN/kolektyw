// The forest that closes the view round depot 6 (#746): flat see-through tree cards, the thicket behind them, and what stands above the
// tree tops (chimney, pylons, far tree line, two lamps). One material and one sheet (tools/bake_forest_sheet.py) for all of it.
// COLOR: r = how light this tree is, g = haze (0 = the fog of the map, 1 = the sky just above the horizon), b = 1 a lamp, a = how dry.
// b from 0 to 0.5 = something at the very edge that you walk up to with a torch: at 0.5 its foot is not darkened at all (#1189, the allotments only).
// The fog is mixed here and not by the engine, because the engine would turn every tree into the same flat colour: here each tree
// keeps its own tone in the fog, and the foot of the wood stays darkest. Hard cut edges, hard steps. Numbers: data/depot6/surroundings.json.
shader_type spatial;
render_mode cull_disabled, fog_disabled;

uniform sampler2D sheet : source_color, filter_nearest_mipmap, repeat_disable;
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

void fragment() {
	vec4 c = texture(sheet, UV);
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
		vec3 own = mix(c.rgb, dry_color * light * 9.0, COLOR.a * dry_most);
		vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
		NORMAL = normalize(VIEW + up * 0.6);  // a tree is round: the card must not go black when the torch hits it from the side
		float f = smoothstep(fog_begin, fog_end, length(VERTEX)) * fog_most;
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
