// glass_proc (#616): dirty window glass, wired glass and glass blocks of depot 6 as WHOLE-WINDOW procedural glass. No texture at all.
// Colour and alpha per pane / block still come from the vertex colour (built in code, so broken / painted panes stay as they were).
// THE FRAME of one window (or one glazing strip of a saw roof) comes per vertex: CUSTOM0 = (frame lo.xyz world m, seed 0..1),
// CUSTOM1 = (frame hi.xyz world m, pane pitch m). Layers, all by position inside that frame, on the 40 px/m texel grid:
//   grime rising from the bottom rows and along the frame edge (ragged), soot / rain runs falling from the top (different lengths),
//   per-pane tone, wired glass (a diamond wire mesh) on some windows, a long crack through a few panes, a dirty cement / cardboard
//   repair on a few panes (clustered low, where stones fly), glass blocks: per-block tone, some cracked, some bricked in with cement.
// Numbers: data/wear_layers.json "glassProc" (uniforms, set by Depot6SteelWindows.glass_material). Alpha blend, no glow, no gloss.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_disabled, diffuse_lambert;

uniform float texels_per_m = 40.0;
uniform float grime_h = 0.55;      // mean height (m) the grime rises from the bottom, strength (0..1)
uniform float grime_str = 0.45;
uniform float edge_w = 0.12;       // dirt along the frame sides (m), strength
uniform float edge_str = 0.35;
uniform float rain_chance = 0.35;  // share of columns with a run from the top, strength, longest run (fraction of the window height)
uniform float rain_str = 0.4;
uniform float rain_len = 0.8;
uniform float tone_var = 0.14;     // per pane / block brightness swing
uniform float wired_chance = 0.3;  // share of windows with wired glass, wire strength
uniform float wired_str = 0.4;
uniform float crack_chance = 0.12; // share of panes (blocks) with a crack
uniform float patch_chance = 0.05; // share of panes (blocks) mended with cardboard / cement, clustered low
uniform float block_pitch = 0.25;  // pitch below this is a glass block band (m)
uniform vec4 soot_col : source_color = vec4(0.18, 0.16, 0.15, 1.0);
uniform vec4 damp_col : source_color = vec4(0.31, 0.35, 0.23, 1.0);
uniform vec4 card_col : source_color = vec4(0.36, 0.3, 0.22, 1.0);
uniform vec4 cement_col : source_color = vec4(0.5, 0.49, 0.46, 1.0);

varying vec3 v_lo;
varying vec3 v_hi;
varying vec3 v_wp;
varying float v_seed;
varying float v_pitch;
varying vec4 v_col;

float h21(vec2 c, float s) {
	uvec2 q = uvec2(ivec2(floor(c)) + ivec2(40000)) * uvec2(1597334677u, 3812015801u);
	uint n = (q.x ^ q.y) * 1597334677u ^ uint(s * 8191.0) * 2246822519u;
	n = (n ^ (n >> 15u)) * 2654435761u;
	return float((n ^ (n >> 13u)) & 65535u) / 65535.0;
}
float vn(vec2 p, float s) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i, s), h21(i + vec2(1, 0), s), f.x), mix(h21(i + vec2(0, 1), s), h21(i + vec2(1, 1), s), f.x), f.y);
}
float fbm(vec2 p, float s) { return vn(p, s) * 0.55 + vn(p * 2.1, s + 3.0) * 0.3 + vn(p * 4.3, s + 7.0) * 0.15; }
float q4(float m) { return floor(clamp(m, 0.0, 0.999) * 4.0) / 3.0; } // hard steps, no soft gradient

void vertex() {
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_lo = CUSTOM0.xyz;
	v_seed = CUSTOM0.w;
	v_hi = CUSTOM1.xyz;
	v_pitch = CUSTOM1.w;
	v_col = COLOR;
}

