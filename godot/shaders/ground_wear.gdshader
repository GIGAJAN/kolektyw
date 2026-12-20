// Depot 6 ground (#559): the look of every flat ground piece outside the halls comes from the GROUND MAP (one 8-bit
// weight image per ground kind, built by scripts/depot6/depot6_ground_map.gd), not from the box colour, so stacked boxes
// (grass plane, patches, road, path, ballast strip) read as one continuous ground. NO tile textures: every kind is generated
// here from world XZ with procedural noise on the 40 px/m texel grid. Detail is DARKER variation only (gaps, tufts, pores);
// no texel may pass `light_cap` x its palette colour (no white specks). A kind's edge is the map weight pushed around by hash noise and snapped to the texel grid (hard pixels,
// like floor_wear / wall_wear). Slow macro noise picks the grass shade and bald patches so nothing repeats.
// Order (later wins): grass -> allotment/thicket grass -> works dirt -> mud -> gravel apron -> ballast -> cinder -> asphalt.
// Overlays on top of the winner (only a mix, never lighter than the cap): coal dust, oil stains (not on grass), puddles (mud/dirt only).
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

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
// #616 stage 3 (style 1; 0 = the old look). Grass shades no longer come as big hard-edged blobs (read as camouflage from above):
// each ~25 cm tuft picks its shade with a probability that follows the slow noise, so areas only get denser in dark or light
// tufts. Bald patches fray into grass. Asphalt gets aggregate grain, rectangular repair patches with tar-sealed edges, long
// wandering cracks and tar-sealed crack lines, all by world position. Oil comes as drip spots, not one big blot.
uniform float style = 0.0;
uniform float tuft_cells = 4.0;        // tufts per metre
uniform float tuft_soft = 0.14;        // width (noise units) of the dark/light shade transitions
uniform float bald_dither = 0.1;       // how far bald-patch edges fray into the grass
uniform float blade_chance = 0.1;      // share of grass texels that are a dark blade
uniform float asph_patch_cell = 5.0;   // metres: one possible repair patch per cell
uniform float asph_patch_chance = 0.3;
uniform float asph_patch_tone = 0.86;
uniform float asph_seal = 0.62;        // tar seal (patch edges, sealed cracks) vs asphalt
uniform float asph_crack_freq = 0.35;  // per metre: how fast the crack lines wander
uniform float asph_crack_w = 0.012;      // metres
uniform float asph_crack_keep = 0.55;  // share of the crack lines that are really cracked
uniform float asph_seal_w = 0.045;       // metres
uniform float oil_freq = 2.2;          // oil noise: higher = smaller drip spots
// #616 stage 3b (style 2: grass only; asphalt keeps its style 1 look). Grass is built big-to-small: a moisture field first
// (dry straw-yellow open ground, lush dark grass under walls, in the ditch mud and in slow low spots, drier near the tracks),
// trampled grass and bare earth along asphalt, paths and door fans, then ragged clumps of tall grass, then texel-sized blades
// that dither between two neighbouring shades. The "near" maps are mip-mapped copies of the ground map (read blurred:
// distance to roads, walls, tracks, mud without any extra pass). No cellular tufts (they read as round spots).
uniform sampler2D near_asphalt : filter_linear_mipmap, repeat_disable;
uniform sampler2D near_dirt : filter_linear_mipmap, repeat_disable;
uniform sampler2D near_apron : filter_linear_mipmap, repeat_disable;
uniform sampler2D near_ballast : filter_linear_mipmap, repeat_disable;
uniform sampler2D near_mud : filter_linear_mipmap, repeat_disable;
uniform vec3 c_straw : source_color;
uniform float g2_dry_scale = 16.0;   // metres: size of the dry / lush areas
uniform float g2_dry = 0.7;          // how strongly the slow field swings between dry and lush
uniform float g2_straw = 0.38;       // driest shade: GRASS_LIGHT this far toward STRAW
uniform float g2_wall = 0.7;         // lush grass along walls (apron nearby)
uniform float g2_damp = 0.5;         // lush grass round mud and in low spots
uniform float g2_track = 0.35;       // drier grass beside the ballast
uniform float g2_trample = 1.0;      // trampled / bare earth along asphalt, paths and fans
uniform float g2_clump_scale = 1.4;  // metres: tall grass and weed clumps
uniform float g2_clump_cut = 0.56;
uniform float g2_blade = 0.12;       // share of extra-dark blades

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

