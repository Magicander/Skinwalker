extends Node3D
## Builds a Terrain3D forest. Heavy GLBs are GPU-instanced (MultiMesh) at runtime.

const MAP_SIZE := 128
const ORIGIN := Vector3(-64, 0, -64)
const DATA_DIR := "res://maps/forest_data"
const TEX_ASSETS := "res://Environment/ForestAssetLibrary/Terrain3D/ForestTerrainTextures.tres"
const SPRUCE_SRC := "res://Environment/ForestAssetLibrary/Trees/NorwaySpruce/source/"
const GRASS_REEDS := "res://Environment/ForestAssetLibrary/Vegetation/Grass/grass_reeds.glb"
const GRASS_CLUMPS := "res://Environment/ForestAssetLibrary/Vegetation/Grass/grass_clumps.glb"
const BUSH_GLB := "res://Environment/ForestAssetLibrary/Vegetation/Bushes/photorealistic_bush.glb"
const PINE_BUSH := "res://Environment/ForestAssetLibrary/Vegetation/Bushes/3_pine_bushes.glb"
const CAMPER := "res://props/camper/camper.tscn"
const CamperModel := preload("res://props/camper/camper.gd")
const CAMPER_YAW := 0.7
const CAMPER_AXES := Basis(Vector3.UP, CAMPER_YAW)
const INST := "res://Environment/ForestAssetLibrary/Terrain3D/InstancerMeshes/"
const CLEARING := Vector2(72.0, 82.0)
const CLEARING_R := 12.0

@export var built := false

const T_FLOOR := 0
const T_MOSS := 1
const T_GRASS := 2
const T_SOIL := 3
const T_MUD := 4
const T_ROCK := 6


func _ready() -> void:
	if not built:
		_build()
		built = true
		_save()
	var terrain := get_node_or_null("Terrain3D") as Terrain3D
	if terrain:
		_prepare_campsite(terrain)
		_dress_ground(terrain)
		_scatter_trees(terrain)
		_scatter_grass(terrain)
		_scatter_bushes(terrain)
		_scatter_pine_bushes(terrain)
		_scatter_clearing(terrain)
		_spawn_camper(terrain)
		_spawn_walker(terrain)
		_tune_perf()
		_apply_forest_fog()
		_spawn_ambience()


func _build() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DATA_DIR))

	var cam := Camera3D.new()
	cam.name = "Camera3D"
	cam.current = true
	cam.far = 280.0
	cam.look_at_from_position(Vector3(8, 2.8, 18), Vector3(-10, 4.5, -6), Vector3.UP)
	add_child(cam)
	cam.owner = self

	var terrain: Terrain3D = Terrain3D.new()
	terrain.name = "Terrain3D"
	terrain.region_size = Terrain3D.SIZE_128
	terrain.data_directory = DATA_DIR
	add_child(terrain)
	terrain.owner = self

	var mat: Terrain3DMaterial = terrain.material
	mat.world_background = Terrain3DMaterial.NONE
	mat.auto_shader_enabled = false
	terrain.assets = load(TEX_ASSETS).duplicate(true)

	_bind_mesh(terrain, 0, "Fern A", INST + "fern_02_a.tscn", 45.0, false)
	_bind_mesh(terrain, 1, "Shrub 3a", INST + "shrub_03_a.tscn", 55.0, false)
	_bind_mesh(terrain, 2, "Shrub 2a", INST + "shrub_02_a.tscn", 55.0, false)
	_bind_mesh(terrain, 3, "Moss tall", INST + "moss_01_tall_a_LOD0.tscn", 35.0, false)
	_bind_mesh(terrain, 4, "Rock", INST + "rock_07.tscn", 80.0, true)
	_bind_mesh(terrain, 5, "Stump", INST + "tree_stump_01.tscn", 70.0, true)
	_bind_mesh(terrain, 6, "Shrub 3b", INST + "shrub_03_b.tscn", 55.0, false)
	_bind_mesh(terrain, 7, "Fern C", INST + "fern_02_c.tscn", 45.0, false)

	terrain.data.import_images([_height_image(), null, null], ORIGIN, 0.0, 1.0)
	var path := _paint_ground(terrain)
	for mesh_id in 8:
		terrain.instancer.clear_by_mesh(mesh_id)
	_scatter_ground_props(terrain, path)

	terrain.collision.mode = Terrain3DCollision.FULL_GAME
	terrain.data.save_directory(DATA_DIR)
	print("[forest] rebuilt terrain + instancer props")

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-32, -52, 0)
	sun.light_color = Color(1.0, 0.94, 0.82)
	sun.light_energy = 1.12
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 70.0
	sun.shadow_opacity = 0.7
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	add_child(sun)
	sun.owner = self

	var env_node := WorldEnvironment.new()
	env_node.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.28, 0.46, 0.72)
	sky_mat.sky_horizon_color = Color(0.66, 0.74, 0.68)
	sky_mat.ground_horizon_color = Color(0.32, 0.36, 0.28)
	sky_mat.ground_bottom_color = Color(0.1, 0.12, 0.08)
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.05
	_style_forest_fog(env)
	env_node.environment = env
	add_child(env_node)
	env_node.owner = self


