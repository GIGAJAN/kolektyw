// Depot 6 sheet-metal garages, garage leaves and gate leaves (#714), from photos. Every hard 40 px/m texel shows ONE of the pictures, never a
// blend. pics = families of four states (0 kept, 1 pale, 2 dirty, 3 worst): rust, steel, green, red, boards (Depot6Sheds.PHOTOS).
// The wear is laid out over the whole object from its own rect: rust climbs from the ground, hangs under fixings and laps, paint goes at edges and
// where hands touch. Corrugation and dents are only a bent NORMAL, so light and torch draw them. Numbers: data/depot6/sheds.json "shader".
// Per vertex (Depot6Merge): CUSTOM0 = object rect (x0, z0, x1, z1), UV2 = (top y, door side +1 N / -1 S / 0; 10 + family = a leaf of that family).
shader_type spatial;
render_mode diffuse_burley, specular_disabled;

uniform sampler2DArray pics : source_color, filter_nearest_mipmap, repeat_enable;
uniform float rib_bend;       // how far the corrugation bends the light
uniform float dent_bend;
uniform float sheet_w;        // m
uniform float patch_share;    // share of sheets swapped for another one
uniform float rust_rise_min;  // m, rust from the ground up
uniform float rust_rise_var;
uniform float streak_len;     // m, longest run under a fixing
uniform float streak_share;
uniform float peel;           // 0..1, how much paint is gone in the middle of a sheet
uniform float door_half;

const float PPM = 40.0;
const float SIZE = 256.0;     // one picture, px
const float RUST = 0.0;
const float STEEL = 1.0;
const float GREEN = 2.0;
const float RED = 3.0;
const float BOARDS = 4.0;

