// Depot 6 roofs (#553, #714): tar paper and rusty corrugated sheet. The layout (strips, patches, moss, soot, blotches) is worked out
// from world XZ + the surface normal on the 40 px/m texel grid; every texel then shows ONE of the photo pictures, never a blend.
// pics = families of four states: tar (0 weathered, 1 pale, 2 fresh / sooty, 3 mossy), rust, steel, green, red (0 kept, 1 pale, 2 dirty, 3 worst).
// Seams and laps are irregular (wandering, some missing). Per-vertex data from Depot6Merge: CUSTOM0 = roof rect (x0, z0, x1, z1),
// UV2 = (eave y, ridge y) of the slope, so the shader knows edges, corners and the low (rain) edge without any map.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2DArray pics : source_color, filter_nearest_mipmap, repeat_enable;
uniform float rust_roof = 0.0; // 0 = tar paper, 1 = corrugated sheet
uniform vec3 chimneys[4]; // x, z, unused
uniform int chimney_n = 0;
uniform float texels_per_m = 40.0;
uniform float roughness = 0.95;
uniform float specular = 0.1;
uniform float strip_w = 0.9; // tar strips (m)
uniform float seam_w = 0.045;
uniform float seam_keep = 0.6; // share of seams that exist
uniform float patch_cell = 5.0;
uniform float patch_prob = 0.7; // cell is patched when its hash is above this
uniform float moss_cut = 1.0;
uniform float moss_edge = 0.5;
uniform float soot_r = 3.2;
uniform float sheet_w = 0.9;
uniform float sheet_l = 2.0;
uniform float rib_period = 0.14;
uniform float rib_bend = 0.5; // how far the corrugation bends the light
uniform float paint_cut = 0.74;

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

vec3 photo(vec2 at, float layer, float seed) {
	vec2 dx = dFdx(at) * texels_per_m / 256.0;
	vec2 dy = dFdy(at) * texels_per_m / 256.0;
	vec2 uv = (floor(at * texels_per_m + 0.01) + 0.5 + floor(vec2(seed * 251.0, seed * 97.0))) / 256.0;
	return textureGrad(pics, vec3(uv, layer), dx, dy).rgb;
}

const float RUST = 4.0;
const float STEEL = 8.0;
const float GREEN = 12.0;
const float RED = 16.0;

