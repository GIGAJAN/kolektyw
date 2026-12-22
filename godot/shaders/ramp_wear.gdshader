// Loading ramps of the depot 6 warehouse: the same old concrete as the yard's slabs (yard_slabs.gdshader: photo grain on palette
// colours, 40 px/m, hard edges), worn where a ramp wears: chipped front edge and step nosings, trodden dirt from the steps to the
// door, black grime along the wall, rust rings of drums running to the edge, dark streaked sides. By world position, no UVs.
// Numbers: data/depot6/yard_wear.json "ramp"; material: scripts/depot6/depot6_yard_wear.gd.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 c_light : source_color;
uniform vec3 c_dark : source_color;
uniform vec3 c_dirt : source_color;
uniform vec3 c_mud : source_color;
uniform vec3 c_moss : source_color;
uniform vec3 c_rust : source_color;
uniform vec3 c_rust_bright : source_color;
uniform sampler2D photo : source_color, filter_nearest_mipmap, repeat_disable;

uniform float texels_per_m = 40.0;
uniform vec4 dock_a = vec4(0.0);  // x0, z of the front edge, x1, z of the wall
uniform vec4 dock_b = vec4(0.0);
uniform vec2 tops = vec2(1.0);
uniform vec3 steps = vec3(0.0);   // x of the lowest nosing, tread, end
uniform vec4 way_a = vec4(0.0);   // trodden way: segments x0, z0, x1, z1
uniform vec4 way_a2 = vec4(0.0);
uniform vec4 way_b = vec4(0.0);
uniform float way_half = 0.5;
uniform float base_mix = 0.2;
uniform float shade = 0.68;
uniform float grain_mean = 0.2;
uniform float grain_power = 0.75;
uniform float macro_amount = 0.2;
uniform float damp_amount = 0.25;
uniform float grime_amount = 0.6;
uniform float dirt_amount = 0.55;
uniform float side_dark = 0.72;   // faces that never dry or get walked on
uniform float roughness = 0.92;
uniform float specular = 0.15;
uniform vec3 drums[8];            // x, z, radius
uniform int drum_count = 0;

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

// One clean cut-out of the photo (left or right panel), mirrored at its edges.
float photo_lum(vec2 px, float right, vec2 dx, vec2 dy) {
	const vec2 size = vec2(108.0, 72.0);
	vec2 m = size - abs(mod(px, 2.0 * size) - size);
	vec2 at = vec2(mix(8.0, 138.0, right), 24.0) + clamp(m, vec2(0.5), size - 0.5);
	return dot(textureGrad(photo, at / vec2(256.0, 128.0), dx, dy).rgb, vec3(0.2126, 0.7152, 0.0722));
}

float seg(vec2 p, vec4 s) {
	vec2 ab = s.zw - s.xy;
	return length(p - s.xy - ab * clamp(dot(p - s.xy, ab) / dot(ab, ab), 0.0, 1.0));
}

