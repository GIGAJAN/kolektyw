// Walls and columns of the wagon hall from the inside, from photos (#698): dirty distemper above, pale green oil paint (lamperia) below,
// both coming off: paint down to the old whitewash, plaster down to the brick (walls) or the concrete (columns). Soot thickens towards the
// roof, damp climbs from the floor. Laid out over the whole hall by position. Numbers: data/hall_photo.json.
shader_type spatial;
#include "res://shaders/hall_photo.gdshaderinc"

uniform sampler2D plaster[5] : source_color, filter_nearest_mipmap, repeat_enable;  // pale, base, grime, soot, damp
uniform sampler2D paint[3] : source_color, filter_nearest_mipmap, repeat_enable;    // clean, worn, dirty
uniform sampler2D under[4] : source_color, filter_nearest_mipmap, repeat_enable;    // clean, a little soot, much soot, damp
uniform bool brick = true;          // under = wall_brick_*.png (504 px high, shuffled in strips of 6 courses)
uniform float foot = 0.1;           // floor level
uniform float top = 10.0;           // where the soot is thickest
uniform float edge_h = 1.62;        // top of the oil paint above the floor
uniform float peel = 0.30;          // share of the paint that is gone
uniform float fallen = 0.14;        // share of the plaster that is gone
uniform float soot_from = 0.30;     // soot starts at this share of the height
uniform float damp_h = 0.9;
uniform float streaks = 1.0;
uniform float upkeep = 0.0;         // 0 = left to itself .. 0.9 = still washed and painted: less soot, damp and grime
uniform float storey = 0.0;         // floors this far apart (m): paint, damp and soot start again on each (0 = one tall room)
uniform float tile_m = 0.0;         // tiles this big instead of plain paint, with dark joints (0 = paint)
uniform float aside = 0.0;          // reads the wear this many metres further on: a column must not continue the stains of the wall behind it

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	n = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

vec3 pic_plaster(int i, vec2 uv, vec2 dx, vec2 dy) {
	if (i == 0) return textureGrad(plaster[0], uv, dx, dy).rgb;
	if (i == 1) return textureGrad(plaster[1], uv, dx, dy).rgb;
	if (i == 2) return textureGrad(plaster[2], uv, dx, dy).rgb;
	if (i == 3) return textureGrad(plaster[3], uv, dx, dy).rgb;
	return textureGrad(plaster[4], uv, dx, dy).rgb;
}
vec3 pic_paint(int i, vec2 uv, vec2 dx, vec2 dy) {
	if (i == 0) return textureGrad(paint[0], uv, dx, dy).rgb;
	if (i == 1) return textureGrad(paint[1], uv, dx, dy).rgb;
	return textureGrad(paint[2], uv, dx, dy).rgb;
}
vec3 pic_under(int i, vec2 px, vec2 dx, vec2 dy) {
	float high = brick ? 504.0 : 512.0;
	if (brick) {
		float strip = floor(px.y / 42.0);
		px = vec2(px.x + floor(hash(vec2(strip, 5.0)) * 32.0) * 16.0, px.y - strip * 42.0 + floor(hash(vec2(strip, 9.0)) * 12.0) * 42.0);
	}
	vec2 uv = vec2(px.x / 512.0, 1.0 - px.y / high);
	vec2 k = vec2(1.0 / 512.0, -1.0 / high);
	if (i == 0) return textureGrad(under[0], uv, dx * k, dy * k).rgb;
	if (i == 1) return textureGrad(under[1], uv, dx * k, dy * k).rgb;
	if (i == 2) return textureGrad(under[2], uv, dx * k, dy * k).rgb;
	return textureGrad(under[3], uv, dx * k, dy * k).rgb;
}

float above_floor(float y) {
	return storey > 0.0 ? mod(y - foot, storey) : y - foot;
}

// How badly the plaster (x) and the paint (y) hold at a spot; above 0 = gone.
vec2 gone(vec2 w, float bare_room) {
	float up = above_floor(w.y);
	float luck = stains(w * vec2(1.0, 0.6) + 71.0, 13.0);                   // whole stretches of wall held better than others
	float low = smoothstep(1.4, 0.0, up);
	float a = peeling(w + 3.1) + (luck - 0.5) * 0.7 + low * 0.10;
	float b = peeling(w * 1.9 + 17.0) + (stains(w + 29.0, 10.0) - 0.5) * 0.7 + low * 0.16 + smoothstep(0.25, 0.0, abs(edge_h - up)) * 0.06;
	return vec2(a - (1.0 - (fallen + bare_room) * 0.9) + 0.10, b - (1.0 - peel - bare_room) + 0.02);
}

