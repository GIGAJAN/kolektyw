// The brick walls of the goods shed (#714): like wall_shared_photo.gdshader, but the walls are the flat faces of the old model. Their openings
// (windows with arches, gates) are cut by the see-through parts of the old painted pictures, so the model's windows and doors still fit.
shader_type spatial;
#define SHARED
#define CUT
#include "wall_photo.gdshaderinc"
