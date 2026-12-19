// Procedural (non-repeating) base colours (#616 stage 2), shared by surface_wear, floor_wear and rolling_wear.
// Everything is a function of a world position in a plane (metres), snapped to the texel grid (texels_per_m, 40) so it
// stays hard-pixel. No texture and no tile: nothing can repeat. The including shader declares `texels_per_m` BEFORE the
// #include. Numbers arrive as uniforms (data/wear_layers.json, written by tools/surface_wear_tres.gd); colours are palette names.
//   proc 0  off (the shader keeps its old calm tile)
//   proc 1  plain: 3-octave value noise of pb_plain (concrete, plaster, fence, flat painted steel, rust)
//   proc 2  planks: boards of width pb_cell_a with pieces of about pb_cell_b metres, ends staggered per board, tone per
//           piece from a hash, grain along the board, knots, nail heads, dark gaps; pb_dir 0 = boards run along v, 1 = along u;
//           pb_post_m > 0 adds steel posts every pb_post_m metres (wagon sides)
//   proc 3  plates: sheets pb_cell_a x pb_cell_b metres, row edges and seams jittered per row, tone per sheet, dark seam + light
//           lip, rivets, optional corrugation of period pb_ribs_m (roof sheet)
uniform float proc = 0.0;
uniform float seed = 0.0;
uniform vec4 pb_plain : source_color = vec4(0.56, 0.55, 0.52, 1.0);
uniform float pb_plain_amount = 0.12;
uniform float pb_plain_scale = 1.3;
uniform float pb_dir = 0.0;
uniform float pb_cell_a = 0.4;
uniform float pb_cell_b = 2.4;
uniform float pb_tone_var = 0.1;
uniform float pb_seam = 0.3;
uniform float pb_post_m = 0.0;
uniform float pb_rivets = 0.0;
uniform float pb_grain = 0.5;
uniform float pb_knots = 0.2;
uniform float pb_ribs_m = 0.0;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), f.x), mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0)), f.x), f.y);
}

// proc 1: calm 3-octave noise on the texel grid (the stage 1 concrete / plaster base, unchanged)
vec3 proc_plain(vec2 pt) {
	vec2 pp = floor(pt * texels_per_m);
	vec2 q = pp / texels_per_m + vec2(seed * 5.7, seed * 3.1);
	float fn = 0.5 * vnoise(q / pb_plain_scale) + 0.3 * vnoise(q / (pb_plain_scale * 0.37) + 11.0) + 0.2 * vnoise(q / (pb_plain_scale * 0.13) + 29.0);
	float sp0 = hash12(pp + 9.0);
	return pb_plain.rgb * (1.0 + (fn - 0.5) * 2.0 * pb_plain_amount) * (1.0 + (hash12(pp + 2.0) - 0.5) * 0.06 + (sp0 < 0.03 ? (sp0 < 0.015 ? -0.1 : 0.08) : 0.0));
}

// proc 2: planks
vec3 proc_planks(vec2 pt) {
	float sd = seed * 31.7;
	vec2 pp = floor(pt * texels_per_m);
	vec2 c = pb_dir > 0.5 ? pp.yx : pp.xy;       // c.x across the boards, c.y along them
	float w = max(floor(pb_cell_a * texels_per_m), 3.0);
	float bi = floor(c.x / w);
	float rx = c.x - bi * w;
	float len = pb_cell_b * texels_per_m * (0.65 + 0.7 * hash12(vec2(bi, 3.0) + sd));
	float off = hash12(vec2(bi, 5.0) + sd) * len;  // butt joints of neighbouring boards never line up
	float yy = c.y + off;
	float seg = floor(yy / len);
	float ry = yy - seg * len;
	vec2 id = vec2(bi, seg) + sd;
	float ph = hash12(id + 13.0);
	float k = 1.0 + (ph - 0.5) * 2.0 * pb_tone_var;
	// grain: noise stretched along the board, hard steps
	float gy = c.y / texels_per_m;
	float gn = 0.6 * vnoise(vec2(c.x * 0.8 + ph * 40.0, gy * 1.6)) + 0.4 * vnoise(vec2(c.x * 0.3 + ph * 9.0, gy * 0.5 + 7.0));
	k *= 1.0 - step(gn, 0.34) * 0.14 * pb_grain * 2.0 + step(0.74, gn) * 0.05 * pb_grain * 2.0;
	// knot
	if (hash12(id + 9.0) < pb_knots) {
		float kx = 2.0 + hash12(id + 21.0) * max(w - 4.0, 1.0);
		float ky = 6.0 + hash12(id + 23.0) * max(len - 12.0, 1.0);
		float d = length(vec2((rx - kx) / 1.7, (ry - ky) / 3.4));
		k *= d < 1.0 ? 0.55 : (d < 1.5 ? 0.82 : 1.0);
	}
	// nail heads near both ends of a piece
	if (w >= 6.0 && (ry >= 5.0 && ry < 6.0 || len - ry >= 5.0 && len - ry < 6.0) && abs(rx - 0.5 * w) < 1.0) k *= 1.22;
	// gaps between boards, butt joints
	if (rx < 1.0) k *= 1.0 - 1.3 * pb_seam;
	else if (rx < 2.0) k *= 1.05;
	if (ry < 1.0) k *= 1.0 - 1.1 * pb_seam;
	else if (ry < 2.0) k *= 1.0 - 0.3 * pb_seam;
	// steel posts across the boards (wagon sides)
	if (pb_post_m > 0.0) {
		float pm = mod(c.y + hash12(vec2(sd, 1.0)) * pb_post_m * texels_per_m, pb_post_m * texels_per_m);
		if (pm < 4.0) k *= pm < 1.0 ? 1.0 - 0.9 * pb_seam : (pm < 3.0 ? 0.93 : 1.05);
	}
	k *= 1.0 + (hash12(pp + 4.0) - 0.5) * 0.06;
	return pb_plain.rgb * k;
}

