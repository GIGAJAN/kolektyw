// Depot 6 warehouse yard: old Soviet road slabs (geometry: scripts/depot6/depot6_yard_slabs.gd, numbers: data/depot6/yard_slabs.json).
// Grain = a photo of real concrete (textures/photo/panel_cc0.png), a different cut-out of it on every slab, used only as light and
// dark on palette colours. On top, by world position or per slab, so nothing repeats: slab tone, damp blotches, cracks, chipped edges
// with the gravel showing, four lifting pockets with rusty loops, earth and moss creeping in from the joints, tyre grime along the
// lorries' way (gate -> turning place), oil. Every edge sits on the 40 px/m texel grid. Fine detail fades out with distance
// (no mipmaps for drawn noise, so it would shimmer).
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 c_light : source_color;
uniform vec3 c_dark : source_color;
uniform vec3 c_mossy : source_color;
uniform vec3 c_dirt : source_color;
uniform vec3 c_mud : source_color;
uniform vec3 c_moss : source_color;
uniform vec3 c_moss_light : source_color;
uniform vec3 c_rust : source_color;
uniform vec3 c_rust_bright : source_color;
uniform vec3 c_tar : source_color;
uniform sampler2D photo : source_color, filter_nearest_mipmap, repeat_disable;

uniform float texels_per_m = 40.0;
uniform float base_mix = 0.2;       // 0 = dark concrete, 1 = light concrete
uniform float shade = 0.68;          // decades of dirt: the whole slab against its palette colour
uniform float tone_var = 0.3;       // how much one slab differs from another
uniform float grain_mean = 0.17;    // mean linear brightness of the photo cut-outs
uniform float grain_power = 0.75;   // contrast of the photo grain
uniform float macro_amount = 0.2;
uniform float damp_amount = 0.25;
uniform float moss_amount = 0.55;
uniform float earth_amount = 0.6;
uniform float crack_share = 0.5;    // share of slabs with a crack across
uniform float grime_amount = 0.5;
uniform float wheel_half = 0.95;    // half the distance between a lorry's wheel tracks
uniform float wheel_width = 0.36;
uniform vec4 lane = vec4(0.0);      // lorry lane x0, z0, x1, z1 (runs along x)
uniform vec3 turn = vec3(0.0);      // turning circle x, z, radius
uniform float oil_amount = 0.7;
uniform vec3 oil[12];               // x, z, radius
uniform int oil_count = 0;
uniform float roughness = 0.92;
uniform float specular = 0.15;

varying vec3 w_pos;
varying flat vec4 slab;    // seed, broken corner (-1 none), its cut in x and z
varying flat vec4 bounds;  // the cut slab in its own metres: x0, z0, x1, z1

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	slab = CUSTOM0;
	bounds = CUSTOM1;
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

float fbm(vec2 p) {
	return 0.55 * vnoise(p) + 0.3 * vnoise(p * 2.7 + 5.3) + 0.15 * vnoise(p * 6.9 + 11.1);
}

// One cut-out of the photo (left or right panel, clear of its joints and foot grime), mirrored at its edges.
float photo_lum(vec2 px, float right, vec2 dx, vec2 dy) {
	const vec2 size = vec2(108.0, 72.0);
	vec2 m = size - abs(mod(px, 2.0 * size) - size);
	vec2 at = vec2(mix(8.0, 138.0, right), 24.0) + clamp(m, vec2(0.5), size - 0.5);
	return dot(textureGrad(photo, at / vec2(256.0, 128.0), dx, dy).rgb, vec3(0.2126, 0.7152, 0.0722));
}

