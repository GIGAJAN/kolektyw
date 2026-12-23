// A lit room seen through a window from far away (office of depot 6): under its tin shade the bulb lights the lower part of the back wall,
// so the glass glows warm below and dims in hard steps upwards. Seen only from outside (one-sided); close up it dissolves pixel by pixel
// and you look into the real room. Numbers: data/depot6/lamps.json "office".
shader_type spatial;
render_mode unshaded, shadows_disabled;

const float PPM = 64.0;
uniform sampler2D wall : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D masks : filter_linear_mipmap, repeat_enable;
uniform vec4 bulb : source_color = vec4(1.0);
uniform float strength = 3.0;
uniform float top = 2.6;       // upper edge of the window (m)
uniform float tall = 1.4;
uniform float near_m = 6.0;    // closer than this: gone, from far_m on: whole
uniform float far_m = 10.0;

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 px = floor(vec2(at.x, at.y) * PPM * 0.5) * 2.0;
	float grain = textureLod(masks, px / 512.0, 0.0).b;
	if (smoothstep(near_m, far_m, distance(at, CAMERA_POSITION_WORLD)) <= grain) {
		discard;
	}
	float down = clamp((top - at.y) / tall, 0.0, 1.0);
	float level = floor((0.45 + 0.55 * down) * 5.0 + grain * 0.6) / 5.0;
	ALBEDO = texture(wall, vec2(at.x, -at.y) * PPM / 512.0).rgb * bulb.rgb * bulb.rgb * level * strength;  // squared: smoky yellow, never white
}
