// The lit part of a paraffin tail lantern (#1135, scripts/depot6/depot6_tail_lamps.gd): the red glass, and a weak hard-edged red on the boards
// right behind it. All fake: no light, no halo. Drawn only while the pair burns. UV2.x: 0 = the glass (UV = -1..1 from its middle), 1 = the boards (UV = metres from the lantern). UV2.y = its own beat, so two flames never waver together.
// Numbers: data/depot6/tail_lamps.json "glow"; the fog is the place's own.
shader_type spatial;
render_mode unshaded, blend_mix, fog_disabled, shadows_disabled, depth_draw_never, cull_disabled;

uniform vec3 color : source_color;
uniform float lit = 0.0;          // 0 = dead, 1 = burns
uniform float radius = 0.055;     // of the glass (m)
uniform float tone = 0.62;
uniform float tremble = 0.14;
uniform float min_px = 2.2;
uniform float fog_most = 0.45;
uniform float wash = 0.05;
uniform float wash_m = 0.30;
uniform vec3 fog_color : source_color;
uniform float fog_begin = 6.0;
uniform float fog_end = 49.0;

const float TEXELS = 64.0;        // hard pixels of the wagons
const float BAYER[16] = float[16](0., 8., 2., 10., 12., 4., 14., 6., 3., 11., 1., 9., 15., 7., 13., 5.);

varying flat vec2 what;
varying float grown;

void vertex() {
	what = UV2;
	grown = 1.0;
	if (UV2.x < 0.5) {   // far away the glass is less than a pixel wide: keep it a small hard point instead of letting it blink in and out
		float far = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
		float px = 2.0 * far / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
		grown = max(1.0, min_px * 0.5 * px / radius);
		VERTEX += transpose(mat3(MODELVIEW_MATRIX)) * vec3(UV, 0.0) * radius * (grown - 1.0);   // what is added faces the eye: seen aslant it is still a point
	}
}

float bayer(vec2 cell) {
	ivec2 p = ivec2(mod(cell, 4.0));
	return (BAYER[p.y * 4 + p.x] + 0.5) / 16.0;
}

void fragment() {
	float t = TIME;
	float b = what.y;
	float waver = 0.5 * sin(t * 1.7 + b) + 0.3 * sin(t * 2.9 + b * 2.3) + 0.2 * sin(t * 5.1 + b * 4.1);   // slow and uneven, never off
	float flame = lit * (1.0 + tremble * waver);
	float f = smoothstep(fog_begin, fog_end, length(VERTEX));
	if (what.x < 0.5) {
		vec2 q = grown > 1.5 ? vec2(0.0) : (floor(UV * 9.0) + 0.5) / 9.0;                       // the glass in hard pixels
		float r = length(q - vec2(0.0, -0.18));                                                // the wick stands low
		float k = r < 0.36 * sqrt(max(flame, 0.0)) ? 1.0 : (r < 0.72 ? 0.68 : 0.42);           // flame, ground glass, rim
		ALBEDO = mix(color * tone * k * flame, fog_color, f * fog_most);
		ALPHA = clamp(lit * 1.5, 0.0, 1.0);
	} else {
		vec2 cell = floor(UV * TEXELS);
		vec2 m = (cell + 0.5) / TEXELS;
		float k = 1.0 - length(m * vec2(1.0, 0.85)) / wash_m;
		k = clamp(k * 1.5, 0.0, 0.9) * flame;
		if (k <= bayer(cell)) discard;
		ALBEDO = color;
		ALPHA = wash * (1.0 - f);
	}
}
