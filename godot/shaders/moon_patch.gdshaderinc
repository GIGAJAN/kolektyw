// Moonlight on the surfaces inside the depot 6 halls (#581). scripts/depot6/depot6_moon_patches.gd puts it into a copy of the surface's own
// shader that is drawn on top and only adds. The map (tools/bake_moon_patches.gd) knows for every moon ray how much of it gets past the
// glazing bars (R) and at what height it ends (G). Light is cut into a few dithered steps on the 2.5 cm grid of the map: hard pixels.
uniform sampler2D moon_map : filter_nearest_mipmap, repeat_disable;
uniform vec2 moon_corner;
uniform vec2 moon_size;
uniform float moon_step_y = 0.05;
uniform float moon_floor = 0.1;
uniform vec3 moon_dir;
uniform vec3 moon_color : source_color;
uniform vec2 moon_fog = vec2(5.8, 48.7);  // begin, end of the place's fog (m)
uniform float moon_strength = 1.0;
uniform float moon_steps = 4.0;
uniform float moon_cold = 1.0;            // more = the moon's own colour stronger at the same brightness, to hold against a warm torch (#1083)
uniform float moon_pale = 0.0;            // 1 = no colour left: by moonlight rust and green paint are only grey

const float MOON_BAYER[16] = float[16](0., 8., 2., 10., 12., 4., 14., 6., 3., 11., 1., 9., 15., 7., 13., 5.);

vec2 moon_uv(vec3 p) {
	return (p.xz - moon_dir.xz * ((p.y - moon_floor) / moon_dir.y) - moon_corner) / moon_size;
}

// How much moonlight a point gets, before steps. lod: how coarse the bars are read far away.
float moon_reach(vec3 p, float lod) {
	vec2 uv = moon_uv(p);
	if (any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)))) return 0.0;
	if (p.y < textureLod(moon_map, uv, 0.0).g * 255.0 * moon_step_y - 0.12) return 0.0;
	return textureLod(moon_map, uv, lod).r;
}

#ifdef MOON_SURFACE  // a surface that catches the light; its vertex() sets these two (depot6_moon_patches.gd)
varying vec3 moon_at;
varying vec3 moon_n;

float moon_light(float away) {
	float facing = dot(moon_n, moon_dir);
	if (facing <= 0.0) return 0.0;
	vec2 cell = moon_uv(moon_at) * vec2(textureSize(moon_map, 0));
	float wide = max(length(dFdx(cell)), length(dFdy(cell)));
	float m = moon_reach(moon_at, clamp(log2(max(wide, 0.001)) - 1.0, 0.0, 3.0));
	ivec2 p = ivec2(mod(floor(cell), 4.0));
	m = floor(m * moon_steps + (MOON_BAYER[p.y * 4 + p.x] + 0.5) / 16.0) / moon_steps;
	return m * facing * moon_strength * (1.0 - smoothstep(moon_fog.x, moon_fog.y, away));
}

vec3 moon_on(vec3 albedo, float light) {
	vec3 tint = max(mix(vec3(dot(moon_color, vec3(0.2126, 0.7152, 0.0722))), moon_color, moon_cold), vec3(0.0));
	return mix(albedo, vec3(dot(albedo, vec3(0.3, 0.55, 0.15))), moon_pale) * tint * light;
}
#endif
