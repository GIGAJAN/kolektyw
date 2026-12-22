// Floor of the weigher's hut (depot 6): old boards laid from the door to the far wall, brown-red floor paint left only where nobody
// walks (along the walls, under the shelves). Bare wood trodden pale from the door to the desk and the stove, soot and ash in front of
// the stove, dirt in the corners, mud at the door; the doorway has a worn sill across. Wood grain = materials/js/tex/js_wood.png, a
// different piece of it on every board. World position, 40 px/m, hard edges. Numbers: data/depot6/yard_wear.json "boards".
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 c_wood : source_color;
uniform vec3 c_wood_dark : source_color;
uniform vec3 c_paint : source_color;
uniform vec3 c_dirt : source_color;
uniform vec3 c_mud : source_color;
uniform vec3 c_soot : source_color;
uniform vec3 c_ash : source_color;
uniform sampler2D photo : source_color, filter_nearest_mipmap, repeat_enable;

uniform float texels_per_m = 40.0;
uniform vec4 room = vec4(0.0);    // x0, z0, x1, z1 inside the walls; west of x0 is the sill
uniform vec4 way = vec4(0.0);     // door -> chair
uniform vec4 way2 = vec4(0.0);    // turn to the stove
uniform float way_half = 0.42;
uniform vec3 stove = vec3(0.0);   // x, z, reach of the soot
uniform float board_px = 6.0;     // board width in texels (15 cm)
uniform float grain_mean = 0.09;
uniform float paint_amount = 0.8;
uniform float pale_amount = 0.5;
uniform float dirt_amount = 0.75;
uniform float soot_amount = 0.85;
uniform float roughness = 0.93;
uniform float specular = 0.15;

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

float fbm(vec2 p) {
	return 0.55 * vnoise(p) + 0.3 * vnoise(p * 2.7 + 5.3) + 0.15 * vnoise(p * 6.9 + 11.1);
}

float seg(vec2 p, vec4 s) {
	vec2 ab = s.zw - s.xy;
	return length(p - s.xy - ab * clamp(dot(p - s.xy, ab) / dot(ab, ab), 0.0, 1.0));
}

