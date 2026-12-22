// The glow of a town far beyond the wood round the allotment garden (#949): one bent band behind the trees and the chimney, brightest low in
// the middle, gone at both ends and at the top. Cut into a few hard dithered steps like the sky, added to it, lights nothing.
// UV: x along the band, y = 0 at the top. Numbers: data/plots/site.json "night" / "glow".
shader_type spatial;
render_mode unshaded, blend_add, fog_disabled, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec3 color : source_color;
uniform float strength = 0.1;
uniform float steps = 6.0;

const float BAYER[16] = float[16](0., 8., 2., 10., 12., 4., 14., 6., 3., 11., 1., 9., 15., 7., 13., 5.);

void fragment() {
	float side = 1.0 - abs(UV.x * 2.0 - 1.0);
	float lump = 0.88 + 0.12 * sin(UV.x * 21.0) * sin(UV.x * 8.0 + 1.0);  // no clean arch: low cloud over it is uneven
	float k = smoothstep(0.0, 0.85, side) * pow(UV.y, 1.7) * lump;
	ivec2 p = ivec2(mod(FRAGCOORD.xy, 4.0));
	k = floor(k * steps + (BAYER[p.y * 4 + p.x] + 0.5) / 16.0) / steps;
	ALBEDO = color * strength * k;
}