void fragment() {
	vec3 n = normalize(w_n);
	vec2 sn = (floor(w_pos.xz * texels_per_m + 0.01) + 0.5) / texels_per_m; // texel grid: hard edges
	float grit = hash12(floor(sn * texels_per_m) + 3.0);
	float seed = hash12(floor(w_rect.xy * 2.0 + 0.5) + floor(w_rect.zw * 2.0 + 0.5) * 0.37);
	float layer = 0.0;
	ROUGHNESS = roughness;
	SPECULAR = specular;
	METALLIC = 0.0;
	if (n.y < 0.35) { // fascia and undersides: water runs over the edge, so the runs hang from the top
		vec2 at = abs(n.y) > 0.6 ? w_pos.xz : vec2(abs(n.x) > abs(n.z) ? w_pos.z : w_pos.x, w_pos.y);
		vec2 q = (floor(at * texels_per_m + 0.01) + 0.5) / texels_per_m;
		float b = 0.6 * vnoise(vec2(q.x * 1.1, q.y * 2.0) + seed * 9.0) + 0.4 * vnoise(vec2(q.x * 7.0, q.y * 1.5) + seed * 4.0);
		if (rust_roof > 0.5) {
			layer = RUST + (b > 0.62 ? 0.0 : (b > 0.46 ? 1.0 : (b > 0.36 ? 2.0 : 3.0)));
		} else {
			layer = b > 0.6 ? 0.0 : 2.0;
		}
		ALBEDO = photo(at, layer, seed);
	} else {
		float slope_len = length(n.xz);
		vec2 along_long = (w_rect.z - w_rect.x >= w_rect.w - w_rect.y) ? vec2(1.0, 0.0) : vec2(0.0, 1.0);
		vec2 d = slope_len > 0.08 ? n.xz / slope_len : along_long; // down the slope; flat roofs: along the longer side
		float ang = (seed - 0.5) * 0.14; // each roof laid a little skew
		d = vec2(d.x * cos(ang) - d.y * sin(ang), d.x * sin(ang) + d.y * cos(ang));
		vec2 pd = vec2(-d.y, d.x);
		float a = dot(sn, pd);
		float b = dot(sn, d);
		float ribs = a;
		a += (vnoise(vec2(b * 0.22, seed * 40.0)) - 0.5) * 0.3; // lines wander
		// distance to the roof edge and corner, low-edge (eave) fade 0..1 (1 = at the eave)
		float ex = max(min(sn.x - w_rect.x, w_rect.z - sn.x), 0.0);
		float ez = max(min(sn.y - w_rect.y, w_rect.w - sn.y), 0.0);
		float e = min(ex, ez);
		float wob = vnoise(sn * 3.0 + seed * 11.0);
		float eave;
		if (w_lv.y - w_lv.x > 0.3) {
			eave = 1.0 - smoothstep(0.0, 0.5, (w_pos.y - w_lv.x) / (w_lv.y - w_lv.x) + (wob - 0.5) * 0.3);
		} else {
			eave = 1.0 - smoothstep(0.0, 1.3, e + (wob - 0.5) * 0.9);
		}
		float sw = rust_roof > 0.5 ? sheet_w : strip_w;
		float ac = a / sw + 0.6 * vnoise(vec2(a / sw * 0.5, seed * 20.0)); // uneven widths
		float ci = floor(ac);
		float fa = fract(ac);
		float h_i = hash12(vec2(ci, seed * 31.0));
		float soot = 0.0;
		for (int k = 0; k < 4; k++) {
			if (k < chimney_n) {
				float dd = distance(sn, chimneys[k].xy) + (vnoise(sn * 2.5 + float(k)) - 0.5) * 1.6;
				soot = max(soot, 1.0 - smoothstep(0.4, soot_r, dd));
			}
		}
		if (rust_roof < 0.5) {
			// ---- tar paper: weathered grey, pale where the grit has washed out (eaves, south slopes), black where it was tarred again
			float south = smoothstep(0.1, 0.5, -n.z);
			float wn = 0.6 * vnoise(sn * 0.8 + seed * 13.0) + 0.25 * vnoise(sn * 2.6 + 7.0) + 0.15 * vnoise(sn * 9.0 + 2.0);
			float wt = wn + 0.14 * eave + 0.1 * south + (h_i - 0.5) * 0.16;
			layer = wt > 0.66 ? 1.0 : (wt < 0.37 ? 2.0 : 0.0);
			bool kept = 1.0 - seam_keep < hash12(vec2(ci, seed * 7.0)) && vnoise(vec2(b * 1.3, ci * 7.3 + seed * 5.0)) > 0.3;
			if (kept && fa < seam_w / sw) layer = 2.0;                                // tar squeezed out of the lap
			else if (kept && fa < 2.2 * seam_w / sw && grit > 0.4) layer = 1.0;      // and the dust it catches
			vec2 pc = sn / patch_cell + seed * 7.0;
			vec2 pi = floor(pc);
			vec2 pf = fract(pc);
			float ph = hash12(pi + 3.0);
			if (ph > patch_prob) { // repair patch: a newer or an older sheet, its edges ragged and tarred
				vec2 c = vec2(hash12(pi + 5.0), hash12(pi + 9.0)) * 0.3 + 0.35;
				vec2 hs = vec2(0.1, 0.07) + vec2(hash12(pi + 11.0), hash12(pi + 13.0)) * 0.1;
				vec2 q = abs(pf - c) / hs;
				float inside = 1.0 - max(q.x, q.y) + (vnoise(sn * 6.0 + 2.0) - 0.5) * 0.25;
				bool fresh = ph > patch_prob + (1.0 - patch_prob) * 0.5;
				if (inside > 0.0) layer = fresh || inside < 0.12 ? 2.0 : (wn > 0.62 ? 1.0 : 0.0);
			}
			// moss: edges, corners, north-facing slopes, the eave
			float edge_p = 1.0 - smoothstep(0.0, 1.4, e);
			float corner_p = (1.0 - smoothstep(0.0, 2.2, ex)) * (1.0 - smoothstep(0.0, 2.2, ez));
			float north = smoothstep(0.1, 0.5, n.z);
			float mscore = moss_edge * edge_p + 0.7 * corner_p + 0.35 * north + 0.25 * eave;
			float mn = 0.6 * vnoise(sn * 2.7 + seed * 9.0) + 0.25 * vnoise(sn * 7.0 + 4.0) + 0.15 * grit;
			if (mn + 0.55 * mscore > moss_cut) layer = 3.0;
			if (soot + (grit - 0.5) * 0.3 > 0.45) layer = 2.0;
		} else {
			// ---- rusty corrugated sheet: ribs in the light, broad rust blotches that ignore sheet borders
			float off = hash12(vec2(ci, seed * 17.0)) * sheet_l;
			float sl = sheet_l * (0.8 + 0.5 * hash12(vec2(ci, seed * 5.0)));
			float bc = (b + off) / sl + 0.08 * vnoise(vec2(a * 0.4, seed * 5.0));
			float cj = floor(bc);
			float fb = fract(bc);
			float sid = hash12(vec2(ci * 3.0 + cj * 7.0, seed * 11.0));
			float blot = 0.5 * vnoise(sn * 1.1 + seed * 3.0) + 0.3 * vnoise(sn * 3.6 + 5.0) + 0.2 * vnoise(sn * 9.0) + (sid - 0.5) * 0.14;
			layer = RUST + (blot > 0.6 ? 0.0 : (blot > 0.42 ? 1.0 : (blot > 0.34 ? 2.0 : 3.0)));
			if (sid > 0.9) layer = blot > 0.5 ? STEEL + 3.0 : STEEL;                  // a newer sheet, still zinc
			float pn = vnoise(sn * 1.1 + seed * 3.0) * 0.7 + 0.3 * vnoise(sn * 4.0 + 2.0) + 0.05 * grit;
			if (pn > paint_cut) layer = (hash12(vec2(ci + cj, seed)) > 0.5 ? GREEN : RED) + 3.0; // ragged leftovers of paint
			bool lap_a = fa * sw < 0.03 && hash12(vec2(ci, seed * 3.0)) > 0.5;
			bool lap_b = fb * sl < 0.04 && hash12(vec2(ci + cj * 5.0, seed * 2.0)) > 0.4;
			bool bolt = abs(fb * sl - 0.14) < 0.02 && fract(a / 0.32 + sid * 3.0) < 0.12;
			if (lap_a || lap_b || bolt) layer = RUST + 3.0;
			float mm = 0.65 * vnoise(sn * 3.0 + seed * 9.0) + 0.35 * vnoise(sn * 8.0 + 1.0);
			if (mm + 0.4 * eave > 1.08) layer = 3.0;
			if (soot + (grit - 0.5) * 0.3 > 0.5) layer = RUST + 3.0;
			// the waves bend the light; far away they are smaller than a pixel and would shimmer, so they go flat
			float slope = sin(ribs / rib_period * 6.2832) * rib_bend * (1.0 - smoothstep(0.25, 0.6, fwidth(ribs) / rib_period));
			NORMAL = normalize((VIEW_MATRIX * vec4(n + vec3(pd.x, 0.0, pd.y) * slope, 0.0)).xyz);
		}
		ALBEDO = photo(w_pos.xz, layer, seed);
	}
}