func _bind_mesh(terrain: Terrain3D, id: int, asset_name: String, path: String, lod0: float, shadows: bool) -> void:
	if not ResourceLoader.exists(path):
		push_warning("Missing mesh asset %s" % path)
		return
	var asset := Terrain3DMeshAsset.new()
	asset.name = asset_name
	asset.id = id
	asset.scene_file = load(path)
	asset.lod0_range = lod0
	asset.cast_shadows = RenderingServer.SHADOW_CASTING_SETTING_ON if shadows else RenderingServer.SHADOW_CASTING_SETTING_OFF
	terrain.assets.set_mesh_asset(id, asset)


func _height_image() -> Image:
	var noise := FastNoiseLite.new()
	noise.seed = 19
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.012
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 3
	var detail := FastNoiseLite.new()
	detail.seed = 41
	detail.frequency = 0.07
	var img := Image.create(MAP_SIZE, MAP_SIZE, false, Image.FORMAT_RF)
	for y in MAP_SIZE:
		for x in MAP_SIZE:
			var h := 1.2 + noise.get_noise_2d(x, y) * 2.0 + detail.get_noise_2d(x, y) * 0.12
			img.set_pixel(x, y, Color(h, 0, 0, 1))
	return img


func _paint_ground(terrain: Terrain3D) -> Dictionary:
	return _dress_ground(terrain)


func _dress_ground(terrain: Terrain3D) -> Dictionary:
	for z in MAP_SIZE:
		for x in MAP_SIZE:
			terrain.data.set_control_base_id(ORIGIN + Vector3(x, 0, z), T_GRASS)
	var path := {}
	var from := Vector2(18, 22)
	var to := Vector2(104, 100)
	for i in 90:
		var t := float(i) / 89.0
		var p := from.lerp(to, t)
		p.x += sin(t * TAU) * 8.0
		for ox in range(-3, 4):
			for oy in range(-3, 4):
				if ox * ox + oy * oy > 8:
					continue
				var cx := clampi(int(p.x) + ox, 1, MAP_SIZE - 2)
				var cz := clampi(int(p.y) + oy, 1, MAP_SIZE - 2)
				path[Vector2i(cx, cz)] = true
				terrain.data.set_control_base_id(ORIGIN + Vector3(cx, 0, cz), T_MUD)
	for z in range(int(CLEARING.y - CLEARING_R), int(CLEARING.y + CLEARING_R) + 1):
		for x in range(int(CLEARING.x - CLEARING_R), int(CLEARING.x + CLEARING_R) + 1):
			if Vector2(x, z).distance_to(CLEARING) > CLEARING_R:
				continue
			if x < 1 or z < 1 or x > MAP_SIZE - 2 or z > MAP_SIZE - 2:
				continue
			terrain.data.set_control_base_id(ORIGIN + Vector3(x, 0, z), T_GRASS)
			path.erase(Vector2i(x, z))
	if terrain.assets:
		for tex in terrain.assets.get_texture_list():
			if tex != null and int(tex.id) == T_GRASS:
				tex.uv_scale = 0.055
				tex.detiling_rotation = 0.45
				tex.detiling_shift = 0.32
	return path


