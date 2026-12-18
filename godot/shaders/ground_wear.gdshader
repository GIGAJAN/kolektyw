// Depot 6 ground (#559): the look of every flat ground piece outside the halls comes from the GROUND MAP (one 8-bit
// weight image per ground kind, built by scripts/depot6/depot6_ground_map.gd), not from the box colour, so stacked boxes
// (grass plane, patches, road, path, ballast strip) read as one continuous ground. Kinds are calm 40 px/m tiles mapped in
// WORLD space; a kind's edge is the map weight pushed around by hash noise and snapped to the texel grid (hard pixels,
// like floor_wear / wall_wear). Slow macro noise picks the grass shade and bald patches so nothing repeats.
// Order (later wins): grass -> allotment/thicket grass -> works dirt -> mud -> ballast -> cinder -> asphalt.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D grass_dull_tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D grass_dark_tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D grass_light_tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D dirt_tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D mud_tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D ballast_tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D cinder_tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D asphalt_tex : source_color, filter_nearest_mipmap, repeat_enable;
// ground map: weights 0..1, bilinear. Rect = min x, min z, 1/width, 1/depth (metres).
uniform sampler2D map_ballast : filter_linear, repeat_disable;
uniform sampler2D map_cinder : filter_linear, repeat_disable;
uniform sampler2D map_asphalt : filter_linear, repeat_disable;
uniform sampler2D map_dirt : filter_linear, repeat_disable;
uniform sampler2D map_mud : filter_linear, repeat_disable;
uniform sampler2D map_thicket : filter_linear, repeat_disable;
uniform sampler2D map_allotment : filter_linear, repeat_disable;
uniform vec4 map_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform float map_on = 0.0; // 0 = no map (plain grass), set by Depot6GroundMap.install()

uniform float texels_per_m = 40.0;
uniform float tile_m = 4.0;
uniform float ballast_tile_m = 3.2;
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

void fragment() {
	vec2 xz = w_pos.xz;
	vec2 sn = floor(xz * texels_per_m) / texels_per_m; // texel grid: hard edges
	vec2 uv = xz / tile_m;
	vec3 grass = texture(grass_dull_tex, uv).rgb;

	if (map_on > 0.5) {
		vec2 q = (xz - map_rect.xy) * map_rect.zw;
		float w_ballast = texture(map_ballast, q).r;
		float w_cinder = texture(map_cinder, q).r;
		float w_asphalt = texture(map_asphalt, q).r;
		float w_dirt = texture(map_dirt, q).r;
		float w_mud = texture(map_mud, q).r;
		float w_thicket = texture(map_thicket, q).r;
		float w_allot = texture(map_allotment, q).r;

		// grass: three shades in slow patches, lighter on allotments, darker and denser in thickets
		float gn = 0.6 * vnoise(sn / grass_scale + 3.1) + 0.4 * vnoise(sn / (grass_scale * 0.37) + 8.7);
		float dark = max(step(gn, grass_dark_below), cut(w_thicket, edge_noise(sn, 1.0)));
		float light = step(grass_light_above, gn) * (1.0 - dark);
		light = max(light, cut(w_allot, edge_noise(sn, 2.0)) * (1.0 - dark));
		vec3 col = grass;
		if (dark > 0.5) {
			col = texture(grass_dark_tex, uv).rgb;
		} else if (light > 0.5) {
			col = texture(grass_light_tex, uv).rgb;
		}

		// bald dirt patches in open grass (never in thickets)
		float bn = 0.65 * vnoise(sn / bald_scale + 11.3) + 0.35 * vnoise(sn / (bald_scale * 0.31) + 5.9);
		float bald = step(bald_threshold, bn) * step(w_thicket, 0.3);
		if (bald > 0.5) {
			col = texture(dirt_tex, uv).rgb;
		}
		// works yards, paths, door fans: trodden dirt; with the odd darker mud patch inside it
		if (w_dirt > 0.02 && cut(w_dirt, edge_noise(sn, 3.0)) > 0.5) {
			col = texture(dirt_tex, uv).rgb;
			float pm = 0.6 * vnoise(sn / puddle_mud_scale + 21.0) + 0.4 * vnoise(sn / (puddle_mud_scale * 0.3) + 4.0);
			if (pm > puddle_mud_threshold) {
				col = texture(mud_tex, uv).rgb;
			}
		}
		if (w_mud > 0.02 && cut(w_mud, edge_noise(sn, 4.0)) > 0.5) {
			col = texture(mud_tex, uv).rgb;
		}
		// ballast: sparser where the thicket has grown over old tracks
		float bw = w_ballast - w_thicket * weed_cut;
		if (w_ballast > 0.02 && cut(bw, edge_noise(sn, 5.0)) > 0.5) {
			col = texture(ballast_tex, xz / ballast_tile_m).rgb;
		}
		// cinder shoulder, then asphalt whose edge crumbles into it
		if (w_cinder > 0.02 && cut(w_cinder, edge_noise(sn, 6.0)) > 0.5) {
			col = texture(cinder_tex, uv).rgb;
		}
		if (w_asphalt > 0.02 && cut(w_asphalt, edge_noise(sn, 7.0)) > 0.5) {
			col = texture(asphalt_tex, uv).rgb;
		}
		grass = col;
	}

	// slow macro tone: two unrelated scales never line up
	float m = 0.5 * (vnoise(sn / macro_scale + 1.7) + vnoise(sn / (macro_scale * 1.63) + 9.1)) - 0.5;
	grass *= 1.0 + m * 2.0 * macro_amount;
	ALBEDO = grass;
	ROUGHNESS = roughness;
	METALLIC = 0.0;
	SPECULAR = specular;
}
