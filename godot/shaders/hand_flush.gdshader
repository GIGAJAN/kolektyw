// Your own hands seen close (#955, scripts/cuff_hand_mesh.gd): the picture of the first-person arms, lit like them (matte, no shine), and
// blood in the finger tips when you force something: whole texels turn red, tip first, never a smooth tint. Vertex colour red = how near a
// tip. OFF (the plain arm) while "force" is 0.
shader_type spatial;
render_mode specular_disabled;

uniform sampler2D sheet : source_color, filter_nearest_mipmap;
uniform vec3 flush : source_color;
uniform vec3 flush_deep : source_color;
uniform float force : hint_range(0.0, 1.0) = 0.0;
const float SHEET = 512.0;

float speck(vec2 c) {
	return fract(sin(dot(c, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec3 skin = texture(sheet, UV).rgb;
	vec2 texel = floor(UV * SHEET);
	float blood = COLOR.r * 1.7 * force;
	float light = dot(skin, vec3(0.333));
	// the creases stay dark, so the hand keeps its drawing
	if (light > 0.05 && speck(texel) < blood * 0.85) {
		skin = mix(skin, speck(texel + 7.0) < 0.3 ? flush_deep : flush, 0.75);
	}
	ALBEDO = skin;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