func _scatter_ground_props(terrain: Terrain3D, path: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var fern_a: Array[Transform3D] = []
	var fern_c: Array[Transform3D] = []
	var shrub_a: Array[Transform3D] = []
	var shrub_b: Array[Transform3D] = []
	var shrub_2: Array[Transform3D] = []
	var moss: Array[Transform3D] = []
	var rocks: Array[Transform3D] = []
	var stumps: Array[Transform3D] = []
	for i in 70:
		var pos := _ground(terrain, rng.randf_range(8, 120), rng.randf_range(8, 120))
		if pos == Vector3.INF:
			continue
		var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.85, 1.35)), pos)
		if rng.randf() < 0.5:
			fern_a.append(xf)
		else:
			fern_c.append(xf)
	for i in 40:
		var pos := _ground(terrain, rng.randf_range(8, 120), rng.randf_range(8, 120))
		if pos == Vector3.INF:
			continue
		var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.9, 1.5)), pos)
		var r := rng.randf()
		if r < 0.38:
			shrub_a.append(xf)
		elif r < 0.7:
			shrub_b.append(xf)
		else:
			shrub_2.append(xf)
	for i in 48:
		var pos := _ground(terrain, rng.randf_range(8, 120), rng.randf_range(8, 120))
		if pos == Vector3.INF:
			continue
		moss.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.8, 1.4)), pos))
	for i in 24:
		var pos := _ground(terrain, rng.randf_range(8, 120), rng.randf_range(8, 120))
		if pos == Vector3.INF:
			continue
		rocks.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.4)), pos))
	for i in 10:
		var pos := _ground(terrain, rng.randf_range(10, 118), rng.randf_range(10, 118))
		if pos == Vector3.INF:
			continue
		stumps.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.8, 1.2)), pos))
	terrain.instancer.add_transforms(0, fern_a)
	terrain.instancer.add_transforms(1, shrub_a)
	terrain.instancer.add_transforms(2, shrub_2)
	terrain.instancer.add_transforms(3, moss)
	terrain.instancer.add_transforms(4, rocks)
	terrain.instancer.add_transforms(5, stumps)
	terrain.instancer.add_transforms(6, shrub_b)
	terrain.instancer.add_transforms(7, fern_c)


