// Cast concrete of the wagon hall from photos (#698). roof = false: the inspection pits: a chipped rim, oil running down from the rails, a
// wet foot with a lime tide line, a black puddled floor. roof = true: the underside of the saw roof: precast slabs with open joints, a
// hundred years of smoke, rain coming through the joints and leaving lime. Laid out by position. Numbers: data/hall_photo.json.
shader_type spatial;
#include "res://shaders/hall_photo.gdshaderinc"

uniform sampler2D states[5] : source_color, filter_nearest_mipmap, repeat_enable;  // pale, base, grime, soot, wet
uniform bool roof = false;
uniform float bottom = -1.4;        // floor of the pits
uniform float wet_h = 0.45;         // how high the wet foot reaches
uniform float slab = 1.5;           // width of a roof slab along x (m)
uniform float valley_z = 9.6;       // where the first tooth of the saw roof starts, and how long a tooth is
uniform float pitch = 5.6;
uniform float upkeep = 0.0;         // a swept floor: this much cleaner (0..1.5)
uniform float leaks = 1.0;
uniform float smoke = 2.35;         // roof: how black it is on average (0 pale .. 3 soot)
uniform bool gutters = true;        // false = a plain ceiling: no wet gutter, no rib
uniform float aside = 0.0;          // reads the wear this many metres further on: no two halls wear the same stains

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
	bool lies = abs(n.y) > 0.5;
	vec2 p = lies ? at.xz : vec2(abs(n.x) > 0.5 ? at.z : at.x, at.y);
	p.x += aside;
	vec2 px = p * PPM;
	vec2 dx = dFdx(px);
	vec2 dy = dFdy(px);
	vec4 room = vec4(0.0);
	if (rooms > 0) {
		int r = room_at(at.x + n.x * 0.06);
		room = room_wear[r];
		px.x += floor(float(r) * 17.0 * slab * PPM);              // whole slabs: the joints run on over the partitions
	}
	float size = max(length(dx), length(dy));
	float cell = exp2(clamp(floor(log2(max(size, 0.001)) + 0.6), 0.0, 4.0));                       // hard pixels, about as big as the picture's
	float calm = 1.0 + far_calm * smoothstep(far_from, far_from * 1.35, size);
	dx *= calm;
	dy *= calm;
	vec2 w = (floor(px / cell) + 0.5) * cell / PPM;
	float grain = textureLod(masks, (floor(px / cell) + 0.5) / 512.0, 0.0).b;
	float g = (grain - 0.5) * ragged * 2.0 / cell;
	float s1 = stains(w, 9.0);
	float s2 = stains(w + 23.0, 5.0);
	vec2 shift = vec2(0.0);
	int i;
	if (roof) {
		float bx = w.x / slab;
		float tooth = floor((w.y - valley_z) / pitch);
		float f = fract((w.y - valley_z) / pitch);              // 0 = the gutter, 1 = the glass
		vec2 id = vec2(floor(bx), tooth);
		float h = hash(id + 3.0);
		shift = floor(vec2(h, hash(id + 11.0)) * PIC_PX);
		float joint = min(fract(bx), 1.0 - fract(bx)) * slab;
		float jid = floor(bx + 0.5);
		float leak = smoothstep(0.45, 0.9, hash(vec2(jid, tooth + 40.0))) * leaks * (1.0 + room.y);                         // some joints leak
		float wide = 0.08 + 0.5 * leak * stains(vec2(w.x * 2.0, w.y) + jid * 3.7, 4.0);
		float soot = smoke + room.z + (s1 - 0.5) * 2.4 + (h - 0.5) * 0.7 + f * 0.5;
		soot -= smoothstep(0.62, 0.84, s2) * 1.3;                                                          // whitewash that is still there
		i = int(clamp(floor(soot + g + 0.5), 0.0, 3.0));
		float halo = joint / wide + (s2 - 0.5) * 1.2;
		if (leak > 0.15 && halo < 1.0) i = halo + g < 0.45 ? (s1 > 0.60 ? 0 : 1) : 4;                       // lime in the middle, damp round it
		if (gutters && f + (s1 - 0.5) * 0.35 < 0.10) i = 4;                                                           // wet along the gutter
		if (joint < 0.022 * max(1.0, cell * 0.5) && cell < 5.0) i = 4;                                     // the joint itself
		if (gutters && abs(f - 0.5) * pitch < 0.02 && cell < 3.0 && grain > 0.3) i = min(i + 1, 4);                    // slabs meet over a rib
	} else {
		float o = oil(w + 9.0);
		float run = runs(w + 3.0);
		if (lies) {                                             // the floor of the pit (and its rim)
			float dirt = 2.6 + (s1 - 0.5) * 2.0 + smoothstep(0.45, 0.7, o) * 1.2 - upkeep;
			i = int(clamp(floor(dirt + g + 0.5), 1.0, 4.0));
		} else {
			float up = w.y - bottom;
			float down = -w.y;
			float dirt = 1.3 + (s1 - 0.5) * 2.0 + smoothstep(0.5, 0.75, run) * 1.6 * smoothstep(1.3, 0.2, down);
			dirt = max(dirt, smoothstep(0.55, 0.75, o) * 3.0);
			dirt -= smoothstep(0.10, 0.02, down + (s2 - 0.5) * 0.15) * 1.5;                                   // chipped rim
			float tide = wet_h * (0.55 + 0.9 * s2);
			i = int(clamp(floor(dirt + g + 0.5), 0.0, 3.0));
			if (abs(up - tide - 0.05) < 0.035 && s1 > 0.38) i = max(i - 2, 0);                                // lime left by the water
			if (up + g * 0.1 < tide) i = 4;
		}
	}
	ALBEDO = state(i, (px + shift) * vec2(1.0, -1.0) / PIC_PX, vec2(dx.x, -dx.y) / PIC_PX, vec2(dy.x, -dy.y) / PIC_PX);
	ROUGHNESS = i > 3 && !roof ? 0.6 : 0.9;
	METALLIC = 0.0;
	SPECULAR = i > 3 && !roof ? 0.35 : 0.2;
}