// Distance (in noise units) to the 0.5 isoline of a value noise: |n - 0.5| / |gradient|.
float iso_dist(vec2 p) {
	float n = vnoise(p);
	vec2 g = vec2(vnoise(p + vec2(0.01, 0.0)) - n, vnoise(p + vec2(0.0, 0.01)) - n) / 0.01;
	return abs(n - 0.5) / max(length(g), 0.05);
}

float fbm2(vec2 p) {
	return 0.65 * vnoise(p) + 0.35 * vnoise(p * 2.3 + 7.0);
}

// kind: 0 grass (base = chosen shade), 1 dirt, 2 mud, 3 ballast, 4 cinder, 5 asphalt. Returns the colour for this texel.
vec3 ground_kind(int kind, vec3 base, vec2 sn, float damp) {
	vec2 t = floor(sn * texels_per_m);
	float h = hash12(t);
	float tone = 1.0;
	if (kind == 0 && style > 0.5) {
		tone = 1.0 + 0.05 * (fbm2(sn * 2.0) - 0.5) * 2.0 - 0.05 * hash12(t + 5.0);
		float bh = hash12(vec2(t.x, floor(t.y * 0.5)) + 31.0); // 1x2 texel blades
		tone *= 1.0 - 0.2 * step(bh, blade_chance) + 0.06 * step(1.0 - blade_chance * 0.4, bh);
	} else if (kind == 0) {
		tone = 1.0 + 0.04 * (fbm2(sn * 3.0) - 0.5) * 2.0 - 0.06 * hash12(t + 5.0);
		vec3 cl = cellular(sn * 3.5); // tufts: dark cores
		tone *= 1.0 - 0.14 * smoothstep(0.55, 0.15, cl.x) * step(0.35, cl.z);
		tone *= 1.0 - 0.17 * step(hash12(vec2(t.x, floor(t.y * 0.5)) + 31.0), 0.06); // short dark blades
	} else if (kind == 1) {
		tone = 1.0 + 0.03 * (fbm2(sn * 2.5) - 0.5) * 2.0;
		tone *= 1.0 - 0.1 * step(0.55, fbm2(sn * 7.0 + 3.0)) * step(0.5, h);
		tone *= 1.0 - 0.2 * step(h, 0.025); // darker pebbles
		tone *= 1.0 - 0.07 * step(vnoise(sn * vec2(1.4, 0.35) + 9.0), 0.3); // faint ruts
	} else if (kind == 2) {
		tone = 0.82 + 0.2 * fbm2(sn * 2.6 + 4.0) - 0.04 * hash12(t + 2.0);
		tone *= 1.0 - 0.15 * step(0.62, fbm2(sn * 5.0 + 1.0));
	} else if (kind == 3) {
		vec3 cl = cellular(sn * ballast_cell);
		tone = 0.93 + 0.15 * cl.z - 0.03 * hash12(t + 8.0); // stones +-8%
		tone *= 1.0 - 0.22 * step(cl.y - cl.x, 0.09); // dark gaps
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
	} else if (style > 0.5) {
		// asphalt: aggregate grain (pores darker, a few pale stones under the cap)
		tone = 0.97 - 0.06 * hash12(t + 6.0) + 0.05 * (vnoise(sn * 1.1 + 2.0) - 0.5) + 0.03 * (vnoise(sn * 7.0 + 4.0) - 0.5);
		tone *= 1.0 - 0.14 * step(h, 0.05) + 0.07 * step(0.975, h);
		// repair patches: an axis-aligned rectangle of newer, darker asphalt in some cells, edged with a tar seal
		vec2 pc = floor(sn / asph_patch_cell);
		if (hash12(pc + 51.0) < asph_patch_chance) {
			vec2 lo = (pc + 0.08 + 0.35 * vec2(hash12(pc + 3.0), hash12(pc + 5.0))) * asph_patch_cell;
			vec2 hi = lo + (0.2 + 0.4 * vec2(hash12(pc + 7.0), hash12(pc + 9.0))) * asph_patch_cell;
			vec2 dlo = sn - lo;
			vec2 dhi = hi - sn;
			float dm = min(min(dlo.x, dlo.y), min(dhi.x, dhi.y));
			if (dm > 0.0) {
				float sw = 0.05 + 0.04 * hash12(t * 0.25 + pc); // seal strip width wobbles a little
				tone = dm < sw ? asph_seal * (0.95 + 0.05 * hash12(t + 2.0)) : asph_patch_tone * (0.97 - 0.04 * hash12(t + 8.0));
			}
		}
		// long wandering cracks: the 0.5 isoline of a noise, drawn a constant width in METRES (value / gradient), so flat noise
		// never makes a blob; a small jagged warp keeps them from reading as smooth curves; only some stretches are cracked
		vec2 cj = sn + 0.12 * (vec2(vnoise(sn * 3.0 + 7.0), vnoise(sn * 3.0 + 19.0)) - 0.5);
		float cd = iso_dist(cj * asph_crack_freq + 13.0) / asph_crack_freq;
		float ck = step(1.0 - asph_crack_keep, vnoise(sn * 0.6 + 21.0));
		tone *= 1.0 - 0.45 * step(cd, asph_crack_w) * ck;
		// tar-sealed crack lines: wider, flat dark, straighter (old repair)
		float sd = iso_dist(cj * asph_crack_freq * 0.7 + 41.0) / (asph_crack_freq * 0.7);
		float sk = step(0.55, vnoise(sn * 0.45 + 61.0));
		tone = mix(tone, asph_seal * (0.95 + 0.05 * hash12(t + 12.0)), step(sd, asph_seal_w) * sk);
	} else {
		tone = 1.0 - 0.06 * hash12(t + 6.0) + 0.06 * (vnoise(sn * 1.3 + 2.0) - 0.5);
		vec3 cl = cellular(sn * crack_scale);
		float keep = step(1.0 - crack_keep, 0.7 * vnoise(sn * 1.9 + 13.0) + 0.3 * vnoise(sn * 4.3 + 7.0)); // short broken runs, never a closed net
		tone *= 1.0 - 0.4 * step(cl.y - cl.x, 0.02 * crack_scale / 0.8) * keep; // thin cracks
	}
	vec3 col = base * min(tone, light_cap);
	if (kind == 4) {
		col = mix(col, c_rust, 0.8 * step(hash12(t + 99.0), 0.006)); // sparse rust specks
	}
	return col;
}