func _scatter_trees(terrain: Terrain3D) -> void:
	if get_node_or_null("Spruce6m") != null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var dens := FastNoiseLite.new()
	dens.seed = 8
	dens.frequency = 0.045
	var t6: Array[Transform3D] = []
	var t7: Array[Transform3D] = []
	var t14: Array[Transform3D] = []
	var t27: Array[Transform3D] = []
	var sapling: Array[Transform3D] = []

	for z in range(5, MAP_SIZE - 5, 4):
		for x in range(5, MAP_SIZE - 5, 4):
			if terrain.data.get_control_base_id(ORIGIN + Vector3(x, 0, z)) == T_MUD:
				continue
			if Vector2(x, z).distance_to(Vector2(80, 90)) < 8.0:
				continue
			if Vector2(x, z).distance_to(CLEARING) < CLEARING_R:
				continue
			var d := dens.get_noise_2d(x, z)
			if d < -0.5 and rng.randf() < 0.45:
				continue
			if rng.randf() < 0.04:
				continue
			var jitter := Vector2(rng.randf_range(-1.6, 1.6), rng.randf_range(-1.6, 1.6))
			var px := clampf(x + jitter.x, 5, MAP_SIZE - 6)
			var pz := clampf(z + jitter.y, 5, MAP_SIZE - 6)
			_place_tree(terrain, rng, px, pz, d, t6, t7, t14)
			if d > 0.08:
				_place_tree(terrain, rng, px + rng.randf_range(-2.4, 2.4), pz + rng.randf_range(-2.4, 2.4), d, t6, t7, t14)

	for g in 16:
		var gx := rng.randf_range(10, 118)
		var gz := rng.randf_range(10, 118)
		if Vector2(gx, gz).distance_to(Vector2(80, 90)) < 9.0:
			continue
		if Vector2(gx, gz).distance_to(CLEARING) < CLEARING_R + 2.0:
			continue
		for k in rng.randi_range(6, 10):
			var px := gx + rng.randf_range(-3.8, 3.8)
			var pz := gz + rng.randf_range(-3.8, 3.8)
			if terrain.data.get_control_base_id(ORIGIN + Vector3(int(px), 0, int(pz))) == T_MUD:
				continue
			_place_tree(terrain, rng, px, pz, 0.45, t6, t7, t14)

	for z in range(8, MAP_SIZE - 8, 5):
		for x in range(8, MAP_SIZE - 8, 5):
			if terrain.data.get_control_base_id(ORIGIN + Vector3(x, 0, z)) == T_MUD:
				continue
			if Vector2(x, z).distance_to(Vector2(80, 90)) < 8.0:
				continue
			if Vector2(x, z).distance_to(CLEARING) < CLEARING_R:
				continue
			if rng.randf() < 0.18:
				continue
			var pos7 := _ground(terrain, x + rng.randf_range(-1.5, 1.5), z + rng.randf_range(-1.5, 1.5))
			if pos7 == Vector3.INF:
				continue
			t7.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.9, 1.12)), pos7))

	var hero := _ground(terrain, 50, 62)
	if hero != Vector3.INF:
		t27.append(Transform3D(Basis(Vector3.UP, 0.4), hero))

	for i in 40:
		var px := rng.randf_range(8, 120)
		var pz := rng.randf_range(8, 120)
		if terrain.data.get_control_base_id(ORIGIN + Vector3(int(px), 0, int(pz))) == T_MUD:
			continue
		if Vector2(px, pz).distance_to(Vector2(80, 90)) < 8.0:
			continue
		if Vector2(px, pz).distance_to(CLEARING) < CLEARING_R:
			continue
		var pos := _ground(terrain, px, pz)
		if pos == Vector3.INF:
			continue
		sapling.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.85, 1.2)), pos))

	_add_multimesh("Spruce6m", SPRUCE_SRC + "spruce_6m_juvenile.glb", t6, -1.0, PackedStringArray(), true, 52.0, false, true, 24.0)
	_add_multimesh("Spruce7m", SPRUCE_SRC + "spruce_7m_forest.glb", t7, -1.0, PackedStringArray(), true, 52.0, false, true, 24.0)
	_add_multimesh("Spruce14m", SPRUCE_SRC + "spruce_14m_damaged.glb", t14, -1.0, PackedStringArray(), true, 58.0, false, true, 24.0)
	_add_multimesh("Spruce27m", SPRUCE_SRC + "spruce_27m_old.glb", t27, -1.0, PackedStringArray(), true, 70.0, false, true, 24.0)
	_add_multimesh("SpruceSapling", SPRUCE_SRC + "spruce_maxwell_sapling.glb", sapling, -1.0, PackedStringArray(), false, 36.0, false, true, 20.0)
	print("[forest] spruce6=%d spruce7=%d spruce14=%d spruce27=%d sapling=%d" % [
		t6.size(), t7.size(), t14.size(), t27.size(), sapling.size()
	])


func _place_tree(terrain: Terrain3D, rng: RandomNumberGenerator, px: float, pz: float, density: float, t6: Array, t7: Array, t14: Array) -> void:
	if px < 5 or pz < 5 or px > MAP_SIZE - 6 or pz > MAP_SIZE - 6:
		return
	if Vector2(px, pz).distance_to(CLEARING) < CLEARING_R:
		return
	var pos := _ground(terrain, px, pz)
	if pos == Vector3.INF:
		return
	var yaw := rng.randf() * TAU
	var sc := rng.randf_range(0.88, 1.12)
	var xf := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc), pos)
	var roll := rng.randf()
	if density > 0.25 and roll < 0.06:
		t14.append(xf)
	elif roll < 0.22:
		t6.append(xf)
	else:
		t7.append(xf)


