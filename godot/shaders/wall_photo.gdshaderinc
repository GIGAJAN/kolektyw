
const float PPM = 64.0;     // texels per metre
const float COURSE = 7.0;   // texels per brick course
const float STRIP = 6.0;    // courses shuffled together
const float STRIPS = 12.0;  // strips in the picture
const vec2 PIC = vec2(512.0, 504.0);
const int MAX_HOLES = 16;

#ifdef SHARED
// One material for many walls (#714): the numbers of a wall stand in one row of `sheet`, its row number comes with every corner (UV2.x).
// Texels of a row: 0 = wall, 1 = turn_m, kind, along_z, number of openings, 2 = lintel height, extra width, height of a cast foot, tidy 0..1, + 2 for pale mouldings (the warehouse: step of its cut-out), 3.. = openings.
uniform sampler2DArray pics : source_color, filter_nearest_mipmap, repeat_enable;      // grey brick, then red brick, each in the eight states
uniform sampler2DArray plasters : source_color, filter_nearest_mipmap, repeat_enable;  // plaster: pale, base, grime, soot, damp; then cast concrete
uniform sampler2D sheet : filter_nearest, repeat_disable;
uniform float peel_share = 0.12;     // plaster that has come off the bricks
// A building kept a little better than the rest (its row says how much, 0 = like all others, 1 = all of this):
uniform float tidy_clouds = 0.25;    // what is left of the big dark areas
uniform float tidy_soot_m = 0.9;     // soot under the eaves reaches down this far (m)
uniform float tidy_damp_m = 0.6;     // damp from the ground reaches this high (m)
uniform float tidy_runs = 0.8;       // what is left of the water runs' strength
uniform float tidy_thin = 0.08;      // the runs get thinner and fewer
uniform float tidy_peel = 0.14;      // less plaster has fallen,
uniform float tidy_low = 0.16;       // and more of that low down
varying flat float row;
const float GREY = 0.0;
const float RED = 1.0;
const float PLASTER = 2.0;
#ifdef CUT
uniform sampler2D cut : filter_nearest, repeat_disable;  // the warehouse: where its walls have openings (white = wall), laid on by UV
#endif
#else
uniform sampler2D bricks[8] : source_color, filter_nearest_mipmap, repeat_enable;  // clean, soot 1..3, damp 1..2, washed 1..2
#endif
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
uniform vec4 deep_soot : source_color = vec4(0.0);  // rooms full of smoke: soot colour, and how far (a) sooty bricks go towards it (0 = off, the pictures as they are)
uniform float coal_m = 0.0;          // coal dust on the foot of the wall, about this high (m, 0 = off); counts as the darkest soot
uniform float washed = 0.8;          // big pale areas anywhere, and the lime line above the damp
uniform float ragged = 0.5;          // how much the grain breaks up the edges
uniform float tone = 1.0;            // how light the whole wall is (1 = as photographed)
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
#ifdef SHARED
	row = UV2.x;
#endif
}

#ifndef SHARED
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
#endif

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
	float tidy = 0.0;
#ifdef SHARED
	int line = int(row + 0.5);
	vec4 whole = texelFetch(sheet, ivec2(0, line), 0);
	vec4 what = texelFetch(sheet, ivec2(1, line), 0);
	vec4 trim = texelFetch(sheet, ivec2(2, line), 0);
	float turn_at = what.x;
	float kind = what.y;
	bool on_z = what.z > 0.5;
	int openings = int(what.w + 0.5);
	float lintel = trim.x;
	float lintel_more = trim.y;
#define HOLE(i) texelFetch(sheet, ivec2(3 + i, line), 0)
#ifndef CUT
	tidy = trim.w > 1.5 ? trim.w - 2.0 : trim.w;
#endif
#ifdef CUT
	if (texture(cut, UV).r < 0.5) {
		discard;
	}
