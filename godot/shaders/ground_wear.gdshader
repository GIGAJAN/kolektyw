// Depot 6 ground (#559): the look of every flat ground piece outside the halls comes from the GROUND MAP (one 8-bit
// weight image per ground kind, built by scripts/depot6/depot6_ground_map.gd), not from the box colour, so stacked boxes
// (grass plane, patches, road, path, ballast strip) read as one continuous ground. NO tile textures: every kind is generated
// here from world XZ with procedural noise on the 40 px/m texel grid. Detail is DARKER variation only (gaps, tufts, pores);
// no texel may pass `light_cap` x its palette colour (no white specks). A kind's edge is the map weight pushed around by hash noise and snapped to the texel grid (hard pixels,
// like floor_wear / wall_wear). Slow macro noise picks the grass shade and bald patches so nothing repeats.
// Order (later wins): grass -> allotment/thicket grass -> works dirt -> mud -> gravel apron -> ballast -> cinder -> asphalt.
// #616: the big layers of asphalt, ballast, dirt, mud and grass follow the SHAPE of the piece of ground: the map is probed for the distance
// to the rim of the kind and for which way the strip runs (see probe()), then obj_proc_ground.gdshaderinc draws lay seams, wheel tracks,
// patches, potholes, tar, oil, crumbling rims, ruts, sinking ballast and thinning grass from the world position. No tile anywhere.
// Overlays on top of the winner (only a mix, never lighter than the cap): coal dust, oil stains (not on grass), puddles (mud/dirt only).
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/obj_proc_ground.gdshaderinc"

// palette colours (set from Palette by Depot6GroundMap, never typed here)
uniform vec3 c_grass_dull : source_color;
uniform vec3 c_grass_dark : source_color;
uniform vec3 c_grass_light : source_color;
uniform vec3 c_dirt : source_color;
uniform vec3 c_mud : source_color;
uniform vec3 c_ballast : source_color;
uniform vec3 c_cinder : source_color;
uniform vec3 c_asphalt : source_color;
uniform vec3 c_rust : source_color;
uniform vec3 c_concrete_dark : source_color;
uniform vec3 c_brick_dark : source_color;
uniform vec3 c_plaster : source_color;
uniform vec3 c_coal : source_color;
// ground map: weights 0..1, bilinear. Rect = min x, min z, 1/width, 1/depth (metres).
uniform sampler2D map_ballast : filter_linear, repeat_disable;
uniform sampler2D map_cinder : filter_linear, repeat_disable;
uniform sampler2D map_asphalt : filter_linear, repeat_disable;
uniform sampler2D map_dirt : filter_linear, repeat_disable;
uniform sampler2D map_mud : filter_linear, repeat_disable;
uniform sampler2D map_thicket : filter_linear, repeat_disable;
uniform sampler2D map_allotment : filter_linear, repeat_disable;
uniform sampler2D map_apron : filter_linear, repeat_disable;
uniform sampler2D map_coal : filter_linear, repeat_disable;
uniform sampler2D map_oil : filter_linear, repeat_disable;
uniform sampler2D map_puddle : filter_linear, repeat_disable;
uniform vec4 map_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform float map_on = 0.0; // 0 = no map (plain grass), set by Depot6GroundMap.install()

uniform float texels_per_m = 40.0;
uniform float light_cap = 1.08; // brightest texel vs the kind's palette colour
uniform float ballast_cell = 12.0; // cells per metre (~8 cm stones)
uniform float coal_cover = 0.85;
uniform float oil_dark = 0.55;
uniform float oil_cover = 0.75;
uniform float oil_rough = 0.8;
uniform float oil_break = 0.8; // oil: how much a 2-octave noise eats the patch outline and thins its inside (0 = flat drop)
uniform float crack_scale = 0.5; // asphalt cracks: cell size 1/scale m; crack_keep = share of the cell edges that are cracked (short broken runs, not a net)
uniform float crack_keep = 0.28;
uniform float puddle_dark = 0.72;
uniform float puddle_rough = 0.6;
uniform float apron_damp = 0.8; // north (weight > 0.9) apron is damper = darker
uniform float roughness = 0.92;
uniform float specular = 0.15;
uniform float rag = 0.6;
uniform float macro_scale = 11.0;
uniform float macro_amount = 0.07;
uniform float grass_scale = 14.0;
uniform float grass_dark_below = 0.36;
uniform float grass_light_above = 0.66;
uniform float bald_scale = 6.5;
uniform float bald_threshold = 0.74;
uniform float weed_cut = 0.45;
uniform float puddle_mud_scale = 4.0;
uniform float puddle_mud_threshold = 0.78;
uniform float dirt_mud_mix = 0.6; // how far the damp patches inside trodden dirt go toward MUD

varying vec3 w_pos;

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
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

