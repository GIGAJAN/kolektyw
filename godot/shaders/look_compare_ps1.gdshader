// PREVIEW ONLY (tools/look_compare.gd, variant D): the PS1 wobble on plain StandardMaterial3D surfaces.
// - vertices snap to a coarse screen grid (`grid`, 320x240), so edges sit in steps and jump when the camera moves;
// - textures are mapped affine (no perspective correction), so they bend and slide on slanted faces.
// look_compare.gd fills in the render_mode line and copies the colours/textures from the original material.
// `wobble` 0 = both effects off: the picture must then match the original material (the tool can check that).
shader_type spatial;
//RENDER_MODE

uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D albedo_tex : source_color, filter_nearest_mipmap, repeat_enable, hint_default_white;
uniform sampler2D albedo_tex_linear : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;
uniform bool tex_nearest = true;
uniform bool use_vertex_color = false;
uniform bool vertex_color_srgb = false;
uniform float roughness = 1.0;
uniform float metallic = 0.0;
uniform float specular = 0.5;
uniform vec3 emission : source_color = vec3(0.0);
uniform float emission_energy = 0.0;
uniform vec3 uv_scale = vec3(1.0);
uniform vec3 uv_offset = vec3(0.0);
uniform bool triplanar = false;        // same projection as StandardMaterial3D's uv1_triplanar
uniform bool triplanar_world = false;
uniform float triplanar_sharpness = 1.0;
uniform vec2 grid = vec2(320.0, 240.0);
uniform float wobble = 1.0;

varying vec4 uvw;  // uv * w and w: dividing them per pixel gives the affine (screen-linear) uv
varying vec3 tri_n;

vec4 tex(vec2 uv) {
	return tex_nearest ? texture(albedo_tex, uv) : texture(albedo_tex_linear, uv);
}

void vertex() {
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	float w = 1.0;
	if (!IN_SHADOW_PASS && wobble > 0.5) {
		if (clip.w > 0.05) {
			clip.xy = round(clip.xy / clip.w * grid * 0.5) / (grid * 0.5) * clip.w;
		}
		w = max(clip.w, 0.05);
	}
	POSITION = clip;
	vec3 uv = vec3(UV * uv_scale.xy + uv_offset.xy, 0.0);
	if (triplanar) {
		vec3 n = triplanar_world ? normalize(MODEL_NORMAL_MATRIX * NORMAL) : NORMAL;
		tri_n = pow(abs(n), vec3(triplanar_sharpness));
		tri_n /= dot(tri_n, vec3(1.0));
		vec3 at = triplanar_world ? (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz : VERTEX;
		uv = (at * uv_scale + uv_offset) * vec3(1.0, -1.0, 1.0);
	}
	uvw = vec4(uv * w, w);
	if (vertex_color_srgb) {
		COLOR.rgb = mix(pow((COLOR.rgb + vec3(0.055)) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, lessThan(COLOR.rgb, vec3(0.04045)));
	}
}

void fragment() {
	vec3 uv = uvw.xyz / uvw.w;
	vec4 c = albedo;
	if (triplanar) {
		c *= tex(uv.xy) * tri_n.z + tex(uv.xz) * tri_n.y + tex(uv.zy * vec2(-1.0, 1.0)) * tri_n.x;
	} else {
		c *= tex(uv.xy);
	}
	if (use_vertex_color) {
		c *= COLOR;
	}
	ALBEDO = c.rgb;
	ROUGHNESS = roughness;
	METALLIC = metallic;
	SPECULAR = specular;
	EMISSION = emission * emission_energy;
	//ALPHA
}