varying vec3 w_pos;
varying vec3 w_n;
varying flat vec4 w_rect;
varying flat vec2 w_lv;

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	w_rect = CUSTOM0;
	w_lv = UV2;
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), f.x), mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec3 n = normalize(w_n);
	bool flat_face = abs(n.y) > 0.6;
	bool run_x = abs(n.z) > abs(n.x);
	vec2 at = flat_face ? w_pos.xz : vec2(run_x ? w_pos.x : w_pos.z, w_pos.y);
	vec2 dx = dFdx(at) * PPM / SIZE;
	vec2 dy = dFdy(at) * PPM / SIZE;
	vec2 px = floor(at * PPM + 0.01);
	vec2 p = (px + 0.5) / PPM;
	float h0 = run_x ? w_rect.x : w_rect.y;
	float h1 = run_x ? w_rect.z : w_rect.w;
	float seed = hash12(floor(w_rect.xy * 2.0 + 0.5) + floor(w_rect.zw * 2.0 + 0.5) * 0.37);
	float u = p.x - h0;
	float y = p.y;
	float to_top = w_lv.x - y;
	float grit = hash12(px + 3.0);
	float blot = 0.5 * vnoise(p * 0.9 + seed * 31.0) + 0.3 * vnoise(p * 3.1 + seed * 17.0) + 0.2 * vnoise(p * 9.0 + 5.0);
	float rise = rust_rise_min + rust_rise_var * vnoise(vec2(p.x * 2.2, seed * 17.0)) + (vnoise(p * 6.0) - 0.5) * 0.3;
	bool leaf = w_lv.y > 5.0;
	float fam = GREEN;
	float state = 0.0;
	float bend = 0.0;  // along the wall
	vec2 shift = vec2(floor(seed * 251.0), floor(seed * 97.0));
	if (flat_face) {
		fam = RUST;
		state = blot > 0.52 ? 1.0 : 3.0;
	} else if (leaf && w_lv.y > 9.5 + BOARDS) {
		// boards nailed on two iron straps, bleached and rotten at the foot
		fam = BOARDS;
		state = blot > 0.6 ? 1.0 : (blot < 0.4 || to_top < 0.12 + 0.2 * blot ? 2.0 : 0.0);
		if (y < rise * 0.8) state = grit > 0.35 ? 3.0 : 2.0;
		float strap = min(abs(y - 0.45), abs(to_top - 0.4));
		if (strap < 0.045) {
			fam = RUST;
			state = blot > 0.5 ? 0.0 : 1.0;
		} else if (min(y - 0.45, 9.0) < 0.0 && y > 0.45 - 0.25 * vnoise(vec2(px.x * 0.9, seed)) && hash12(vec2(px.x, seed)) > 0.7) {
			state = 2.0;  // rust water has run down the boards
		}
	} else {
		float w = max(h1 - h0, 0.01);
		float sid;
		float d_lap;
		if (leaf) {
			fam = w_lv.y - 10.0;
			fam = floor(fam + 0.5);
			// a steel frame with a rail in the middle, the sheet welded behind it
			float rim = min(min(u, w - u), min(to_top, abs(y - w_lv.x * 0.5)));
			d_lap = abs(rim - 0.06);
			sid = 0.0;
			if (w > 0.3) bend = rim < 0.06 ? 0.0 : (rim < 0.085 ? 0.5 : dent_bend * (vnoise(p * 1.7 + seed * 9.0) - vnoise((p + vec2(0.15, 0.0)) * 1.7 + seed * 9.0)) * 4.0);
			fam = rim < 0.06 && hash12(vec2(seed, 4.0)) > 0.5 ? STEEL : fam;
		} else {
			float sx = (u + seed * 0.5) / sheet_w;
			sid = floor(sx);
			d_lap = min(fract(sx), 1.0 - fract(sx)) * sheet_w;
			float h = hash12(vec2(sid + floor(h0), seed * 13.0 + (run_x ? 0.0 : 5.0)));
			// most garages are green, some oxide red or never painted; single sheets come from another one
			fam = seed < 0.55 ? GREEN : (seed < 0.8 ? RED : STEEL);
			if (h < patch_share) fam = h < patch_share * 0.4 ? RUST : (h < patch_share * 0.7 ? STEEL : RED);
			shift += vec2(floor(h * 193.0), floor(h * 71.0));
			float wave = mod(px.x, 4.0);
			bend = rib_bend * (wave < 1.0 ? -1.0 : (wave < 2.0 ? 0.0 : (wave < 3.0 ? 1.0 : 0.0)));
			bend *= 1.0 - smoothstep(0.2, 0.6, fwidth(at.x) * PPM / 4.0);  // far away the waves are smaller than a pixel: flat, or they shimmer
			bend += dent_bend * (vnoise(p * 1.3 + seed * 9.0) - vnoise((p + vec2(0.2, 0.0)) * 1.3 + seed * 9.0)) * 4.0;
		}
		// paint: gone at laps, corners, the top edge, in blots, and beside the door where hands and shoulders touch
		float edge = min(min(u, w - u), to_top);
		float gone = blot + 0.28 * (1.0 - smoothstep(0.0, 0.3, edge + (vnoise(p * 2.3 + seed * 7.0) - 0.45) * 0.45)) + 0.22 * (1.0 - smoothstep(0.0, 0.08, d_lap)) + (peel - 0.5);
		if (!leaf && run_x && w_lv.y != 0.0 && abs(w_pos.z - (w_lv.y > 0.0 ? w_rect.w : w_rect.y)) < 0.4) {
			float dd = abs(p.x - (w_rect.x + w_rect.z) * 0.5) - door_half;
			gone += 0.3 * (1.0 - smoothstep(0.0, 0.45, dd)) * step(0.7, y) * step(y, 1.5);
		}
		if (leaf) gone += 0.3 * (1.0 - smoothstep(0.08, 0.3, distance(vec2(min(u, w - u), y), vec2(0.1, 1.1))));
		state = gone > 0.64 ? 3.0 : (gone > 0.52 ? 1.0 : 0.0);
		if (gone > 0.8) {
			state = blot > 0.55 ? 0.0 : 1.0;
			fam = RUST;
		}
		if (blot < 0.33) state = 2.0;  // soot and grease
		// rust: up from the ground, down from the fixings under the eaves and from laps
		float col = floor(px.x / 2.0);
		float hc = hash12(vec2(col, seed * 23.0));
		if (hc < streak_share && to_top > 0.1 && to_top < 0.12 + streak_len * hash12(vec2(col, 4.0 + seed))) {
			fam = RUST;
			state = hc < streak_share * 0.5 ? 1.0 : 0.0;
		}
		if (d_lap < 0.03 && !leaf && vnoise(vec2(y * 1.4, sid + seed * 7.0)) > 0.55) {
			fam = RUST;
			state = 1.0;
		}
		if (y < rise) {
			fam = RUST;
			state = y < rise * 0.35 ? 3.0 : (y < rise * 0.75 ? 1.0 : (grit > 0.4 ? 0.0 : 2.0));
		}
		// bolts: two rows, with a dark ring of rust
		if (!leaf && min(abs(y - 0.35), abs(to_top - 0.12)) < 0.02 && mod(px.x + floor(seed * 9.0), 12.0) < 1.0) {
			fam = RUST;
			state = 3.0;
		}
	}
	vec2 uv = (px + 0.5 + shift) / SIZE;
	uv.y = -uv.y;
	ALBEDO = textureGrad(pics, vec3(uv, fam * 4.0 + state), dx, dy).rgb;
	if (!flat_face) {
		vec3 along = run_x ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 0.0, 1.0);
		NORMAL = normalize((VIEW_MATRIX * vec4(n + along * bend, 0.0)).xyz);
	}
	ROUGHNESS = 0.9;
	METALLIC = 0.0;
}
