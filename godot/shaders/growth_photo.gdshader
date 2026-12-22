// Dead growth of depot 6 from photos (#713): bushes, weeds, grass and leaf sprays as see-through cards, trunks and branches with real bark.
// One material for all of it, so a whole cell of growth is one draw call. UV2.x: 0 = card (UV = place in growth_cards.png), 1 = birch,
// 2 = black locust (UV = metres round and along the limb, UV2.y = seed). The foot of a trunk is dark, wet and mossy. Hard cut edges, no
// blending; pictures only hold palette colours. Meshes: depot6_trees.gd, depot6_graveyard_growth.gd. Pictures: tools/bake_photo_old.py.
shader_type spatial;
render_mode cull_disabled;

const float TEXELS = 64.0;

uniform sampler2D cards : source_color, filter_nearest_mipmap, repeat_disable;
uniform sampler2D bark : source_color, filter_nearest_mipmap, repeat_disable;  // left half birch, right half locust, 4 x 8 m each
uniform sampler2D masks : filter_linear_mipmap, repeat_enable;
uniform float cut = 0.4;
uniform float wet_m = 0.75;        // how high the dark foot of a birch reaches

varying float high;

void vertex() {
	high = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	if (UV2.x < 0.5) {
		vec4 c = texture(cards, UV);
		ALBEDO = c.rgb;
		ALPHA = c.a;
	} else {
		vec2 dx = dFdx(UV) * TEXELS;
		vec2 dy = dFdy(UV) * TEXELS;
		float lod = clamp(floor(log2(max(max(length(dx), length(dy)) * 0.8, 1.0)) + 0.5), 0.0, 4.0);
		float cell = exp2(lod);
		vec2 px = (floor((UV + vec2(UV2.y * 3.0, UV2.y * 7.0)) * TEXELS / cell) + 0.5) * cell;
		float s = textureLod(masks, px / 190.0, 0.0).r;
		bool dark = UV2.x > 1.5 || high < wet_m * (0.3 + 1.1 * s);
		vec2 t = vec2(mod(px.x, 256.0) + (dark ? 256.0 : 0.0), mod(px.y, 512.0));
		ALBEDO = textureLod(bark, t / 512.0, lod).rgb;
		ALPHA = 1.0;
	}
	ALPHA_SCISSOR_THRESHOLD = cut;
	ROUGHNESS = 0.95;
	METALLIC = 0.0;
	SPECULAR = 0.12;
}
