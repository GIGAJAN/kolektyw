// PREVIEW ONLY (tools/look_compare_moods.gd, #648): puts the photo textures of tools/bake_photo_station.py on the
// depot's station walls and platform by world position, so the existing meshes stay as they are.
// Each texture covers its part of the object exactly once; nothing repeats on a face the player sees.
shader_type spatial;

uniform int kind = 0;  // 0 = station brick, 1 = platform and its steps
uniform sampler2D gable : source_color, filter_nearest_mipmap, repeat_disable;
uniform sampler2D front[4] : source_color, filter_nearest_mipmap, repeat_disable;
uniform sampler2D top[5] : source_color, filter_nearest_mipmap, repeat_disable;
uniform sampler2D steps : source_color, filter_nearest_mipmap, repeat_disable;

varying vec3 at;
varying vec3 n;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

// A rectangle of the steps sheet (504 x 104 px).
vec3 step_px(vec2 px) {
	return texture(steps, px / vec2(504.0, 104.0)).rgb;
}

vec3 brick() {
	if (abs(n.x) > 0.5) {
		return texture(gable, vec2((-5.0 - at.z) / 8.0, 1.0 - at.y / 6.5)).rgb;
	}
	float u = (at.x + 12.25) / 6.125;
	int i = clamp(int(floor(u)), 0, 3);
	vec2 uv = vec2(u - float(i), 1.0 - at.y / 4.25);
	vec2 dx = dFdx(vec2(u, uv.y));
	vec2 dy = dFdy(vec2(u, uv.y));
	if (i == 0) return textureGrad(front[0], uv, dx, dy).rgb;
	if (i == 1) return textureGrad(front[1], uv, dx, dy).rgb;
	if (i == 2) return textureGrad(front[2], uv, dx, dy).rgb;
	return textureGrad(front[3], uv, dx, dy).rgb;
}

vec3 platform() {
	if (at.x > 17.45) {
		float x2 = step(18.65, at.x);  // second (lower) step
		if (n.y > 0.5) {
			// sheet rows run away from the riser (+x), columns along z
			float run = at.x - mix(17.5, 18.7, x2);
			return step_px(vec2(x2 * 122.0 + (at.z + 4.4) * 48.0, 42.0 + run * 48.0));
		}
		if (abs(n.x) > 0.5) {
			if (at.x < 17.6) return step_px(vec2((at.z + 5.0) * 48.0, (0.76 - at.y) * 48.0));
			return step_px(vec2(mix(168.0, 290.0, step(19.5, at.x)) + (at.z + 4.4) * 48.0, (mix(0.5, 0.25, step(19.5, at.x)) - at.y) * 48.0));
		}
		return step_px(vec2(410.0 + (at.x - 17.5) * 39.0, (0.5 - at.y) * 48.0));
	}
	float u = (at.x + 35.0) / 10.5;
	int i = clamp(int(floor(u)), 0, 4);
	float row = n.y > 0.5 ? (at.z + 5.0) * 48.0 : 161.0 + clamp(0.76 - at.y, 0.0, 0.76) * 48.0;
	vec2 uv = vec2(u - float(i), row / 198.0);
	vec2 dx = dFdx(vec2(u, uv.y));
	vec2 dy = dFdy(vec2(u, uv.y));
	if (i == 0) return textureGrad(top[0], uv, dx, dy).rgb;
	if (i == 1) return textureGrad(top[1], uv, dx, dy).rgb;
	if (i == 2) return textureGrad(top[2], uv, dx, dy).rgb;
	if (i == 3) return textureGrad(top[3], uv, dx, dy).rgb;
	return textureGrad(top[4], uv, dx, dy).rgb;
}

void fragment() {
	ALBEDO = kind == 0 ? brick() : platform();
	ROUGHNESS = 0.9;
	METALLIC = 0.0;
	SPECULAR = 0.2;
}
