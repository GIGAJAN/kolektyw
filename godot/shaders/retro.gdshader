// The PS1 look (port of src/ui/retroPass.js): the picture is drawn small (scaling_3d_scale, set by retro_pass.gd),
// this shader blows it up with HARD pixels, then adds an ordered 4x4 Bayer dither and cuts the colours to `levels`
// per channel. Numbers come from data/retro.json (RETRO), the same file as the JS game.
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform vec2 res = vec2(768.0, 432.0);  // size of the small picture in pixels
uniform float levels = 32.0;
uniform float strength = 0.55;          // 0 = flat rounding, 1 = full Bayer

const float BAYER[16] = float[16](0., 8., 2., 10., 12., 4., 14., 6., 3., 11., 1., 9., 15., 7., 13., 5.);

void fragment() {
	vec2 cell = floor(SCREEN_UV * res);
	// Sample the middle of the small pixel: that is exactly the value the small picture had there (nearest-neighbour upscale).
	vec3 c = texture(screen_tex, (cell + 0.5) / res).rgb;
	ivec2 p = ivec2(mod(cell, 4.0));
	float b = mix(0.5, (BAYER[p.y * 4 + p.x] + 0.5) / 16.0, strength);
	COLOR = vec4(floor(c * levels + b) / levels, 1.0);
}