void fragment() {
	vec3 sp = floor(v_wp * texels_per_m + 0.001) / texels_per_m;       // snapped to the texel grid
	vec3 ext = max(v_hi - v_lo, vec3(0.05));
	bool along_x = ext.x >= ext.z;
	float u = (along_x ? sp.x - v_lo.x : sp.z - v_lo.z);               // metres along the window
	float len = max(along_x ? ext.x : ext.z, 0.1);
	float y = sp.y - v_lo.y;
	float hgt = ext.y;
	float sd = v_seed * 97.0;
	vec3 col = mix(pow((v_col.rgb + 0.055) / 1.055, vec3(2.4)), v_col.rgb / 12.92, step(v_col.rgb, vec3(0.04045))); // vertex colours are sRGB
	float a = v_col.a;
	float pitch = max(v_pitch, 0.05);
	bool blocks = pitch < block_pitch;
	vec2 cell = vec2(floor(u / pitch), floor(y / pitch));
	float ph = h21(cell, sd + 1.0);
	// per pane / block tone (real glass is never one tone)
	col *= 1.0 + tone_var * (2.0 * ph - 1.0);

	// grime rises from the bottom rows with a ragged edge, and creeps in from the frame sides
	float rise = grime_h * (0.5 + fbm(vec2(u * 3.0, 0.0), sd) * 1.3);
	float g = clamp(1.0 - y / max(rise, 0.1), 0.0, 1.0);
	float ed = min(u, len - u);
	float eg = clamp(1.0 - ed / edge_w, 0.0, 1.0) * (0.5 + fbm(vec2(y * 4.0, u), sd + 5.0));
	float dirt = q4(max(g * grime_str, eg * edge_str) + (vn(sp.xz * 40.0 + sp.y * 40.0, sd) - 0.5) * 0.12);
	col = mix(col, damp_col.rgb * 0.5, dirt * 0.7);
	a = mix(a, max(a, 0.8), dirt);

	// soot / rain runs falling from the top: column cells of different widths and lengths
	float cw = 0.11 + 0.1 * h21(vec2(floor(u / 0.11), 3.0), sd);
	vec2 rc = vec2(floor(u / cw), 11.0);
	if (h21(rc, sd + 9.0) < rain_chance) {
		float rl = hgt * rain_len * (0.2 + 0.8 * h21(rc, sd + 13.0));
		float down = hgt - y;
		float m = step(down, rl) * step(0.4, h21(vec2(floor(u / 0.025), 5.0), sd + rc.x)); // ragged width on the texel grid
		col = mix(col, soot_col.rgb, m * rain_str);
		a = mix(a, max(a, 0.85), m * rain_str);
	}

	// wired glass: a diamond wire mesh on some windows (only steel windows, blocks have none)
	if (!blocks && h21(vec2(floor(v_seed * 1000.0), 1.0), 3.0) < wired_chance) {
		vec2 w = vec2(u + y, u - y) / 0.0375; // 3.75 cm diamonds
		vec2 f = abs(fract(w) - 0.5);
		if (min(f.x, f.y) > 0.46) {
			col = mix(col, soot_col.rgb * 1.5, wired_str);
			a = max(a, 0.7);
		}
	}

	// a pane (block) with a crack, or mended: low panes more often (stones come from the ground)
	// mended panes (cardboard, cement) only where stones reach: near the ground, never up in the skylights
	float lowness = clamp(1.0 - y / max(hgt, 0.2), 0.0, 1.0) * clamp(1.0 - (v_wp.y - 3.0) / 3.0, 0.0, 1.0);
	float pc = h21(cell, sd + 21.0);
	vec2 lp = vec2(u - cell.x * pitch, y - cell.y * pitch) / pitch; // 0..1 in the pane
	if (pc < crack_chance) {
		float t = lp.x - (0.15 + 0.7 * h21(cell, sd + 22.0)) - (lp.y - 0.5) * (h21(cell, sd + 23.0) * 1.2 - 0.6) + (vn(vec2(lp.y * 5.0, cell.x), sd) - 0.5) * 0.12;
		float wdt = 0.5 * texels_per_m * pitch; // crack width of about one texel
		if (abs(t) * wdt < 0.5) { col = soot_col.rgb * 0.6; a = 0.9; }
	} else if (pc < crack_chance + patch_chance * 2.0 * lowness && !blocks) {
		// cardboard nailed over a pane: dirty, darker, uneven edge (the frame bars are drawn separately)
		float e = min(min(lp.x, 1.0 - lp.x), min(lp.y, 1.0 - lp.y));
		if (e > 0.06 + 0.06 * h21(vec2(floor(u * 40.0), 2.0), sd)) {
			col = card_col.rgb * (0.45 + 0.2 * fbm(sp.xy * 18.0 + sp.z * 18.0, sd)); // dull, dark grey-brown
			a = 1.0;
		}
	} else if (pc < crack_chance + patch_chance * 2.0 * lowness && blocks) {
		col = cement_col.rgb * (0.75 + 0.35 * vn(sp.xy * 30.0 + sp.z * 30.0, sd + 2.0)); // block replaced by cement
		a = 1.0;
	}
	// block bands: the dirt keeps going over mortar-free blocks, but gets darker where the band meets the frame
	ALBEDO = clamp(col, 0.0, 1.0);
	ALPHA = clamp(a, 0.0, 1.0);
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
	SPECULAR = 0.0;
}
