extends Node3D
## Neutral inspection lighting plus a second realistic forest light rig.

const LIB := "res://Environment/ForestAssetLibrary/"
const PACKED_ALB := LIB + "PackedTerrainTextures/AlbedoHeight/"
const BAKED := LIB + "Terrain3D/InstancerMeshes/"

const MATERIALS := [
	["Ground037_AlbedoHeight.png", "Forest floor"],
	["Moss001_AlbedoHeight.png", "Moss"],
	["Grass001_AlbedoHeight.png", "Grass"],
	["Ground033_AlbedoHeight.png", "Dark soil"],
	["Ground048_AlbedoHeight.png", "Mud"],
	["Rock023_AlbedoHeight.png", "Granite"],
	["Rock030_AlbedoHeight.png", "Mossy stone"],
	["Snow001_AlbedoHeight.png", "Snow"],
]


func _ready() -> void:
	_make_lights()
	_make_material_row()
	_make_model_row()


func _make_lights() -> void:
	var env := WorldEnvironment.new()
	env.name = "NeutralEnvironment"
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.18, 0.18, 0.2)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.85, 0.85, 0.9)
	e.ambient_light_energy = 0.7
	env.environment = e
	add_child(env)

	var key := DirectionalLight3D.new()
	key.name = "NeutralKey"
	key.rotation_degrees = Vector3(-42, 35, 0)
	key.light_energy = 0.85
	key.shadow_enabled = true
	add_child(key)

	var forest := DirectionalLight3D.new()
	forest.name = "ForestSun"
	forest.rotation_degrees = Vector3(-28, -50, 0)
	forest.light_color = Color(1.0, 0.93, 0.8)
	forest.light_energy = 0.0
	forest.shadow_enabled = true
	add_child(forest)

	var cam := Camera3D.new()
	cam.name = "Camera3D"
	cam.current = true
	cam.far = 200.0
	cam.look_at_from_position(Vector3(8, 4.2, 14), Vector3(8, 0.6, 0), Vector3.UP)
	add_child(cam)


func _make_material_row() -> void:
	for i in MATERIALS.size():
		var tex_path := PACKED_ALB + MATERIALS[i][0]
		var label: String = MATERIALS[i][1]
		var mesh := PlaneMesh.new()
		mesh.size = Vector2(1.6, 1.6)
		var mat := StandardMaterial3D.new()
		if ResourceLoader.exists(tex_path):
			mat.albedo_texture = load(tex_path)
		mat.roughness = 0.9
		var mi := MeshInstance3D.new()
		mi.name = "Mat_" + label.replace(" ", "")
		mi.mesh = mesh
		mi.material_override = mat
		mi.position = Vector3(i * 2.0, 0.01, -3.2)
		add_child(mi)
		var caption := Label3D.new()
		caption.text = label
		caption.font_size = 48
		caption.position = Vector3(i * 2.0, 1.05, -3.2)
		add_child(caption)


func _make_model_row() -> void:
	var curated := [
		"fern_02_a.tscn",
		"shrub_03_a.tscn",
		"shrub_02_a.tscn",
		"moss_01_a_LOD0.tscn",
		"rock_07.tscn",
		"rock_09_LOD0.tscn",
		"rock_moss_set_01_rock01.tscn",
		"rock_moss_set_02_rock08.tscn",
		"tree_stump_01.tscn",
		"tree_stump_02.tscn",
		"dry_branches_medium_01_a.tscn",
		"dead_tree_trunk.tscn",
	]
	var x := 0.0
	for fname in curated:
		var path := BAKED + fname
		if not ResourceLoader.exists(path):
			continue
		var packed: PackedScene = load(path)
		if packed == null:
			continue
		var node := packed.instantiate()
		node.position = Vector3(x, 0.0, 0.0)
		add_child(node)
		var caption := Label3D.new()
		caption.text = fname.get_basename()
		caption.font_size = 28
		caption.position = Vector3(x, 2.4, 0.6)
		add_child(caption)
		x += 3.2
	var spruce_note := Label3D.new()
	spruce_note.text = "Norway spruce: drop licensed GLBs into Trees/NorwaySpruce (see README)"
	spruce_note.font_size = 42
	spruce_note.position = Vector3(6.0, 5.0, 2.0)
	add_child(spruce_note)
