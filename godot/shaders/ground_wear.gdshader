// Depot 6 ground (#559, from photos since #692): the look of every flat ground piece outside the halls. Two parts:
// 1. WHERE each kind lies comes from the GROUND MAP (one 8-bit weight image per kind, scripts/depot6/depot6_ground_map.gd), not from
//    the boxes, so stacked boxes (grass plane, patches, road, path) read as one ground. A kind's edge is the weight pushed around by
//    noise and snapped to the 48 px/m grid of hard pixels.
// 2. WHAT it looks like comes from calm photo pictures (tools/bake_photo_ground.py): 10.7 m each, and cut into ragged areas that start
//    somewhere else in the picture, so they never line up. The wear is laid out by world position over the whole map: wet areas, worn
//    areas, tar patches, cracks, potholes with water. It picks, per hard pixel, one of the pictures of that kind in another state:
//    so every pixel is a palette colour and there are no soft gradients.
// Only the ballast under the rails is still drawn in code here (its own stage). Numbers: data/depot6/ground.json "shader".
// Order (later wins): grass -> dirt -> mud -> gravel apron -> ballast -> cinder -> asphalt; then puddles, oil, coal dust on top.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// palette colours (set from Palette by Depot6GroundMap, never typed here): the ballast and the oil on it
uniform vec3 c_ballast : source_color;
uniform vec3 c_asphalt : source_color;
// photo pictures, one per layer (LAYERS in depot6_ground_map.gd, the same order), and masks: R stains, G cracks, B grain
uniform sampler2DArray pics : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D masks : filter_linear_mipmap, repeat_enable;
const float ASPHALT = 0.0;
const float ASPHALT_WET = 1.0;
const float ASPHALT_WORN = 2.0;
const float DIRT = 3.0;
const float DIRT_DAMP = 4.0;
const float MUD = 5.0;
const float MUD_WET = 6.0;
const float GRASS = 7.0;
const float GRASS_DARK = 8.0;
const float GRASS_DEAD = 9.0;
const float GRAVEL = 10.0;
const float GRAVEL_DAMP = 11.0;
const float CINDER = 12.0;
const float COAL = 13.0;
const float PUDDLE = 14.0;
// not pictures: whitewash of a pedestrian crossing on the asphalt (#724), drawn here
const float PAINT = 15.0;
const float PAINT_DIRTY = 16.0;
const float PAINT_FRESH = 17.0;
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

const float TEXELS = 48.0;            // texels per metre of the pictures
const float PIC_M = 512.0 / 48.0;     // size of a picture (m)
uniform float light_cap = 1.08;       // ballast: brightest texel vs its palette colour
uniform float ballast_cell = 12.0;    // ballast: cells per metre (~8 cm stones)
uniform float roughness = 0.92;
uniform float puddle_rough = 0.6;
uniform float specular = 0.15;
uniform float rag = 0.6;              // how far noise pushes the edge between two kinds
uniform float ragged = 0.5;           // how much grain breaks up the edges of the wear
uniform float far_calm = 1.0;         // hard pixels grow with distance: 1 = as big as one screen pixel, more = calmer
uniform float stain_m = 17.0;         // size of the stain picture (m), twice
uniform float stain2_m = 6.1;
uniform float area_m = 9.0;           // ragged areas that start somewhere else in the picture
uniform float wet_share = 0.3;        // share of the ground (asphalt, dirt, mud) that is wet and dark
uniform float worn_share = 0.24;      // asphalt: share with the stones worn bare
uniform float crack_share = 0.6;      // asphalt: share of the road where cracks run
uniform float patch_m = 9.0;          // asphalt: one tar patch at most per square of this size
uniform float patch_share = 0.55;     // and in this share of the squares
uniform float hole_share = 0.035;     // asphalt: potholes, gravel in them and water in the deepest part
uniform float grass_dark_share = 0.3; // open grass: darker areas, dead straw areas, bald earth
uniform float grass_dead_share = 0.3;
uniform float bald_share = 0.12;
uniform float mud_in_dirt = 0.12;     // trodden earth: share that is mud
uniform float weed_cut = 0.45;        // ballast grown over by a thicket
uniform float oil_dark = 0.55;        // oil on ballast
uniform float oil_break = 0.8;        // how much noise eats the outline of an oil patch

