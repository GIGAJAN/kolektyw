// Allotment sample (#827): see-through things made of thin lines (wire mesh, dry weeds, torn felt and plastic).
// Close up: a plain hard cut, whole texels. Far away one wire is thinner than a screen pixel: a hard cut would then make it
// blink in and out as you walk. So by mip level it goes over to a 4x4 Bayer screen of the small PS1 picture: the share of
// pixels drawn is the share of wire in that spot, and it stays put. No blending, so no sorting faults.
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

uniform sampler2D tex : source_color, filter_nearest_mipmap, repeat_disable;
uniform float soft_from = 0.2;  // mip level where the dot screen starts
uniform float soft_to = 1.1;    // and where it has taken over
uniform float gain = 1.0;       // above 1: more wire far away than there really is

const float BAYER[16] = float[16](0., 8., 2., 10., 12., 4., 14., 6., 3., 11., 1., 9., 15., 7., 13., 5.);

void fragment() {
	vec4 t = texture(tex, UV);
	vec2 at = UV * vec2(textureSize(tex, 0));
	float lod = log2(max(max(length(dFdx(at)), length(dFdy(at))), 0.001));
	float k = smoothstep(soft_from, soft_to, lod);
	ivec2 p = ivec2(mod(FRAGCOORD.xy, 4.0));
	float dots = (BAYER[p.y * 4 + p.x] + 0.5) / 16.0;
	float share = mix(t.a, textureLod(tex, UV, lod + 1.5).a, k);  // a wider patch: an even veil, no clumps
	if (share * mix(1.0, gain, k) < mix(0.5, dots, k)) {
		discard;
	}
	ALBEDO = t.rgb * COLOR.rgb;  // a tint per piece in the whole garden (#828); white in the sample, whose meshes have no colours
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
}
