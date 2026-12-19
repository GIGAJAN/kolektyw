// Depot 6 rolling stock wear (#562): ONE look of age for the shunter and every Godot-built wagon, all in WORLD space
// (like wall_wear.gdshader), so nothing repeats in tiles and a merged mesh needs no extra vertex data. Layers:
//   a. base colour: the model's own UV texture ("uv" mode, the shunter glb) or the old world-triplanar tile ("triplanar", merged boxes)
//   b. slight paint fade: the colour is pulled a little toward a pale grey-green
//   c. grime and brake dust rising from the rail, ragged top edge (noise), gone by ~1.3 m above the rail top
//   d. rust streaks running DOWN from the roof line and body top edges: thin, sparse, longest under the roof edge
//   e. dust and soot on up-facing surfaces (roof, footplate, hood top)
// Stain coordinates snap to the texel grid (40 px/m) like the wall shader: hard pixels, not smooth gradients.
// All strengths are uniforms of the materials in godot/materials/rolling/; `wear` scales every one at once.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 albedo_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform bool use_tex = false; // false = flat colour only
uniform bool triplanar = false; // false = mesh UVs, true = world triplanar
uniform float uv_scale = 0.15625; // triplanar: tiles per metre
uniform float triplanar_sharpness = 4.0;
uniform float roughness = 0.92;
uniform float specular = 0.2;
uniform float texels_per_m = 40.0;
#include "res://shaders/proc_base.gdshaderinc"
uniform float wear = 1.0;
uniform float rail_top = 0.26; // world y of the rail head: all heights below are measured from it

uniform float fade_amount = 0.12; // paint fade toward fade_color
uniform vec4 fade_color : source_color = vec4(0.416, 0.455, 0.4, 1.0); // PAINT_GREEN_FADED

uniform float grime_height = 1.0; // m above the rail where the grime band ends (plus noise)
uniform float grime_noise_m = 0.3;
uniform float grime_strength = 0.6;
uniform vec4 grime_color : source_color = vec4(0.184, 0.165, 0.149, 1.0); // SOOT
uniform float dust_height = 0.55; // brake dust: a lower, browner band
uniform float brake_strength = 0.4;
uniform vec4 brake_color : source_color = vec4(0.357, 0.329, 0.263, 1.0); // DIRT

uniform float streak_cell_m = 0.55;
uniform float streak_chance = 0.35;
uniform float streak_width_m = 0.07;
uniform float streak_strength = 0.55;
uniform float streak_top_min = 2.3; // m above the rail: where the lowest streaks start (body top edges)
uniform float streak_top_max = 4.2; // the roof line
uniform float streak_len_min = 0.4;
uniform float streak_len_max = 1.8;
uniform vec4 rust_color : source_color = vec4(0.353, 0.227, 0.149, 1.0); // RUST

uniform float top_amount = 0.35; // dust on up-facing surfaces
uniform float top_noise = 0.4;
uniform vec4 top_color : source_color = vec4(0.357, 0.329, 0.263, 1.0); // DIRT

