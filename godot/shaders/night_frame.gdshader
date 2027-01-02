// The night frame of a raid (#1215): the edges of the screen get darker, the middle stays clear. It MULTIPLIES the picture
// (blend_mul) by white in the middle and towards edge_color at the edges, so no pixel can ever get brighter than without it.
// (Painted over with ordinary blending, the frame's own colour lifted black scenery into a grey-green ring.)
// Set by raid_run.gd: strength = night * nightEdge (data/raid.json), 0 = off.
shader_type canvas_item;
render_mode blend_mul, unshaded;

uniform vec3 edge_color : source_color = vec3(1.0);
uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform float clear_to : hint_range(0.0, 0.99) = 0.55;  // the clear middle, as a share of the half width and half height

void fragment() {
	float ring = clamp((length(UV - 0.5) * 2.0 - clear_to) / (1.0 - clear_to), 0.0, 1.0);
	COLOR = vec4(mix(vec3(1.0), edge_color, ring * clamp(strength, 0.0, 1.0)), 1.0);
}
