// Dirty panes of the depot 6 foreman's booth (#608, #648): the glass stays see-through (you watch both halls through it), grime from photos
// lies on it in hard-edged steps: caked along the lower edge and in the corners, washed off in runs. Numbers: data/gallery_photo.json "glass".
shader_type spatial;
render_mode cull_disabled, blend_mix, specular_disabled;

uniform sampler2D grime : source_color, filter_nearest_mipmap, repeat_enable;  // hall_paint_dirty.png, 8 m
uniform sampler2D masks : filter_linear_mipmap, repeat_enable;                 // wall_masks.png: R stains, G water runs, B grain
uniform vec4 pane = vec4(-68.0, 4.9, 2.5, 6.3);  // x of the first mullion, lower edge, width of a pane, upper edge
uniform float clear = 0.22;       // opacity of clean, dirty and caked glass
uniform float dirty = 0.42;
uniform float caked = 0.62;
uniform float dirt_share = 0.36;  // share of the glass that is dirty
uniform float far_calm = 1.25;

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = at.xy;
	float size = max(length(dFdx(p)), length(dFdy(p))) * 64.0 * far_calm;
	float lod = clamp(floor(log2(max(size, 1.0)) + 0.5), 0.0, 5.0);
	float cell = exp2(lod);
	vec2 w = (floor(p * 64.0 / cell) + 0.5) * cell / 64.0;
	vec2 o = w + (at.z > 72.0 ? vec2(17.0, 3.0) : vec2(0.0));
	float s = 0.6 * textureLod(masks, o / 3.7, 0.0).r + 0.4 * textureLod(masks, o.yx / 1.6 + 0.3, 0.0).r;
	float run = textureLod(masks, vec2(o.x / 2.1, o.y / 9.0), 0.0).g;
	float g = (textureLod(masks, w / 8.0, 0.0).b - 0.5) * 0.3 / cell;
	float across = fract((w.x - pane.x) / pane.z) * pane.z;
	float rim = min(min(across, pane.z - across), min((w.y - pane.y) * 0.7, pane.w - w.y));
	float d = s + exp(-rim / 0.10) * 0.42 + (run - 0.5) * 0.35 + g;
	ALBEDO = textureLod(grime, vec2(o.x, -o.y) / 8.0, lod).rgb;
	ALPHA = d > 1.0 ? caked : (d > 1.0 - dirt_share ? dirty : clear);
	ROUGHNESS = 0.9;
	METALLIC = 0.0;
}
