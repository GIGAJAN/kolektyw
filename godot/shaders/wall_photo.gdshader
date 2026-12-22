// Brick wall from our own photos, for a wall of ANY length and height (#660). Pictures: tools/bake_photo_wall.py; materials and
// numbers: scripts/wall_photo.gd, data/wall_photo.json. Two parts:
// 1. calm bricks: one 8 m picture, shuffled in strips of 6 courses (each strip starts somewhere else), so it never lines up;
// 2. wear laid out over the WHOLE wall from its own ends, top and openings: soot under the eaves, dirt and damp from the ground,
//    streaks from the top and from window sills, old sooty and rain-washed areas. Stain shapes come from photo masks read at two
//    sizes that never meet again. The wear picks, per hard pixel, one of eight pictures of the same bricks in different states:
//    so every pixel stays a palette colour and there are no soft gradients.
shader_type spatial;

const float PPM = 64.0;     // texels per metre
const float COURSE = 7.0;   // texels per brick course
const float STRIP = 6.0;    // courses shuffled together
const float STRIPS = 12.0;  // strips in the picture
const vec2 PIC = vec2(512.0, 504.0);
const int MAX_HOLES = 16;

uniform sampler2D bricks[8] : source_color, filter_nearest_mipmap, repeat_enable;  // clean, soot 1..3, damp 1..2, washed 1..2
uniform sampler2D masks : filter_linear_mipmap, repeat_enable;  // R stains, G streaks, B grain; each value equally common
uniform bool along_z = true;         // the wall runs along z (W / E walls) or x (S / N walls)
uniform vec4 wall = vec4(0.0, 10.0, 0.0, 10.0);  // start, end (m along the wall), foot, top (m)
uniform float seed = 0.0;
uniform float start_m = 0.0;         // all walls share one pattern measured as x + z + this: it runs on round corners and from hall to hall
uniform float turn_m = -1000.0;       // x + z of the corner this wall counts back from: E and S walls, else the two sides of a corner mirror each other (-1000 = off)
uniform vec3 gable = vec3(0.0);      // foundry gables: ridge (m along the wall), ridge height, fall per metre; the soot follows the slopes (0 = off)
uniform vec3 round_at = vec3(0.0);   // chimneys and the water tower: centre x, z and radius; the bricks run round it (0 = off)
uniform vec4 holes[MAX_HOLES];       // openings: from, to, bottom, top
uniform int hole_count = 0;
uniform float lintel_h = 0.35;       // bricks stand upright over an opening, this high
uniform float lintel_extra = 0.25;   // and this much wider than it

uniform float soot_share = 0.24;     // soot under the eaves: how far down
uniform float soot_min = 0.6;
uniform float soot_max = 2.6;
uniform float soot_strength = 1.0;
uniform float damp_share = 0.17;     // dirt and damp from the ground: how far up
uniform float damp_min = 0.5;
uniform float damp_max = 1.9;
uniform float damp_strength = 1.0;
uniform float streak_amount = 0.8;   // water runs
uniform float old_soot = 0.75;       // big dark areas anywhere
uniform float washed = 0.8;          // big pale areas anywhere, and the lime line above the damp
uniform float ragged = 0.5;          // how much the grain breaks up the edges
uniform float far_calm = 0.0;         // how much coarser the bricks are read far away (0 = off)
uniform float far_from = 2.5;         // "far" starts at this many texels per screen pixel (2.5 = about 9 m at 320 lines)
uniform float stain_m = 11.0;        // size of the stain picture (m), twice
uniform float stain2_m = 4.3;
uniform float streak_m = 5.5;

varying vec3 at;
varying vec3 n;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	n = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