void fragment() {
	bool lies = abs(n.y) > 0.7;
	bool faces_x = abs(n.x) > 0.5;
	vec2 p = lies ? at.xz : vec2((faces_x ? at.z + 100.0 : at.x) + aside, at.y);
	vec2 px = p * PPM;
	vec2 dx = dFdx(px);
	vec2 dy = dFdy(px);
	vec4 room = vec4(0.0);
	if (rooms > 0) {                                        // every wall of every room is another piece of the wear
		int r = room_at(at.x + n.x * 0.06);
		room = room_wear[r];
		px.x += floor((float(r) * 37.3 + (n.x + n.z < 0.0 ? 17.9 : 0.0)) * PPM);
	}
	float size = max(length(dx), length(dy));
	float cell = exp2(clamp(floor(log2(max(size, 0.001)) + 0.6), 0.0, 4.0));                       // hard pixels, about as big as the picture's
	float calm = 1.0 + far_calm * smoothstep(far_from, far_from * 1.35, size);
	dx *= calm;
	dy *= calm;
	vec2 w = (floor(px / cell) + 0.5) * cell / PPM;
	float grain = textureLod(masks, (floor(px / cell) + 0.5) / 512.0, 0.0).b;
	float g = (grain - 0.5) * ragged * 2.0 / cell;
	vec2 uv = vec2(px.x, -px.y) / PIC_PX;
	vec2 ux = vec2(dx.x, -dx.y) / PIC_PX;
	vec2 uy = vec2(dy.x, -dy.y) / PIC_PX;

	float up = lies ? 5.0 : above_floor(w.y);
	float share = up / (top - foot);
	float s1 = stains(w, 11.0);
	float s2 = stains(w + 31.7, 6.3);
	float run = runs(w);
	float soot = smoothstep(soot_from, 1.05, share + (s1 - 0.5) * 0.75 + (run - 0.5) * 0.25) * 2.2;
	soot = max(soot, smoothstep(0.58, 0.80, s2) * 1.3);                                             // old smoke stains anywhere
	soot = max(soot, smoothstep(0.64, 0.78, run) * 1.5 * streaks * smoothstep(1.0, 2.6, up));       // water that ran down from the roof
	soot = max(soot + room.z, 0.0);
	float wet = smoothstep(0.0, 1.0, 1.0 - up / (damp_h * (1.0 + room.y)) + (s1 - 0.5) * 1.5);

	soot *= 1.0 - upkeep;
	wet *= 1.0 - upkeep;

	// ---- plaster gone: brick or concrete, with a dark edge above and a lit one below, as thick plaster has
	float one = cell / PPM;
	vec2 bare = gone(w, room.w);
	vec2 above = gone(w + vec2(0.0, one * 1.5), room.w);
	float rough = 0.92;
	vec3 c;
	if (bare.x > 0.0 && !lies) {
		int i = wet > 0.55 + g ? 3 : int(clamp(floor(soot * 0.9 + s2 * 0.8 + g + 0.3), 0.0, 2.0));
		if (above.x <= 0.0 && cell < 3.0) i = 2;
		c = pic_under(i, px, dx, dy);
	} else {
		int i = 1 + int(clamp(floor(soot + g + 0.5), 0.0, 2.0));
		if (soot < 0.4 && smoothstep(0.60 - upkeep * 0.50, 0.85 - upkeep * 0.50, stains(w + 57.0, 8.0) + (run - 0.5) * 0.3) + g > 0.5) i = 0;  // washed pale
		// ---- the oil paint: its top edge was drawn by hand and has a dark line
		float slow = textureLod(masks, vec2(w.x / 23.0, 0.31), 0.0).r + 0.5 * textureLod(masks, vec2(w.x / 5.3, 0.77), 0.0).r;
		float edge = edge_h + (slow - 0.75) * 0.075;
		bool painted = up < edge && !lies;
		bool line = up >= edge - 0.045 && up < edge && textureLod(masks, w * vec2(0.9, 0.2), 0.0).r > 0.28;
		if (painted && bare.y <= 0.0) {
			float rubbed = smoothstep(0.50, 0.75, s2) * exp(-pow((up - 1.1) / 0.3, 2.0));                 // hands and shoulders
			float low = smoothstep(0.15, 1.0, 1.0 - up / 0.75 + (s1 - 0.5) * 1.5);                         // splashed from the floor
			float drip = smoothstep(0.60, 0.72, run) * smoothstep(0.0, 1.0, 1.2 - (edge - up) / (0.4 + s1)) * 1.1;
			float grime = max(max(rubbed * 1.2, low * (2.2 + room.x)), max(drip, (s2 - 0.42) * 2.6));
			grime *= 1.0 - upkeep;
			int k = int(clamp(floor(grime + 0.35 - upkeep * 0.30 + g + 0.5), 0.0, 2.0));
			if (line) k = 2;
			else if (cell < 3.0 && gone(w - vec2(0.0, one * 1.5), room.w).y > 0.0) k = max(k - 1, 0);                // the curled edge catches the light
			vec2 j = fract(vec2(w.x, up) / max(tile_m, 0.01)) * tile_m;
			if (tile_m > 0.0 && !line && min(j.x, j.y) < one && cell < 5.0) k = upkeep > 0.5 ? 1 : 2;                        // joints between the tiles
			c = pic_paint(k, uv, ux, uy);
			rough = 0.8;
		} else {
			if (painted) {                                                                                 // under the paint: old whitewash
				i = wet > 0.6 + g ? 4 : (s2 + g * 0.4 > 0.5 ? 1 : 0);
				if (above.y <= 0.0 && cell < 3.0) i = 2;                                                     // shadow of the paint's edge
			} else if (wet > 0.5 + g) {
				i = 4;
			}
			c = pic_plaster(i, uv, ux, uy);
		}
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	METALLIC = 0.0;
	SPECULAR = 0.2;
}
