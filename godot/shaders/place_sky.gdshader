// The night sky of a place (port of the dome in src/world/sky.js): a gradient in hard steps, drifting cloud bands,
// stars, the moon in its phase, all cut into dithered steps like a PS1 sky. A still picture of one moment of the
// JS sky (the Godot port has no world clock yet); the numbers for it are in data/place_setup.json.
shader_type sky;

uniform vec3 top : source_color;
uniform vec3 horizon : source_color;
uniform vec3 moon_color : source_color;
uniform vec3 star_color : source_color;
uniform vec3 moon_dir = vec3(0.0, 0.5, -1.0);
uniform float cloud = 0.0;       // 0..1 cloud cover
uniform float stars = 0.0;       // 0..1 how many stars show
uniform float moon_vis = 0.0;
uniform float phase = 0.0;       // 0..1 moon phase
// Extras for a place that shows off its moon (depot 6, #648). The defaults keep the old moon of the other places.
uniform float moon_size = 0.055;   // radius of the disc (0.055 = about 3 degrees)
uniform float moon_halo = 0.07;    // faint glow round the disc, 0 = none
uniform float moon_pixels = 0.0;   // hard square pixels across the disc, 0 = smooth disc
uniform float moon_dirt = 0.0;     // 0..1 nibbled rim and dirty blotches (needs moon_pixels)
uniform float moon_cloud_max = 1.0; // how much of the moon a passing cloud may hide, 1 = all of it
uniform vec2 wind_start = vec2(0.0);
uniform vec2 wind_rate = vec2(0.026, 0.004);  // cloud drift per second

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// 4x4 ordered dither, 0..1 (the same kind of pattern the retro pass uses).
float b2(vec2 p) { p = mod(p, 2.0); return mod(p.x * 2.0 + p.y * 3.0, 4.0); }
float bayer(vec2 p) {
	vec2 q = mod(floor(p), 4.0);
	return (b2(q) * 4.0 + b2(floor(q * 0.5))) / 16.0 + 0.03;
}

void sky() {
	vec3 v = normalize(EYEDIR);
	float bay = bayer(FRAGCOORD.xy);

	// Gradient in a few visible steps.
	float h = clamp(v.y, 0.0, 1.0);
	float t = floor(pow(h, 0.55) * 8.0 + 0.5) / 8.0;
	vec3 col = mix(horizon, top, t);

	// Cloud bands: two octaves of value noise on a flat plane, stretched along the wind.
	float above = smoothstep(0.0, 0.14, v.y);
	vec2 p = v.xz / (v.y + 0.28);
	p = vec2(p.x * 0.55, p.y * 1.5) * 1.6 + wind_start + wind_rate * TIME;
	float n = vnoise(p) * 0.6 + vnoise(p * 2.3 + 7.0) * 0.4;
	float thr = 1.0 - cloud * 0.95;
	float dens = smoothstep(thr - 0.12, thr + 0.12, n) * above;
	float thick = smoothstep(thr + 0.1, thr + 0.4, n);
	vec3 cc = horizon * 1.3 * mix(1.0, 0.82, thick);  // night cloud = the horizon colour, a little lighter
	float a = clamp(floor(dens * 0.92 * 4.0 + bay) / 4.0, 0.0, 1.0);

	// Stars: one hashed point in a few cells of an angular grid, a slow twinkle.
	if (stars > 0.01 && v.y > 0.04) {
		vec2 uv = vec2(atan(v.x, v.z), asin(clamp(v.y, -1.0, 1.0))) * 30.0;
		vec2 id = floor(uv);
		vec2 f = fract(uv);
		float r = hash(id);
		vec2 sp = vec2(hash(id + 3.1), hash(id + 7.7)) * 0.8 + 0.1;
		float tw = 0.75 + 0.25 * sin(TIME * 2.0 + r * 40.0);
		float star = step(0.955, r) * step(length(f - sp), 0.09) * tw;
		col = mix(col, star_color, star * stars * smoothstep(0.04, 0.2, v.y));
	}

	// The moon: a disc, lit from the side the phase says; a dark side that is barely there.
	vec3 md3 = normalize(moon_dir);
	float md = dot(v, md3);
	if (moon_vis > 0.01 && md > 0.97) {
		vec3 right = normalize(cross(md3, vec3(0.0, 1.0, 0.0)));
		vec3 up2 = cross(right, md3);
		vec2 q = vec2(dot(v, right), dot(v, up2)) / moon_size;
		float rim = 1.0;
		float blotch = 0.0;
		if (moon_pixels > 0.5) {
			q = (floor(q * moon_pixels * 0.5) + 0.5) / (moon_pixels * 0.5);
			rim = 1.0 - moon_dirt * 0.22 * hash(floor(q * moon_pixels * 0.5) + 11.0) - moon_dirt * 0.1 * vnoise(q * 1.7 + 4.0);
			// Seas in two hard steps, thicker on one side, so the disc is not an even coin.
			float sea = vnoise(q * 2.1 + 5.3) * 0.65 + vnoise(q * 5.0 + 1.7) * 0.35 - 0.12 * q.x;
			blotch = moon_dirt * (0.38 * step(0.46, sea) + 0.25 * step(0.6, sea));
		}
		float rr = dot(q, q);
		if (rr < rim) {
			vec3 nrm = vec3(q, sqrt(1.0 - rr));
			float al = phase * 6.2831853;
			vec3 L = vec3(sin(al), 0.0, -cos(al));
			float lit = dot(nrm, L);
			float s = floor(clamp(lit, 0.0, 1.0) * 3.0) / 3.0;
			float mare = 1.0 - 0.18 * step(0.55, vnoise(q * 3.0 + 2.0));
			float bright = 0.07 + 0.93 * step(0.02, lit) * (0.6 + 0.4 * s) * mare;
			col = mix(col, moon_color * bright * (1.0 - blotch), moon_vis);
			a = min(a, moon_cloud_max);
		}
	}
	col += moon_color * moon_halo * smoothstep(0.985, 0.998, md) * moon_vis;

	col = mix(col, cc, a * 0.95);
	COLOR = col;
}
