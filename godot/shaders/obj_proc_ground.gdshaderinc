// obj_proc_ground: whole-object procedural OUTDOOR ground kit of depot 6 (#616). Used by ground_wear.gdshader (ground map) and
// js_ground_wear.gdshader (object frames). Self-contained (own hash and noise, no obj_proc), so it can be included next to anything.
// No tile, no repeating sampler: every layer is a function of the world position and of the SHAPE of the ground piece, which the caller
// gives as `edge` (metres to the rim of the piece: the road edge, the edge of the ballast bed, the edge of the path) and `ax_x` (the
// piece runs along world x, else along z). Everything runs on the 40 px/m texel grid (the caller snaps `sn`), masks are hard steps.
//
//   gr_asphalt  PRL road laid in STRIPS (wandering lay seams, one batch tone per strip), crocodile cracking in the wheel tracks and
//               near the edges and seams (not everywhere), rectangular repair patches (darker, newer), potholes, cold-tar crack
//               sealing (transverse lines and sealed seams), edges crumbling into gravel and dirt with weeds in the cracks there,
//               oil drips at stopping spots, wet dark dips, faded grey areas.
//   gr_ballast  irregular stones (warped cells), oily and darker in the middle of the bed, stones sinking into dirt at the rim, sparse weeds
//   gr_ruts     tyre ruts for dirt and mud (two wheel lines per wandering lane, broken, wet in places), dry tufts at the rim
//   gr_thin     grass thinning to bare soil near paths and walls
// Numbers: data/wear_layers.json "groundProc" (gr_* uniforms below, set from code / the bake tool).
// Colours come from the caller as palette uniforms.

#define GR_T 40.0

uniform float gr_seam_w = 3.4;       // lay strip width (m) and its spread (fraction)
uniform float gr_seam_jit = 0.45;
uniform float gr_croc_base = 0.04;   // crocodile crack density: everywhere, in the wheel tracks, at the rim, along the seams
uniform float gr_croc_track = 0.65;
uniform float gr_croc_edge = 0.55;
uniform float gr_croc_seam = 0.3;
uniform float gr_patch_chance = 0.55;
uniform float gr_hole_chance = 0.3;
uniform float gr_tar_chance = 0.22;  // share of lane cells with a tarred transverse crack
uniform float gr_oil_chance = 0.24;
uniform float gr_wet_thr = 0.7;
uniform float gr_fade_thr = 0.64;
uniform float gr_crumble_w = 0.6;    // width (m) of the crumbling road rim
uniform float gr_weed = 0.4;         // weeds in cracks near the rim
uniform float gr_ballast_sink = 0.9; // ballast: width (m) of the rim where stones sink into dirt
uniform float gr_ballast_oil = 0.5;
uniform float gr_rut_w = 0.62;       // ruts: half gauge (m)
uniform float gr_rut_chance = 0.65;
uniform float gr_thin_w = 1.8;       // grass thinning reach (m) next to paths and walls

struct GrOut {
	vec3 col;
	float rough;
};

float gr_h(vec2 c, float s) {
	uvec3 v = uvec3(uint(int(floor(c.x))), uint(int(floor(c.y))), floatBitsToUint(s));
	v = v * 1664525u + 1013904223u;
	v.x += v.y * v.z;
	v.y += v.z * v.x;
	v.z += v.x * v.y;
	v ^= v >> 16u;
	v.x += v.y * v.z;
	v.y += v.z * v.x;
	v.z += v.x * v.y;
	return float(v.x >> 8u) / 16777216.0;
}

float gr_vn(vec2 p, float s) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(gr_h(i, s), gr_h(i + vec2(1.0, 0.0), s), f.x), mix(gr_h(i + vec2(0.0, 1.0), s), gr_h(i + vec2(1.0), s), f.x), f.y);
}