// one worn pedestrian crossing painted on the asphalt; its size is 0 = none (set by Depot6GroundMap.install() only)
uniform vec3 c_paint : source_color;
uniform vec3 c_paint_fresh : source_color;
uniform vec4 cross_rect = vec4(0.0);  // min x, min z, size x, size z (m); stripes long along x, repeated along z
uniform float cross_stripe = 0.45;    // width of a stripe (m)
uniform float cross_period = 1.0;     // stripe + gap (m)
uniform vec2 cross_tracks = vec2(0.0);// z of the two wheel tracks
uniform float cross_track_w = 0.4;    // half width of a wheel track (m)
uniform float cross_left = 0.6;       // how much paint is left beside the tracks (0..1)
uniform float cross_track_wear = 0.2; // and how much of that the wheels took
uniform float cross_dirty = 0.7;      // tone of the dirty paint
uniform float cross_seed = 0.0;

// inside this rect (min x, min z, max x, max z) the ballast is the photo ballast of the track beds, scattering stone by stone (#1147).
// All 0 = nowhere (set by Depot6GroundMap.install() only); numbers: ground.json "blend"
uniform sampler2DArray track_pics : source_color, filter_nearest_mipmap, repeat_enable;  // layers: Depot6TrackMesh.LAYERS
uniform vec4 blend_rect = vec4(0.0);
uniform float blend_loose = 0.8;      // share of single stones beyond the edge
uniform float blend_stone = 7.0;      // cells per metre they are set in
uniform float blend_weeds = 0.4;      // share of the ballast with weeds in it
uniform float blend_rust = 0.15;      // and with rust dust
uniform float blend_damp = 0.0;       // this much more of a footpath is dark, trodden wet
uniform float blend_feather = 1.5;    // m over which the look gives way at the edge of the rect
const float TRACK_BALLAST = 0.0;
const float TRACK_RUSTY = 2.0;
const float TRACK_WEEDS = 3.0;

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

// Ragged-edge noise: a wide wobble, a medium one and per-pixel grit (sn = already on the grid of hard pixels).
float edge_noise(vec2 sn, float seed) {
	return 0.64 * vnoise(sn * 1.6 + seed) + 0.28 * vnoise(sn * 5.5 + seed * 2.0) + 0.08 * hash12(floor(sn * TEXELS) + seed);
}

// 1 where the weight (pushed by the noise) passes 0.5. w = 0 never passes, w = 1 always does (rag <= 1).
float cut(float w, float n) {
	return step(0.5, w + (n - 0.5) * rag);
}

