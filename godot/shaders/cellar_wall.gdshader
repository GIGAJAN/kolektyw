// One picture for one whole wall of the cellar (#659), laid on by world position: the wall is built of several boxes
// (piers and lintels round the slot windows), but reads as one piece without seams or repeats.
// Picture: materials/cellar/<wall>.png, baked by tools/bake_cellar_wall.py. Material: materials/cellar/<wall>.tres.
shader_type spatial;

uniform sampler2D wall_tex : source_color, filter_nearest_mipmap, repeat_disable;
uniform vec3 origin;          // the wall's bottom left corner as you look at it, metres
uniform vec3 along;           // direction of the picture's left-to-right, unit vector
uniform vec2 size_m;          // width and height the picture covers
uniform float roughness = 0.9;
uniform float specular = 0.2;

varying vec3 at;
varying vec3 n;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 face = normalize(cross(along, vec3(0.0, 1.0, 0.0)));  // points into the room
	vec3 p = at - origin;
	// Window reveals: carry the picture on round the edge, instead of smearing its last pixel through the wall.
	p -= n * max(-dot(p, face), 0.0) * (1.0 - abs(dot(n, face)));
	ALBEDO = texture(wall_tex, vec2(dot(p, along) / size_m.x, 1.0 - p.y / size_m.y)).rgb;
	ROUGHNESS = roughness;
	SPECULAR = specular;
	METALLIC = 0.0;
}