void fragment() {
	vec3 fn = normalize(cross(dFdx(w_pos), dFdy(w_pos)));
	bool flat_face = abs(fn.y) > 0.7;
	bool along_x = abs(fn.z) > abs(fn.x);
	vec2 grid = flat_face ? w_pos.xz : (along_x ? w_pos.xy : w_pos.zy);
	vec2 t = floor(grid * texels_per_m);
	vec2 s = (t + 0.5) / texels_per_m;
	vec2 n = s + (flat_face ? vec2(0.0) : (along_x ? vec2(3.7, 40.0) : vec2(90.0, 71.0)));  // noise point: every plane its own
	vec2 p = flat_face ? s : w_pos.xz;  // plan position
	float foot = max(length(dFdx(w_pos)), length(dFdy(w_pos))) * texels_per_m;
	float fine = clamp(2.2 - foot, 0.0, 1.0);
	float mid = clamp(1.6 - foot * 0.2, 0.0, 1.0);
	float h = hash12(t);
	bool yard_side = p.y > 0.5 * (dock_a.w + dock_b.w);
	vec4 dock = yard_side ? dock_a : dock_b;
	float top = yard_side ? tops.x : tops.y;
	bool on_steps = yard_side && p.x < dock.x;

	// ---- the slabs' concrete
	float tone = clamp(base_mix + 0.3 * (fbm(n * 0.4 + 60.0) - 0.5), 0.0, 1.0);
	vec2 dx = dFdx(grid) * texels_per_m / vec2(256.0, 128.0);
	vec2 dy = dFdy(grid) * texels_per_m / vec2(256.0, 128.0);
	float a = photo_lum(t + vec2(37.5, 12.5), 1.0, dx, dy);
	float b = photo_lum(t.yx * vec2(-1.0, 1.0) + vec2(81.5, 7.5), 0.0, dx.yx, dy.yx);
	float lum = fbm(n * 0.9 + 14.0) + 0.06 * (h - 0.5) > 0.5 ? a : b;
	vec3 col = mix(c_dark, c_light, tone) * shade * clamp(pow(max(lum, 0.01) / grain_mean, grain_power), 0.35, 1.5);
	col *= 1.0 - 0.1 * step(0.9, h) * fine;
	col *= 1.0 + (0.5 * vnoise(n / 4.3 + 1.7) + 0.5 * vnoise(n / 1.9 + 9.1) - 0.5) * 2.0 * macro_amount;
	float damp = fbm(n * vec2(0.6, 0.9) + 21.0) + 0.05 * (h - 0.5);
	col *= 1.0 - damp_amount * (0.55 * step(0.55, damp) + 0.45 * step(0.62, damp));

	float rag = fbm(n * 5.0 + 3.0);
	float edge;  // metres to the nearest edge that gets knocked
	if (on_steps) {
		float f = fract((p.x - steps.x) / steps.y) * steps.y;
		edge = flat_face ? f : 9.0;
		if (!flat_face && !along_x) {  // a riser: its top is the next nosing
			edge = 0.275 - mod(w_pos.y - 0.004, 0.275);
		}
	} else if (flat_face) {
		edge = min(abs(p.y - dock.y), min(p.x - dock.x + (yard_side ? 9.0 : 0.0), dock.z - p.x));
	} else {
		edge = top - w_pos.y;
	}

	if (flat_face) {
		// ---- cracks right across the ramp, one in each stretch of about 2.6 m, never at the same place
		float cell = floor(p.x / 2.6);
		float at = (cell + 0.25 + 0.5 * hash12(vec2(cell, 5.0))) * 2.6;
		float wob = (fbm(vec2(p.y * 1.1, cell * 7.0)) - 0.5) * 1.3 + (vnoise(vec2(p.y * 7.0, cell)) - 0.5) * 0.14;
		float cr = abs(p.x - at - wob) + step(hash12(vec2(cell, 8.0)), 0.3) * 9.0;
		float open = 0.55 + 0.7 * vnoise(n * 1.7 + 20.0);
		if (!on_steps) {
			col *= 1.0 - 0.22 * step(cr, 0.05 * open) * step(0.45, vnoise(n * 11.0)) * mid;
			col = mix(col, c_mud * 0.55, 0.9 * step(cr, 0.02 * open) * mid);
		}

		// ---- trodden dirt: a dark film from boots, worn through to paler concrete in the very middle
		float way = yard_side ? min(seg(p, way_a), seg(p, way_a2)) : seg(p, way_b);
		float film = 1.0 - way / way_half + (fbm(n * 1.9 + 31.0) - 0.5) * 1.5 + 0.1 * (h - 0.5);
		vec3 boots = mix(c_mud, c_dirt, 0.45 + 0.2 * step(0.5, fbm(n * 4.0))) * 0.8;
		col = mix(col, boots, dirt_amount * (0.6 * step(0.15, film) + 0.4 * step(0.5, film)));

		// ---- grime where the wall keeps it wet, a little moss in it
		float wall = abs(p.y - dock.w);
		float gr = (0.12 + 0.75 * fbm(n * vec2(1.3, 2.2) + 44.0)) * 0.8 - wall;
		col = mix(col, c_mud * 1.1, grime_amount * (0.6 * step(0.0, gr) + 0.4 * step(0.18, gr)));
		float moss = 0.45 * smoothstep(0.42, 0.68, vnoise(n * 0.8 + 3.0)) * fbm(n * 3.1 + 51.0) - 0.8 * wall;
		col = mix(col, mix(c_mud, c_moss, 0.4 + 0.4 * step(0.5, hash12(floor(t * 0.5)))) * 0.75, 0.85 * step(0.05, moss + 0.08 * (h - 0.5)));

		// ---- rust: a ring under each drum, and water carrying it to the front edge
		float dir = sign(dock.y - dock.w);
		for (int i = 0; i < drum_count; i++) {
			vec2 q = p - drums[i].xy;
			float d = length(q);
			float ring = step(abs(d - drums[i].z), 0.032) * step(0.36, vnoise(n * 6.0 + float(i) * 5.0));
			float inside = step(d, drums[i].z) * step(0.5, fbm(n * 5.0 + 9.0));
			float run = q.y * dir;
			float width = drums[i].z * (0.95 - 0.35 * run) * (0.35 + 1.1 * vnoise(vec2(p.x * 9.0, run * 1.2 + float(i) * 3.0)));
			float bleed = step(0.0, run) * step(run, 0.5 + 0.9 * hash12(vec2(float(i), 2.0))) * step(abs(q.x), width) * step(0.4, fbm(n * vec2(9.0, 2.5)));
			col = mix(col, c_rust, max(0.6 * ring, max(0.42 * inside, 0.4 * bleed)));
			col = mix(col, c_rust_bright * 0.8, 0.5 * ring * step(0.8, h));
		}
	} else {
		// ---- sides and risers: darker, streaks from the top, mud and damp at the foot
		col *= side_dark;
		float column = floor(grid.x * 20.0);
		float len = (0.15 + 0.9 * hash12(vec2(column, 3.0))) * step(0.6, vnoise(vec2(column * 0.21, 6.0)) + 0.25 * hash12(vec2(column, 4.0)));
		col = mix(col, c_mud, 0.45 * step(top - w_pos.y, len * top) * mid);
		float rise = 0.08 + 0.34 * fbm(vec2(n.x * 1.7, 5.0)) + 0.05 * h;
		if (!on_steps || along_x) {
			col = mix(col, mix(c_mud, c_moss, 0.45 * step(0.55, vnoise(n * 6.0))), 0.6 * step(w_pos.y, rise));
		} else {
			col = mix(col, c_mud, 0.45 * step(0.275 - edge, 0.05 + 0.12 * rag));  // dirt kicked into the corner of each step
		}
	}

	// ---- knocked edges: gravel in the mortar behind a worn, paler lip
	float deep = on_steps ? 0.36 : 0.62;
	float reach = (rag - 0.44) * deep + 0.02;
	float stone = hash12(floor(s * 20.0 + (vnoise(s * 9.0) - 0.5)) + 5.0);
	vec3 gravel = mix(c_mud * 1.7, c_dark * 0.75, step(0.38, stone));
	gravel = mix(gravel, c_light * 0.42, step(0.86, stone));
	col = mix(col, col * 1.18, step(edge, reach + 0.05) * step(0.4, vnoise(n * 8.0)));
	col = mix(col, gravel, step(edge, reach) * mix(0.6, 1.0, mid));

	ALBEDO = col;
	ROUGHNESS = roughness;
	METALLIC = 0.0;
	SPECULAR = specular;
}
