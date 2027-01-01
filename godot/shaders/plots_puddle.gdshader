// The puddles of the allotment garden (#828) and of the old road outside its gate (#1189), one picture, one draw call.
// COLOR.r = 0: a puddle in the garden, as accepted: the picture shines a little by itself (#949).
// COLOR.r = 1: standing water in a rut. The picture's alpha says what lies here: 1 = water, about 0.7 = wet mud of the torn shore, 0 = nothing. The
// water is black; what shows in it is the real sky of the hour, broken up by the trunks and tree tops that stand round the road: they are worked out
// from the way you look, so the streaks run towards you, as in real water, and never lie across it like stripes on cloth. Numbers: data/plots/site.json "water_look".
shader_type spatial;
render_mode specular_schlick_ggx;

uniform sampler2D tex : source_color, filter_nearest_mipmap, repeat_disable;
uniform float glow = 0.1;         // the garden's puddles: their own shine
uniform float sky = 0.6;          // the road's: how strongly the sky lies in the water
uniform float gaps = 0.35;        // how much of it comes through between the trunks
uniform vec2 tops = vec2(0.24, 0.34);  // the tree tops in the water: sine of the lowest one's height over the horizon, and how much the highest is higher

varying vec3 w_pos;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float line(float x) {
	float i = floor(x);
	return mix(hash12(vec2(i, 3.0)), hash12(vec2(i + 1.0, 3.0)), smoothstep(0.0, 1.0, x - i));
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), f.x), mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 t = texture(tex, UV);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	ALBEDO = t.rgb;
	ROUGHNESS = 0.3;
	SPECULAR = 0.28;
	if (COLOR.r < 0.5) {
		EMISSION = t.rgb * glow;
	} else if (t.a < 0.85) {
		ROUGHNESS = 0.55;  // wet mud
		SPECULAR = 0.3;
	} else {
		vec3 at = vec3((floor(w_pos.xz * 40.0) + 0.5) / 40.0, w_pos.y).xzy;  // the same hard texels as the ground
		vec3 r = reflect(normalize(at - CAMERA_POSITION_WORLD), vec3(0.0, 1.0, 0.0));
		float az = atan(r.x, r.z) + 0.02 * (hash12(floor(w_pos.xz * 40.0)) - 0.5) + 0.03 * sin(at.x * 23.0 + 4.0 * sin(at.z * 9.0));
		float high = tops.x + tops.y * (0.65 * line(az * 5.0 + 40.0) + 0.35 * line(az * 23.0 + 90.0));
		float open = r.y > high ? 1.0 : gaps * step(0.55, line(az * 31.0 + 200.0)) * (0.4 + 0.6 * step(0.4, line(az * 6.0 + 300.0)));
		vec2 up = r.xz / max(r.y, 0.05) * 9.0;  // ragged crowns over the road, thinner towards the middle of the sky
		open *= step(mix(0.62, 0.34, r.y), 0.55 * vnoise(up * 0.45) + 0.45 * vnoise(up * 2.4 + 31.0));
		ROUGHNESS = 0.12;
		SPECULAR = 0.2;
		if (open > 0.0) {  // a mirror of the sky, weaker the steeper you look down into it
			METALLIC = 1.0;
			ALBEDO = t.rgb + vec3(sky * open * (0.22 + 0.78 * pow(1.0 - clamp(r.y, 0.0, 1.0), 2.5)));
		}
	}
}
