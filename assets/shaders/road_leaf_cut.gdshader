shader_type spatial;
// Leaves cut out of a picture.
render_mode cull_disabled, specular_schlick_ggx;
#define CUT_OUT
#include "res://assets/shaders/road_leaf.gdshaderinc"
