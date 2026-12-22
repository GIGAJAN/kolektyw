// Station brick walls and platform from our own photos (#648), textures by tools/bake_photo_station.py, laid on by world
// position: no UVs needed. Each picture covers its part of the object exactly once; nothing repeats.
// Materials: scripts/station_photo.gd. `origin` = how far the building / platform stands from where the pictures were drawn
// (the old depot's metres), so the same pictures fit a station in another place.
shader_type spatial;

uniform int kind = 0;  // 0 = station brick, 1 = the old depot's platform with its two steps, 2 = depot 6 platform (16 m longer)
uniform vec3 origin = vec3(0.0);
uniform sampler2D gable[2] : source_color, filter_nearest_mipmap, repeat_disable;  // east x=12.25, west x=-12.25
uniform sampler2D front[4] : source_color, filter_nearest_mipmap, repeat_disable;
uniform sampler2D back[4] : source_color, filter_nearest_mipmap, repeat_disable;
uniform sampler2D wing[4] : source_color, filter_nearest_mipmap, repeat_disable;
uniform sampler2D top[5] : source_color, filter_nearest_mipmap, repeat_disable;
uniform sampler2D steps : source_color, filter_nearest_mipmap, repeat_disable;
uniform sampler2D east[2] : source_color, filter_nearest_mipmap, repeat_disable;
uniform sampler2D east_ends : source_color, filter_nearest_mipmap, repeat_disable;

varying vec3 at;
varying vec3 n;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - origin;
	n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

// Picture i of a row of four; u counts pictures from the left, v from the top. Own gradients: u jumps where pictures meet.
vec3 row4(sampler2D t[4], float u, float v) {
	int i = clamp(int(floor(u)), 0, 3);
	vec2 uv = vec2(u - float(i), v);
	vec2 dx = dFdx(vec2(u, v));
	vec2 dy = dFdy(vec2(u, v));
	if (i == 0) return textureGrad(t[0], uv, dx, dy).rgb;
	if (i == 1) return textureGrad(t[1], uv, dx, dy).rgb;
	if (i == 2) return textureGrad(t[2], uv, dx, dy).rgb;
	return textureGrad(t[3], uv, dx, dy).rgb;
}

vec3 brick() {
	bool side = abs(n.x) > 0.5;
	if (at.z < -13.02) {  // the wing, unrolled round its three walls
		float s = side ? (n.x > 0.0 ? -13.0 - at.z : 32.0 + at.z) : 9.5 - at.x;
		return row4(wing, s / 4.75, 1.0 - at.y / 3.40625);
	}
	if (side) {
		vec2 uv = vec2((n.x > 0.0 ? -5.0 - at.z : at.z + 13.0) / 8.0, 1.0 - at.y / 6.5);
		return n.x > 0.0 ? texture(gable[0], uv).rgb : texture(gable[1], uv).rgb;
	}
	if (at.y > 4.25) {  // chimneys: the sooty tip of the gable picture
		return texture(gable[0], vec2((abs(at.x) - 4.4) / 8.0, 1.0 - at.y / 6.5)).rgb;
	}
	float v = 1.0 - at.y / 4.25;
	return n.z > 0.0 ? row4(front, (at.x + 12.25) / 6.125, v) : row4(back, (12.25 - at.x) / 6.125, v);
}

// A rectangle of the steps sheet (504 x 104 px).
vec3 step_px(vec2 px) {
	return texture(steps, px / vec2(504.0, 104.0)).rgb;
}

vec3 old_steps() {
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

vec3 new_end() {
	float down = clamp(0.76 - at.y, 0.0, 0.76) * 48.0;
	if (abs(n.x) > 0.5) {
		float px = n.x > 0.0 ? (-1.65 - at.z) * 48.0 : 264.0 + (at.z + 7.15) * 48.0;
		return texture(east_ends, vec2(px, down) / vec2(367.0, 37.0)).rgb;
	}
	float row = n.y > 0.5 ? (at.z + 7.15) * 48.0 : (n.z > 0.0 ? 264.0 : 301.0) + min(down, 36.5);
	float u = (at.x - 17.5) / 8.0;
	int i = clamp(int(floor(u)), 0, 1);
	vec2 uv = vec2(u - float(i), row / 338.0);
	vec2 dx = dFdx(vec2(u, uv.y));
	vec2 dy = dFdy(vec2(u, uv.y));
	return i == 0 ? textureGrad(east[0], uv, dx, dy).rgb : textureGrad(east[1], uv, dx, dy).rgb;
}

vec3 platform() {
	if (kind == 1 && at.x > 17.45) return old_steps();
	if (kind == 2 && (at.x > 17.5 || (n.x < -0.5 && at.x > 17.0))) return new_end();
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
