extends "res://maps/krucze/etap37/forest.gd"
var distant:ShaderMaterial

func _draw(i:int,tier:int,shadow:bool)->void:
	if tier==2 and not distant:
		near_mesh=near_mesh.duplicate()
		var mesh:Mesh=near_mesh[-1].duplicate()
		distant=mesh.surface_get_material(0).duplicate()
		distant.shader=preload("res://maps/krucze/etap40/crown.gdshader")
		distant.set_shader_parameter("silhouettes",preload("res://maps/krucze/etap37/meshes/crowns.res"))
		mesh.surface_set_material(0,distant)
		near_mesh[-1]=mesh
	super._draw(i,tier,shadow)
