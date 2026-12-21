// Depot 6 walls as ONE building (#501, #552, #616): brick / plaster / concrete drawn entirely in the shader from the position in the world
// and the SHAPE of the object (shaders/obj_proc.gdshaderinc has the kit and the full list of functions). No texture, no tile, no repeat:
//   kind 0 brick  : bond with a row offset of its own in every course, bricks +-15 % in length, crooked courses, a header course now and
//                   then, clusters of replaced bricks, chipped corners;
//   kind 1 plaster: whitewash with flaked plates (more at the foot, the top and the corners) showing the same brick bond under it;
//   kind 2 concrete: irregular formwork panels (every panel has its own width, board height, slope) with tie holes and joints.
// On top, by the shape of the object: big lighter / darker areas along the whole length, repair patches (cement smears, faded paint),
// damp and dirt rising unevenly from the ground, soot under the eaves and above windows (CUSTOM1), wet runs under sills, rain streaks from
// the top (less in roofed places), dirt and rust at the corners, 1-2 long cracks, oil near the ground where the place map says so.
// Per-vertex frame: CUSTOM2/3 (see obj_proc.gdshaderinc), UV2 = (wall top y, building seed 0..1). `wear` scales every strength.
// Numbers: data/wear_layers.json "wallProc", written into the materials by tools/bake_js_bricks.gd (scripts/wall_proc.gd).
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/wall_wear_body.gdshaderinc"
