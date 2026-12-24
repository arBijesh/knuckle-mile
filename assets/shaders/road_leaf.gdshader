shader_type spatial;
// Leaves modelled as geometry: fully opaque, which the graphics chip hides and sorts far more cheaply.
render_mode cull_disabled, specular_schlick_ggx;
#include "res://assets/shaders/road_leaf.gdshaderinc"
