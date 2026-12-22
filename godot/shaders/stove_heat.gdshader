// Red-hot steel of the barrel stove (#682): a thin skin round the drum and its pipe that only adds heat colour to the rusty
// steel under it. The red climbs from the fire door up to the pipe as the work goes on. Hard texels, a few flat steps.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;

uniform float climb = 0.0;   // 0 = cold, 1 = red up to the pipe
uniform float bottom = 0.2;  // where the fire sits (m above the floor)
uniform float top = 1.35;    // how high the red gets at climb 1
uniform float strength = 1.0;
uniform vec3 c_red : source_color;
uniform vec3 c_fire : source_color;

varying vec3 v_pos;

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
}

void fragment() {
	vec2 q = floor(vec2(atan(v_pos.z, v_pos.x) * 0.29, v_pos.y) / 0.0125);  // 80 texels a metre
	float y = q.y * 0.0125;
	float blotch = noise(q * 0.11 + 7.0) * 0.6 + noise(q * 0.31) * 0.3 + hash(q) * 0.1;
	float edge = mix(bottom, top, climb) + (blotch - 0.5) * 0.22;
	float h = clamp((edge - y) / 0.4, 0.0, 1.0) * smoothstep(bottom - 0.12, bottom + 0.08, y);
	h *= (0.45 + 0.9 * blotch) * smoothstep(0.0, 0.12, climb) * strength;
	h = floor(h * 5.0 + 0.5) / 5.0;
	// Deeper than the palette reds: added on lit rust in a brightly set camera they would turn pink.
	ALBEDO = pow(mix(c_red, c_fire, smoothstep(0.6, 1.2, h)), vec3(1.7)) * h * 0.42;
}