// Tyre tracks: 0..1, two wheels either side of a wandering line, a few passes, then the turning circle.
float tyres(vec2 p) {
	float g = 0.0;
	float along = step(lane.x - 1.0, p.x) * smoothstep(lane.z + 1.5, lane.z - 2.5, p.x);
	for (int i = 0; i < 3; i++) {
		float fi = float(i);
		float off = (vnoise(vec2(p.x * 0.13, fi * 7.7)) - 0.5) * (1.6 + 0.8 * fi) + (fi - 1.0) * 0.35;
		float d = abs(abs(p.y - lane.y - off) - wheel_half);
		g = max(g, along * (1.0 - 0.18 * fi) * smoothstep(wheel_width, wheel_width * 0.25, d));
	}
	for (int i = 0; i < 4; i++) {  // lorries backing and turning: loose arcs round different points, each worn on a part of its way only
		float fi = float(i);
		vec2 c = turn.xy + turn.z * vec2(cos(fi * 1.9 + 0.6), sin(fi * 1.9 + 0.6)) * (0.35 + 0.25 * fi);
		vec2 q = p - c;
		float r = turn.z * (0.75 + 0.3 * fi) + (vnoise(normalize(q) * 1.4 + fi * 3.0) - 0.5) * 1.2;
		float d = abs(abs(length(q) - r) - wheel_half);
		float part = smoothstep(0.42, 0.68, vnoise(p * 0.33 + fi * 19.0));
		float inside = smoothstep(turn.z + 3.6, turn.z + 1.8, length(p - turn.xy));
		g = max(g, (1.0 - 0.12 * fi) * part * inside * smoothstep(wheel_width * 1.1, wheel_width * 0.25, d));
	}
	// the turning place as a whole is dirtier than the rest: a loose stain, never a shape
	g = max(g, 0.55 * smoothstep(turn.z + 3.0, turn.z, length(p - turn.xy)) * smoothstep(0.4, 0.7, fbm(p * 0.7 + 70.0)));
	return g;
}