func _scatter_grass(terrain: Terrain3D) -> void:
	if get_node_or_null("GrassReeds") != null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var reeds: Array[Transform3D] = []
	var clumps: Array[Transform3D] = []
	var x := 2.0
	while x < MAP_SIZE - 2.0:
		var z := 2.0
		while z < MAP_SIZE - 2.0:
			if _on_path(terrain, x, z) or _under_camper(x, z):
				z += 0.48
				continue
			var pos := _ground(terrain, x + rng.randf_range(-0.18, 0.18), z + rng.randf_range(-0.18, 0.18))
			if pos != Vector3.INF:
				reeds.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.85, 1.45)), pos))
				if rng.randf() < 0.22:
					var pos2 := _ground(terrain, x + rng.randf_range(-0.22, 0.22), z + rng.randf_range(-0.22, 0.22))
					if pos2 != Vector3.INF and not _on_path(terrain, pos2.x - ORIGIN.x, pos2.z - ORIGIN.z):
						reeds.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.2)), pos2))
				if rng.randf() < 0.08:
					clumps.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.85, 1.25)), pos))
			z += 0.48
		x += 0.48
	_add_multimesh("GrassReeds", GRASS_REEDS, reeds, 0.62, PackedStringArray(), false, 20.0, true, true, 10.0)
	_add_multimesh("GrassClumps", GRASS_CLUMPS, clumps, 0.48, PackedStringArray(["Grass1"]), false, 16.0, true, true, 10.0)
	print("[forest] grass reeds=%d clumps=%d" % [reeds.size(), clumps.size()])


func _scatter_bushes(terrain: Terrain3D) -> void:
	if get_node_or_null("PhotoBushes") != null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	var bushes: Array[Transform3D] = []
	for z in range(5, MAP_SIZE - 5, 5):
		for x in range(5, MAP_SIZE - 5, 5):
			if terrain.data.get_control_base_id(ORIGIN + Vector3(x, 0, z)) == T_MUD:
				continue
			if Vector2(x, z).distance_to(CLEARING) < CLEARING_R:
				continue
			if rng.randf() < 0.5:
				continue
			var pos := _ground(terrain, x + rng.randf_range(-1.1, 1.1), z + rng.randf_range(-1.1, 1.1))
			if pos == Vector3.INF:
				continue
			var s := rng.randf_range(0.75, 1.35)
			bushes.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), pos))
	_add_multimesh("PhotoBushes", BUSH_GLB, bushes, 1.35, PackedStringArray(), false, 34.0, false, true, 16.0)
	print("[forest] photo bushes=%d" % bushes.size())


func _scatter_pine_bushes(terrain: Terrain3D) -> void:
	if get_node_or_null("PineBushA") != null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var a: Array[Transform3D] = []
	var b: Array[Transform3D] = []
	var c: Array[Transform3D] = []
	for z in range(4, MAP_SIZE - 4, 3):
		for x in range(4, MAP_SIZE - 4, 3):
			if terrain.data.get_control_base_id(ORIGIN + Vector3(x, 0, z)) == T_MUD:
				continue
			if Vector2(x, z).distance_to(CLEARING) < CLEARING_R:
				continue
			if rng.randf() < 0.38:
				continue
			var pos := _ground(terrain, x + rng.randf_range(-0.9, 0.9), z + rng.randf_range(-0.9, 0.9))
			if pos == Vector3.INF:
				continue
			var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.8, 1.4)), pos)
			var pick := rng.randf()
			if pick < 0.34:
				a.append(xf)
			elif pick < 0.67:
				b.append(xf)
			else:
				c.append(xf)
	_add_multimesh("PineBushA", PINE_BUSH, a, 1.15, PackedStringArray(["Plane001"]), false, 34.0, false, true, 16.0)
	_add_multimesh("PineBushB", PINE_BUSH, b, 1.25, PackedStringArray(["Plane009"]), false, 34.0, false, true, 16.0)
	_add_multimesh("PineBushC", PINE_BUSH, c, 1.05, PackedStringArray(["Plane019"]), false, 34.0, false, true, 16.0)
	print("[forest] pine bushes a=%d b=%d c=%d" % [a.size(), b.size(), c.size()])


