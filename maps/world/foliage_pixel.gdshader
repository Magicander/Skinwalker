shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled, world_vertex_coords;

// Grass keeps its slightly pixelated look.
#define FOLIAGE_FILTER filter_nearest_mipmap
#include "res://maps/world/foliage.gdshaderinc"
