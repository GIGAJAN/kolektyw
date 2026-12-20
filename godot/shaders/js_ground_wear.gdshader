// Outdoor ground pieces of depot 6 (#587, rewritten whole-object #616): asphalt, ballast, dirt, mud, grass, each as ONE ground piece.
// NO tile, no base texture, no noise texture: everything is drawn here from the world position and the SHAPE of the piece (its frame:
// CUSTOM2/3 from Depot6Merge or the instance uniforms, see obj_proc.gdshaderinc; the long side of the box is the way the strip runs,
// the distance to the rim of the box is the edge of the road / bed / path). The kit is obj_proc_ground.gdshaderinc:
//   kind 0 asphalt: lay strips with wandering seams, crocodile cracking in the wheel tracks and at the rim, repair patches, potholes,
//                   tar sealing, oil drips, wet dips, faded areas, a crumbling rim with weeds in the cracks
//   kind 1 ballast: irregular stones, oily and dark in the middle, sinking into dirt at the rim, sparse weeds
//   kind 2 dirt, 3 mud: tyre ruts (two wheel lines per wandering lane, broken, wet in places), dry tufts at the rim, bare pebbles
//   kind 4 grass: slow shade patches, dark-cored tufts, short blades, thinning to bare soil toward the rim
// Vertical faces (embankments, kerbs) use the wall plane: dirt at the foot, no strips. Pixels are hard (40 px/m), masks are steps.
// Numbers: data/wear_layers.json "ground" (per material) and "groundProc" (shared), written into materials/js/*.tres by tools/bake_js_ground.gd.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/obj_proc.gdshaderinc"
#include "res://shaders/obj_proc_ground.gdshaderinc"

uniform int kind = 0; // 0 asphalt, 1 ballast, 2 dirt, 3 mud, 4 grass
uniform float seed = 0.0;
uniform float roughness = 0.9;
uniform float specular = 0.2;
uniform vec4 base_col : source_color = vec4(0.25, 0.25, 0.23, 1.0);
uniform vec4 dirt_col : source_color = vec4(0.36, 0.33, 0.26, 1.0);
uniform vec4 mud_col : source_color = vec4(0.17, 0.15, 0.12, 1.0);
uniform vec4 weed_col : source_color = vec4(0.22, 0.25, 0.18, 1.0);
uniform vec4 fade_col : source_color = vec4(0.37, 0.36, 0.34, 1.0);
uniform float macro_scale = 13.0;
uniform float macro_amount = 0.08;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
	OP_VERTEX(wp, wn)
}

void fragment() {
	OpCtx c = op_ctx(0.0);
	float salt = c.sd * 977.0 + seed * 31.0;
	vec2 sn = c.sp;
	float edge = 99.0;
	bool ax_x = true;
	if (c.side) {
		edge = 99.0;
	} else if (!c.world) {
		vec3 d = min(op_wp - op_lo, op_hi - op_wp);
		edge = max(min(d.x, d.z), 0.0);
		ax_x = (op_hi.x - op_lo.x) >= (op_hi.z - op_lo.z);
	}
	vec2 t = floor(sn * texels_per_m);
	float hpx = gr_h(t, salt + 90.0);
	vec3 col = base_col.rgb;
	float rough = roughness;
	if (kind == 0) {
		float oilm = 0.5 * op_char(c).g;
		GrOut o = gr_asphalt(sn, ax_x, edge, oilm, salt, base_col.rgb, dirt_col.rgb, fade_col.rgb, weed_col.rgb);
		col = o.col;
		rough = o.rough;
	} else if (kind == 1) {
		GrOut o = gr_ballast(sn, edge, op_char(c).g, salt, base_col.rgb, dirt_col.rgb, weed_col.rgb);
		col = o.col;
	} else if (kind == 2 || kind == 3) {
		float tone = kind == 2 ? 1.0 + 0.05 * (gr_vn(sn * 2.5, salt + 1.0) - 0.5) * 2.0 : 0.82 + 0.2 * gr_vn(sn * 2.6, salt + 2.0);
		tone -= 0.04 * hpx;
		tone *= 1.0 - 0.1 * step(0.55, gr_vn(sn * 7.0, salt + 3.0)) * step(0.5, hpx);
		tone *= 1.0 - 0.2 * step(hpx, 0.025); // darker pebbles
		tone *= 1.0 - 0.12 * step(0.66, gr_vn(sn / 4.5, salt + 4.0)); // damp patches in slow blobs
		GrOut o = gr_ruts(sn, ax_x, edge, kind == 3 ? 1.0 : 0.8, salt + 5.0, base_col.rgb * tone, mud_col.rgb, weed_col.rgb);
		col = o.col;
		rough = o.rough;
	} else {
		float shade = gr_vn(sn / 14.0, salt + 6.0) * 0.6 + 0.4 * gr_vn(sn / 5.2, salt + 7.0);
		float tone = 1.0 + 0.04 * (shade - 0.5) * 2.0 - 0.06 * hpx;
		vec3 cl = gr_cell(sn * 3.5, salt + 8.0); // tufts: dark cores
		tone *= 1.0 - 0.14 * smoothstep(0.55, 0.15, cl.x) * step(0.35, cl.z);
		tone *= 1.0 - 0.17 * step(gr_h(vec2(t.x, floor(t.y * 0.5)), salt + 9.0), 0.06); // short dark blades
		col = gr_thin(sn, c.side ? 0.0 : edge + 0.8, salt + 10.0, base_col.rgb * tone, dirt_col.rgb);
	}
	if (c.side) { // the foot of an embankment or kerb: dirt rising from the ground
		float foot = 1.0 - smoothstep(0.0, 0.5, c.h + (gr_vn(sn * 2.0, salt + 11.0) - 0.5) * 0.3);
		col = mix(col, dirt_col.rgb * 0.8, foot * 0.5 * step(0.4, hpx + 0.2));
	}
	// slow macro tone over the whole piece (never a tile)
	float m = gr_vn(sn / macro_scale, salt + 12.0) - 0.5;
	col *= 1.0 + m * 2.0 * macro_amount;
	ALBEDO = col;
	ROUGHNESS = clamp(rough, 0.3, 1.0);
	METALLIC = 0.0;
	SPECULAR = specular;
}