#endif
#else
	vec4 whole = wall;
	float turn_at = turn_m;
	bool on_z = along_z;
	int openings = hole_count;
	float lintel = lintel_h;
	float lintel_more = lintel_extra;
#define HOLE(i) holes[i]
#endif
	float along = on_z ? at.z : at.x;
	float out_from = on_z ? at.x : at.z;
	bool flat_face = abs(n.y) > 0.7;
	bool front = !flat_face && abs(on_z ? n.x : n.z) > 0.5;
	// metres along the wall (unrolled round the sides of pilasters and doors) and up; tops of pieces run into the wall
	bool is_round = round_at.z > 0.0 && !flat_face;
	vec2 p = flat_face ? vec2(along, out_from) : vec2(at.x + at.z, at.y);
	float way = 1.0;
	if (!flat_face) {
		if (turn_at > -999.0) {
			way = -1.0;
			p.x = 2.0 * turn_at - p.x;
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
	for (int i = 0; i < openings; i++) {                               // upright bricks over the openings
		vec4 h = HOLE(i);
		if (front && at.y > h.w && at.y < h.w + lintel && along > h.x - lintel_more && along < h.y + lintel_more) {
			px = vec2(at.y - h.w, along - h.x) * PPM + vec2(20.0, 0.0);
			dx = dx.yx;
			dy = dy.yx;
		}
	}
#ifdef CUT
	// the arches over the windows and gates: a course of bricks on end follows the edge of the opening
	bool arch = openings > 0 && texture(cut, UV - vec2(0.0, 0.26 * trim.w)).r < 0.5 && at.y > whole.z + trim.z;
	if (arch) {
		px = vec2(at.y, along) * PPM;
		dx = dx.yx;
		dy = dy.yx;
	}
#endif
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
	float tall = whole.w - whole.z;
	float up = w.y - whole.z;
	float below = (gable.z > 0.0 ? min(whole.w, gable.y - abs(wa - gable.x) * gable.z) : whole.w) - w.y;
	float s1 = stains(w, 1.0);
	float s2 = stains(w + vec2(31.7, 12.3), 1.6);
	float run = streaks(w);
	float soot_h = clamp(tall * soot_share, soot_min, soot_max);
	float damp_h = clamp(tall * damp_share, damp_min, damp_max);
	float clouds = old_soot;
	float runs = streak_amount;
	float thin = 0.0;
	float rough = 1.0;                                                   // how far the stains push the soot and damp lines up and down
#ifdef SHARED
	soot_h = mix(soot_h, tidy_soot_m, tidy);
	damp_h = mix(damp_h, tidy_damp_m, tidy);
	clouds *= mix(1.0, tidy_clouds, tidy);
	runs *= mix(1.0, tidy_runs, tidy);
	thin = tidy_thin * tidy;
	rough = 1.0 - 0.45 * tidy;
#endif
	float dark = smoothstep(0.05, 1.0, 1.0 - below / soot_h + (s1 - 0.5) * 1.5 * rough + (run - 0.5) * 1.1) * soot_strength;
	dark = max(dark, smoothstep(0.50, 0.85, s2 + (run - 0.5) * 0.15) * clouds);
	// water from the leaking gutter: long thin runs, each one ends somewhere else
	float reach = tall * (0.25 + 0.75 * textureLod(masks, vec2(w.x / streak_m + seed, 0.37), 0.0).r);
	dark = max(dark, smoothstep(0.64 + thin, 0.80 + thin, run) * (1.0 - smoothstep(0.5, 1.0, below / reach)) * runs);
	float wet = smoothstep(0.0, 1.0, 1.0 - up / damp_h + (s1 - 0.5) * 1.6 * rough) * damp_strength;
	for (int i = 0; i < openings; i++) {
		vec4 h = HOLE(i);
		if (h.z > 0.3 && w.y < h.z) {                                    // dirty water off a window sill, most at its two ends
			float d = min(abs(wa - h.x - 0.1), abs(wa - h.y + 0.1));
			float k = max(1.0 - d / 0.45, step(h.x, wa) * step(wa, h.y) * smoothstep(0.45, 0.8, run) * 0.8);
			dark = max(dark, clamp(k * 1.2 + (run - 0.5) - thin * 5.0, 0.0, 1.0) * (1.0 - smoothstep(0.3, 1.0, (h.z - w.y) / (1.0 + 2.0 * s1))) * runs);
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
	float deep = i > 0 && i < 6 ? 0.4 + 0.2 * float(i < 4 ? i : 1) : 0.0;                     // in steps like the pictures, so the edges stay hard; damp takes a film too, or it would glow between the soot
	if (coal_m > 0.0 && !flat_face && up < coal_m * (0.4 + s1 * 0.8 + run * 0.4 + g * 0.3)) {
		i = 3;
		deep = 1.2;
	}
#ifdef CUT
	if (arch && i < 3) i += 1;                                           // smoke and rain sit on the arches
	if (texture(cut, UV).g > 0.5 && i < 3 && s1 + g * 0.2 < 0.72) i = 7;  // lettering in lime paint, half gone
#endif
	vec2 gx = vec2(dx.x, -dx.y) / PIC;
	vec2 gy = vec2(dy.x, -dy.y) / PIC;
#ifdef SHARED
	float layer = float(i) + (kind == RED ? 8.0 : 0.0);
	ALBEDO = textureGrad(pics, vec3(uv, layer), gx, gy).rgb;
	bool foot = trim.z > 0.0 && w.y < whole.z + trim.z;
	if (kind == PLASTER || foot) {
		// ---- plaster over the bricks: it comes off low down, at the corners and round openings, in ragged pieces with a dark lower edge
		float end = min(wa - whole.x, whole.y - wa);
		float off = stains(w + vec2(3.3, 21.0), 0.42) + (s1 - 0.5) * 0.25 + g * 0.05 + 0.13 * (1.0 - smoothstep(0.1, 0.9, up)) + 0.10 * (1.0 - smoothstep(0.0, 0.5, end));
		off -= 0.10 * (1.0 - smoothstep(0.0, 0.5, below));
		off += tidy * (tidy_low * (1.0 - smoothstep(0.4, 2.2, up)) - tidy_peel);
		float bare = 1.0 - peel_share * 2.0;
		float skin = i == 0 ? 1.0 : (i == 1 ? 2.0 : (i < 4 ? 3.0 : (i < 6 ? 4.0 : 0.0)));     // base, grime, soot, damp, pale
		if (foot) {
			skin = 5.0 + (i == 0 || i > 5 ? 1.0 : (i == 1 ? 2.0 : (i < 4 ? 3.0 : 4.0)));
			if (abs(w.y - whole.z - trim.z) < 0.6 * cell / PPM) skin = 8.0;                   // the dirty lip on top of the foot
#ifndef CUT
			if (trim.w > 1.5) skin = i == 3 || i == 5 ? 7.0 : (i == 2 || i == 4 ? 6.0 : 5.0);     // mouldings: paler than the brick, so they read
#endif
		}
		if (off < bare || foot) {
			if (!foot && off > bare - 0.012 * (1.0 + s2)) skin = 3.0;                             // the edge of the plaster
			vec2 q = (floor(p * PPM / cell) + 0.5) * cell / 512.0;
			vec2 gq = vec2(cell / 512.0, 0.0);
			ALBEDO = textureGrad(plasters, vec3(q.x, 1.0 - q.y, skin), gq, gq.yx).rgb;
		}
	}
#else
	ALBEDO = state(i, uv, gx, gy);
#endif
	ALBEDO *= tone;
	if (deep_soot.a > 0.0) {
		ALBEDO = mix(ALBEDO, deep_soot.rgb, min(deep_soot.a * deep, 0.9));
	}
	ROUGHNESS = 0.9;
	METALLIC = 0.0;
	SPECULAR = 0.2;
}