// cell boundaries (k + jitter) * size on a line, snapped to texels; returns the cell index, b0 / b1 its two boundaries
float gr_cut(float x, float size, float jit, float salt, out float b0, out float b1) {
	float k = floor(x / size);
	float t1 = floor((k + 1.0 + (gr_h(vec2(k + 1.0, 1.0), salt) - 0.5) * jit) * size * GR_T + 0.5) / GR_T;
	float t0 = floor((k + (gr_h(vec2(k, 1.0), salt) - 0.5) * jit) * size * GR_T + 0.5) / GR_T;
	float idx = x >= t1 ? k + 1.0 : (x >= t0 ? k : k - 1.0);
	b0 = floor((idx + (gr_h(vec2(idx, 1.0), salt) - 0.5) * jit) * size * GR_T + 0.5) / GR_T;
	b1 = floor((idx + 1.0 + (gr_h(vec2(idx + 1.0, 1.0), salt) - 0.5) * jit) * size * GR_T + 0.5) / GR_T;
	return idx;
}

vec3 gr_cell(vec2 p, float salt) { // x nearest, y second nearest distance, z hash of the nearest cell
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d1 = 9.0;
	float d2 = 9.0;
	float id = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = vec2(gr_h(i + g, salt), gr_h(i + g, salt + 17.0));
			float d = length(g + o - f);
			if (d < d1) {
				d2 = d1;
				d1 = d;
				id = gr_h(i + g, salt + 41.0);
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	return vec3(d1, d2, id);
}

float gr_q(float m) { // 4 hard levels
	return floor(clamp(m, 0.0, 1.0) * 4.0 + 0.5) * 0.25;
}

// ------------------------------------------------------------------------------------------------ asphalt
GrOut gr_asphalt(vec2 sn, bool ax_x, float edge, float oilm, float salt, vec3 base, vec3 dirt, vec3 fade, vec3 weed) {
	GrOut o;
	vec2 t = floor(sn * GR_T);
	float hpx = gr_h(t, salt + 1.0);
	float u = ax_x ? sn.x : sn.y;
	float v = ax_x ? sn.y : sn.x;
	// lay strips: a seam that wanders along the road (two slow noises), every strip its own batch of asphalt
	float vw = v + (gr_vn(vec2(u / 11.0, 1.5), salt + 2.0) - 0.5) * 0.9 + (gr_vn(vec2(u / 1.3, 4.5), salt + 3.0) - 0.5) * 0.3 + (gr_vn(vec2(u / 0.45, 8.5), salt + 61.0) - 0.5) * 0.07;
	float b0;
	float b1;
	float si = gr_cut(vw, gr_seam_w, gr_seam_jit, salt + 4.0, b0, b1);
	float sh = gr_h(vec2(si, 0.5), salt + 5.0);
	float dseam = min(vw - b0, b1 - vw);
	float rim = edge + (gr_vn(sn * 3.1, salt + 6.0) - 0.5) * 0.5; // ragged rim distance
	float ep = clamp(1.0 - rim / 1.1, 0.0, 1.0);
	float slow = gr_vn(sn / 6.0, salt + 7.0);
	// big lighter / darker stretches along the road (a wavelength of ~20 m by 9 m), grain whose crispness changes from place to place
	float big = gr_vn(sn / vec2(20.0, 9.0) + 3.0, salt + 55.0) * 0.7 + 0.3 * gr_vn(sn / vec2(7.0, 4.0), salt + 56.0);
	float crisp = 0.3 + 1.4 * gr_vn(sn / 8.0, salt + 57.0);
	float tone = 1.0 + (sh - 0.5) * 0.09 + (big - 0.5) * 0.26 - 0.16 * hpx * (0.9 + 0.1 * crisp) + (gr_vn(sn * 1.3, salt + 8.0) - 0.5) * 0.06 * crisp + (slow - 0.5) * 0.05 + (gr_vn(sn * 4.3, salt + 63.0) - 0.5) * 0.07 * (0.8 + 0.2 * crisp) + (gr_vn(sn * 9.0, salt + 64.0) - 0.5) * 0.05 * (0.8 + 0.2 * crisp); // chip-seal blotches
	vec3 col = base * tone;
	o.rough = 0.92;
	// wheel tracks: two lines per lane, heavy in stretches, light in others, each lane its own traffic
	float r = abs(vw - (b0 + b1) * 0.5);
	float tr = clamp(1.0 - abs(r - 0.8) / 0.42, 0.0, 1.0);
	float ti = clamp(gr_vn(vec2(u / 13.0, si * 3.7), salt + 9.0) * 1.5 - 0.15, 0.0, 1.0) * (0.35 + 0.65 * gr_h(vec2(si, 7.0), salt + 10.0));
	float wheel = gr_q(tr * ti);
	col *= 1.0 - 0.07 * wheel * step(0.4, gr_vn(vec2(u / 0.8, vw / 0.3), salt + 62.0)); // polished / oily stretches in the tracks, broken
	// crocodile cracking: where the road is worn (tracks, rim, seams); broken runs, never a closed net everywhere
	float dens = gr_croc_base + gr_croc_track * wheel + gr_croc_edge * ep + gr_croc_seam * (1.0 - smoothstep(0.0, 0.5, dseam));
	vec2 wrp = vec2(gr_vn(sn * 0.7, salt + 11.0), gr_vn(sn * 0.7 + 5.0, salt + 12.0)) - 0.5;
	vec3 cl = gr_cell(sn * 2.2 + wrp * 0.9, salt + 13.0);
	float nz = 0.7 * gr_vn(sn * 1.1, salt + 14.0) + 0.3 * gr_vn(sn * 3.7, salt + 15.0);
	float crack = step(cl.y - cl.x, 0.05) * step(1.0 - clamp(dens, 0.0, 0.95), nz);
	vec3 cl2 = gr_cell(sn * 0.45 + wrp * 0.3, salt + 16.0); // the long ones: 2 m blocks
	crack = max(crack, step(cl2.y - cl2.x, 0.022) * step(0.8 - 0.3 * ep - 0.25 * wheel, nz));
	// lay seams: 1 texel groove, broken; some strips are sealed with tar (2 texels, black)
	float sb0;
	float sb1;
	float sk = gr_cut(u + si * 13.7, 2.4, 0.95, salt + 17.0, sb0, sb1); // runs of unequal length: the seam is there, then gone
	float seam_on = step(0.42, gr_h(vec2(sk, si), salt + 17.5));
	bool sealed = gr_h(vec2(si, 9.0) + floor(sk * 0.5), salt + 18.0) < 0.25;
	float sline = step(dseam * GR_T, sealed ? 2.0 : 1.0) * seam_on;
	float lip = step(dseam * GR_T, 3.0) * (1.0 - sline) * step(0.5, gr_h(t, salt + 19.0));
	col *= 1.0 - 0.04 * lip;
	// repair patches: rectangles cut and filled with newer, blacker asphalt, laid along the road
	vec2 pcell = vec2(14.3, 6.7);
	vec2 pk = floor(vec2(u, v) / pcell);
	float pe = gr_h(pk, salt + 20.0);
	float patch_m = 0.0;
	float patch_rim = 0.0;
	if (pe < gr_patch_chance) {
		vec2 pc = (pk + 0.25 + 0.5 * vec2(gr_h(pk, salt + 21.0), gr_h(pk, salt + 22.0))) * pcell;
		vec2 hs = vec2(0.5 + 1.4 * gr_h(pk, salt + 23.0), 0.35 + 0.75 * gr_h(pk, salt + 24.0));
		vec2 dd = abs(vec2(u, v) - pc) - hs;
		float rag = (gr_vn(sn * 6.0, salt + 25.0) - 0.5) * 0.1 + (hpx - 0.5) * 0.03;
		float d = max(dd.x, dd.y) + rag;
		patch_m = step(d, 0.0);
		patch_rim = step(-0.05, d) * patch_m;
	}
	col = mix(col, base * (0.8 + 0.08 * gr_h(pk, salt + 26.0)) * (1.0 - 0.05 * hpx), patch_m * (1.0 - patch_rim * 0.0));
	col *= 1.0 - 0.3 * patch_rim * (hpx < 0.7 ? 1.0 : 0.0);
	crack *= 1.0 - patch_m * 0.85; // new asphalt is whole
	// potholes: small dark ellipses, a cracked ring round them, mostly where the wheels run
	vec2 hcell = vec2(9.1, 5.3);
	vec2 hk = floor(vec2(u, v) / hcell);
	if (gr_h(hk, salt + 27.0) < gr_hole_chance) {
		vec2 hc = (hk + 0.25 + 0.5 * vec2(gr_h(hk, salt + 28.0), gr_h(hk, salt + 29.0))) * hcell;
		vec2 hr = vec2(0.22 + 0.4 * gr_h(hk, salt + 30.0), 0.18 + 0.28 * gr_h(hk, salt + 31.0));
		float hd = length((vec2(u, v) - hc) / hr) + (gr_vn(sn * 5.0, salt + 32.0) - 0.5) * 0.4;
		if (hd < 1.0) {
			col = base * (hpx < 0.25 ? 0.72 : 0.5);
			crack = 0.0;
		} else if (hd < 1.3) {
			crack = max(crack, step(0.5, hpx));
		}
	}
	// cold-tar crack sealing: transverse lines across a lane, in some lane cells only; wobbly, 2-3 texels
	float ph = gr_h(vec2(si, 2.0), salt + 33.0) * 8.3;
	float tk = floor((u - ph) / 8.3);
	float tl = ph + (tk + 0.15 + 0.7 * gr_h(vec2(tk, si), salt + 34.0)) * 8.3;
	float tw = (gr_vn(vec2(vw / 0.8, tk + si * 7.0), salt + 35.0) - 0.5) * 0.35;
	float tar = step(abs(u - tl - tw) * GR_T, 1.5 + 0.7 * gr_h(vec2(floor(vw * 4.0), tk), salt + 36.0)) * step(gr_h(vec2(tk, si), salt + 37.0), gr_tar_chance) * step(0.25, dseam) * (1.0 - patch_m);
	// oil drips where trucks stood: a pool with a trail of drops along the road
	vec2 ocell = vec2(7.7, 5.1);
	vec2 ok = floor(vec2(u, v) / ocell);
	float oil = 0.0;
	if (gr_h(ok, salt + 38.0) < gr_oil_chance + 0.3 * oilm) {
		vec2 oc = (ok + 0.25 + 0.5 * vec2(gr_h(ok, salt + 39.0), gr_h(ok, salt + 40.0))) * ocell;
		vec2 dv = vec2(u, v) - oc;
		float pool = length(dv / vec2(0.3 + 0.3 * gr_h(ok, salt + 41.0), 0.22)) + (gr_vn(sn * 6.0, salt + 42.0) - 0.5) * 0.5;
		oil = step(pool, 1.0);
		for (int i = 1; i < 5; i++) {
			vec2 dp = vec2(dv.x - float(i) * (0.45 + 0.3 * gr_h(ok, salt + 43.0 + float(i))), dv.y - (gr_h(ok, salt + 50.0 + float(i)) - 0.5) * 0.3);
			oil = max(oil, step(length(dp) * GR_T, 1.0 + 1.2 * gr_h(ok, salt + 60.0 + float(i))) * step(float(i), 1.0 + 3.0 * gr_h(ok, salt + 70.0)));
		}
	}
	// wet dips (darker, a little smoother) and faded areas
	float wn = 0.6 * gr_vn(sn / 6.5, salt + 44.0) + 0.4 * gr_vn(sn / 2.2, salt + 45.0) + 0.12 * wheel + (hpx - 0.5) * 0.03;
	float wet = step(hpx, clamp((wn + (gr_vn(sn * 4.0, salt + 58.0) - 0.5) * 0.1 - gr_wet_thr) * 14.0, 0.0, 1.0)); // stippled edge, like the dither
	float fn = 0.65 * gr_vn(sn / 17.0, salt + 46.0) + 0.35 * gr_vn(sn / 5.7, salt + 47.0);
	float faded = step(gr_h(t, salt + 59.0), clamp((fn + (gr_vn(sn * 3.0, salt + 60.0) - 0.5) * 0.14 - gr_fade_thr) * 9.0, 0.0, 1.0)) * (1.0 - wet);
	col = mix(col, fade * (0.9 + 0.1 * tone), 0.3 * faded * (0.5 + 0.5 * crisp * 0.7));
	col *= 1.0 - 0.18 * wet;
	o.rough = mix(o.rough, 0.6, wet);
	// the rim: crumbles into gravel, dirt creeps in, weeds root in the cracks
	float cr = step(rim, gr_crumble_w);
	float grit = gr_h(t, salt + 48.0);
	col = mix(col, dirt * (0.7 + 0.3 * hpx), 0.55 * ep * ep * step(0.45, gr_vn(sn * 2.4, salt + 49.0)));
	if (cr > 0.5 && grit < (1.0 - rim / gr_crumble_w) * 0.55) {
		col = grit < 0.2 ? col * 1.22 : dirt * (0.55 + 0.4 * gr_h(t, salt + 51.0));
		crack = 0.0;
	}
	// cracks, tar, seams, oil, weeds (last: they sit on top)
	col *= 1.0 - 0.42 * crack;
	col = mix(col, base * 0.5, max(tar, sline * (sealed ? 1.0 : 0.0)));
	col *= 1.0 - 0.18 * sline * (sealed ? 0.0 : 1.0);
	if (oil > 0.5) {
		col = base * 0.4;
		o.rough = 0.75;
	}
	float wd = step(gr_h(floor(sn * GR_T * 0.5), salt + 52.0), gr_weed * ep * (0.2 + 0.8 * gr_vn(sn / 3.0, salt + 53.0))) * max(crack, step(0.5, ep) * step(0.7, hpx));
	col = mix(col, weed * (0.8 + 0.4 * gr_h(t, salt + 54.0)), wd);
	o.col = col;
	return o;
}

// ------------------------------------------------------------------------------------------------ ballast
// edge = metres to the rim of the bed, oilm = 0..1 oil from the map (where locos stand)
GrOut gr_ballast(vec2 sn, float edge, float oilm, float salt, vec3 base, vec3 dirt, vec3 weed) {
	GrOut o;
	vec2 t = floor(sn * GR_T);
	vec2 warp = vec2(gr_vn(sn * 1.1, salt + 1.0), gr_vn(sn * 1.1 + 5.0, salt + 2.0)) - 0.5;
	float coarse = gr_vn(sn / 4.0, salt + 3.0); // patches of coarser / finer stones
	vec3 cl = gr_cell(sn * (10.0 + 4.0 * coarse) + warp * 1.6, salt + 4.0);
	float tone = 0.72 + 0.46 * cl.z - 0.03 * gr_h(t, salt + 5.0);
	float rim = edge + (gr_vn(sn * 2.7, salt + 6.0) - 0.5) * 0.5;
	// oily and darker in the middle of the bed (between the rails) and where the map says oil
	float mid = smoothstep(0.4, 2.0, rim) * (0.35 + 0.65 * gr_vn(sn / 4.3, salt + 7.0));
	float oily = clamp(0.12 + gr_ballast_oil * mid + oilm * 0.5, 0.0, 0.85);
	tone *= mix(1.0, 0.6, step(fract(cl.z * 7.31), oily));
	tone *= 1.0 - 0.28 * step(cl.y - cl.x, 0.09);
	vec3 col = base * min(tone, 1.12);
	// stones sink into the dirt at the rim: whole stones, more of them the closer to the edge
	float sink = 1.0 - smoothstep(0.0, gr_ballast_sink, rim);
	if (fract(cl.z * 3.7 + 0.3) < sink) {
		col = dirt * (0.72 + 0.25 * cl.z) * (1.0 - 0.15 * step(cl.y - cl.x, 0.09));
	}
	// sparse weeds in the gaps, more near the rim
	float wp = 0.01 + 0.1 * (1.0 - smoothstep(0.2, 1.6, rim));
	wp *= step(0.45, gr_vn(sn / 3.3, salt + 8.0));
	if (step(gr_h(floor(sn * GR_T * 0.5), salt + 9.0), wp) > 0.5 && (cl.y - cl.x < 0.14 || sink > 0.3)) {
		col = weed * (0.8 + 0.4 * gr_h(t, salt + 10.0));
	}
	o.col = col;
	o.rough = 0.92;
	return o;
}

// ------------------------------------------------------------------------------------------------ ruts (dirt, mud)
// strength 0..1 (how much of a track the spot is); returns the colour with ruts + dry tufts at the rim
GrOut gr_ruts(vec2 sn, bool ax_x, float edge, float strength, float salt, vec3 col_in, vec3 mud, vec3 dry) {
	GrOut o;
	o.col = col_in;
	o.rough = 0.92;
	vec2 t = floor(sn * GR_T);
	float u = ax_x ? sn.x : sn.y;
	float v = ax_x ? sn.y : sn.x;
	float vw = v + (gr_vn(vec2(u / 9.0, 2.5), salt + 1.0) - 0.5) * 1.1;
	float b0;
	float b1;
	float li = gr_cut(vw, 2.3, 0.5, salt + 2.0, b0, b1);
	float r = abs(abs(vw - (b0 + b1) * 0.5) - gr_rut_w * (0.9 + 0.2 * gr_h(vec2(li, 1.0), salt + 3.0)));
	float on = step(gr_h(vec2(li, 2.0), salt + 4.0), gr_rut_chance * strength);
	float run = gr_vn(vec2(u / 5.0 + li * 7.0, 3.5), salt + 5.0);
	float rut = step(r, 0.1 + 0.04 * gr_vn(vec2(u / 1.3, li), salt + 6.0)) * on * step(0.3, run) * step(0.3, edge);
	float wetn = gr_vn(vec2(u / 2.4 + li * 3.0, 6.5), salt + 7.0);
	float wet = rut * step(0.62, wetn);
	o.col = mix(o.col, mud * 0.95, rut * 0.55);
	o.col *= 1.0 - 0.1 * rut;
	o.col = mix(o.col, mud * 0.7, wet * 0.6);
	o.rough = mix(0.92, 0.6, wet);
	// at the rim of a path the grass gives way to dry tufts
	float rimn = 1.0 - clamp(edge / 0.7, 0.0, 1.0);
	if (gr_h(t, salt + 8.0) < rimn * 0.22) {
		o.col = dry * (0.75 + 0.35 * gr_h(t, salt + 9.0));
	}
	return o;
}

// grass near a path or a wall (near = metres to it): thins out to bare soil, a little duller
vec3 gr_thin(vec2 sn, float near, float salt, vec3 col_in, vec3 dirt) {
	vec2 t = floor(sn * GR_T);
	float th = 1.0 - smoothstep(0.2, gr_thin_w, near + (gr_vn(sn * 2.2, salt + 1.0) - 0.5) * 0.8);
	vec3 col = col_in * (1.0 - 0.1 * th);
	if (gr_h(t, salt + 2.0) < th * 0.5 * (0.4 + 0.6 * gr_vn(sn * 3.0, salt + 3.0))) {
		col = dirt * (0.7 + 0.25 * gr_h(t, salt + 4.0));
	}
	return col;
}