// Stain shapes at two sizes and two angles: together they do not come back within the map. Every value 0..1 about equally common.
float stains(vec2 p, float k, float seed) {
	vec2 a = vec2(p.x * 0.819 + p.y * 0.574, p.y * 0.819 - p.x * 0.574);
	vec2 b = vec2(p.x * 0.423 - p.y * 0.906, p.y * 0.423 + p.x * 0.906);
	float v = 0.6 * textureLod(masks, a / (stain_m * k) + seed * 0.37, 0.0).r + 0.4 * textureLod(masks, b / (stain2_m * k) + seed * 0.71, 0.0).r;
	v = clamp((v - 0.1) / 0.8, 0.0, 1.0);
	return v * v * (3.0 - 2.0 * v);  // the sum of two crowds round the middle: spread it out again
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

vec3 ballast(vec2 sn) {
	vec3 cl = cellular(sn * ballast_cell);
	float tone = 0.93 + 0.15 * cl.z - 0.03 * hash12(floor(sn * TEXELS) + 8.0);  // stones +-8%
	tone *= 1.0 - 0.22 * step(cl.y - cl.x, 0.09);  // dark gaps
	return c_ballast * min(tone, light_cap);
}

// Which track picture a hard pixel of scattered ballast shows, or -1 = no stone here. w = weight of the ballast.
float stones(vec2 sn, float w, float g, float cell) {
	float s1 = stains(sn, 0.35, 1.0) + g * 0.4;
	float layer = TRACK_BALLAST;
	if (s1 > 1.0 - blend_rust) layer = TRACK_RUSTY;
	if (s1 * 0.6 + (1.0 - w) * 0.8 > 1.0 - blend_weeds) layer = TRACK_WEEDS;
	if (cut(w, edge_noise(sn, 5.0)) > 0.5) return layer;
	if (cell > 4.0) return -1.0;  // a single stone is smaller than a pixel there
	vec3 cl = cellular(sn * blend_stone);
	return cl.z < w * w * blend_loose * 1.6 && cl.x < 0.2 + 0.25 * fract(cl.z * 57.0) ? TRACK_BALLAST : -1.0;
}

// The crossing: PAINT, PAINT_DIRTY, PAINT_FRESH or -1 where none is left. Hand-painted, so no two stripes are alike.
float crossing(vec2 w, float g, float cell) {
	vec2 p = w - cross_rect.xy;
	if (p.x < 0.0 || p.y < 0.0 || p.x > cross_rect.z || p.y > cross_rect.w) return -1.0;
	float id = floor(p.y / cross_period) + cross_seed;
	float wob = (vnoise(w * 3.1 + cross_seed) - 0.5) * 0.07;
	float mid = (hash12(vec2(id, 1.0)) - 0.5) * 0.12 + (hash12(vec2(id, 2.0)) - 0.5) * 0.07 * (p.x - cross_rect.z * 0.5) + wob;
	float side = cross_stripe * 0.5 - abs((fract(p.y / cross_period) - 0.5) * cross_period - mid);
	float ends = min(p.x - 0.2 * hash12(vec2(id, 3.0)), cross_rect.z - p.x - 0.2 * hash12(vec2(id, 4.0))) + wob;
	float fine = mix(vnoise(w * 20.0 + 61.0), 0.5, clamp(cell / 8.0 - 0.125, 0.0, 1.0));  // far away: no pepper
	if (min(side, ends) + g * 0.03 + (fine - 0.5) * 0.09 < 0.0) return -1.0;  // the edge has crumbled
	float gone = 0.42 * vnoise(w * 4.5 + 13.0) + 0.3 * fine + 0.28 * vnoise(w * 0.8 + 29.0) + 0.2 * g;
	vec2 t = (vec2(w.y) - cross_tracks + wob * 2.0) / cross_track_w;
	float left = cross_left - 0.1 * hash12(vec2(id, 5.0)) - cross_track_wear * max(exp(-t.x * t.x), exp(-t.y * t.y));
	if (gone > left) return -1.0;
	if (gone < left - 0.34 && hash12(floor(w * TEXELS) + 5.0) > 0.95) return PAINT_FRESH;
	return gone + 0.35 * vnoise(w * 9.0 + 71.0) + 0.2 * g > left - 0.03 ? PAINT_DIRTY : PAINT;
}

// Asphalt: which picture a hard pixel shows. x = layer, y = 1 where a pothole is deep enough to hold water.
vec2 asphalt(vec2 w, float g, float cell) {
	float layer = ASPHALT;
	float wet = stains(w, 1.0, 1.0);
	float worn = stains(w, 0.7, 5.0);
	if (worn + g * 0.3 > 1.0 - worn_share) layer = ASPHALT_WORN;
	if (wet + g * 0.3 > 1.0 - wet_share) layer = ASPHALT_WET;
	if (cross_rect.z > 0.0) {  // paint lies on the road, everything below here lies on the paint
		float painted = crossing(w, g, cell);
		if (painted > 0.0) layer = layer == ASPHALT_WET ? PAINT_DIRTY : painted;
	}
	// tar patches of old repairs: crooked rectangles, not one like the other, sunk edges
	vec2 id = floor(w / patch_m);
	if (hash12(id + 3.0) < patch_share) {
		vec2 half_size = mix(vec2(0.5), vec2(1.9, 1.3), vec2(hash12(id + 11.0), hash12(id + 23.0)));
		vec2 d = w - (id + mix(vec2(0.25), vec2(0.75), vec2(hash12(id + 31.0), hash12(id + 47.0)))) * patch_m;
		float turn = (hash12(id + 59.0) - 0.5) * 0.35;
		d += vec2(-d.y, d.x) * turn + (vec2(vnoise(w * 2.3), vnoise(w * 2.3 + 40.0)) - 0.5) * 0.35;
		float in_m = min(half_size.x - abs(d.x), half_size.y - abs(d.y)) + g * 0.04;
		if (in_m > 0.0) layer = layer == ASPHALT_WET || in_m < 0.05 ? MUD_WET : ASPHALT_WET;
	}
	// cracks: two sizes, only where the road has sunk
	float where_cracked = stains(w, 1.3, 9.0);
	if (where_cracked < crack_share) {
		vec2 t = vec2(w.x * 0.9 - w.y * 0.436, w.y * 0.9 + w.x * 0.436);
		float lod = log2(cell);
		float c = max(textureLod(masks, w / PIC_M * 1.13, lod).g, textureLod(masks, t / (PIC_M * 1.7) + 0.3, lod).g);
		if (c > 0.34) layer = layer == ASPHALT_WET ? COAL : ASPHALT_WET;
	}
	// potholes: the asphalt is gone, wet gravel shows, water in the middle
	float hole = stains(w, 0.33, 14.0) * 0.8 + 0.2 * where_cracked;
	hole = (hole + g * 0.04 - (1.0 - hole_share)) / hole_share;
	if (hole > 0.0) layer = hole < 0.15 ? MUD_WET : GRAVEL_DAMP;
	return vec2(layer, step(0.5, hole));
}

void fragment() {
	vec2 xz = w_pos.xz;  // where the ground map is read (the kind of ground under this point)
	vec2 np = xz;        // where the pictures and the noise are read
	// #601: the side of a pit, a kerb or a ballast bed is a vertical face: its XZ is a line, so the picture would be smeared down it as
	// streaks. There the wall plane is used instead; the map is still read at the face's own XZ (the kind stays the same).
	// The face direction comes from the screen derivatives (the exported side faces carry up-pointing vertex normals).
	vec3 gn_face = normalize(cross(dFdx(w_pos), dFdy(w_pos)));
	if (abs(gn_face.y) < 0.7) {
		np = abs(gn_face.x) > abs(gn_face.z) ? vec2(w_pos.z, w_pos.y) : vec2(w_pos.x, w_pos.y);
	}
	// texels per screen pixel. The ground lies flat, so far away a pixel is long and narrow: take the size between the two, or the
	// picture would turn into one flat colour a few steps away.
	vec2 dx = dFdx(np) * TEXELS;
	vec2 dy = dFdy(np) * TEXELS;
	float longest = max(length(dx), length(dy));
	float area = abs(dx.x * dy.y - dx.y * dy.x);
	float size = clamp(sqrt(max(area, 0.0)), longest / 8.0, longest) * far_calm;
	float lod = clamp(floor(log2(max(size, 1.0)) + 0.5), 0.0, 5.0);
	float cell = exp2(lod);                              // side of a hard pixel in texels
	vec2 sn = (floor(np * TEXELS / cell) + 0.5) * cell / TEXELS;  // hard pixels: hard edges
	float g = (textureLod(masks, sn * TEXELS / 512.0, 0.0).b - 0.5) * 2.0 * ragged / cell;  // far away: clean shapes, no pepper

	float layer = GRASS;
	bool is_ballast = false;
	float track_layer = -1.0;
	bool holds_water = false;
	float w_coal = 0.0;
	float w_oil = 0.0;
	float w_puddle = 0.0;

	if (map_on > 0.5) {
		vec2 q = (xz - map_rect.xy) * map_rect.zw;
		float w_ballast = texture(map_ballast, q).r;
		float w_cinder = texture(map_cinder, q).r;
		float w_asphalt = texture(map_asphalt, q).r;
		float w_dirt = texture(map_dirt, q).r;
		float w_mud = texture(map_mud, q).r;
		float w_thicket = texture(map_thicket, q).r;
		float w_allot = texture(map_allotment, q).r;
		float w_apron = texture(map_apron, q).r;
		w_coal = texture(map_coal, q).r;
		w_oil = texture(map_oil, q).r;
		w_puddle = texture(map_puddle, q).r;
		float wet = stains(sn, 1.0, 1.0) + g * 0.3;
		vec2 in_blend = min(xz - blend_rect.xy, blend_rect.zw - xz);
		bool blended = blend_rect.z > blend_rect.x && min(in_blend.x, in_blend.y) > blend_feather * edge_noise(sn, 12.0);
		if (blended && w_ballast > 0.02) track_layer = stones(sn, w_ballast, g, cell);

		if (w_asphalt > 0.02 && cut(w_asphalt, edge_noise(sn, 7.0)) > 0.5) {
			vec2 a = asphalt(sn, g, cell);
			layer = a.x;
			holds_water = a.y > 0.5;
		} else if (w_cinder > 0.02 && cut(w_cinder, edge_noise(sn, 6.0)) > 0.5) {
			layer = stains(sn, 0.6, 17.0) + g * 0.3 > 0.8 ? MUD_WET : CINDER;
		} else if (blended && w_ballast > 0.02 && track_layer > -0.5) {
			is_ballast = true;
		} else if (!blended && w_ballast > 0.02 && cut(w_ballast - w_thicket * weed_cut, edge_noise(sn, 5.0)) > 0.5) {
			is_ballast = true;  // sparser where the thicket has grown over old tracks
		} else if (w_apron > 0.02 && cut(w_apron, edge_noise(sn, 8.0)) > 0.5) {
			layer = w_apron > 0.9 || wet > 0.6 ? GRAVEL_DAMP : GRAVEL;  // the north side of a wall never dries
		} else if (w_mud > 0.02 && cut(w_mud, edge_noise(sn, 4.0)) > 0.5) {
			layer = wet > 1.0 - 1.5 * wet_share ? MUD_WET : MUD;
		} else if (w_dirt > 0.02 && cut(w_dirt, edge_noise(sn, 3.0)) > 0.5) {
			float low = 1.0 - wet;  // the lowest spots are mud, damp earth round them
			layer = low < mud_in_dirt ? MUD : (low < mud_in_dirt + wet_share + (blended ? blend_damp : 0.0) ? DIRT_DAMP : DIRT);
			if (stains(sn, 0.45, 21.0) + g * 0.3 > 0.93) layer = GRAVEL_DAMP;  // trodden-in rubble
			if (w_dirt < 0.9 && stains(sn, 0.3, 27.0) + g * 0.3 > 0.72) layer = GRASS_DEAD;  // grass pokes through a path
		} else {
			// open grass: green, dark and dead straw in slow areas, bald earth here and there; a thicket is dark, an allotment dug over
			float tone = stains(sn, 1.2, 33.0) + g * 0.3;
			float dead = stains(sn, 0.5, 38.0) + g * 0.3;
			layer = tone > 1.0 - grass_dark_share ? GRASS_DARK : GRASS;
			if (dead > 1.0 - grass_dead_share) layer = GRASS_DEAD;
			if (cut(w_thicket, edge_noise(sn, 1.0)) > 0.5) {
				layer = dead > 0.85 ? GRASS_DEAD : GRASS_DARK;
			} else if (wet > 1.0 - bald_share) {
				layer = DIRT_DAMP;
			} else if (cut(w_allot, edge_noise(sn, 2.0)) > 0.5 && tone < 0.4) {
				layer = DIRT;
			}
		}
	}

	float rough = roughness;
	bool wettable = layer != GRASS && layer != GRASS_DARK && layer != GRASS_DEAD && !is_ballast;
	float pw = holds_water ? 1.0 : (wettable && w_puddle > 0.02 ? w_puddle + (edge_noise(sn, 9.0) - 0.5) * rag : 0.0);
	if (pw > 0.5) {  // still water: its own dark cold picture, no reflections
		layer = PUDDLE;
		rough = puddle_rough;
	} else if (pw > 0.28) {  // the soaked rim round it
		layer = MUD_WET;
	}
	float oil_n = 0.6 * vnoise(sn * 2.2 + 31.0) + 0.4 * vnoise(sn * 6.5 + 17.0);
	bool oily = (wettable || is_ballast) && layer != PUDDLE && w_oil > 0.02
		&& cut(w_oil * (1.0 - oil_break * 0.5 + oil_break * oil_n), edge_noise(sn, 10.0)) > 0.5;  // soaked patch, ragged outline
	if (oily) layer = oil_n > 0.55 ? COAL : ASPHALT_WET;
	bool coaly = w_coal > 0.02 && w_coal < 0.98 && cut(w_coal + (stains(sn, 0.35, 44.0) - 0.5) * 0.7, edge_noise(sn, 11.0)) > 0.5 || w_coal >= 0.98;  // coal dust over whatever lies there
	if (coaly) layer = COAL;

	vec3 col;
	if (is_ballast && !coaly) {
		if (track_layer > -0.5) {
			vec2 part = floor(sn / 7.0 + 0.3 * vec2(stains(sn, 0.4, 3.0), stains(sn, 0.4, 7.0)));
			vec2 from = floor(vec2(hash12(part), hash12(part + 31.0)) * 32.0) / 32.0;
			col = textureLod(track_pics, vec3(np / PIC_M + from, track_layer), lod).rgb;
		} else {
			col = ballast(sn);
		}
		if (oily) col = mix(col, c_asphalt * oil_dark, 0.7);
	} else if (layer > PUDDLE + 0.5) {
		col = layer == PAINT_FRESH ? c_paint_fresh : c_paint * (layer == PAINT_DIRTY ? cross_dirty : 1.0);
	} else {
		float part = floor(textureLod(masks, sn / (area_m * 2.3), 0.0).r * 6.0 + g * 0.4);
		vec2 from = floor(vec2(hash12(vec2(part, 2.0)), hash12(vec2(part, 9.0))) * 512.0) / 512.0;
		vec2 uv = (np * TEXELS + 0.0) / 512.0 + from;
		col = textureLod(pics, vec3(uv, layer), lod).rgb;
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = 0.0;
	SPECULAR = specular;
}