// Style 2 grass for one texel: clumps of tall grass on the moisture field, then blades dithering between two shades.
vec3 grass2(vec2 sn, float wet, float trample) {
	vec2 t = floor(sn * texels_per_m);
	vec2 cw = sn + 0.8 * (vec2(vnoise(sn * 1.3 + 11.0), vnoise(sn * 1.3 + 23.0)) - 0.5);
	float cn = 0.6 * vnoise(cw / g2_clump_scale + 4.0) + 0.3 * vnoise(cw / (g2_clump_scale * 0.35) + 9.0) + 0.1 * hash12(t + 41.0);
	float cc = g2_clump_cut - 0.18 * clamp(wet, 0.0, 1.2) + 0.3 * trample;
	float clump = step(cc, cn);
	// a clump's sunny side is its top, the shadow falls on the +Z side (one texel row band), so it reads as standing up
	float shade_side = clump * (1.0 - step(cc, 0.6 * vnoise((cw - vec2(0.0, 0.1)) / g2_clump_scale + 4.0) + 0.3 * vnoise((cw - vec2(0.0, 0.1)) / (g2_clump_scale * 0.35) + 9.0) + 0.1 * hash12(t + 41.0)));
	float s = clamp(wet, 0.0, 1.0) * 3.0 + clump * 1.1 + shade_side * 0.9;
	float bh = hash12(vec2(t.x, floor(t.y * 0.5)) + 31.0); // 1x2 texel blades
	float lv = floor(s + bh); // dither: the share of the upper shade follows the fraction of s
	vec3 dry = mix(c_grass_light, c_straw, g2_straw);
	vec3 col = lv < 0.5 ? dry : (lv < 1.5 ? c_grass_light : (lv < 2.5 ? c_grass_dull : (lv < 3.5 ? c_grass_dark : c_grass_dark * 0.86)));
	float tone = 1.0 + 0.06 * (fbm2(sn * 1.5 + 2.0) - 0.5) - 0.05 * hash12(t + 5.0);
	tone *= 1.0 - 0.18 * step(hash12(t + 77.0), g2_blade * (0.5 + clump));
	return col * min(tone, light_cap);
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
	float g_wet = 0.5;      // style 2 grass: moisture 0 (dry) .. 1 (lush)
	float g_trample = 0.0;  // style 2 grass: 0 .. 1 near roads, paths and door fans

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
		if (style > 0.5) {
			// per tuft: the shade follows the slow noise only as a probability, so there is no blob outline
			vec3 tc = cellular(sn * tuft_cells);
			float pd = smoothstep(grass_dark_below + tuft_soft, grass_dark_below - tuft_soft, gn);
			float pl = smoothstep(grass_light_above - tuft_soft, grass_light_above + tuft_soft, gn);
			float in_tuft = step(tc.x + 0.12 * (hash12(floor(sn * texels_per_m) + 19.0) - 0.5), 0.42);
			float thick = cut(w_thicket, edge_noise(sn, 1.0));
			dark = max(thick, in_tuft * step(tc.z, pd));
			dark = max(dark, step(0.9, pd) * step(hash12(floor(sn * texels_per_m) + 23.0), pd - 0.3)); // deep dark areas fill in between tufts
			light = (1.0 - dark) * max(in_tuft * step(1.0 - pl, tc.z), cut(w_allot, edge_noise(sn, 2.0)));
		}
		if (dark > 0.5) {
			base = c_grass_dark;
		} else if (light > 0.5) {
			base = c_grass_light;
		}

		if (style > 1.5) {
			vec2 qn = (xz - map_rect.xy) * map_rect.zw; // the map is 4 px/m: lod 2 = ~1 m blur, lod 4 = ~4 m
			float hard1 = max(textureLod(near_asphalt, qn, 2.0).r, textureLod(near_dirt, qn, 2.0).r);
			float hard2 = max(textureLod(near_asphalt, qn, 4.0).r, textureLod(near_dirt, qn, 4.0).r);
			vec2 wp = sn + 4.0 * (vec2(vnoise(sn / 9.0 + 1.3), vnoise(sn / 9.0 + 7.7)) - 0.5); // warped: no round outlines
			float dn = 0.6 * vnoise(wp / g2_dry_scale + 2.0) + 0.4 * vnoise(wp / (g2_dry_scale * 0.43) + 5.0);
			float low = smoothstep(0.62, 0.82, vnoise(wp / 7.0 + 31.0)); // damp hollows
			g_trample = g2_trample * clamp(smoothstep(0.03, 0.5, hard1) * 0.85 + 0.35 * hard2 + 0.2 * (vnoise(wp * 0.7 + 3.0) - 0.5), 0.0, 1.0);
			g_wet = 0.5 + (0.5 - dn) * 2.0 * g2_dry + g2_wall * textureLod(near_apron, qn, 3.5).r + g2_damp * (textureLod(near_mud, qn, 4.0).r + low)
				+ 0.4 * w_thicket - g2_track * textureLod(near_ballast, qn, 3.0).r - 0.35 * g_trample - 0.15 * w_allot;
		}
		// bald dirt patches in open grass (never in thickets): ragged, 2-octave noise threshold
		float bn = 0.65 * vnoise(sn / bald_scale + 11.3) + 0.35 * vnoise(sn / (bald_scale * 0.31) + 5.9);
		bn += (vnoise(sn * 3.1 + 2.0) - 0.5) * 0.14 + (hash12(floor(sn * texels_per_m) + 6.0) - 0.5) * max(0.04, bald_dither * style);
		if (style > 1.5) { // bare earth where it is trampled; open-field bald patches only on the driest ground
			bn = max(bn - 0.3 * (clamp(g_wet, 0.0, 1.0) - 0.3), step(hash12(floor(sn * texels_per_m) + 71.0), smoothstep(0.45, 0.95, g_trample + 0.2 * (vnoise(sn * 1.7 + 9.0) - 0.5))) * 2.0);
		}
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

	vec3 col = ground_kind(kind, base, sn, damp); // only the winning kind is evaluated
	if (kind == 0 && style > 1.5) {
		col = grass2(sn, g_wet, g_trample);
	}
	float rough = roughness;
	if (kind == 1 || kind == 2) { // a puddle: flat, darker, slightly cooler mud; no shine, no highlight
		if (w_puddle > 0.02 && cut(w_puddle, edge_noise(sn, 9.0)) > 0.5) {
			col = c_mud * vec3(0.9, 0.97, 1.05) * puddle_dark * (1.0 - 0.06 * hash12(floor(sn * texels_per_m) + 4.0));
			rough = puddle_rough;
		}
	}
	float oil_n = 0.6 * vnoise(sn * oil_freq + 31.0) + 0.4 * vnoise(sn * oil_freq * 2.95 + 17.0);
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