vec3 state(int i, vec2 uv, vec2 dx, vec2 dy) {
	if (i == 0) return textureGrad(bricks[0], uv, dx, dy).rgb;
	if (i == 1) return textureGrad(bricks[1], uv, dx, dy).rgb;
	if (i == 2) return textureGrad(bricks[2], uv, dx, dy).rgb;
	if (i == 3) return textureGrad(bricks[3], uv, dx, dy).rgb;
	if (i == 4) return textureGrad(bricks[4], uv, dx, dy).rgb;
	if (i == 5) return textureGrad(bricks[5], uv, dx, dy).rgb;
	if (i == 6) return textureGrad(bricks[6], uv, dx, dy).rgb;
	return textureGrad(bricks[7], uv, dx, dy).rgb;
}

// Two sizes of a mask, the second one turned a little: together they do not come back within any real wall.
float stains(vec2 p, float k) {
	vec2 q = vec2(p.x * 0.966 + p.y * 0.259, p.y * 0.966 - p.x * 0.259);
	return 0.6 * textureLod(masks, p / (stain_m * k) + seed * 7.3 + k, 0.0).r + 0.4 * textureLod(masks, q / (stain2_m * k) + seed * 3.1 + k * 0.7, 0.0).r;
}

float streaks(vec2 p) {
	return 0.55 * textureLod(masks, vec2(p.x / streak_m + seed * 5.7, p.y / (streak_m * 2.3)), 0.0).g
		+ 0.45 * textureLod(masks, vec2(p.x / (streak_m * 0.37) + seed * 2.9, p.y / (streak_m * 1.7) + 0.4), 0.0).g;
}

// Metres round a round body, a whole number of bricks, so the bond closes behind it.
float round_len() {
	return floor(TAU * round_at.z * PPM / 16.0 + 0.5) * 16.0 / PPM;
}

