// Pictures of whole cellar walls, floors and ceilings (#659), laid on by world position: a wall may be built of several
// boxes (piers, lintels) and still reads as one piece, and the two faces of one box can belong to two rooms.
// A face takes the picture of its direction: e = faces +x, w = -x, n = -z, s = +z, up, down. A face without a picture
// (door and window reveals) carries the nearest picture on round the edge.
// Pictures: materials/cellar/*.png, baked by tools/bake_cellar_wall.py and tools/bake_cellar_rooms.py (which also
// writes the materials).
shader_type spatial;

uniform sampler2D tex_e : source_color, filter_nearest_mipmap, repeat_disable;
uniform sampler2D tex_w : source_color, filter_nearest_mipmap, repeat_disable;
uniform sampler2D tex_n : source_color, filter_nearest_mipmap, repeat_disable;
uniform sampler2D tex_s : source_color, filter_nearest_mipmap, repeat_disable;
uniform sampler2D tex_up : source_color, filter_nearest_mipmap, repeat_disable;
uniform sampler2D tex_down : source_color, filter_nearest_mipmap, repeat_disable;
// Walls: x = world z (e, w) or x (n, s) where the wall starts on the LEFT as you look at it, y = metres into the
// picture at that spot (one picture can run round a whole room), z = the wall's plane. Size: metres the picture covers.
uniform vec3 at_e;
uniform vec2 size_e = vec2(0.0);  // 0 = no picture
uniform vec3 at_w;
uniform vec2 size_w = vec2(0.0);
uniform vec3 at_n;
uniform vec2 size_n = vec2(0.0);
uniform vec3 at_s;
uniform vec2 size_s = vec2(0.0);
uniform vec4 plan_up = vec4(0.0);    // floors and ceilings, seen as a plan: north-west corner x, z, size x, z
uniform vec4 plan_down = vec4(0.0);
uniform float roughness = 0.9;
uniform float specular = 0.2;

varying vec3 at;
varying vec3 n;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

// Metres to the right along the wall for a point (or a gradient, with left = into = 0).
float along(int side, vec3 p) {
	if (side == 0) return -p.z;
	if (side == 1) return p.z;
	if (side == 2) return -p.x;
	return p.x;
}

vec3 wall(int side, sampler2D tex, vec3 spec, vec2 size, vec3 p, vec3 dx, vec3 dy) {
	float left = (side == 1 || side == 3) ? spec.x : -spec.x;
	vec2 uv = vec2((along(side, p) - left + spec.y) / size.x, 1.0 - p.y / size.y);
	return textureGrad(tex, uv, vec2(along(side, dx), -dx.y) / size, vec2(along(side, dy), -dy.y) / size).rgb;
}

void fragment() {
	vec3 dx = dFdx(at);
	vec3 dy = dFdy(at);
	vec3 col = vec3(1.0, 0.0, 1.0);  // no picture at all: shout
	if (n.y > 0.5 && plan_up.z > 0.0) {
		col = textureGrad(tex_up, (at.xz - plan_up.xy) / plan_up.zw, dx.xz / plan_up.zw, dy.xz / plan_up.zw).rgb;
	} else if (n.y < -0.5 && plan_down.z > 0.0) {
		col = textureGrad(tex_down, (at.xz - plan_down.xy) / plan_down.zw, dx.xz / plan_down.zw, dy.xz / plan_down.zw).rgb;
	} else {
		int side = -1;
		float deep = 0.0;
		if (n.x > 0.5 && size_e.x > 0.0) side = 0;
		else if (n.x < -0.5 && size_w.x > 0.0) side = 1;
		else if (n.z < -0.5 && size_n.x > 0.0) side = 2;
		else if (n.z > 0.5 && size_s.x > 0.0) side = 3;
		if (side < 0) {
			deep = 100.0;
			// Only pictures at right angles to this face can be carried round its edge.
			if (size_e.x > 0.0 && abs(n.x) < 0.5 && at_e.z - at.x < deep) { side = 0; deep = at_e.z - at.x; }
			if (size_w.x > 0.0 && abs(n.x) < 0.5 && at.x - at_w.z < deep) { side = 1; deep = at.x - at_w.z; }
			if (size_n.x > 0.0 && abs(n.z) < 0.5 && at.z - at_n.z < deep) { side = 2; deep = at.z - at_n.z; }
			if (size_s.x > 0.0 && abs(n.z) < 0.5 && at_s.z - at.z < deep) { side = 3; deep = at_s.z - at.z; }
			vec3 inward = (side == 0 || side == 1) ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 0.0, 1.0);
			dx -= n * dot(dx, inward);
			dy -= n * dot(dy, inward);
		}
		vec3 p = at - n * max(deep, 0.0);
		if (side == 0) col = wall(0, tex_e, at_e, size_e, p, dx, dy);
		else if (side == 1) col = wall(1, tex_w, at_w, size_w, p, dx, dy);
		else if (side == 2) col = wall(2, tex_n, at_n, size_n, p, dx, dy);
		else if (side == 3) col = wall(3, tex_s, at_s, size_s, p, dx, dy);
	}
	ALBEDO = col;
	ROUGHNESS = roughness;
	SPECULAR = specular;
	METALLIC = 0.0;
}
