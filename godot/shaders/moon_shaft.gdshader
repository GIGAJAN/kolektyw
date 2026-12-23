// The air under a hole in the roof or a window of the depot 6 halls at night (#581): a faint slanting shaft of moonlight with dust drifting in
// it, cut into a few dithered steps, eaten by the fog, weaker than any torch. One mesh for all shafts of a hall: a box round each shaft
// (UV2.y = 0) and small squares for the dust (UV2.y = 1, VERTEX = its place in the shaft, 0..1). A pixel looks at a few points along its
// own way through the box and asks the moon map which of them are lit, so walkways and wagons cut the shaft like the patch below it.
// It has no hard start and no hard sides: the light comes in over the first metres below the opening (`rise`) and thins out towards all four
// sides (`feather`), and a flat shaft, the one under a long low skylight, almost goes when you look along it (`edge_on`), or it reads as glass.
shader_type spatial;
render_mode blend_add, unshaded, shadows_disabled, fog_disabled, depth_draw_never, depth_test_disabled, cull_front;
#include "res://shaders/moon_patch.gdshaderinc"

uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 hole[6];      // corner of the opening
uniform vec3 across[6];    // its two edges
uniform vec3 upward[6];
uniform float down[6];     // the height the shaft ends at
uniform float strength = 0.01;
uniform float steps = 4.0;
uniform float speck = 0.05;
uniform float speck_size = 0.012;
uniform float drift = 0.02;
uniform float rise = 3.0;          // m of its way over which a shaft comes in
uniform vec2 feather = vec2(0.3, 0.5);  // share of its length and of its height that thins out at each side
uniform float edge_on = 0.3;       // what is left of a flat shaft seen along its sheet
uniform vec4 room;         // the hall: seen from outside it there is no shaft

varying flat int which;
varying flat float is_speck;
varying vec3 world;
varying flat float outside;

const int POINTS = 10;

void vertex() {
	which = int(UV2.x + 0.5);
	is_speck = step(0.5, UV2.y);
	vec3 cam = CAMERA_POSITION_WORLD;
	vec2 past = max(max(room.xy - cam.xz, cam.xz - room.zw), vec2(0.0));
	outside = 1.0 - smoothstep(0.0, 2.0, max(past.x, past.y));
	vec3 p = VERTEX;
	if (is_speck > 0.5) {
		vec3 s = VERTEX;
		float t = TIME * drift;
		s = fract(s + vec3(t * (s.y - 0.4), t * (s.z - 0.5), t * (0.35 + 0.5 * s.x)) + 0.02 * sin(TIME * vec3(0.31, 0.23, 0.17) + s.zxy * 40.0));
		p = hole[which] + across[which] * s.x + upward[which] * s.y;
		p -= moon_dir * ((p.y - down[which]) / moon_dir.y) * s.z;
		float size = max(speck_size, distance(p, cam) * 0.0022);
		p += (INV_VIEW_MATRIX[0].xyz * UV.x - INV_VIEW_MATRIX[1].xyz * UV.y) * size;  // wound like the far side of a box
	}
	world = p;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz;
}

void fragment() {
	if (outside <= 0.0) discard;
	vec3 cam = CAMERA_POSITION_WORLD;
	vec3 ray = world - cam;
	float far = length(ray);
	ray /= far;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV, texture(depth_tex, SCREEN_UV).r) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r);
#endif
	vec4 seen = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	float solid = length(seen.xyz / seen.w);
	float bayer = (MOON_BAYER[int(mod(FRAGCOORD.y, 4.0)) * 4 + int(mod(FRAGCOORD.x, 4.0))] + 0.5) / 16.0;
	if (is_speck > 0.5) {
		if (far > solid) discard;
		float lit = moon_reach(world, 0.0) * smoothstep(0.4, 1.2, far) * (1.0 - smoothstep(moon_fog.x, moon_fog.y, far));
		if (lit < 0.2) discard;
		ALBEDO = moon_color * lit * speck * outside;
	} else {
		// the way through the slanted box, in its own measure: along the opening, up the opening, along the light
		mat3 own = inverse(mat3(across[which], upward[which], -moon_dir));
		vec3 a = own * (cam - hole[which]);
		vec3 b = own * ray;
		vec2 t0 = (vec2(0.0) - a.xy) / b.xy;
		vec2 t1 = (vec2(1.0) - a.xy) / b.xy;
		vec2 lo = min(t0, t1);
		vec2 hi = max(t0, t1);
		float from = max(max(lo.x, lo.y), 0.0);
		float to = min(min(hi.x, hi.y), solid);
		float gate = -a.z / b.z;                                 // the opening itself
		if (b.z > 0.0) from = max(from, gate); else to = min(to, gate);
		float ground = (down[which] - cam.y) / ray.y;
		if (ray.y < 0.0) to = min(to, ground); else from = max(from, ground);
		if (to <= from) discard;
		// flat = how much wider than thick the shaft is; along = the look runs in its sheet
		vec3 sheet = normalize(cross(across[which], moon_dir));
		float flat_box = 1.0 - clamp(abs(dot(upward[which], sheet)) / length(across[which]), 0.0, 1.0);
		float thin = mix(1.0, mix(edge_on, 1.0, smoothstep(0.05, 0.6, abs(dot(ray, sheet)))), flat_box);
		float sum = 0.0;
		for (int i = 0; i < POINTS; i++) {
			float t = mix(from, to, (float(i) + bayer) / float(POINTS));
			vec3 p = cam + ray * t;
			float cloud = 0.72 + 0.28 * sin(dot(p, vec3(1.1, 1.7, 0.9)) + TIME * 0.11) * sin(dot(p, vec3(-0.7, 0.8, 1.9)) - TIME * 0.07);
			vec3 at = a + b * t;
			vec2 side = smoothstep(vec2(0.0), feather, min(at.xy, 1.0 - at.xy));
			float ends = side.x * side.y * smoothstep(0.0, rise, at.z);
			sum += moon_reach(p, 0.0) * cloud * ends * smoothstep(0.5, 2.5, t) * (1.0 - smoothstep(moon_fog.x, moon_fog.y, t));
		}
		float air = 1.0 - exp(-sum * (to - from) / float(POINTS) * 1.2);   // metres of lit air
		air = floor(air * thin * steps + bayer) / steps;
		ALBEDO = moon_color * air * strength * outside;
	}
}