func _add_multimesh(node_name: String, glb_path: String, xforms: Array[Transform3D], target_h: float, name_filter: PackedStringArray, shadows: bool, vis_end: float, skip_base: bool, dull: bool, cell: float) -> void:
	if xforms.is_empty() or not ResourceLoader.exists(glb_path):
		push_warning("Skip mesh %s" % node_name)
		return
	var packed: PackedScene = load(glb_path)
	if packed == null:
		return
	var src: Node3D = packed.instantiate()
	add_child(src)
	src.visible = false
	var holder := Node3D.new()
	holder.name = node_name
	add_child(holder)
	for mi in src.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		if skip_base and str(mi.name).contains("Base"):
			continue
		if name_filter.size() > 0:
			var hit := false
			var mesh_n := str(mi.name)
			var parent_n := str(mi.get_parent().name)
			for token in name_filter:
				if parent_n == token or mesh_n.begins_with(token):
					hit = true
					break
			if not hit:
				continue
		var aabb: AABB = mi.mesh.get_aabb()
		if aabb.size.length() < 0.001:
			continue
		if target_h < 0.0 and aabb.get_longest_axis_size() < 0.12:
			continue
		var surface_arrays: Array = mi.mesh.surface_get_arrays(0)
		if surface_arrays[Mesh.ARRAY_INDEX] is PackedInt32Array and (surface_arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() > 120000:
			continue
		if dull:
			_kill_shine(mi.mesh)
		if node_name.begins_with("Grass"):
			_pixelate_grass(mi.mesh)
		var cells: Dictionary = {}
		for xf in xforms:
			var key := Vector2i(int(floor(xf.origin.x / cell)), int(floor(xf.origin.z / cell)))
			if not cells.has(key):
				cells[key] = []
			(cells[key] as Array).append(xf)
		var mesh_fix := _mesh_fix(src, mi, target_h)
		var mesh_name := str(mi.name).to_lower()
		var named_bark := mesh_name.contains("bark") or mesh_name.contains("trunk") or mesh_name.contains("wood")
		for key in cells:
			var chunk: Array = cells[key]
			var center := Vector3.ZERO
			for placed_xf in chunk:
				center += (placed_xf as Transform3D).origin
			center /= float(chunk.size())
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mi.mesh
			mm.instance_count = chunk.size()
			for i in chunk.size():
				var placed: Transform3D = chunk[i]
				var local := Transform3D(placed.basis, placed.origin - center)
				mm.set_instance_transform(i, local * mesh_fix)
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "%s_%s" % [mi.name, str(key)]
			mmi.position = center
			mmi.multimesh = mm
			mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			mmi.extra_cull_margin = cell * 0.35
			mmi.lod_bias = 1.15
			var shadow_this := shadows and named_bark
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow_this else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if vis_end > 0.0:
				mmi.visibility_range_begin = 0.0
				mmi.visibility_range_end = vis_end
				mmi.visibility_range_end_margin = clampf(vis_end * 0.22, 8.0, 14.0)
				mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			holder.add_child(mmi)
	src.queue_free()


func _mesh_fix(src: Node3D, mi: MeshInstance3D, target_h: float) -> Transform3D:
	var node_xf := src.global_transform.affine_inverse() * mi.global_transform
	if target_h <= 0.0:
		return node_xf
	var world_aabb: AABB = node_xf * mi.mesh.get_aabb()
	if world_aabb.size.y < 0.001:
		return node_xf
	var s := target_h / world_aabb.size.y
	var center := world_aabb.get_center()
	var pivot := Vector3(center.x, world_aabb.position.y, center.z)
	return Transform3D(Basis.from_scale(Vector3.ONE * s), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -pivot) * node_xf


func _kill_shine(mesh: Mesh) -> void:
	if mesh.has_meta(&"no_shine"):
		return
	mesh.set_meta(&"no_shine", true)
	for i in mesh.get_surface_count():
		var mat := mesh.surface_get_material(i)
		if mat == null:
			continue
		var next: Material = mat.duplicate()
		if next is BaseMaterial3D:
			var base := next as BaseMaterial3D
			base.metallic = 0.0
			base.metallic_specular = 0.0
			base.roughness = 1.0
			base.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
			base.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_DISABLED
			base.proximity_fade_enabled = false
		mesh.surface_set_material(i, next)


func _pixelate_grass(mesh: Mesh) -> void:
	if mesh.has_meta(&"pixel_grass"):
		return
	mesh.set_meta(&"pixel_grass", true)
	for i in mesh.get_surface_count():
		var mat := mesh.surface_get_material(i)
		if mat == null or not (mat is BaseMaterial3D):
			continue
		var base := mat.duplicate() as BaseMaterial3D
		base.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		mesh.surface_set_material(i, base)


func _on_path(terrain: Terrain3D, x: float, z: float) -> bool:
	for offset in [Vector2.ZERO, Vector2(0.45, 0), Vector2(-0.45, 0), Vector2(0, 0.45), Vector2(0, -0.45)]:
		if terrain.data.get_control_base_id(ORIGIN + Vector3(x + offset.x, 0.0, z + offset.y)) == T_MUD:
			return true
	return false


func _scatter_clearing(terrain: Terrain3D) -> void:
	if get_node_or_null("ClearingGrass") != null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 72
	var reeds: Array[Transform3D] = []
	var x := CLEARING.x - CLEARING_R
	while x < CLEARING.x + CLEARING_R:
		var z := CLEARING.y - CLEARING_R
		while z < CLEARING.y + CLEARING_R:
			var spot := Vector2(x, z)
			if spot.distance_to(CLEARING) < CLEARING_R - 0.6 and not _under_camper(x, z):
				var pos := _ground(terrain, x + rng.randf_range(-0.12, 0.12), z + rng.randf_range(-0.12, 0.12))
				if pos != Vector3.INF:
					reeds.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.9, 1.35)), pos))
			z += 0.36
		x += 0.36
	_add_multimesh("ClearingGrass", GRASS_REEDS, reeds, 0.7, PackedStringArray(), false, 28.0, true, true, 10.0)
	var photo: Array[Transform3D] = []
	var pines: Array[Transform3D] = []
	for i in 8:
		var ang := TAU * float(i) / 8.0 + 0.3
		var radius := rng.randf_range(8.2, 10.4)
		var px := CLEARING.x + cos(ang) * radius
		var pz := CLEARING.y + sin(ang) * radius
		var pos := _ground(terrain, px, pz)
		if pos == Vector3.INF:
			continue
		var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.85, 1.2)), pos)
		if i % 2 == 0:
			photo.append(xf)
		else:
			pines.append(xf)
	_add_multimesh("ClearingBushes", BUSH_GLB, photo, 1.25, PackedStringArray(), false, 36.0, false, true, 16.0)
	_add_multimesh("ClearingPines", PINE_BUSH, pines, 1.1, PackedStringArray(["Plane001"]), false, 32.0, false, true, 16.0)
	print("[forest] clearing grass=%d bushes=%d" % [reeds.size(), photo.size() + pines.size()])


