shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled, world_vertex_coords;

#define FOLIAGE_FILTER filter_linear_mipmap_anisotropic
#include "res://maps/world/foliage.gdshaderinc"
