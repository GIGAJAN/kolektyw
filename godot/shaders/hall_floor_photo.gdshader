// The wagon hall's concrete floor from photos (#698). Bays cast between the tracks, each showing another piece of the picture, with
// dirty joints. Dirt by where work happens: oil along the rails and under the wagons, black blots, mud dragged in through the gates,
// feet in the aisles, dry pale dust along the walls. Numbers: data/hall_photo.json, pictures: tools/bake_photo_hall.py.
shader_type spatial;
#include "res://shaders/hall_photo.gdshaderinc"
#include "res://shaders/calm.gdshaderinc"

uniform sampler2D states[5] : source_color, filter_nearest_mipmap, repeat_enable;  // dry, base, grime, oil, soaked
uniform vec4 hall = vec4(-88.0, 31.5, -34.0, 52.3);  // x0, z0, x1, z1
uniform vec3 track_z = vec3(35.0, 42.0, 49.0);
uniform int tracks = 3;            // how many of them the hall has (0..3)
uniform float bay = 3.0;           // length of a cast bay (m)
uniform float track_half = 1.62;   // the strip cast round a track
uniform float rail_oil = 1.5;
uniform float under_wagon = 0.8;
uniform float blots = 1.0;
uniform float dry_edge = 1.7;      // width of the dusty strip along the walls (m)
uniform float gate_mud = 1.0;
uniform float worn = 1.0;          // how dirty the floor is where nothing special happens (0 = dry, 1 = base)
uniform float patches = 0.0;       // big oily places anywhere: where machines stood in a room without tracks
uniform float aside = 0.0;         // reads the stains this many metres further on: no two halls wear the same ones
uniform float calm_pale = 0.6;     // calm floors only (calm.gdshaderinc): a few big pale stains, how pale
uniform float calm_line = 0.4;     // and how dark the joints are, against the heaviest dirt

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	n = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

vec3 state(int i, vec2 uv, vec2 dx, vec2 dy) {
	if (i == 0) return textureGrad(states[0], uv, dx, dy).rgb;
	if (i == 1) return textureGrad(states[1], uv, dx, dy).rgb;
	if (i == 2) return textureGrad(states[2], uv, dx, dy).rgb;
	if (i == 3) return textureGrad(states[3], uv, dx, dy).rgb;
	return textureGrad(states[4], uv, dx, dy).rgb;
}

