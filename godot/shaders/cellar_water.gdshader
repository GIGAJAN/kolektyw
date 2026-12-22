// The shallow black water at the flooded end of the cellar corridor (#659): one flat picture laid on by world position
// (materials/cellar/water_edge.png, baked by tools/bake_cellar_water.py): wet floor, scum line, water, floating dirt.
// Its alpha also says what is what: up to 0.66 = wet floor, 0.7 to 0.97 = open water, 1 = scum and dirt on it.
// Only open water gives back a lamp, as a long dull smear toward the eye, broken up by the ripples: no mirror. It comes
// from the real lights, so it goes out with the bad bulb. Numbers: data/cellar/water.json, written into the material.
shader_type spatial;
render_mode blend_mix, depth_draw_never;

uniform sampler2D tex : source_color, filter_nearest_mipmap, repeat_disable;
uniform vec4 plan;                    // north-west corner x, z, size x, z
uniform float strength = 0.0;         // how bright the smear is (0 = no reflection)
uniform float across = 0.12;          // half width of the smear (slope of the ripples sideways)
uniform float along = 0.5;            // half length of the smear (slope toward the eye)
uniform float wobble = 0.2;           // how far single texels are thrown sideways
uniform float steps = 4.0;            // hard brightness steps
uniform float texels = 40.0;          // per metre, the ripple grain

varying vec3 at;
varying vec3 n;
varying float open_water;
varying float grain;   // throws a row sideways
varying float glint;   // makes a dash brighter or duller

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	if (n.y < 0.5) {
		discard;
	}
	vec4 c = textureGrad(tex, (at.xz - plan.xy) / plan.zw, dFdx(at).xz / plan.zw, dFdy(at).xz / plan.zw);
	ALBEDO = c.rgb;
	ALPHA = c.a;
	open_water = step(0.7, c.a) * step(c.a, 0.97);
	// Ripples lie across the corridor: thin rows, each cut into dashes, so the smear breaks into level bars.
	float row = floor(at.z * texels);
	grain = 0.65 * hash(vec2(row, 3.0)) + 0.35 * hash(vec2(row, floor(at.x * texels * 0.2 + hash(vec2(row, 9.0)) * 5.0)));
	glint = 0.5 * hash(vec2(row, 21.0)) + 0.5 * hash(vec2(row, floor(at.x * texels * 0.14 + hash(vec2(row, 15.0)) * 7.0)));
	ROUGHNESS = 0.9;
}

void light() {
	DIFFUSE_LIGHT += max(dot(NORMAL, LIGHT), 0.0) * ATTENUATION * LIGHT_COLOR / PI;
	// The slope a ripple needs to send this lamp to the eye, split into "toward the eye" and "sideways".
	vec3 h = normalize(LIGHT + VIEW);
	vec3 slope = h / max(dot(h, NORMAL), 0.05) - NORMAL;
	vec3 to_eye = normalize(VIEW - NORMAL * dot(VIEW, NORMAL) + vec3(1e-4));
	float a = dot(slope, to_eye) / along;
	float s = (dot(slope, cross(NORMAL, to_eye)) + (grain - 0.5) * wobble) / across;
	float g = exp(-(a * a + s * s)) * (0.45 + 0.9 * glint);
	g = floor(g * steps + 0.5) / steps;
	SPECULAR_LIGHT += g * strength * open_water * ATTENUATION * LIGHT_COLOR / PI;
}