func _site_distance(x: float, z: float) -> float:
	var local := (Vector2(x, z) - CLEARING).rotated(CAMPER_YAW)
	var trailer := (local - Vector2(-0.2, -0.3)).abs() - Vector2(1.7, 3.2)
	var car_center := Vector2(CamperModel.CAR.x, CamperModel.CAR.z) * CamperModel.UNIT
	var car := (local - car_center).rotated(CamperModel.CAR_YAW).abs() - Vector2(1.1, 2.77)
	var steps := (local - Vector2(-1.95, 1.44)).abs() - Vector2(0.55, 0.5)
	return minf(minf(maxf(trailer.x, trailer.y), maxf(car.x, car.y)), maxf(steps.x, steps.y))


func _under_camper(x: float, z: float) -> bool:
	return _site_distance(x, z) < 0.85


func _prepare_campsite(terrain: Terrain3D) -> void:
	# Level the parking area in memory only, blending into the original heightmap.
	var level := _ground(terrain, CLEARING.x, CLEARING.y).y
	for z in range(int(CLEARING.y) - 12, int(CLEARING.y) + 13):
		for x in range(int(CLEARING.x) - 12, int(CLEARING.x) + 13):
			var distance := _site_distance(x, z)
			if distance >= 2.7:
				continue
			var pos := _ground(terrain, x, z)
			terrain.data.set_height(pos, lerpf(level, pos.y, smoothstep(1.15, 2.7, distance)))
	terrain.data.update_maps()
	terrain.collision.update(Vector2i.MAX, true)