// proc 3: plates. Row edges are jittered (+-25 % of the row height) so no seam line runs through a whole wall; every row has its
// own sheet width and shift, so vertical seams of neighbouring rows never line up.
float pb_row_edge(float r, float ch, float sd) {
	return (r + (hash12(vec2(r, 71.0) + sd) - 0.5) * 0.5) * ch;
}

vec3 proc_plates(vec2 pt) {
	float sd = seed * 31.7;
	vec2 pp = floor(pt * texels_per_m);
	float ch = max(pb_cell_b * texels_per_m, 8.0);
	float cw = max(pb_cell_a * texels_per_m, 8.0);
	float rk = floor(pp.y / ch);
	float row = rk;
	float yb = pb_row_edge(rk, ch, sd);
	if (pp.y < yb) {
		row = rk - 1.0;
		yb = pb_row_edge(row, ch, sd);
	} else {
		float yn = pb_row_edge(rk + 1.0, ch, sd);
		if (pp.y >= yn) {
			row = rk + 1.0;
			yb = yn;
		}
	}
	float ry = pp.y - yb;
	float cwr = cw * (0.75 + 0.5 * hash12(vec2(row, 5.0) + sd));
	float xs = pp.x + hash12(vec2(row, 9.0) + sd) * cwr;
	float col = floor(xs / cwr);
	float rx = xs - col * cwr;
	float k = 1.0 + (hash12(vec2(col, row) + sd + 33.0) - 0.5) * 2.0 * pb_tone_var;
	// corrugation: a dark groove and a light crest per rib
	if (pb_ribs_m > 0.0) {
		float rp = max(pb_ribs_m * texels_per_m, 4.0);
		float m = mod(pp.x, rp);
		float u = m / rp;
		k *= u < 0.25 ? 0.72 : (u >= 0.5 && u < 0.75 ? 1.12 : 1.0);
	}
	// seams: one dark texel and one light lip texel; horizontal ones lie under the sheet above
	if (ry < 1.0) k *= 1.0 - pb_seam;
	else if (ry < 2.0) k *= 1.06;
	if (rx < 1.0) k *= 1.0 - pb_seam;
	else if (rx < 2.0) k *= 1.06;
	if (pb_rivets > 0.0) {
		if (rx >= 4.0 && rx < 6.0 && ry >= 6.0 && mod(ry - 6.0, 12.0) < 2.0) k *= 1.0 + 0.16 * pb_rivets;
		if (ry >= 4.0 && ry < 6.0 && rx >= 6.0 && mod(rx - 6.0, 24.0) < 2.0) k *= 1.0 + 0.16 * pb_rivets;
	}
	k *= 1.0 + (hash12(pp + 4.0) - 0.5) * 0.08;
	float fn = vnoise((pp / texels_per_m + vec2(seed * 5.7, seed * 3.1)) / pb_plain_scale);
	return pb_plain.rgb * k * (1.0 + (fn - 0.5) * 2.0 * pb_plain_amount);
}

vec3 proc_base(vec2 pt) {
	if (proc > 2.5) return proc_plates(pt);
	if (proc > 1.5) return proc_planks(pt);
	return proc_plain(pt);
}
