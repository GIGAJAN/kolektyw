// What you see through the door of the barrel stove (#682). The baked drum is solid, so the inside is not real geometry:
// this shader sits on one flat quad in the door and walks each view ray into a make-believe firebox behind it (sooty walls,
// an ember bed, a tangle of cable read from a small height map, three rows of flames). It shifts with the player's head
// like a real hole. Everything is snapped to fat square texels. Unshaded on purpose: the fire is the light.
// Picture data: stove_fire_art.gd. Numbers: data/stove_fire.json, pushed by stove_fire.gd.
shader_type spatial;
render_mode unshaded, shadows_disabled;

uniform sampler2D pile : filter_nearest, repeat_disable;  // r = height / 0.2 m, g = when it burns 0..1, b = shade, a = wire core (1) or sheath only (0.5)
uniform float work = -1.0;      // 0..1 how far the insulation has burnt; below 0: no cable in the stove
uniform float glow = 0.0;       // how hot the bare metal is
uniform float flame = 0.0;      // height of the flames
uniform float embers = 0.4;     // brightness of the ember bed
uniform float tick = 0.0;       // whole number, one step per flame picture
uniform float exposure = 0.5;   // the cellar camera is set bright: without this the fire washes out to white
uniform vec3 c_black : source_color;
uniform vec3 c_soot : source_color;
uniform vec3 c_sheath : source_color;
uniform vec3 c_metal : source_color;
uniform vec3 c_red : source_color;
uniform vec3 c_fire : source_color;
uniform vec3 c_hot : source_color;

const vec3 LO = vec3(-0.22, 0.24, -0.2);   // the firebox: back, grate, side
const vec3 HI = vec3(0.335, 0.66, 0.2);
const float TEXEL = 0.0087;
const int STEPS = 56;

varying vec3 v_pos;
varying vec3 v_cam;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	v_pos = VERTEX;
	v_cam = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

vec4 cell_at(vec2 xz) {
	return texture(pile, vec2((xz.y - LO.z) / (HI.z - LO.z), (xz.x - LO.x) / (HI.x - LO.x)));
}

// Height of the tangle over the grate now: burnt sheath is gone, the bare wire sinks a little.
float height_now(vec4 c) {
	if (work < 0.0 || c.a < 0.25) {
		return 0.0;
	}
	float burnt = step(c.g, work);
	if (burnt > 0.5 && c.a < 0.75) {
		return 0.0;
	}
	return c.r * 0.2 * (1.0 - 0.35 * work);
}

vec3 ember_bed(vec2 xz) {
	vec2 q = floor(xz / TEXEL);
	float n = noise(q * 0.33) * 0.6 + hash(q) * 0.4;
	float breath = 0.85 + 0.15 * sin(tick * 0.35 + n * 20.0);
	float e = n * breath * embers * 1.5;
	vec3 c = mix(c_black, c_soot, step(0.35, n));
	c = mix(c, c_red * 0.45, step(0.36, e));
	c = mix(c, c_red, step(0.56, e));
	return mix(c, c_fire, step(0.8, e));
}

// One row of flames standing across the stove at depth x: hard-edged tongues, three colours.
vec4 flames(vec3 p, float row) {
	float z = floor(p.z / TEXEL);
	float y = floor((p.y - LO.y) / TEXEL);
	float t = tick + row * 17.0;
	float tongue = noise(vec2(z * 0.19 + row * 9.0, t * 0.45)) * 0.75 + noise(vec2(z * 0.5, t * 0.9 + row)) * 0.35;
	float lick = noise(vec2(z * 0.35 + row * 5.0, y * 0.22 - t * 1.3));
	float top = (tongue * 1.5 - 0.35) * flame * 40.0 * (0.75 + 0.5 * lick);
	float k = y / max(top, 0.01);
	if (top < 1.0 || k > 1.0 || y < 4.0 * hash(vec2(z, row))) {  // ragged at the foot too
		return vec4(0.0);
	}
	float ragged = 0.1 * hash(vec2(z, t)) + 0.12 * lick;  // no straight line between two colours
	k += ragged;
	vec3 c = (k < 0.5 && lick > 0.6 && y > 4.0) ? c_hot : (k < 0.68 ? c_fire : c_red);
	return vec4(c, 1.0);
}

void fragment() {
	vec3 dir = normalize(v_pos - v_cam);
	vec3 p = v_pos;
	float len = 0.75 / float(STEPS);
	vec2 old_cell = vec2(-999.0);
	vec3 c = c_black;
	bool found = false;
	float lit = 0.18 + 0.5 * embers + 0.9 * flame;
	for (int i = 0; i < STEPS && !found; i++) {
		vec3 q = p + dir * len;
		for (int r = 0; r < 3; r++) {  // did this step pass through a row of flames?
			float x = 0.23 - 0.15 * float(r);
			if (flame > 0.02 && p.x >= x && q.x < x) {
				vec4 f = flames(mix(p, q, (p.x - x) / (p.x - q.x)), float(r));
				if (f.a > 0.5) {
					c = f.rgb;
					found = true;
					break;
				}
			}
		}
		if (found) {
			break;
		}
		p = q;
		if (p.x < LO.x || abs(p.z) > HI.z || p.y > HI.y) {  // sooty wall: lit from below, the light dies upwards
			vec2 s = floor(vec2(p.x < LO.x ? p.z : p.x, p.y) / TEXEL);
			float up = clamp((p.y - LO.y) / (HI.y - LO.y), 0.0, 1.0);
			float n = 0.6 * noise(s * 0.25) + 0.4 * hash(s);
			c = mix(c_black, c_soot, n) + c_red * floor(lit * (1.0 - up) * (0.35 + 0.65 * n) * 5.0) / 5.0 * 0.4;
			found = true;
			break;
		}
		vec2 xz = (floor(p.xz / TEXEL) + 0.5) * TEXEL;
		vec4 cell = cell_at(xz);
		float h = height_now(cell);
		if (p.y > LO.y + h) {
			old_cell = xz;
			continue;
		}
		float under = LO.y + h - p.y;
		bool bare = h > 0.0 && cell.g <= work;
		if (bare && under > TEXEL * 2.6 && p.y > LO.y) {  // a bare wire is thin: look on under it
			continue;
		}
		found = true;
		if (h <= 0.0 || p.y <= LO.y) {
			c = ember_bed(p.xz);
			break;
		}
		float side = (under > TEXEL * 0.8) ? 0.6 : 1.0;
		float edge = work - cell.g;
		if (edge < 0.0) {  // still in its sheath: black, its back catching the fire
			c = c_sheath * (0.4 + 2.2 * cell.b * side) + c_red * step(0.62, cell.b * side) * (0.12 + lit * 0.2);
			c = mix(c, c_fire, step(-0.05, edge) * step(0.5, hash(xz * 91.0 + tick)) * step(0.01, work));
		} else {  // burnt bare: metal, red-hot while the glow lasts
			// High wires are brighter than the ones deep in the heap; the back of the wire catches most.
			float m = (clamp((cell.b - 0.86) / 0.14, 0.0, 1.0) * 0.45 + cell.r * 0.55 + hash(xz * 57.0) * 0.18) * (side < 1.0 ? 0.62 : 1.0);
			vec3 cold = c_metal * (0.12 + 0.6 * m);
			vec3 hot = mix(c_red, c_fire, step(0.42, m));
			hot = mix(hot, c_hot, step(0.93, m));
			c = mix(cold, hot, floor(clamp(glow, 0.0, 1.0) * 6.0 + 0.5) / 6.0);
		}
	}
	ALBEDO = pow(c, vec3(1.3)) * exposure;
}
