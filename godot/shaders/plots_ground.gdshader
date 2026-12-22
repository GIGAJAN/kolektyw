// Allotment sample (#827): the mud. The picture lies on the ground, which you always see at a slant: the engine would then pick the
// mip level by the long direction and show big slabs, and anisotropic filtering smears the pixels. So the level is picked half
// way between both directions: whole hard texels close up, still calm far away.
shader_type spatial;
render_mode specular_schlick_ggx;

uniform sampler2D tex : source_color, filter_nearest_mipmap, repeat_disable;

void fragment() {
	vec2 at = UV * vec2(textureSize(tex, 0));
	float a = max(length(dFdx(at)), 0.001);
	float b = max(length(dFdy(at)), 0.001);
	ALBEDO = textureLod(tex, UV, max(0.5 * (log2(a) + log2(b)), 0.0)).rgb;
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
}
