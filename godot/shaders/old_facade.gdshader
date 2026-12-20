// old_facade (#616): the baked facade PICTURES of the old glb buildings (warehouse.glb: one picture per wall, brick + arched window holes
// + limewash blobs) as a "picture mask". The picture is sampled ONCE by its own UV (nearest, clamped, never repeated). Each texel is classified:
//   transparent  -> a window hole, dropped (as before: alpha scissor);
//   brick-red    -> replaced by the procedural brick of the WHOLE building (op_brick on world position, so bricks and joints run on
//                   continuously across bays, piers and walls), with its own brick tones;
//   anything else (limewash blobs, the mossy parapet band, painted text) -> keeps the picture colour.
// On top of both, the same whole-object layers as shaders/wall_wear.gdshader: big light / dark areas, damp and dirt from the ground, soot under
// the top, rain runs, corner dirt, long cracks, place character map, dust. The frame comes from the instance uniforms (obj_lo_seed / obj_hi_tag,
// set by scripts/depot6/depot6_old_models.gd). Numbers: copied from the wall_wear brick material at build time (Depot6OldModels._facade_material).
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
#include "res://shaders/obj_proc.gdshaderinc"

uniform sampler2D pic : source_color, filter_nearest, repeat_disable;
uniform vec2 pic_scale = vec2(1.0);  // the glb material's uv1_scale / uv1_offset: some pictures sit on a quad whose UV runs 0..10, not 0..1
uniform vec2 pic_offset = vec2(0.0);
uniform float red_thr = 0.28;      // how red a texel must be (r minus the mean of g, b, over r) to count as brick
uniform float wear = 1.0;
uniform float roughness = 0.9;
uniform float specular = 0.2;
uniform float building_tone = 0.05;
uniform float building_warm = 0.03;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
	OP_VERTEX(wp, wn)
}

void fragment() {
	vec4 px = texture(pic, UV * pic_scale + pic_offset);
	if (px.a < 0.5) {
		discard;
	}
	float topy = (UV2.x > op_lo.y + 0.5 && UV2.x <= op_hi.y + 0.01) ? UV2.x : 0.0;
	OpCtx c = op_ctx(topy);
	float W = wear;
	float bs = (UV2.y > 0.0 ? UV2.y : c.sd) - 0.5;
	float near_b = 1.0 - smoothstep(2.5, 6.0, max(fwidth(c.p.x * texels_per_m), fwidth(c.p.y * texels_per_m)));
	float near_k = 1.0 - smoothstep(1.0, 3.0, fwidth(c.p.x * texels_per_m) + fwidth(c.p.y * texels_per_m));
	float red = (px.r - 0.5 * (px.g + px.b)) / max(px.r, 0.02);
	float joint = 0.0;
	vec3 alb = px.rgb;
	if (red > red_thr && c.side) {
		alb = op_brick(c.p, c.salt, c.sd, near_b, joint);
		// the picture's own darkening (soot streaks painted into it) is dropped, only a hint of its tone is kept
		alb *= 0.92 + 0.16 * dot(px.rgb, vec3(0.3, 0.6, 0.1));
	}
	alb *= (1.0 + bs * 2.0 * building_tone) * vec3(1.0 + bs * 2.0 * building_warm, 1.0, 1.0 - bs * 2.0 * building_warm);
	float bg = c.side ? op_big(c) : 0.0;
	alb *= (1.0 + bg * op_big_amount * W) * vec3(1.0 + bg * 0.04, 1.0, 1.0 - bg * 0.04);

	vec4 ch = op_char(c);
	float roofed = ch.a * op_char_str;
	vec3 gd = c.side ? op_ground(c) : vec3(0.0);
	float dn = op_vn(c.sp / 0.5, c.salt + 170.0);
	alb = mix(alb, op_damp_col.rgb, gd.y * op_damp_str * W * (0.45 + 0.55 * step(0.35, dn)));
	alb = mix(alb, op_soot_col.rgb, gd.x * op_grime_str * W);
	alb = mix(alb, op_dust_col.rgb * 1.35, gd.z * 0.55);
	float oil = ch.g * op_char_str * (1.0 - smoothstep(0.1, 0.7, c.h));
	alb = mix(alb, op_oil_col.rgb, oil * 0.7 * step(0.35, op_vn(c.sp / 0.6, c.salt + 171.0)));
	float sm = (c.side ? op_soot(c) : 0.0) * op_soot_str * (1.0 + ch.r * op_char_str * 1.5);
	alb = mix(alb, op_soot_col.rgb, clamp(sm, 0.0, 0.85) * W);
	float rn = op_rain(c) * (1.0 - 0.85 * roofed);
	alb = mix(alb, mix(op_soot_col.rgb, op_rust_col.rgb, 0.2), rn * op_rain_str * W);
	alb = mix(alb, mix(op_soot_col.rgb, op_rust_col.rgb, 0.5), (c.side ? op_edge(c) : 0.0) * op_edge_str * W);
	float ck = op_crack(c);
	alb *= 1.0 - step(0.9, ck) * op_crack_str * 0.6 * near_k;
	float up = c.side ? 1.0 - smoothstep(0.0, 5.0, c.t) : 1.0;
	alb = mix(alb, op_dust_col.rgb, clamp(op_dust * W * (0.7 + 0.6 * up), 0.0, 0.6));

	ALBEDO = alb;
	ROUGHNESS = roughness - oil * 0.15;
	METALLIC = 0.0;
	SPECULAR = specular;
}