void fragment() {
	vec2 t = floor(w_pos.xz * texels_per_m);
	vec2 s = (t + 0.5) / texels_per_m;
	float foot = max(length(dFdx(w_pos)), length(dFdy(w_pos))) * texels_per_m;
	float mid = clamp(1.6 - foot * 0.2, 0.0, 1.0);
	float h = hash12(t);
	bool sill = s.x < room.x;
	vec2 b = sill ? t.yx : t;              // b.x runs along the board, b.y across
	float width = sill ? 8.0 : board_px;
	float across = b.y - (sill ? floor(room.x * texels_per_m) : 0.0);
	float row = floor(across / width);
	float in_row = across - row * width;   // 0 .. width - 1
	// boards are 1.9 - 2.6 m long: each row has its own butt joints
	float len = 76.0 + floor(28.0 * hash12(vec2(row, 3.0)));
	float along = b.x + floor(200.0 * hash12(vec2(row, 4.0)));
	float piece = sill ? 0.0 : floor(along / len);
	float in_piece = sill ? 40.0 : along - piece * len;
	vec2 id = vec2(row + (sill ? 500.0 : 0.0), piece);

	// ---- wood: a strip out of one plank of the picture, its light and dark only
	vec2 px = vec2(2.0 + 16.0 * floor(8.0 * hash12(id + 7.0)) + floor(7.0 * hash12(id + 9.0)) + in_row, b.x + floor(128.0 * hash12(id + 11.0)));
	vec2 dx = dFdx(w_pos.zx) * texels_per_m / 128.0;
	vec2 dy = dFdy(w_pos.zx) * texels_per_m / 128.0;
	float lum = dot(textureGrad(photo, (px + 0.5) / 128.0, dx, dy).rgb, vec3(0.2126, 0.7152, 0.0722));
	float grain = clamp(lum / grain_mean, 0.35, 1.5) * (0.9 + 0.2 * vnoise(vec2(b.x * 0.09, b.y * 0.9 + 30.0)));
	float tone = hash12(id + 13.0);
	vec3 wood = mix(c_wood_dark, c_wood, 0.35 + 0.35 * tone) * grain * (0.85 + 0.3 * hash12(id + 15.0));

	// ---- where feet go
	float d_way = sill ? 0.0 : min(seg(s, way), seg(s, way2));
	float trod = 1.0 - d_way / way_half * 0.75 + (fbm(s * 2.3 + 31.0) - 0.5) * 0.9 + 0.12 * (h - 0.5);
	float worn = step(0.2, trod) * 0.6 + step(0.55, trod) * 0.4;
	vec3 col = mix(wood, mix(c_wood, c_ash, 0.35) * grain, pale_amount * worn);

	// ---- the last of the floor paint: flakes, more of them the farther from the way and the closer to a wall
	vec2 e2 = min(s - room.xy, room.zw - s);
	float wall = min(e2.x, e2.y);
	float keep = 0.37 + 0.24 * clamp(d_way - 0.35, 0.0, 1.0) - 0.22 * clamp(wall, 0.0, 1.0) + 0.12 * (tone - 0.5);
	float flake = fbm(vec2(s.x * 2.2, s.y * 5.5) + 60.0) + 0.1 * (h - 0.5);
	float lies = step(flake, keep) * (sill ? 0.0 : 1.0);
	vec3 paint = mix(c_paint, c_wood_dark, 0.5) * (0.72 + 0.16 * vnoise(s * 9.0)) * mix(1.0, grain, 0.35);
	col = mix(col, paint, paint_amount * lies);
	col *= 1.0 - 0.25 * step(keep, flake) * step(flake, keep + 0.025) * (sill ? 0.0 : 1.0);  // the edge a flake left

	// ---- gaps, butt joints, nails
	float gap = step(in_row, 0.5);
	float butt = step(in_piece, 0.5) * (sill ? 0.0 : 1.0);
	col = mix(col, c_soot * 0.45, max(gap * (0.7 + 0.3 * hash12(id + 21.0)), butt) * mid);
	col *= 1.0 + 0.1 * step(abs(in_row - 1.0), 0.1) * worn;  // rounded lip
	float nail = step(abs(in_piece - 3.0), 0.1) + step(abs(in_piece - len + 3.0), 0.1);
	col = mix(col, c_soot * 0.6, 0.85 * nail * (step(abs(in_row - 2.0), 0.1) + step(abs(in_row - width + 2.0), 0.1)) * mid * (sill ? 0.0 : 1.0));

	// ---- dirt swept to the walls and corners, mud from the yard at the door
	float corner = clamp(1.0 - max(e2.x, e2.y) / 0.9, 0.0, 1.0);
	float dust = (0.09 + 0.46 * fbm(s * 1.7 + 17.0)) * (0.7 + 1.1 * corner) - wall;
	vec3 dirt = mix(c_mud, c_dirt, 0.3 + 0.25 * step(0.5, fbm(s * 5.0))) * (0.75 + 0.15 * h);
	col = mix(col, dirt, dirt_amount * (0.55 * step(0.0, dust) + 0.45 * step(0.09, dust)) * (sill ? 0.0 : 1.0));
	float mud = 1.0 - length((s - way.xy) * vec2(0.8, 1.1)) / 1.25 + (fbm(s * 3.4 + 5.0) - 0.5) * 1.5 + 0.12 * (h - 0.5);
	col = mix(col, c_mud * (1.15 + 0.35 * vnoise(s * 12.0)), 0.6 * step(0.3, mud) * step(0.3, h + mud * 0.6));

	// ---- soot and spilled ash in front of the stove
	float ds = length(s - stove.xy) / stove.z + (fbm(s * 3.1 + 80.0) - 0.5) * 0.9 + 0.1 * (h - 0.5);
	col = mix(col, c_soot * (0.6 + 0.3 * h), soot_amount * (0.45 * step(ds, 1.0) + 0.55 * step(ds, 0.62)));
	float ash = length((s - stove.xy - vec2(-0.42, -0.1)) * vec2(1.0, 1.5)) / 0.3 + (fbm(s * 6.0 + 8.0) - 0.5) * 1.3;
	col = mix(col, mix(c_soot, c_ash, 0.42) * (0.8 + 0.2 * vnoise(s * 14.0)), 0.8 * step(ash, 0.8));

	if (abs(normalize(cross(dFdx(w_pos), dFdy(w_pos))).y) < 0.7) {  // the outer face of the sill
		col = mix(c_wood_dark, c_mud, 0.5) * (0.7 + 0.3 * h);
	}
	ALBEDO = col;
	ROUGHNESS = roughness;
	METALLIC = 0.0;
	SPECULAR = specular;
}