void fragment() {
	float along = along_z ? at.z : at.x;
	float out_from = along_z ? at.x : at.z;
	bool flat_face = abs(n.y) > 0.7;
	bool front = !flat_face && abs(along_z ? n.x : n.z) > 0.5;
	// metres along the wall (unrolled round the sides of pilasters and doors) and up; tops of pieces run into the wall
	bool is_round = round_at.z > 0.0 && !flat_face;
	vec2 p = flat_face ? vec2(along, out_from) : vec2(at.x + at.z, at.y);
	float way = 1.0;
	if (!flat_face) {
		if (turn_m > -999.0) {
			way = -1.0;
			p.x = 2.0 * turn_m - p.x;
		}
		p.x += start_m;
	}
	vec2 spoke = at.xz - round_at.xy;
	if (is_round) {
		p.x = atan(spoke.y, spoke.x) / TAU * round_len();
	}

	// ---- bricks
	vec2 px = p * PPM;
	vec2 dx = dFdx(px);
	vec2 dy = dFdy(px);
	if (is_round) {                                                      // the angle jumps behind the body, its slope does not
		vec2 turn = normalize(vec2(-spoke.y, spoke.x)) * PPM;
		dx.x = dot(dFdx(at.xz), turn);
		dy.x = dot(dFdy(at.xz), turn);
	}
	float size = max(length(dx), length(dy));                            // texels per screen pixel
	float calm = 1.0 + far_calm * smoothstep(far_from, far_from * 1.35, size);            // joints thinner than a screen pixel sparkle: far away read a coarser picture
	size *= calm;
	dx *= calm;
	dy *= calm;
	float cell = exp2(clamp(floor(log2(max(size, 0.001)) + 0.5), 0.0, 5.0));  // hard pixels of the picture's mip level
	for (int i = 0; i < hole_count; i++) {                               // upright bricks over the openings
		vec4 h = holes[i];
		if (front && at.y > h.w && at.y < h.w + lintel_h && along > h.x - lintel_extra && along < h.y + lintel_extra) {
			px = vec2(at.y - h.w, along - h.x) * PPM + vec2(20.0, 0.0);
			dx = dx.yx;
			dy = dy.yx;
		}
	}
	float strip = floor(px.y / (COURSE * STRIP));
	vec2 pick = vec2(hash(vec2(strip, seed * 91.0)), hash(vec2(strip + 0.5, seed * 57.0)));
	vec2 t = vec2(px.x + floor(pick.x * 32.0) * 16.0, px.y - strip * COURSE * STRIP + floor(pick.y * STRIPS) * COURSE * STRIP);
	vec2 uv = vec2(t.x, PIC.y - t.y) / PIC;

	// ---- wear, on the grid of hard pixels
	vec2 w = (floor(p * PPM / cell) + 0.5) * cell / PPM;
	float grain = textureLod(masks, (floor(p * PPM / cell) + 0.5) / 512.0, 0.0).b;
	float wa = along + way * (w.x - p.x);                                // the same spot in this wall's own metres
	if (is_round) {
		w.x = abs(w.x);                                                  // stains meet themselves behind the body
	}
	float tall = wall.w - wall.z;
	float up = w.y - wall.z;
	float below = (gable.z > 0.0 ? min(wall.w, gable.y - abs(wa - gable.x) * gable.z) : wall.w) - w.y;
	float s1 = stains(w, 1.0);
	float s2 = stains(w + vec2(31.7, 12.3), 1.6);
	float run = streaks(w);
	float soot_h = clamp(tall * soot_share, soot_min, soot_max);
	float damp_h = clamp(tall * damp_share, damp_min, damp_max);
	float dark = smoothstep(0.05, 1.0, 1.0 - below / soot_h + (s1 - 0.5) * 1.5 + (run - 0.5) * 1.1) * soot_strength;
	dark = max(dark, smoothstep(0.50, 0.85, s2 + (run - 0.5) * 0.15) * old_soot);
	// water from the leaking gutter: long thin runs, each one ends somewhere else
	float reach = tall * (0.25 + 0.75 * textureLod(masks, vec2(w.x / streak_m + seed, 0.37), 0.0).r);
	dark = max(dark, smoothstep(0.64, 0.80, run) * (1.0 - smoothstep(0.5, 1.0, below / reach)) * streak_amount);
	float wet = smoothstep(0.0, 1.0, 1.0 - up / damp_h + (s1 - 0.5) * 1.6) * damp_strength;
	for (int i = 0; i < hole_count; i++) {
		vec4 h = holes[i];
		if (h.z > 0.3 && w.y < h.z) {                                    // dirty water off a window sill, most at its two ends
			float d = min(abs(wa - h.x - 0.1), abs(wa - h.y + 0.1));
			float k = max(1.0 - d / 0.45, step(h.x, wa) * step(wa, h.y) * smoothstep(0.45, 0.8, run) * 0.8);
			dark = max(dark, clamp(k * 1.2 + (run - 0.5), 0.0, 1.0) * (1.0 - smoothstep(0.3, 1.0, (h.z - w.y) / (1.0 + 2.0 * s1))) * streak_amount);
		}
	}
	float pale = smoothstep(0.61, 0.92, stains(w + vec2(7.9, 44.1), 1.25) + (run - 0.5) * 0.2) * washed;
	float lime = exp(-pow((up - damp_h * (0.75 + s2 * 0.6)) / 0.22, 2.0)) * smoothstep(0.4, 0.7, s2) * washed;
	pale = max(pale, lime);

	float g = (grain - 0.5) * ragged * 2.0 / cell;                 // far away: clean shapes, no pepper
	int i = 0;
	if (!flat_face && wet >= dark && wet * 2.0 + g > 0.5) {
		i = 3 + int(clamp(floor(wet * 2.0 + g + 0.5), 1.0, 2.0));
	} else if (dark * 3.0 + g > 0.5) {
		i = int(clamp(floor(dark * 3.0 + g + 0.5), 1.0, 3.0));
	} else if (pale * 2.0 + g > 0.5) {
		i = 5 + int(clamp(floor(pale * 2.0 + g + 0.5), 1.0, 2.0));
	}
	ALBEDO = state(i, uv, vec2(dx.x, -dx.y) / PIC, vec2(dy.x, -dy.y) / PIC);
	ROUGHNESS = 0.9;
	METALLIC = 0.0;
	SPECULAR = 0.2;
}
