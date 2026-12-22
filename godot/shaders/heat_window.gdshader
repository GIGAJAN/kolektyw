// What is seen through a cellar window when the neighbours watch it (#683): a figure from materials/heat/ standing or walking by, the
// glare of a torch held to the glass, a blue car lamp turning outside. Everything on the texels of the pane, no soft edges.
// All of it is 0 by default: the quad is then invisible (and heat_signs.gd hides it anyway).
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform sampler2D figure : source_color, filter_nearest, repeat_disable;
uniform float who = 0.0;                 // 1 = the figure is there
uniform float shift = 0.0;               // window widths the figure stands off its place (walking by)
uniform vec2 texels = vec2(160.0, 72.0);
uniform vec2 torch = vec2(0.5, 0.5);     // where the torch is, 0..1 of the window
uniform float torch_k = 0.0;
uniform float blue = 0.0;                // 0..1, how much the lamp faces us now
uniform float blue_from = 0.0;           // 0..1, the place in the window it comes from
uniform vec3 c_torch : source_color = vec3(1.0);
uniform vec3 c_blue : source_color = vec3(0.0);

float bayer(vec2 p) {
	int x = int(p.x) & 3;
	int y = int(p.y) & 3;
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[y * 4 + x]) + 0.5) / 16.0;
}

void fragment() {
	vec2 px = floor(UV * texels);
	vec2 uv = (px + 0.5) / texels;
	float th = bayer(px);
	vec3 col = vec3(0.0);
	float a = 0.0;
	// The pane itself, lit blue from one side
	float b = clamp(blue * (1.25 - 0.8 * abs(uv.x - blue_from)), 0.0, 1.0);
	b = floor(b * 4.0 + th) / 4.0;
	col = c_blue * (0.6 + 3.4 * b);
	a = min(1.0, b * 1.4);
	vec2 at = uv - vec2(shift, 0.0);
	if (who > 0.5 && at.x >= 0.0 && at.x <= 1.0) {
		vec4 f = texture(figure, at);
		if (f.a > 0.5) {
			col = f.rgb + c_blue * b * 0.35;
			a = 1.0;
		}
	}
	// The torch: a burnt-out middle, a ring, then a glow that breaks up in pixels on the dirty glass
	float d = length((uv - torch) * vec2(texels.x / texels.y, 1.0));
	float glow = clamp(1.0 - (d - 0.10) / 0.5, 0.0, 1.0);
	glow = floor(glow * glow * 5.0 + th) / 5.0 * torch_k;
	col = mix(col, c_torch, glow * 0.75);
	a = max(a, glow * 0.85);
	if (d < 0.135 && torch_k > 0.0) {
		col = mix(col, c_torch * (d < 0.09 ? 2.2 : 1.3), torch_k);
		a = max(a, torch_k);
	}
	ALBEDO = col;
	ALPHA = a;
}