// Ragged-edge noise on the texel grid: a wide wobble, a medium one and per-texel grit.
float edge_noise(vec2 sn, float seed) {
	return 0.64 * vnoise(sn * 1.6 + seed) + 0.28 * vnoise(sn * 5.5 + seed * 2.0) + 0.08 * hash12(floor(sn * texels_per_m) + seed);
}

// 1 where the weight (pushed by the noise) passes 0.5. w = 0 never passes, w = 1 always does (rag <= 1).
float cut(float w, float n) {
	return step(0.5, w + (n - 0.5) * rag);
}

vec3 cellular(vec2 p) { // x = nearest, y = second nearest distance, z = hash of the nearest cell
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d1 = 9.0;
	float d2 = 9.0;
	float id = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = vec2(hash12(i + g), hash12(i + g + 17.0));
			float d = length(g + o - f);
			if (d < d1) {
				d2 = d1;
				d1 = d;
				id = hash12(i + g + 41.0);
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	return vec3(d1, d2, id);
}

float fbm2(vec2 p) {
	return 0.65 * vnoise(p) + 0.35 * vnoise(p * 2.3 + 7.0);
}

// Distance (m, max 4) from here to the rim of a kind (inside = true: nearest map texel that is NOT this kind; false: nearest that IS), and
// the way the strip runs (ax_x: along world x). up to 24 taps, only for the kinds that need it.
float probe(sampler2D m, vec2 q, bool inside, out bool ax_x) {
	float dist = 4.0;
	float gx = 0.0;
	float gz = 0.0;
	for (int i = 0; i < 6; i++) {
		float d = i == 0 ? 0.3 : (i == 1 ? 0.6 : (i == 2 ? 1.0 : (i == 3 ? 1.5 : (i == 4 ? 2.2 : 3.2))));
		vec2 s = d * map_rect.zw;
		float e = textureLod(m, q + vec2(s.x, 0.0), 0.0).r;
		float w = textureLod(m, q - vec2(s.x, 0.0), 0.0).r;
		float n = textureLod(m, q + vec2(0.0, s.y), 0.0).r;
		float so = textureLod(m, q - vec2(0.0, s.y), 0.0).r;
		float mx = inside ? min(min(e, w), min(n, so)) : max(max(e, w), max(n, so));
		if (inside ? mx < 0.5 : mx > 0.5) {
			dist = min(dist, d);
		}
		if (i == 4) {
			gx = abs(e - w);
			gz = abs(n - so);
		}
	}
	ax_x = gz >= gx;
	return dist;
}

// kind: 0 grass (base = chosen shade), 1 dirt, 2 mud, 3 ballast, 4 cinder, 5 asphalt. Returns the colour for this texel.
vec3 ground_kind(int kind, vec3 base, vec2 sn, float damp, float edge, bool ax_x, float oilm, float near, inout float rough) {
	vec2 t = floor(sn * texels_per_m);
	float h = hash12(t);
	float tone = 1.0;
	if (kind == 0) {
		tone = 1.0 + 0.04 * (fbm2(sn * 3.0) - 0.5) * 2.0 - 0.06 * hash12(t + 5.0);
		vec3 cl = cellular(sn * 3.5); // tufts: dark cores
		tone *= 1.0 - 0.14 * smoothstep(0.55, 0.15, cl.x) * step(0.35, cl.z);
		tone *= 1.0 - 0.17 * step(hash12(vec2(t.x, floor(t.y * 0.5)) + 31.0), 0.06); // short dark blades
		return gr_thin(sn, near, 3.0, base * min(tone, light_cap), c_dirt);
	} else if (kind == 1) {
		tone = 1.0 + 0.03 * (fbm2(sn * 2.5) - 0.5) * 2.0;
		tone *= 1.0 - 0.1 * step(0.55, fbm2(sn * 7.0 + 3.0)) * step(0.5, h);
		tone *= 1.0 - 0.2 * step(h, 0.025); // darker pebbles
		GrOut gd = gr_ruts(sn, ax_x, edge, 1.0, 5.0, base * min(tone, light_cap), c_mud, c_grass_dull);
		rough = gd.rough;
		return gd.col;
	} else if (kind == 2) {
		tone = 0.82 + 0.2 * fbm2(sn * 2.6 + 4.0) - 0.04 * hash12(t + 2.0);
		tone *= 1.0 - 0.15 * step(0.62, fbm2(sn * 5.0 + 1.0));
		GrOut gm = gr_ruts(sn, ax_x, edge, 1.0, 6.0, base * min(tone, light_cap), c_mud * 0.8, c_grass_dark);
		rough = gm.rough;
		return gm.col;
	} else if (kind == 3) {
		GrOut gb = gr_ballast(sn, edge, oilm, 2.0, base, c_dirt, c_grass_dark);
		return gb.col;
	} else if (kind == 4) {
		tone = 1.0 - 0.07 * hash12(t + 3.0) + 0.02 * (vnoise(sn * 4.0) - 0.5);
		vec3 cl = cellular(sn * 5.0);
		tone *= 1.0 - 0.2 * step(cl.x, 0.22) * step(0.5, cl.z); // clinker lumps
	} else if (kind == 6) {
		// gravel and rubble: small stones, dark gaps, bits of fallen brick and plaster (both kept darker than the gravel)
		vec3 cl = cellular(sn * 16.0);
		tone = (0.84 + 0.07 * cl.z - 0.02 * hash12(t + 12.0)) * mix(1.0, apron_damp, damp);
		tone *= 1.0 - 0.16 * step(cl.y - cl.x, 0.09);
		float bit = hash12(floor(sn * 20.0) + 77.0); // ~5 cm chips
		vec3 col6 = base * min(tone, light_cap);
		col6 = mix(col6, c_brick_dark * 0.55, step(bit, 0.035));
		col6 = mix(col6, c_plaster * 0.34, step(0.97, bit));
		return col6;
	} else {
		GrOut ga = gr_asphalt(sn, ax_x, edge, oilm, 4.0, base, c_dirt, c_concrete_dark, c_grass_dark);
		rough = ga.rough;
		return min(ga.col, base * light_cap * 1.2 + c_dirt * 0.5); // never a white speck
	}
	vec3 col = base * min(tone, light_cap);
	if (kind == 4) {
		col = mix(col, c_rust, 0.8 * step(hash12(t + 99.0), 0.006)); // sparse rust specks
	}
	return col;
}

void fragment() {
	vec2 xz = w_pos.xz;  // where the ground map is read (the kind of ground under this point)
	vec2 np = xz;        // where the noise is read
	// #601: the side of a pit, a kerb or a ballast bed is a vertical face: its XZ is a line, so the noise would be smeared down it as
	// streaks. There the noise uses the wall plane instead; the map is still read at the face's own XZ (the kind stays the same).
	// The face direction comes from the screen derivatives (the exported side faces carry up-pointing vertex normals).
	vec3 gn_face = normalize(cross(dFdx(w_pos), dFdy(w_pos)));
	if (abs(gn_face.y) < 0.7) {
		np = abs(gn_face.x) > abs(gn_face.z) ? vec2(w_pos.z, w_pos.y) : vec2(w_pos.x, w_pos.y);
	}
	vec2 sn = floor(np * texels_per_m) / texels_per_m; // texel grid: hard edges
	int kind = 0;
	float w_apron = 0.0;
	float w_coal = 0.0;
	float w_oil = 0.0;
	float w_puddle = 0.0;
	float damp = 0.0;
	vec3 base = c_grass_dull;

	if (map_on > 0.5) {
		vec2 q = (xz - map_rect.xy) * map_rect.zw;
		float w_ballast = texture(map_ballast, q).r;
		float w_cinder = texture(map_cinder, q).r;
		float w_asphalt = texture(map_asphalt, q).r;
		float w_dirt = texture(map_dirt, q).r;
		float w_mud = texture(map_mud, q).r;
		float w_thicket = texture(map_thicket, q).r;
		float w_allot = texture(map_allotment, q).r;
		w_apron = texture(map_apron, q).r;
		w_coal = texture(map_coal, q).r;
		w_oil = texture(map_oil, q).r;
		w_puddle = texture(map_puddle, q).r;

		// grass: three shades in slow patches, lighter on allotments, darker and denser in thickets
		float gn = 0.6 * vnoise(sn / grass_scale + 3.1) + 0.4 * vnoise(sn / (grass_scale * 0.37) + 8.7);
		float dark = max(step(gn, grass_dark_below), cut(w_thicket, edge_noise(sn, 1.0)));
		float light = step(grass_light_above, gn) * (1.0 - dark);
		light = max(light, cut(w_allot, edge_noise(sn, 2.0)) * (1.0 - dark));
		if (dark > 0.5) {
			base = c_grass_dark;
		} else if (light > 0.5) {
			base = c_grass_light;
		}

		// bald dirt patches in open grass (never in thickets): ragged, 2-octave noise threshold
		float bn = 0.65 * vnoise(sn / bald_scale + 11.3) + 0.35 * vnoise(sn / (bald_scale * 0.31) + 5.9);
		bn += (vnoise(sn * 3.1 + 2.0) - 0.5) * 0.14 + (hash12(floor(sn * texels_per_m) + 6.0) - 0.5) * 0.04;
		if (bn > bald_threshold && w_thicket <= 0.3) {
			kind = 1;
			base = c_dirt;
		}
		// works yards, paths, door fans: trodden dirt; with the odd darker mud patch inside it
		if (w_dirt > 0.02 && cut(w_dirt, edge_noise(sn, 3.0)) > 0.5) {
			kind = 1;
			base = c_dirt;
			float pm = 0.6 * vnoise(sn / puddle_mud_scale + 21.0) + 0.4 * vnoise(sn / (puddle_mud_scale * 0.3) + 4.0);
			pm += 0.14 * (vnoise(sn * 3.1 + 9.0) - 0.5) + 0.05 * (hash12(floor(sn * texels_per_m) + 61.0) - 0.5); // ragged outline, not a smooth drop
			if (pm > puddle_mud_threshold) {
				kind = 2;
				base = mix(c_dirt, c_mud, dirt_mud_mix); // damp dirt, not a black hole in the yard
			}
		}
		if (w_mud > 0.02 && cut(w_mud, edge_noise(sn, 4.0)) > 0.5) {
			kind = 2;
			base = c_mud;
		}
		if (w_apron > 0.02 && cut(w_apron, edge_noise(sn, 8.0)) > 0.5) {
			kind = 6;
			base = c_concrete_dark;
			damp = step(0.9, w_apron);
		}
		// ballast: sparser where the thicket has grown over old tracks
		float bw = w_ballast - w_thicket * weed_cut;
		if (w_ballast > 0.02 && cut(bw, edge_noise(sn, 5.0)) > 0.5) {
			kind = 3;
			base = c_ballast;
		}
		// cinder shoulder, then asphalt whose edge crumbles into it
		if (w_cinder > 0.02 && cut(w_cinder, edge_noise(sn, 6.0)) > 0.5) {
			kind = 4;
			base = c_cinder;
		}
		if (w_asphalt > 0.02 && cut(w_asphalt, edge_noise(sn, 7.0)) > 0.5) {
			kind = 5;
			base = c_asphalt;
		}
	}

	float rough = roughness;
	// the shape of the piece of ground under this texel (rim distance, direction), only for the kinds that use it
	float edge = 99.0;
	bool ax_x = true;
	float near = 9.0;
	if (map_on > 0.5 && abs(gn_face.y) >= 0.7) {
		vec2 q0 = (xz - map_rect.xy) * map_rect.zw;
		if (kind == 5) {
			edge = probe(map_asphalt, q0, true, ax_x);
		} else if (kind == 3) {
			edge = probe(map_ballast, q0, true, ax_x);
		} else if (kind == 1) {
			edge = probe(map_dirt, q0, true, ax_x);
		} else if (kind == 2) {
			edge = probe(map_mud, q0, true, ax_x);
		} else if (kind == 0) {
			bool a2;
			near = min(probe(map_dirt, q0, false, a2), probe(map_apron, q0, false, a2));
		}
	}
	float oilm_k = map_on > 0.5 ? texture(map_oil, (xz - map_rect.xy) * map_rect.zw).r : 0.0;
	vec3 col = ground_kind(kind, base, sn, damp, edge, ax_x, oilm_k, near, rough); // only the winning kind is evaluated
	if (kind == 1 || kind == 2) { // a puddle: flat, darker, slightly cooler mud; no shine, no highlight
		if (w_puddle > 0.02 && cut(w_puddle, edge_noise(sn, 9.0)) > 0.5) {
			col = c_mud * vec3(0.9, 0.97, 1.05) * puddle_dark * (1.0 - 0.06 * hash12(floor(sn * texels_per_m) + 4.0));
			rough = puddle_rough;
		}
	}
	float oil_n = 0.6 * vnoise(sn * 2.2 + 31.0) + 0.4 * vnoise(sn * 6.5 + 17.0);
	if (kind != 0 && w_oil > 0.02 && cut(w_oil * (1.0 - oil_break * 0.5 + oil_break * oil_n), edge_noise(sn, 10.0)) > 0.5) { // soaked patch over dirt, ballast, asphalt: ragged outline, blotchy inside
		col = mix(col, c_asphalt * oil_dark, oil_cover * (1.0 - oil_break * 0.55 + oil_break * 0.55 * oil_n));
		rough = oil_rough;
	}
	if (w_coal > 0.02 && cut(w_coal, edge_noise(sn, 11.0)) > 0.5) { // coal dust over whatever lies there
		float ct = 1.0 - 0.3 * hash12(floor(sn * texels_per_m) + 13.0) - 0.15 * step(0.6, vnoise(sn * 6.0));
		col = mix(col, c_coal * min(ct, light_cap), coal_cover);
	}
	// slow macro tone: two unrelated scales never line up; stays under the light cap
	float m = 0.5 * (vnoise(sn / macro_scale + 1.7) + vnoise(sn / (macro_scale * 1.63) + 9.1)) - 0.5;
	col *= 1.0 + min(m * 2.0 * macro_amount, 0.02);
	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = 0.0;
	SPECULAR = specular;
}
