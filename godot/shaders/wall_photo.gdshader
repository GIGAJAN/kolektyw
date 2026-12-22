// Brick wall from our own photos, for a wall of ANY length and height (#660). Pictures: tools/bake_photo_wall.py; materials and
// numbers: scripts/wall_photo.gd, data/wall_photo.json. Two parts:
// 1. calm bricks: one 8 m picture, shuffled in strips of 6 courses (each strip starts somewhere else), so it never lines up;
// 2. wear laid out over the WHOLE wall from its own ends, top and openings: soot under the eaves, dirt and damp from the ground,
//    streaks from the top and from window sills, old sooty and rain-washed areas. Stain shapes come from photo masks read at two
//    sizes that never meet again. The wear picks, per hard pixel, one of eight pictures of the same bricks in different states:
//    so every pixel stays a palette colour and there are no soft gradients.
shader_type spatial;
#include "wall_photo.gdshaderinc"
