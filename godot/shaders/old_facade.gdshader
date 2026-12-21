// old_facade (#616): the inner walls of the old warehouse (warehouse.glb exported them as one baked PICTURE per wall). The picture is now
// ONLY a cut-out mask: its alpha cuts the window holes and the gate arch. Every colour comes from the procedural wall of the whole
// building, the same code as shaders/wall_wear.gdshader (shaders/wall_wear_body.gdshaderinc): brick (kind 0) or limewash flaking off the
// brick (kind 1), damp and dirt from the ground, soot under the top, rain runs, corner dirt, cracks, the place character map.
// The frame comes from the instance uniforms (obj_lo_seed / obj_hi_tag) and UV2, set by scripts/depot6/depot6_old_models.gd; the numbers
// are copied from the wall_wear material named in data/wear_materials.json DEPOT6 "oldFacadeKind" (Depot6OldModels._facade_material).
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
#define WALL_WEAR_MASK
#include "res://shaders/wall_wear_body.gdshaderinc"
