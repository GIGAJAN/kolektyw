// The open manhole (#1128): a flat disc just over the solid ground that shows a round shaft under itself. The look ray is carried on
// below the disc and met with a cylinder (analytic, no steps): the iron ledge the lid sat on, the neck's wall, a few rungs, then
// nothing. LIGHT_VERTEX moves the lighting to the wall that was hit, so the torch lights the top and loses the rest.
// Local space: the disc lies in the xz plane, y down is the depth. Numbers: data/manhole.json "shaft", set by manhole_art.gd.
shader_type spatial;
render_mode cull_back;

uniform sampler2D wall_tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform vec3 dark : source_color;
uniform float mouth = 0.318;  // radius at the frame
uniform float neck = 0.283;   // radius under the ledge
uniform float ledge = 0.03;   // how deep the ledge lies
uniform float deep = 1.2;     // black from here on
uniform float fade_from = 0.12;
uniform float fade_steps = 12.0;
uniform vec4 rungs = vec4(0.3, 0.62, -1.0, -1.0);  // depths, negative = none
uniform float rung_half = 0.14;
uniform float rung_out = 0.12;
uniform float rung_thick = 0.011;
uniform float wall_v = 0.90625;  // share of the picture's height that is wall; the iron strip is below it
uniform float iron_v = 0.957;

varying vec3 at;
varying vec3 eye;
varying mat4 to_view;

void vertex() {
	at = VERTEX;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	to_view = VIEW_MATRIX * MODEL_MATRIX;
}

// How far along the ray the inside of a round wall is.
float round_wall(vec3 o, vec3 d, float r) {
	float a = max(dot(d.xz, d.xz), 1e-7);
	float b = dot(o.xz, d.xz);
	return (-b + sqrt(max(b * b - a * (dot(o.xz, o.xz) - r * r), 0.0))) / a;
}

// Nearest hit of a box, its normal in n; -1 = missed.
float box(vec3 o, vec3 d, vec3 c, vec3 h, out vec3 n) {
	vec3 inv = 1.0 / (d + vec3(1e-6));
	vec3 t0 = (c - o) * inv - abs(inv) * h;
	vec3 t1 = (c - o) * inv + abs(inv) * h;
	float t = max(max(t0.x, t0.y), t0.z);
	n = -sign(d) * step(t0.yzx, t0.xyz) * step(t0.zxy, t0.xyz);
	return t > min(min(t1.x, t1.y), t1.z) || t < 0.0 ? -1.0 : t;
}

void fragment() {
	vec3 d = normalize(at - eye);
	d.y = min(d.y, -0.001);
	vec3 o = vec3(at.x, 0.0, at.z);
	float t = round_wall(o, d, mouth);
	float t_ledge = ledge / -d.y;
	vec3 n;
	vec2 uv;
	if (t < t_ledge) {
		vec3 p = o + d * t;  // the frame's inner side
		n = normalize(vec3(-p.x, 0.0, -p.z));
		uv = vec2(atan(p.z, p.x) / TAU * 2.0, iron_v - p.y);
	} else {
		vec3 q = o + d * t_ledge;
		if (length(q.xz) > neck) {
			t = t_ledge;
			n = vec3(0.0, 1.0, 0.0);
			uv = vec2(atan(q.z, q.x) / TAU, iron_v + (length(q.xz) - neck) * 0.5);
		} else {
			t = round_wall(o, d, neck);
			vec3 p = o + d * t;
			n = normalize(vec3(-p.x, 0.0, -p.z));
			uv = vec2(atan(p.z, p.x) / TAU, clamp(-p.y / deep, 0.0, 0.995) * wall_v);
		}
	}
	// Rungs: a bar across and the two legs that hold it in the wall
	float back = -sqrt(neck * neck - rung_half * rung_half);
	for (int i = 0; i < 4; i++) {
		if (rungs[i] < 0.0) {
			continue;
		}
		for (int k = 0; k < 3; k++) {
			float side = float(k - 1);
			vec3 c = vec3(side * rung_half, -rungs[i], k == 1 ? back + rung_out : back + rung_out * 0.5);
			vec3 h = k == 1 ? vec3(rung_half + rung_thick, rung_thick, rung_thick) : vec3(rung_thick, rung_thick, rung_out * 0.5);
			vec3 bn;
			float bt = box(o, d, c, h, bn);
			if (bt > 0.0 && bt < t) {
				t = bt;
				n = bn;
				vec3 p = o + d * t;
				uv = vec2((p.x + p.z) * 0.8 + float(i) * 0.37, iron_v + (p.y - c.y) * 0.8);
			}
		}
	}
	vec3 hit = o + d * t;
	float lod = clamp(log2(max((length(at - eye) + t) * 0.45, 1.0)), 0.0, 4.0);
	vec3 colour = textureLod(wall_tex, uv, lod).rgb;
	// Darker in a few hard steps, gone at `deep`: a PS1 shaft has no soft gradient
	float lost = clamp((-hit.y - fade_from) / (deep - fade_from), 0.0, 1.0);
	lost = ceil(lost * fade_steps) / fade_steps;
	float left = (1.0 - lost) * (1.0 - lost);
	ALBEDO = mix(dark * 0.15, colour, left);
	AO = left * 0.55;
	AO_LIGHT_AFFECT = 0.0;
	ROUGHNESS = 0.85;
	SPECULAR = 0.15 * left;
	NORMAL = normalize((to_view * vec4(n, 0.0)).xyz);
	LIGHT_VERTEX = (to_view * vec4(hit, 1.0)).xyz;
}
