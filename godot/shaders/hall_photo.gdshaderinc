// Shared by the photo surfaces inside the wagon hall (#698): shaders/hall_floor_photo, hall_wall_photo and hall_concrete_photo.
// Every surface has its picture in several states of wear (tools/bake_photo_hall.py); wear laid out over the WHOLE hall by position picks
// one state per hard pixel. So nothing big repeats, there are no soft gradients and every pixel stays a palette colour.

const float PPM = 64.0;    // texels per metre
const float PIC_PX = 512.0;

uniform sampler2D masks : filter_linear_mipmap, repeat_enable;       // wall_masks.png: R stains, G water runs, B grain
uniform sampler2D hall_masks : filter_linear_mipmap, repeat_enable;  // hall_masks.png: R peeling, G oil and puddles, B pits
uniform float far_calm = 3.0;   // how much coarser the picture is read far away: detail thinner than a screen pixel sparkles
uniform float far_from = 2.5;   // "far" starts at this many texels per screen pixel
uniform float ragged = 0.22;    // how much the grain breaks up the edges

varying vec3 at;
varying vec3 n;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

vec2 turned(vec2 p) {
	return vec2(p.x * 0.966 + p.y * 0.259, p.y * 0.966 - p.x * 0.259);
}

// Two sizes of a mask, one of them turned: together they do not come back within the hall. Sums lie closer to 0.5 than each part.
float stains(vec2 p, float size) {
	return 0.6 * textureLod(masks, p / size, 0.0).r + 0.4 * textureLod(masks, turned(p) / (size * 0.39) + 0.37, 0.0).r;
}
float runs(vec2 p) {
	return 0.55 * textureLod(masks, vec2(p.x / 5.5, p.y / 12.6), 0.0).g + 0.45 * textureLod(masks, vec2(p.x / 2.03 + 0.3, p.y / 9.3 + 0.4), 0.0).g;
}
float peeling(vec2 p) {
	return 0.62 * textureLod(hall_masks, p / 4.7, 0.0).r + 0.38 * textureLod(hall_masks, turned(p) / 11.9 + 0.21, 0.0).r;
}
float oil(vec2 p) {
	return 0.58 * textureLod(hall_masks, p / 6.1, 0.0).g + 0.42 * textureLod(hall_masks, turned(p.yx) / 3.7 + 0.43, 0.0).g;
}