void fragment() {
	vec2 p = at.xz + (abs(n.y) > 0.5 ? vec2(0.0) : vec2(at.y));
	vec2 px = p * PPM;
	vec2 dx = dFdx(px);
	vec2 dy = dFdy(px);
	float size = max(length(dx), length(dy));
	float cell = exp2(clamp(floor(log2(max(size, 0.001)) + 0.6), 0.0, 4.0));                       // hard pixels, about as big as the picture's
	float calm = 1.0 + far_calm * smoothstep(far_from, far_from * 1.35, size);
	dx *= calm;
	dy *= calm;
	vec2 w = (floor(px / cell) + 0.5) * cell / PPM;
	float grain = textureLod(masks, (floor(px / cell) + 0.5) / 512.0, 0.0).b;

	// ---- bays: a strip round every track, the aisles in between cut at half width
	float last = float(tracks) - 1.0;
	float d = w.y - track_z.x;
	float row = 0.0;
	if (tracks > 1 && abs(w.y - track_z.y) < abs(d)) { d = w.y - track_z.y; row = 1.0; }
	if (tracks > 2 && abs(w.y - track_z.z) < abs(d)) { d = w.y - track_z.z; row = 2.0; }
	float part = abs(d) < track_half ? 0.0 : (d < 0.0 ? -1.0 : 1.0);
	float strip = part == 1.0 && row < last ? row + 0.5 : (part == -1.0 ? row - 0.5 : row);   // both halves of an aisle are one bay
	float seam = abs(abs(d) - track_half);
	if (tracks == 0) {                                      // no tracks: bays in plain rows
		float rows = (w.y - hall.y) / (track_half * 2.0);
		strip = floor(rows);
		seam = min(fract(rows), 1.0 - fract(rows)) * track_half * 2.0;
		d = 1000.0;
	}
	float bx = w.x / bay + hash(vec2(strip * 7.0, 3.0));
	vec2 id = vec2(floor(bx), strip * 2.0 + 5.0);
	float h1 = hash(id);
	float h2 = hash(id + 17.3);
	float to_joint = min(min(fract(bx), 1.0 - fract(bx)) * bay, seam);
	vec2 uv = (px * vec2(h1 > 0.5 ? 1.0 : -1.0, h2 > 0.5 ? 1.0 : -1.0) + floor(vec2(h2, h1) * PIC_PX)) / PIC_PX;

	// ---- how dirty: 0 dry .. 4 soaked with oil
	vec2 q = w + vec2(aside, 0.0);
	vec4 room = vec4(0.0);
	vec4 edges = hall;
	if (rooms > 0) {
		int r = room_at(at.x);
		room = room_wear[r];
		q.x += float(r) * 37.3;
		edges.xz = room_x[r];
	}
	float s1 = stains(q, 9.0);
	float s2 = stains(q.yx + 13.7, 5.2);
	float o = oil(q * vec2(0.8, 1.0));
	float ad = abs(d);
	float dirt = worn + room.x + (h1 - 0.5) * 0.7 + (s1 - 0.5) * 1.7;
	dirt += exp(-pow((ad - 0.8) / 0.42, 2.0)) * rail_oil * (0.55 + 0.9 * s2);                      // grease along each rail
	dirt += (1.0 - smoothstep(1.1, 2.1, ad + (s2 - 0.5) * 1.6)) * under_wagon;                     // drips under the wagons
	dirt += smoothstep(0.62, 0.86, o) * 2.6 * blots * mix(0.6, 1.0, smoothstep(3.4, 1.0, ad));     // blots and puddles
	dirt += smoothstep(0.50, 0.62, o) * room.y * 1.1;                                              // water that stood on the floor
	dirt += smoothstep(0.52, 0.70, stains(q + 61.0, 13.0) + (s2 - 0.5) * 0.35) * patches;
	dirt -= smoothstep(0.55, 0.80, stains(q * vec2(0.45, 1.0) + 41.0, 7.0)) * 0.7 * smoothstep(1.7, 2.6, ad);  // walked pale along the aisles
	float mud = smoothstep(8.0, 1.0, hall.z - w.x + (s1 - 0.5) * 7.0) * gate_mud;
	dirt = mix(dirt, max(dirt, 2.1), mud);
	float wall = min(min(w.x - edges.x, edges.z - w.x), min(w.y - edges.y, edges.w - w.y)) - 0.4;
	float dust = smoothstep(dry_edge, dry_edge * 0.25, wall + (s2 - 0.5) * 2.2) * (1.0 - mud);
	dirt = mix(dirt, 0.3 + (s1 - 0.5) * 1.5, dust * 0.9);
	dirt = mix(dirt, 2.2, smoothstep(0.22, 0.05, wall + (grain - 0.5) * 0.15));                    // and a line of dirt in the corner itself
	float g = (grain - 0.5) * ragged * 2.0 / cell;
	int i = int(clamp(floor(dirt + g + 0.5), 0.0, 4.0));
	// joints: packed with black dirt, here and there broken out wider or filled up level with the floor
	float open = stains(q * 2.3 + 5.0, 3.1);
	if (cell < 3.0 && to_joint < (open > 0.62 ? 0.034 : 0.017) && open > 0.36) {
		i = min(i + 2, 4);
	}
	ALBEDO = state(i, uv, dx / PIC_PX, dy / PIC_PX);
	if (calm_on > 0.0) {                                       // the same dirt, quietly: one picture in low contrast, darkened in small steps
		vec3 mean = textureLod(states[1], vec2(0.5), 12.0).rgb;
		float quiet = clamp((dirt - 1.0) / 3.0, 0.0, 1.0);
		quiet -= smoothstep(0.55, 0.68, stains(q + 23.0, 15.0)) * calm_pale;
		quiet = to_joint < 0.017 && cell < 3.0 ? max(quiet, 0.0) + calm_line : quiet;
		ALBEDO = mix(ALBEDO, calm_dirty(calm_base(state(1, uv, dx / PIC_PX, dy / PIC_PX), mean), quiet, textureLod(states[3], vec2(0.5), 12.0).rgb / mean, g), calm_on);
		i = 1;                                              // matt: no wet oil
	}
	ROUGHNESS = i > 3 ? 0.62 : (i > 2 ? 0.75 : 0.9);
	METALLIC = 0.0;
	SPECULAR = i > 2 ? 0.3 : 0.2;
}
