// The calm look of a photo surface (#811): one muted tone with small differences, joints a little darker, dirt in few tone steps close to
// each other. The surface's own recipe still says WHERE dirt is; this only says how loud it is. Off (calm_on = 0) unless a place sets it.
uniform float calm_on = 0.0;          // 0 = off (the loud photo look), 1 = calm
uniform float calm_tone = 1.0;      // the surface's one tone, against the mean of its clean picture
uniform float calm_spread = 0.35;   // how much of the picture's lighter spots stays (brick against brick)
uniform float calm_joint = 0.35;    // how much of its darker spots stays (joints, pits)
uniform float calm_dirt = 0.5;      // the heaviest dirt, against the mean of the dirtiest picture (1 = as dark as that)
uniform float calm_steps = 5.0;     // tone steps from clean to the heaviest dirt; hard pixels, no gradient

// Tones are mixed as the eye sees them (square root of light), or the pale bricks would win.
vec3 calm_base(vec3 c, vec3 mean) {
	vec3 m = sqrt(mean);
	vec3 d = sqrt(c) - m;
	vec3 t = (m + d * (dot(d, vec3(0.299, 0.587, 0.114)) > 0.0 ? calm_spread : calm_joint)) * calm_tone;
	return t * t;
}

// dirt 0..1 (below 0 = paler), colour = the dirtiest picture's mean / the clean one's, g = grain that breaks up the edges of the steps
vec3 calm_dirty(vec3 c, float dirt, vec3 colour, float g) {
	float t = floor(clamp(dirt, -1.0, 1.0) * calm_steps + g + 0.5) / calm_steps;
	return c * max(vec3(1.0) - (vec3(1.0) - colour) * t * calm_dirt, vec3(0.0));
}