func _spawn_camper(terrain: Terrain3D) -> void:
	if get_node_or_null("Camper") != null or not ResourceLoader.exists(CAMPER):
		return
	var camper: Node3D = load(CAMPER).instantiate()
	camper.name = "Camper"
	add_child(camper)
	var pos := _ground(terrain, CLEARING.x, CLEARING.y)
	if pos == Vector3.INF:
		pos = ORIGIN + Vector3(CLEARING.x, 0.0, CLEARING.y)
	camper.rotation.y = CAMPER_YAW
	camper.global_position = pos


func _spawn_walker(terrain: Terrain3D) -> void:
	if get_node_or_null("Walker") != null:
		return
	var old_cam := get_node_or_null("Camera3D") as Camera3D
	if old_cam:
		old_cam.current = false
	var walker: CharacterBody3D = load("res://player/forest_walker.tscn").instantiate()
	# The measured doorway is 0.76 m wide. Keep height and eye level unchanged.
	var body: CollisionShape3D = walker.get_node("CollisionShape3D")
	body.shape = body.shape.duplicate()
	body.shape.radius = 0.29
	var center := ORIGIN + Vector3(CLEARING.x, 0, CLEARING.y)
	var stand := center + CAMPER_AXES * Vector3(-7.2, 0, 1.44)
	walker.position = stand
	add_child(walker)
	var h := terrain.data.get_height(stand)
	if is_nan(h):
		stand.y = 1.05
	else:
		stand.y = h + 0.05
	walker.global_position = stand
	var look := center + CAMPER_AXES * Vector3(0, stand.y, 1.44)
	walker.look_at(look, Vector3.UP)
	if has_node("Camper/Door"):
		$Camper/Door.bind_player(walker)


func _tune_perf() -> void:
	var sun := get_node_or_null("Sun") as DirectionalLight3D
	if sun:
		sun.light_color = Color(0.7, 0.76, 0.82)
		sun.light_energy = 0.46
		sun.directional_shadow_max_distance = 28.0
		sun.shadow_opacity = 0.78
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.light_volumetric_fog_energy = 0.0


func _apply_forest_fog() -> void:
	var env_node := get_node_or_null("WorldEnvironment") as WorldEnvironment
	if env_node == null or env_node.environment == null:
		return
	_style_forest_fog(env_node.environment)
	var sky_mat := env_node.environment.sky.sky_material if env_node.environment.sky else null
	if sky_mat is ProceduralSkyMaterial:
		var mat := sky_mat as ProceduralSkyMaterial
		mat.sky_top_color = Color(0.3, 0.33, 0.36)
		mat.sky_horizon_color = Color(0.5, 0.53, 0.56)
		mat.sky_curve = 0.04
		mat.ground_horizon_color = Color(0.4, 0.43, 0.44)
		mat.ground_bottom_color = Color(0.16, 0.18, 0.18)
		mat.ground_curve = 0.02
		mat.sun_angle_max = 0.0
		mat.energy_multiplier = 0.55


func _style_forest_fog(env: Environment) -> void:
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.64
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.58, 0.62, 0.64)
	env.fog_light_energy = 0.5
	env.fog_sun_scatter = 0.01
	env.fog_density = 0.01
	env.fog_aerial_perspective = 0.2
	env.fog_sky_affect = 0.7
	env.fog_height = 2.2
	env.fog_height_density = 0.5
	env.volumetric_fog_enabled = false


func _spawn_ambience() -> void:
	if get_node_or_null("ForestAmbience") != null:
		return
	if not ResourceLoader.exists("res://audio/forest_ambience.mp3"):
		push_warning("Missing forest ambience mp3")
		return
	var player := AudioStreamPlayer.new()
	player.name = "ForestAmbience"
	var stream: AudioStream = load("res://audio/forest_ambience.mp3")
	if stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
	player.stream = stream
	player.autoplay = true
	player.volume_db = -8.0
	add_child(player)
	player.play()


func _ground(terrain: Terrain3D, x: float, z: float) -> Vector3:
	var pos := ORIGIN + Vector3(x, 0, z)
	pos.y = terrain.data.get_height(pos)
	if is_nan(pos.y):
		return Vector3.INF
	return pos


func _save() -> void:
	var packed := PackedScene.new()
	if packed.pack(self) != OK:
		push_error("[forest] pack failed")
		return
	print("[forest] saved ", ResourceSaver.save(packed, "res://maps/forest.tscn"))
