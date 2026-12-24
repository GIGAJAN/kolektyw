// The planted poplars round depot 6 (#1098): bark on trunks and branches, crowns as see-through cards, one material for all.
// UV2.x: 0 = card (UV = place in poplar_sheet.png), 1 = upright bark, 2 = trunk with what is left of the whitewash, 3 = dead trunk
// losing its bark (UV = metres round and along). UV2.y = 0..1, this tree's own number: its tone and how much of the wash is left.
// Fog is mixed here like in forest_wall.gdshader (why: see there), so the row stands in the same air as the wood behind it.
// Hard cut edges, texels, no soft gradients. Sheet: tools/bake_poplar_sheet.py. Numbers: data/depot6/poplars.json "shader".
shader_type spatial;
render_mode cull_disabled, fog_disabled;

const float TEXELS = 64.0;

uniform sampler2D sheet : source_color, filter_nearest_mipmap, repeat_disable;
uniform sampler2D bark : source_color, filter_nearest_mipmap, repeat_disable;  // growth_bark.png, right half
uniform sampler2D masks : filter_linear_mipmap, repeat_enable;
uniform vec3 fog_color : source_color;  // from the map's own Environment
uniform float fog_begin = 6.0;
uniform float fog_end = 49.0;
uniform vec3 wash : source_color;
uniform vec3 wash_old : source_color;
uniform vec3 bare_wood : source_color;
uniform float cut = 0.4;
uniform float fog_most = 0.9;
uniform float tone_spread = 0.25;
uniform float bark_light = 1.6;  // poplar bark is greyer and paler than the black locust's
uniform float wash_m = 1.2;      // the brush reached this high
uniform float wash_left = 0.5;   // share of it that is still there
uniform float peel = 0.5;        // share of the dead trunk without bark
uniform float fallback_light = 0.8;

varying vec3 w_pos;

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 own;
	ALPHA = 1.0;
	if (UV2.x < 0.5) {
		vec4 c = texture(sheet, UV);
		own = c.rgb;
		ALPHA = c.a;
		vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
		NORMAL = normalize(VIEW + up * 0.6);  // a crown is round: a card must not go black when light hits it from the side
	} else {
		vec2 dx = dFdx(UV) * TEXELS;
		vec2 dy = dFdy(UV) * TEXELS;
		float lod = clamp(floor(log2(max(max(length(dx), length(dy)) * 0.8, 1.0)) + 0.5), 0.0, 4.0);
		float cell = exp2(lod);
		vec2 at = (floor(UV * TEXELS / cell) + 0.5) * cell;
		vec2 px = at + vec2(floor(UV2.y * 190.0), floor(UV2.y * 450.0));
		own = textureLod(bark, vec2(mod(px.x, 256.0) + 256.0, mod(px.y, 512.0)) / 512.0, lod).rgb * bark_light;
		float big = textureLod(masks, px / 260.0, 0.0).r;
		float fine = textureLod(masks, px / vec2(61.0, 97.0) + 0.37, 0.0).r;
		float high = at.y / TEXELS;
		if (UV2.x > 2.5) {
			float s = textureLod(masks, px / vec2(150.0, 420.0), 0.0).r * 0.75 + fine * 0.25;
			own = s < peel ? bare_wood * (fine > 0.5 ? 1.0 : 0.8) : own;
		} else if (UV2.x > 1.5) {
			// washed off by thirty years of rain: gone at the upper edge and where mud splashes, left in the shelter of the furrows
			float rim = wash_m * (0.8 + 0.35 * big);
			float keep = wash_left * (0.65 + 0.7 * fract(UV2.y * 7.3));
			keep *= smoothstep(rim, rim * 0.55, high) * smoothstep(0.02, 0.3, high);
			float s = big * 0.4 + fine * 0.6;
			if (s < keep) {
				own = mix(own, s < keep * 0.72 ? wash : wash_old, 0.8);
			}
		}
	}
	ALPHA_SCISSOR_THRESHOLD = cut;
	ROUGHNESS = 0.95;
	METALLIC = 0.0;
	float f = smoothstep(fog_begin, fog_end, length(VERTEX)) * fog_most;
	float tone = 1.0 + (UV2.y - 0.5) * 2.0 * tone_spread;
	ALBEDO = own * tone * (1.0 - f);
	SPECULAR = 0.1 * (1.0 - f);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ALBEDO *= fallback_light;
#endif
	EMISSION = fog_color * tone * f;
}