varying vec3 w_pos;
varying vec3 w_nrm;

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w_nrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 alb = albedo_color.rgb;
	bool pside = abs(w_nrm.y) < 0.7;
	float pu = abs(w_nrm.x) > abs(w_nrm.z) ? w_pos.z : w_pos.x;
	if (use_tex && proc > 0.5 && triplanar) {
		// #616: the same procedural base as the js_* paint it copies, by world position (u, -y on sides, x z on roofs)
		alb *= proc_base(pside ? vec2(pu, -w_pos.y) : w_pos.xz);
	} else if (use_tex) {
		if (triplanar) {
			vec3 bw = pow(abs(w_nrm), vec3(triplanar_sharpness));
			bw /= (bw.x + bw.y + bw.z);
			vec3 t = texture(albedo_tex, w_pos.zy * uv_scale).rgb * bw.x
				+ texture(albedo_tex, w_pos.xz * uv_scale).rgb * bw.y
				+ texture(albedo_tex, w_pos.xy * uv_scale).rgb * bw.z;
			alb *= t;
		} else {
			alb *= texture(albedo_tex, UV).rgb;
		}
	}

	bool side = abs(w_nrm.y) < 0.7;
	float u = abs(w_nrm.x) > abs(w_nrm.z) ? w_pos.z : w_pos.x; // metres along a side face
	float h = w_pos.y - rail_top; // metres above the rail head
	vec2 sn = floor(vec2(u, h) * texels_per_m) / texels_per_m; // texel grid

	// b. paint fade
	float lum = dot(alb, vec3(0.299, 0.587, 0.114));
	alb = mix(alb, mix(vec3(lum), fade_color.rgb, 0.4), fade_amount * wear);

	// c. grime + brake dust from the rail up, ragged noisy top edge
	float gn = texture(noise_tex, vec2(sn.x / 1.7, 0.5)).r - 0.5;
	float edge = grime_height + gn * 2.0 * grime_noise_m + (hash12(vec2(floor(sn.x * 10.0), 3.0)) - 0.5) * 0.05;
	float gk = 1.0 - smoothstep(edge - 0.6, edge, sn.y);
	float bn = texture(noise_tex, vec2(sn.x / 2.3, sn.y / 1.1) + 0.37).g;
	float bk = 1.0 - smoothstep(dust_height - 0.3, dust_height, sn.y + (bn - 0.5) * 0.5);
	alb = mix(alb, grime_color.rgb, gk * grime_strength * wear);
	alb = mix(alb, brake_color.rgb, bk * brake_strength * wear);

	if (side) {
		// d. rust streaks: one lucky column of a cell grid = one streak, starting at a top edge and running down
		vec2 cell = vec2(floor(sn.x / streak_cell_m), abs(w_nrm.x) > abs(w_nrm.z) ? 1.0 : 0.0);
		float h0 = hash12(cell + 11.0);
		if (h0 < streak_chance * wear) {
			float cx = (cell.x + 0.2 + 0.6 * hash12(cell + 3.0)) * streak_cell_m;
			float pick = hash12(cell + 17.0);
			float top = streak_top_max - (1.0 - pick) * (1.0 - pick) * (streak_top_max - streak_top_min); // most start at the roof line
			float len = mix(streak_len_min, streak_len_max, hash12(cell + 9.0)) * mix(0.6, 1.0, pick); // longest under the roof edge
			float t = top - sn.y; // distance below the top edge
			float wob = (texture(noise_tex, vec2(sn.y / 1.1, cell.x * 0.37)).r - 0.5) * 0.06;
			float ft = 1.0 - t / len;
			float wd = streak_width_m * (0.5 + 0.5 * hash12(cell + 5.0)) * (0.7 + 0.3 * ft);
			float sk = (1.0 - smoothstep(wd * 0.3, wd, abs(sn.x - cx - wob))) * smoothstep(0.0, 0.15, t) * smoothstep(0.0, 0.3, len - t);
			alb = mix(alb, rust_color.rgb, sk * streak_strength * (0.5 + 0.5 * ft) * (0.7 + 0.3 * hash12(cell + 13.0)));
		}
	} else if (w_nrm.y > 0.7) {
		// e. dust and soot on roofs and footplates, patchy
		float dn = texture(noise_tex, w_pos.xz / 3.1 + 0.2).b;
		float k = top_amount * wear * (1.0 + (dn - 0.5) * 2.0 * top_noise);
		alb = mix(alb, top_color.rgb, clamp(k, 0.0, 0.8));
		alb = mix(alb, grime_color.rgb, smoothstep(0.55, 0.8, texture(noise_tex, w_pos.xz / 1.3).g) * 0.25 * wear);
	}

	ALBEDO = alb;
	ROUGHNESS = roughness;
	METALLIC = 0.0;
	SPECULAR = specular;
}
