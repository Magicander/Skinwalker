extends Node3D
## Only the viewing range changes. The near-field sampling, terrain and physics are shared.
@export_enum("Wysokie", "Zrównoważone") var road_detail: int = 0


func _ready() -> void:
	var ranges := Vector3(25, 55, 122) if road_detail == 0 else Vector3(16, 36, 90)
	$Terrain3D.material.set_shader_param("road_ranges", ranges)
