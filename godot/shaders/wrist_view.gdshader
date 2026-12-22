// The raised arm over the game (#675): the small picture of wristwatch_view.gd blown up with the same hard pixels, Bayer
// dither and colour levels as the game's own (retro.gdshader). Where there is no arm, only the corners of the screen darken.
shader_type canvas_item;

uniform vec2 res = vec2(768.0, 432.0);  // size of the small picture in pixels
uniform float levels = 32.0;
uniform float strength = 0.55;
uniform vec3 dark : source_color = vec3(0.0);
uniform float edge = 0.0;               // how dark the corners get
uniform float clear_to = 0.5;           // the middle stays clear up to here (1 = the corner)

const float BAYER[16] = float[16](0., 8., 2., 10., 12., 4., 14., 6., 3., 11., 1., 9., 15., 7., 13., 5.);

void fragment() {
	vec2 cell = floor(UV * res);
	vec4 c = texture(TEXTURE, (cell + 0.5) / res);
	ivec2 p = ivec2(mod(cell, 4.0));
	float bayer = (BAYER[p.y * 4 + p.x] + 0.5) / 16.0;
	if (c.a > 0.5) {
		COLOR = vec4(floor(c.rgb * levels + mix(0.5, bayer, strength)) / levels, 1.0);
	} else {
		float far = length((cell + 0.5) / res - 0.5) / length(vec2(0.5));
		float a = edge * smoothstep(clear_to, 1.0, far);
		COLOR = vec4(dark, floor(a * 12.0 + bayer) / 12.0);
	}
}