void fragment() {
	vec2 grid = w_pos.xz;
	bool side = abs(normalize(cross(dFdx(w_pos), dFdy(w_pos))).y) < 0.7;
	if (side) {  // the slab's edge: use the wall plane, or the noise is smeared down it
		vec3 fn = abs(cross(dFdx(w_pos), dFdy(w_pos)));
		grid = fn.x > fn.z ? w_pos.zy : w_pos.xy;
	}
	vec2 t = floor(grid * texels_per_m);
	vec2 s = (t + 0.5) / texels_per_m;       // world metres on the texel grid
	vec2 u = UV + (s - grid) * (side ? 0.0 : 1.0);  // the same point in the slab's own metres
	float foot = max(length(dFdx(w_pos)), length(dFdy(w_pos))) * texels_per_m;  // texels per screen pixel
	float fine = clamp(2.2 - foot, 0.0, 1.0);
	float mid = clamp(1.6 - foot * 0.2, 0.0, 1.0);
	float seed = slab.x;
	float h = hash12(t);
	vec3 col;

	if (UV2.x > 0.5) {  // bare rebar
		col = mix(c_rust, c_rust_bright, step(0.75, h) * 0.35) * (0.6 + 0.3 * hash12(floor(t * 0.5)));
	} else {
		// ---- concrete: slab tone, photo grain, slow blotches
		float tone = clamp(base_mix + (hash12(vec2(seed * 913.0, 3.0)) - 0.5) * tone_var + 0.12 * (fbm(s * 0.35) - 0.5), 0.0, 1.0);
		vec3 base = mix(c_dark, c_light, tone);
		base = mix(base, base * c_mossy / max(dot(c_mossy, vec3(0.333)), 0.01), 0.35 * hash12(vec2(seed * 411.0, 8.0)));
		vec2 dx = dFdx(grid) * texels_per_m / vec2(256.0, 128.0);
		vec2 dy = dFdy(grid) * texels_per_m / vec2(256.0, 128.0);
		vec2 flip = vec2(hash12(vec2(seed * 77.0, 1.0)) < 0.5 ? -1.0 : 1.0, hash12(vec2(seed * 77.0, 2.0)) < 0.5 ? -1.0 : 1.0);
		vec2 offs = floor(vec2(hash12(vec2(seed * 531.0, 4.0)), hash12(vec2(seed * 531.0, 5.0))) * 400.0);
		float a = photo_lum(t * flip + offs + 0.5, step(0.5, hash12(vec2(seed * 77.0, 6.0))), dx, dy);
		float b = photo_lum(t.yx * flip + offs.yx * 1.7 + 0.5, step(0.5, hash12(vec2(seed * 77.0, 7.0))), dx.yx, dy.yx);
		float lum = fbm(s * 0.9 + seed * 60.0) + 0.06 * (h - 0.5) > 0.5 ? a : b;  // two cut-outs, a ragged border between them
		float grain = pow(max(lum, 0.01) / grain_mean, grain_power);
		col = base * shade * clamp(grain, 0.35, 1.5);
		col *= 1.0 - 0.1 * step(0.9, h) * fine;  // pores
		float mac = 0.5 * vnoise(s / 7.3 + 1.7) + 0.5 * vnoise(s / 2.9 + 9.1);
		col *= 1.0 + (mac - 0.5) * 2.0 * macro_amount;
		float damp = fbm(s * vec2(0.55, 0.8) + 21.0) + 0.05 * (h - 0.5);  // old water marks: two hard-edged steps
		col *= 1.0 - damp_amount * (0.55 * step(0.56, damp) + 0.45 * step(0.63, damp));

		// ---- distances to the slab's own edges and to its broken corner
		vec2 e2 = min(u - bounds.xy, bounds.zw - u);
		float edge = min(e2.x, e2.y);
		float brk = 9.0;
		if (slab.y > -0.5) {
			vec2 c = vec2(slab.y > 0.5 && slab.y < 2.5 ? bounds.z : bounds.x, slab.y > 1.5 ? bounds.w : bounds.y);
			vec2 inv = 1.0 / slab.zw;
			brk = (dot(abs(u - c), inv) - 1.0) / length(inv);
		}
		float traffic = tyres(s);

		// ---- cracks: one across the slab, sometimes one along it or off a corner; a dark line with a worn lip
		float hc = hash12(vec2(seed * 219.0, 11.0));
		float cr = 9.0;
		float wob = (fbm(vec2(u.y * 1.3, seed * 90.0)) - 0.5) * 1.5 + (vnoise(vec2(u.y * 7.0, seed * 40.0)) - 0.5) * 0.16;
		if (hc < crack_share) {
			cr = abs(u.x - mix(1.4, 4.6, hash12(vec2(seed * 219.0, 12.0))) - wob);
		}
		if (hc > crack_share * 0.65 && hc < crack_share * 1.25) {
			float wx = (fbm(vec2(u.x * 0.9, seed * 70.0)) - 0.5) * 1.2 + (vnoise(vec2(u.x * 6.0, seed * 30.0)) - 0.5) * 0.14;
			float along = abs(u.y - 1.5 - wx);
			cr = min(cr, along + step(u.x, mix(0.5, 3.5, hash12(vec2(seed * 7.0, 13.0)))) * 9.0);
		}
		if (brk < 8.0) {  // the next piece that will come off the broken corner
			cr = min(cr, abs(brk - 0.42 - (fbm(u * 2.1 + seed * 9.0) - 0.5) * 0.5));
		}
		float open = 0.55 + 0.7 * vnoise(u * 1.7 + seed * 20.0);  // some stretches gape, some are hairlines
		float crack = step(cr, 0.022 * open) * mid;
		float lip = step(cr, 0.05 * open) * (1.0 - crack) * step(0.45, vnoise(s * 11.0)) * mid;
		col *= 1.0 - 0.22 * lip;

		// ---- chipped edges and the broken corner: gravel showing in the mortar
		float rag = fbm(s * 5.0 + 3.0);
		float chip = max(step(edge, (rag - 0.46) * 0.62 + 0.015), step(brk, 0.03 + (rag - 0.35) * 0.4));
		vec2 cellp = floor(s * 20.0 + (vnoise(s * 9.0) - 0.5));
		float stone = hash12(cellp + 5.0);
		vec3 gravel = mix(c_mud * 1.7, c_dark * 0.8, step(0.38, stone));
		gravel = mix(gravel, c_light * 0.42, step(0.86, stone));
		col = mix(col, gravel, chip * mix(0.6, 1.0, mid));
		if (brk < 0.3) {  // rust bleeding out of the bare steel
			col = mix(col, c_rust, 0.55 * step(0.56, fbm(s * vec2(3.0, 6.0) + 40.0)) * step(brk, 0.16 + 0.2 * rag));
		}

		// ---- four lifting pockets near the ends of the full slab, a rusty loop in each
		vec2 pc = vec2(abs(u.x - 3.0) - 2.52, abs(u.y - 1.5) - 1.08);
		vec2 q = pc + (vec2(hash12(vec2(seed * 5.0, step(3.0, u.x))), hash12(vec2(seed * 6.0, step(1.5, u.y)))) - 0.5) * 0.06;
		float pr = 0.25 + 0.75 * hash12(vec2(seed * 300.0, step(3.0, u.x) * 2.0 + step(1.5, u.y)));
		float bleed = length(q * vec2(1.0, 1.5)) - 0.12 - 0.34 * fbm(s * 3.7 + 13.0) * pr;
		col = mix(col, c_rust, 0.34 * step(bleed, 0.0) * step(0.3, fbm(s * 8.0)));
		vec2 pk = abs(q) + (vnoise(s * 14.0 + 3.0) - 0.5) * 0.035;  // a mould-made hole, but its rim has crumbled
		if (pk.x < 0.14 && pk.y < 0.085) {
			col = pr > 0.6 ? mix(c_mud, c_dirt, 0.4 + 0.25 * step(0.55, vnoise(s * 16.0))) * (0.62 + 0.1 * h) : c_tar * 0.55;  // some are packed with earth
			float loop = abs(length(vec2(q.x, max(abs(q.y) - 0.02, 0.0) * 1.3)) - 0.075);
			if (pr <= 0.6 && loop < 0.02) {
				col = mix(c_rust * 0.7, c_rust, step(q.y, 0.0));
			}
		} else if (pk.x < 0.165 && pk.y < 0.11) {
			col *= 0.72;  // worn rim
		}

		// ---- tyre grime and oil along the lorries' way
		float gr = traffic * (0.55 + 0.75 * fbm(s * vec2(0.8, 1.9) + 6.0)) + 0.12 * (h - 0.5) * fine;
		float grime = 0.4 * step(0.3, gr) + 0.32 * step(0.52, gr) + 0.28 * step(0.72, gr);
		col = mix(col, c_mud * 1.25, grime * grime_amount);
		for (int i = 0; i < oil_count; i++) {
			vec2 o = s - oil[i].xy;
			float d = length(o * vec2(1.0, 1.35)) / oil[i].z + (fbm(s * 2.1 + float(i) * 4.0) - 0.5) * 1.5;
			col = mix(col, c_tar * 0.6, oil_amount * (0.5 * step(d, 1.0) + 0.5 * step(d, 0.62)));
			float drip = step(0.985, hash12(floor(s * 13.0) + float(i))) * step(length(o), oil[i].z * 2.6);
			col = mix(col, c_tar * 0.7, oil_amount * 0.8 * drip * mid);
		}

		// ---- earth, then moss, creeping in from the joints and the cracks; the lorries keep their way bare
		float quiet = 1.0 - 0.75 * clamp(smoothstep(4.2, 2.2, abs(s.y - lane.y)), 0.0, 1.0);
		float reach = min(edge, brk);
		float wide = fbm(s * 0.45 + 33.0);  // where the yard is overgrown, over tens of metres
		float earth = (0.07 + 0.4 * smoothstep(0.35, 0.75, wide)) * (0.3 + 1.4 * fbm(s * 2.3 + 17.0)) - reach;
		col = mix(col, mix(c_mud, c_dirt, 0.35 + 0.4 * step(0.5, fbm(s * 4.0))) * (0.65 + 0.2 * h), earth_amount * step(0.0, earth));
		col = mix(col, c_mud * 0.55, crack * 0.9);
		float moss = moss_amount * quiet * (0.35 + 1.1 * smoothstep(0.38, 0.7, wide)) * fbm(s * 3.1 + 51.0) - 0.75 * min(reach, cr * 1.6);
		if (moss > 0.12) {
			float tuft = hash12(floor(t * 0.5) + 9.0);
			vec3 mc = mix(mix(c_mud, c_moss, 0.4) * 0.8, c_moss * 0.62, step(0.45, tuft));
			mc = mix(mc, c_moss_light * 0.55, step(0.93, tuft));
			col = mix(col, mc, step(0.16, moss + 0.1 * (h - 0.5)) * mix(0.75, 0.95, mid));
		}
		if (side) {
			col = mix(c_mud, c_dark, 0.35 + 0.25 * vnoise(s * 9.0)) * 0.8;
			col = mix(col, c_moss * 0.6, step(0.6, vnoise(s * 4.0 + 2.0)) * quiet);
		}
	}
	ALBEDO = col;
	ROUGHNESS = roughness;
	METALLIC = 0.0;
	SPECULAR = specular;
}
