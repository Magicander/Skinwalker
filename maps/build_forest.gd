@tool
extends Node3D
## Builds a Terrain3D forest. Heavy GLBs are GPU-instanced (MultiMesh) at runtime.

const MAP_SIZE := 256
const ORIGIN := Vector3(-128, 0, -128)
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
const CLEARING := Vector2(128.0, 128.0)
const CLEARING_R := 14.0
const TERRAIN_VERSION := 5
const POND := Vector2(150.0, 104.0)
const POND_R := 10.0
const POND_DEPTH := 0.9
const IMPOSTORS := "res://Environment/ForestAssetLibrary/Trees/NorwaySpruce/impostors/"

const Poisson := preload("res://maps/world/poisson.gd")
const Impostor := preload("res://maps/world/impostor.gd")
const DayNight := preload("res://maps/world/day_night.gd")
const PondScript := preload("res://maps/world/pond.gd")
const FlowerCards := preload("res://maps/world/flower_cards.gd")
const SheepScript := preload("res://maps/world/sheep.gd")

# Flower meadow north-west of the camper, ~48 m away.
const FLOWERS := Vector2(92.0, 160.0)
const FLOWERS_R := 10.0

const NO_REFLECTION_LAYER := 1 << 1
const REFLECTION_ONLY_LAYER := 1 << 2

# Closest allowed distance between two plants (Poisson disk radius).
const GRASS_SPACING := 0.36
const BUSH_SPACING := 2.7

# near: full detail up to here. fade_begin..fade_end: plants dissolve, trees turn into impostors.
const TREE := {"cell": 12.0, "near": 17.0, "far_lod": 0.4, "fade_begin": 22.0, "fade_end": 30.0, "impostor": true, "scissor": 0.5, "backlight": Color(0.24, 0.32, 0.13), "sss": 0.1, "up_normal": 0.25}
const SAPLING := {"cell": 20.0, "near": 0.0, "fade_begin": 26.0, "fade_end": 34.0, "scissor": 0.5, "backlight": Color(0.24, 0.32, 0.13), "sss": 0.1, "up_normal": 0.25}
const BUSH := {"cell": 12.0, "near": 14.0, "far_lod": 0.3, "fade_begin": 26.0, "fade_end": 34.0, "scissor": 0.45, "backlight": Color(0.26, 0.31, 0.13), "sss": 0.2, "up_normal": 0.3, "wind": 0.012, "tint": Color(0.27, 0.36, 0.17), "tint_amount": 0.55, "brightness": 0.85}
const GRASS := {"cell": 8.0, "near": 0.0, "fade_begin": 22.0, "fade_end": 32.0, "backlight": Color(0.42, 0.50, 0.20), "sss": 0.3, "up_normal": 0.75, "wind": 0.09, "pixel": true, "tint": Color(0.33, 0.41, 0.18), "tint_amount": 0.88}
const FLOWER := {"cell": 8.0, "near": 0.0, "fade_begin": 26.0, "fade_end": 40.0, "backlight": Color(0.45, 0.38, 0.18), "sss": 0.28, "up_normal": 0.25, "wind": 0.05, "tint_amount": 0.0, "brightness": 1.08, "scissor": 0.32}

@export var built := false
@export var map_span := 128
@export var terrain_version := 1

@export_group("Dzień i noc")
## Minutes from the start of the game to sunset.
@export_range(1.0, 120.0) var day_minutes := 30.0
@export_range(1.0, 120.0) var night_minutes := 15.0
## Time of day shown in the editor: 0 sunrise, 0.5 noon, 1 sunset, 1.5 midnight.
@export_range(0.0, 2.0, 0.01) var preview_time := 0.2:
	set(value):
		preview_time = value
		if Engine.is_editor_hint() and is_inside_tree() and has_node("DayNight"):
			get_node("DayNight").jump_to(value)

const T_FLOOR := 0
const T_MOSS := 1
const T_GRASS := 2
const T_SOIL := 3
const T_MUD := 4
const T_ROCK := 6

var _path_distance := PackedFloat32Array()
var _shadow_materials: Array[ShaderMaterial] = []
var _file_env: Environment
var _live_env: Environment


## The sky is built at start, so the scene file keeps only its small original environment.
func _notification(what: int) -> void:
	if _live_env == null:
		return
	var world := get_node_or_null("WorldEnvironment") as WorldEnvironment
	if world == null:
		return
	if what == NOTIFICATION_EDITOR_PRE_SAVE:
		world.environment = _file_env
	elif what == NOTIFICATION_EDITOR_POST_SAVE:
		world.environment = _live_env


func _ready() -> void:
	if Engine.is_editor_hint():
		call_deferred("_show_in_editor")
		return
	if not built:
		_build()
		built = true
		_save()
	var terrain := get_node_or_null("Terrain3D") as Terrain3D
	if terrain:
		_grow_world(terrain)
		_spawn_walker(terrain)
		_spawn_ambience()


func _show_in_editor() -> void:
	if not Engine.is_editor_hint():
		return
	var terrain := get_node_or_null("Terrain3D") as Terrain3D
	if terrain == null:
		return
	_grow_world(terrain)
	_place_editor_marker("Polana", ORIGIN + Vector3(CLEARING.x, 0.0, CLEARING.y))
	_place_editor_marker("Start", ORIGIN + Vector3(CLEARING.x, 0.0, CLEARING.y + 8.0))
	_place_editor_marker("PolanaKwiatow", ORIGIN + Vector3(FLOWERS.x, 0.0, FLOWERS.y))
	print("[forest] editor preview ready")


## Everything the game and the editor preview share.
func _grow_world(terrain: Terrain3D) -> void:
	var fresh := _ensure_terrain(terrain)
	_dress_ground(terrain)
	if fresh:
		_scatter_ground_props(terrain)
		terrain.data.save_directory(DATA_DIR)
	_scatter_trees(terrain)
	_prepare_campsite(terrain)
	_scatter_grass(terrain)
	_scatter_bushes(terrain)
	_scatter_clearing(terrain)
	_scatter_flowers(terrain)
	_spawn_camper(terrain)
	_collect_blocks(terrain)
	_spawn_sheep(terrain)
	_spawn_sky_and_water(terrain)


func _ensure_terrain(terrain: Terrain3D) -> bool:
	if map_span == MAP_SIZE and terrain_version == TERRAIN_VERSION:
		return false
	_clear_generated()
	terrain.data.import_images([_height_image(), null, null], ORIGIN, 0.0, 1.0)
	map_span = MAP_SIZE
	terrain_version = TERRAIN_VERSION
	if Engine.is_editor_hint():
		var editor := Engine.get_singleton("EditorInterface")
		if editor:
			editor.mark_scene_as_unsaved()
	print("[forest] terrain rebuilt, size ", MAP_SIZE, " version ", TERRAIN_VERSION)
	return true


func _clear_generated() -> void:
	for child_name in [
		"Spruce6m", "Spruce7m", "Spruce14m", "Spruce27m", "SpruceSapling",
		"GrassReeds", "GrassClumps", "PhotoBushes", "PineBushA", "PineBushB", "PineBushC",
		"ClearingGrass", "ClearingBushes", "ClearingPines", "Camper", "Polana", "Start",
		"Pond", "DayNight", "Moon", "Mist", "Flowers", "Sheep", "PolanaKwiatow",
	]:
		var node := get_node_or_null(child_name)
		if node:
			node.free()


func _place_editor_marker(marker_name: String, pos: Vector3) -> void:
	if get_node_or_null(marker_name) != null:
		return
	var marker := Marker3D.new()
	marker.name = marker_name
	add_child(marker)
	marker.owner = self
	var terrain := get_node_or_null("Terrain3D") as Terrain3D
	if terrain:
		var h := terrain.data.get_height(pos)
		if not is_nan(h):
			pos.y = h + 0.2
	marker.global_position = pos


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
	_dress_ground(terrain)
	_scatter_ground_props(terrain)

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
	_dig_pond(img, detail)
	_flatten_meadow(img)
	return img


func _flatten_meadow(img: Image) -> void:
	var target := img.get_pixelv(Vector2i(FLOWERS)).r
	var reach := int(FLOWERS_R + 8.0)
	for y in range(int(FLOWERS.y) - reach, int(FLOWERS.y) + reach + 1):
		for x in range(int(FLOWERS.x) - reach, int(FLOWERS.x) + reach + 1):
			var d := Vector2(x, y).distance_to(FLOWERS)
			var t := 1.0 - smoothstep(FLOWERS_R * 0.35, FLOWERS_R + 6.0, d)
			if t <= 0.0:
				continue
			var h := img.get_pixel(x, y).r
			img.set_pixel(x, y, Color(lerpf(h, target, t * t), 0, 0, 1))


## A basin with an uneven shore. The rim is lifted where needed, so water never spills over.
func _dig_pond(img: Image, detail: FastNoiseLite) -> void:
	var water := img.get_pixelv(Vector2i(POND)).r - 0.25
	var reach := int(POND_R + 10.0)
	for y in range(int(POND.y) - reach, int(POND.y) + reach + 1):
		for x in range(int(POND.x) - reach, int(POND.x) + reach + 1):
			var h := img.get_pixel(x, y).r
			var d := Vector2(x, y).distance_to(POND) + detail.get_noise_2d(x * 2.0, y * 2.0) * 2.6
			var rim := lerpf(maxf(h, water + 0.22), h, smoothstep(POND_R + 4.0, POND_R + 9.0, d))
			var bed := water - POND_DEPTH * (1.0 - smoothstep(POND_R * 0.45, POND_R, d))
			h = lerpf(bed, rim, smoothstep(POND_R - 1.0, POND_R + 2.5, d))
			img.set_pixel(x, y, Color(h, 0, 0, 1))
	img.set_pixelv(Vector2i(POND), Color(water - POND_DEPTH, 0, 0, 1))


## Texture splatting. Every metre of ground stores two textures and a blend weight;
## the terrain shader mixes them by weight and by the height stored in each texture.
func _dress_ground(terrain: Terrain3D) -> void:
	_measure_path()
	var moss := FastNoiseLite.new()
	moss.seed = 57
	moss.frequency = 0.035
	moss.fractal_octaves = 3
	var litter := FastNoiseLite.new()
	litter.seed = 91
	litter.frequency = 0.05
	var rough := FastNoiseLite.new()
	rough.seed = 13
	rough.frequency = 0.23
	var data := terrain.data
	for z in MAP_SIZE:
		for x in MAP_SIZE:
			var spot := Vector2(x, z)
			var pos := ORIGIN + Vector3(x, 0, z)
			var jag := rough.get_noise_2d(x, z)
			var path := _path_distance[z * MAP_SIZE + x] + jag * 0.9
			var shore := spot.distance_to(POND) - POND_R + jag * 1.2
			var base := T_GRASS
			var over := T_MOSS
			var blend := 0.0
			var wet := Color.WHITE
			var rough_mod := 1.0
			if shore < 3.4:
				# Pond bed and wet shore, fading into grass.
				over = T_MUD
				blend = 1.0 - smoothstep(0.6, 3.4, shore)
				var dry := smoothstep(-0.5, 3.4, shore)
				wet = Color(0.40, 0.42, 0.40).lerp(Color.WHITE, dry)
				rough_mod = lerpf(0.45, 1.0, smoothstep(0.0, 2.0, shore))
			elif spot.distance_to(FLOWERS) < FLOWERS_R + 2.4:
				var md := spot.distance_to(FLOWERS)
				base = T_GRASS
				over = T_MOSS
				blend = 0.12 * (1.0 - smoothstep(FLOWERS_R * 0.4, FLOWERS_R + 2.0, md))
				wet = Color(0.88, 0.96, 0.62).lerp(Color.WHITE, smoothstep(FLOWERS_R, FLOWERS_R + 2.4, md))
			elif path < 4.2:
				wet = Color(0.70, 0.74, 0.72).lerp(Color.WHITE, smoothstep(1.0, 4.2, path))
				# Trodden mud in the middle, needle litter in it, grass creeping in from the sides.
				if path < 1.5:
					base = T_MUD
					over = T_FLOOR
					blend = clampf(0.1 + jag * 0.6, 0.0, 0.35)
				else:
					over = T_MUD
					blend = 1.0 - smoothstep(1.4, 4.2, path)
			else:
				# Grass stays the main texture; moss and needle litter only break it up.
				var m := smoothstep(0.08, 0.5, moss.get_noise_2d(x, z))
				var l := smoothstep(0.12, 0.5, litter.get_noise_2d(x, z))
				if spot.distance_to(CLEARING) < CLEARING_R:
					l = 0.0
				if l > m:
					over = T_FLOOR
					blend = l * 0.5
				else:
					blend = m * 0.55
				# Moss and litter are bright textures; keep them from shining through the grass.
				wet = Color(0.80, 0.84, 0.76).lerp(Color(0.40, 0.46, 0.36), clampf(blend * 2.0, 0.0, 1.0))
			data.set_control_base_id(pos, base)
			data.set_control_overlay_id(pos, over)
			data.set_control_blend(pos, blend)
			data.set_color(pos, wet)
			data.set_roughness(pos, rough_mod)
	data.update_maps(Terrain3DRegion.TYPE_CONTROL, true, false)
	data.update_maps(Terrain3DRegion.TYPE_COLOR, true, true)
	if terrain.assets:
		for tex in terrain.assets.get_texture_list():
			if tex != null and int(tex.id) == T_GRASS:
				tex.uv_scale = 0.055
				tex.detiling_rotation = 0.45
				tex.detiling_shift = 0.32


## Distance from every metre of the map to the middle of the path.
## Only the south-west trail is kept; the other side of the clearing is grass.
func _measure_path() -> void:
	_path_distance.resize(MAP_SIZE * MAP_SIZE)
	_path_distance.fill(99.0)
	var from := Vector2(36, 44)
	var to := Vector2(208, 200)
	var steps := 360
	var reach := 7
	for i in steps:
		var t := float(i) / float(steps - 1)
		# The old trail ran through the clearing and out the far side.
		# Keep the approach to the camper, drop everything past the middle.
		if t > 0.48:
			continue
		var p := from.lerp(to, t)
		p.x += sin(t * TAU) * 8.0
		if p.distance_to(CLEARING) < CLEARING_R:
			continue
		for z in range(maxi(int(p.y) - reach, 0), mini(int(p.y) + reach + 1, MAP_SIZE)):
			for x in range(maxi(int(p.x) - reach, 0), mini(int(p.x) + reach + 1, MAP_SIZE)):
				var d := Vector2(x, z).distance_to(p)
				var at := z * MAP_SIZE + x
				if d < _path_distance[at]:
					_path_distance[at] = d


## True where a plant may not grow. `room` is how far it keeps from the path and the water.
func _blocked(x: float, z: float, room: float) -> bool:
	if x < 3.0 or z < 3.0 or x > MAP_SIZE - 4.0 or z > MAP_SIZE - 4.0:
		return true
	if _path_distance[int(z) * MAP_SIZE + int(x)] < room:
		return true
	return Vector2(x, z).distance_to(POND) < POND_R + room - 1.0


## Open strip between the clearing and the pond, so the water is visible from the start.
func _in_view_lane(x: float, z: float) -> bool:
	var spot := Vector2(x, z)
	return spot.distance_to(Geometry2D.get_closest_point_to_segment(spot, CLEARING, POND)) < 6.0


func _spread(rng: RandomNumberGenerator, x: float, z: float, low: float, high: float, terrain: Terrain3D) -> Transform3D:
	var pos := _ground(terrain, x, z)
	return Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(low, high)), pos)


func _scatter_ground_props(terrain: Terrain3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var lists: Array[Array] = []
	for mesh_id in 8:
		terrain.instancer.clear_by_mesh(mesh_id)
		var list: Array[Transform3D] = []
		lists.append(list)
	# id, share, smallest, largest: ferns, shrubs, moss, rocks, stumps.
	var mix := [[0, 0.20, 0.85, 1.35], [7, 0.20, 0.85, 1.35], [1, 0.09, 0.9, 1.5], [6, 0.08, 0.9, 1.5], [2, 0.06, 0.9, 1.5], [3, 0.22, 0.8, 1.4], [4, 0.10, 0.7, 1.4], [5, 0.05, 0.8, 1.2]]
	for spot in Poisson.tile(MAP_SIZE, 7.0, 404):
		if _blocked(spot.x, spot.y, 3.0) or spot.distance_to(CLEARING) < CLEARING_R or spot.distance_to(FLOWERS) < FLOWERS_R:
			continue
		var pick := rng.randf()
		for m in mix:
			pick -= m[1]
			if pick <= 0.0:
				lists[m[0]].append(_spread(rng, spot.x, spot.y, m[2], m[3], terrain))
				break
	for mesh_id in 8:
		terrain.instancer.add_transforms(mesh_id, lists[mesh_id])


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
			var d := dens.get_noise_2d(x, z)
			if d < -0.5 and rng.randf() < 0.45:
				continue
			if rng.randf() < 0.04:
				continue
			var px := x + rng.randf_range(-1.6, 1.6)
			var pz := z + rng.randf_range(-1.6, 1.6)
			_place_tree(terrain, rng, px, pz, d, t6, t7, t14)
			if d > 0.08:
				_place_tree(terrain, rng, px + rng.randf_range(-2.4, 2.4), pz + rng.randf_range(-2.4, 2.4), d, t6, t7, t14)

	for g in 48:
		var gx := rng.randf_range(10, MAP_SIZE - 10)
		var gz := rng.randf_range(10, MAP_SIZE - 10)
		for k in rng.randi_range(6, 10):
			_place_tree(terrain, rng, gx + rng.randf_range(-3.8, 3.8), gz + rng.randf_range(-3.8, 3.8), 0.45, t6, t7, t14)

	for z in range(8, MAP_SIZE - 8, 5):
		for x in range(8, MAP_SIZE - 8, 5):
			if rng.randf() < 0.18:
				continue
			var px := x + rng.randf_range(-1.5, 1.5)
			var pz := z + rng.randf_range(-1.5, 1.5)
			if _tree_allowed(px, pz):
				t7.append(_spread(rng, px, pz, 0.9, 1.12, terrain))

	t27.append(Transform3D(Basis(Vector3.UP, 0.4), _ground(terrain, CLEARING.x - 36.0, CLEARING.y - 28.0)))

	for i in 160:
		var px := rng.randf_range(8, MAP_SIZE - 8)
		var pz := rng.randf_range(8, MAP_SIZE - 8)
		if _tree_allowed(px, pz):
			sapling.append(_spread(rng, px, pz, 0.85, 1.2, terrain))

	_add_multimesh("Spruce6m", SPRUCE_SRC + "spruce_6m_juvenile.glb", t6, -1.0, PackedStringArray(), TREE)
	_add_multimesh("Spruce7m", SPRUCE_SRC + "spruce_7m_forest.glb", t7, -1.0, PackedStringArray(), TREE)
	_add_multimesh("Spruce14m", SPRUCE_SRC + "spruce_14m_damaged.glb", t14, -1.0, PackedStringArray(), TREE)
	_add_multimesh("Spruce27m", SPRUCE_SRC + "spruce_27m_old.glb", t27, -1.0, PackedStringArray(), TREE)
	_add_multimesh("SpruceSapling", SPRUCE_SRC + "spruce_maxwell_sapling.glb", sapling, -1.0, PackedStringArray(), SAPLING)
	print("[forest] spruce6=%d spruce7=%d spruce14=%d spruce27=%d sapling=%d" % [
		t6.size(), t7.size(), t14.size(), t27.size(), sapling.size()
	])


func _tree_allowed(px: float, pz: float) -> bool:
	if px < 5 or pz < 5 or px > MAP_SIZE - 6 or pz > MAP_SIZE - 6:
		return false
	if Vector2(px, pz).distance_to(CLEARING) < CLEARING_R:
		return false
	if Vector2(px, pz).distance_to(FLOWERS) < FLOWERS_R + 1.5:
		return false
	return not _blocked(px, pz, 3.2) and not _in_view_lane(px, pz)


func _place_tree(terrain: Terrain3D, rng: RandomNumberGenerator, px: float, pz: float, density: float, t6: Array, t7: Array, t14: Array) -> void:
	if not _tree_allowed(px, pz):
		return
	var xf := _spread(rng, px, pz, 0.88, 1.12, terrain)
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
	# One seamless Poisson tile repeated over the map: even, dense and random at once.
	var tile_size := 32.0
	var spots := Poisson.tile(tile_size, GRASS_SPACING, 21)
	for tz in int(MAP_SIZE / tile_size):
		for tx in int(MAP_SIZE / tile_size):
			var corner := Vector2(tx, tz) * tile_size
			for spot in spots:
				var p := corner + spot
				if _blocked(p.x, p.y, 1.5) or _under_camper(p.x, p.y):
					continue
				if p.distance_to(FLOWERS) < FLOWERS_R:
					if rng.randf() < 0.55:
						continue
					reeds.append(_spread(rng, p.x, p.y, 0.55, 0.85, terrain))
					continue
				reeds.append(_spread(rng, p.x, p.y, 0.85, 1.45, terrain))
				if rng.randf() < 0.07:
					clumps.append(_spread(rng, p.x, p.y, 0.85, 1.25, terrain))
	_add_multimesh("GrassReeds", GRASS_REEDS, reeds, 0.62, PackedStringArray(), GRASS)
	_add_multimesh("GrassClumps", GRASS_CLUMPS, clumps, 0.48, PackedStringArray(["Grass1"]), GRASS)
	print("[forest] grass reeds=%d clumps=%d, spacing %.2f m" % [reeds.size(), clumps.size(), GRASS_SPACING])


## All bushes share one Poisson set, so different kinds never grow into each other.
func _scatter_bushes(terrain: Terrain3D) -> void:
	if get_node_or_null("PhotoBushes") != null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	var thick := FastNoiseLite.new()
	thick.seed = 65
	thick.frequency = 0.04
	var photo: Array[Transform3D] = []
	var pines: Array[Array] = []
	for i in 3:
		var list: Array[Transform3D] = []
		pines.append(list)
	for spot in Poisson.tile(MAP_SIZE, BUSH_SPACING, 33):
		if _blocked(spot.x, spot.y, 2.8) or spot.distance_to(CLEARING) < CLEARING_R or spot.distance_to(FLOWERS) < FLOWERS_R:
			continue
		if _in_view_lane(spot.x, spot.y) and rng.randf() < 0.75:
			continue
		if rng.randf() > 0.82 + thick.get_noise_2d(spot.x, spot.y) * 0.8:
			continue
		if rng.randf() < 0.23:
			photo.append(_spread(rng, spot.x, spot.y, 0.75, 1.35, terrain))
		else:
			pines[rng.randi() % 3].append(_spread(rng, spot.x, spot.y, 0.8, 1.4, terrain))
	_add_multimesh("PhotoBushes", BUSH_GLB, photo, 1.35, PackedStringArray(), BUSH)
	_add_multimesh("PineBushA", PINE_BUSH, pines[0], 1.15, PackedStringArray(["Plane001"]), BUSH)
	_add_multimesh("PineBushB", PINE_BUSH, pines[1], 1.25, PackedStringArray(["Plane009"]), BUSH)
	_add_multimesh("PineBushC", PINE_BUSH, pines[2], 1.05, PackedStringArray(["Plane019"]), BUSH)
	print("[forest] bushes photo=%d pine=%d, spacing %.1f m" % [photo.size(), pines[0].size() + pines[1].size() + pines[2].size(), BUSH_SPACING])


func _add_multimesh(node_name: String, glb_path: String, xforms: Array, target_h: float, name_filter: PackedStringArray, look: Dictionary) -> void:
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
	var cell: float = look.cell
	var chunks := _split_into_chunks(xforms, cell)
	# Whole chunk stays until its farthest plant has faded out in the shader.
	var vis_end: float = look.fade_end + cell * 0.72
	for mi in src.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		if str(mi.name).contains("Base"):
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
		_dress_plant(mi.mesh, look)
		var mesh_fix := _mesh_fix(src, mi, target_h)
		for chunk in chunks:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.mesh = mi.mesh
			var list: Array = chunk.list
			mm.instance_count = list.size()
			for i in list.size():
				var placed: Transform3D = list[i]
				mm.set_instance_transform(i, Transform3D(placed.basis, placed.origin - chunk.center) * mesh_fix)
				mm.set_instance_custom_data(i, Color(placed.origin.y, 0.0, 0.0, 0.0))
			# Close chunks keep full detail, farther ones use the simplified mesh.
			if look.near > 0.0:
				_add_chunk(holder, mm, chunk.center, look, 0.0, look.near, 1.15)
				_add_chunk(holder, mm, chunk.center, look, look.near, vis_end, look.far_lod)
			else:
				_add_chunk(holder, mm, chunk.center, look, 0.0, vis_end, 1.0)
	if look.has("impostor"):
		_add_impostors(holder, src, glb_path, xforms, look)
	src.queue_free()


func _add_chunk(holder: Node3D, mm: MultiMesh, center: Vector3, _look: Dictionary, from: float, to: float, lod: float) -> void:
	var mmi := MultiMeshInstance3D.new()
	mmi.position = center
	mmi.multimesh = mm
	mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.layers = NO_REFLECTION_LAYER
	mmi.extra_cull_margin = 0.5
	mmi.lod_bias = lod
	mmi.visibility_range_begin = from
	mmi.visibility_range_end = to
	mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	holder.add_child(mmi)


func _split_into_chunks(xforms: Array, cell: float) -> Array[Dictionary]:
	var cells: Dictionary = {}
	for xf in xforms:
		var key := Vector2i(int(floor(xf.origin.x / cell)), int(floor(xf.origin.z / cell)))
		if not cells.has(key):
			cells[key] = []
		(cells[key] as Array).append(xf)
	var out: Array[Dictionary] = []
	for key in cells:
		var center := Vector3.ZERO
		for xf in cells[key]:
			center += (xf as Transform3D).origin
		out.append({"center": center / float(cells[key].size()), "list": cells[key]})
	return out


## Distant trees, tree shadows and trees in the pond reflection: one quad per tree.
func _add_impostors(holder: Node3D, src: Node3D, glb_path: String, xforms: Array, look: Dictionary) -> void:
	var tex_path := IMPOSTORS + glb_path.get_file().get_basename() + ".png"
	if not ResourceLoader.exists(tex_path):
		push_warning("Missing tree impostor %s" % tex_path)
		return
	var rect := Impostor.bounds(src)
	var quad := QuadMesh.new()
	quad.size = rect.size
	quad.center_offset = Vector3(0.0, rect.get_center().y, 0.0)
	var tex: Texture2D = load(tex_path)
	var chunks := _split_into_chunks(xforms, 32.0)
	for role in ["Far", "Shadow", "Mirror"]:
		if role == "Mirror" and Engine.is_editor_hint():
			continue
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://maps/world/world_shader.gd").fetch("res://maps/world/impostor.gdshader")
		mat.set_shader_parameter("albedo_tex", tex)
		if role == "Far":
			mat.set_shader_parameter("fade_begin", look.fade_begin)
			mat.set_shader_parameter("fade_end", look.fade_end)
		elif role == "Shadow":
			mat.set_shader_parameter("shadow_caster", true)
			_shadow_materials.append(mat)
		for chunk in chunks:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = quad
			mm.instance_count = chunk.list.size()
			for i in chunk.list.size():
				var placed: Transform3D = chunk.list[i]
				mm.set_instance_transform(i, Transform3D(placed.basis, placed.origin - chunk.center))
			var mmi := MultiMeshInstance3D.new()
			mmi.name = role
			mmi.position = chunk.center
			mmi.multimesh = mm
			mmi.material_override = mat
			mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			mmi.extra_cull_margin = rect.size.x
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if role == "Shadow" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi.layers = REFLECTION_ONLY_LAYER if role == "Mirror" else NO_REFLECTION_LAYER
			holder.add_child(mmi, true)


func _dress_plant(mesh: Mesh, look: Dictionary) -> void:
	for i in mesh.get_surface_count():
		var mat := mesh.surface_get_material(i)
		if not (mat is BaseMaterial3D):
			continue
		var base := mat as BaseMaterial3D
		# Leaves, needles and grass have see-through textures; bark and twigs do not.
		var leafy := base.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
		var next := ShaderMaterial.new()
		next.shader = preload("res://maps/world/world_shader.gd").fetch("res://maps/world/foliage_pixel.gdshader" if look.get("pixel", false) else "res://maps/world/foliage.gdshader")
		next.set_shader_parameter("albedo_tex", base.albedo_texture)
		if base.normal_enabled and base.normal_texture:
			next.set_shader_parameter("normal_tex", base.normal_texture)
		next.set_shader_parameter("fade_begin", look.fade_begin)
		next.set_shader_parameter("fade_end", look.fade_end)
		next.set_shader_parameter("wind", look.get("wind", 0.0))
		next.set_shader_parameter("up_normal", look.get("up_normal", 0.0))
		if leafy:
			next.set_shader_parameter("scissor", look.get("scissor", 0.35))
			next.set_shader_parameter("backlight", look.backlight)
			next.set_shader_parameter("sss", look.sss)
			next.set_shader_parameter("brightness", look.get("brightness", 1.0))
			next.set_shader_parameter("tint", look.get("tint", Color.WHITE))
			next.set_shader_parameter("tint_amount", look.get("tint_amount", 0.0))
		mesh.surface_set_material(i, next)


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


func _scatter_clearing(terrain: Terrain3D) -> void:
	if get_node_or_null("ClearingGrass") != null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 72
	var reeds: Array[Transform3D] = []
	for spot in Poisson.tile(CLEARING_R * 2.0, GRASS_SPACING, 72):
		var p := CLEARING - Vector2.ONE * CLEARING_R + spot
		if p.distance_to(CLEARING) < CLEARING_R - 0.6 and not _under_camper(p.x, p.y):
			reeds.append(_spread(rng, p.x, p.y, 0.9, 1.35, terrain))
	_add_multimesh("ClearingGrass", GRASS_REEDS, reeds, 0.7, PackedStringArray(), GRASS)
	var photo: Array[Transform3D] = []
	var pines: Array[Transform3D] = []
	for i in 8:
		var ang := TAU * float(i) / 8.0 + 0.3
		var radius := rng.randf_range(8.2, 10.4)
		var xf := _spread(rng, CLEARING.x + cos(ang) * radius, CLEARING.y + sin(ang) * radius, 0.85, 1.2, terrain)
		if i % 2 == 0:
			photo.append(xf)
		else:
			pines.append(xf)
	_add_multimesh("ClearingBushes", BUSH_GLB, photo, 1.25, PackedStringArray(), BUSH)
	_add_multimesh("ClearingPines", PINE_BUSH, pines, 1.1, PackedStringArray(["Plane001"]), BUSH)
	print("[forest] clearing grass=%d bushes=%d" % [reeds.size(), photo.size() + pines.size()])


func _spawn_sky_and_water(terrain: Terrain3D) -> void:
	if get_node_or_null("DayNight") != null:
		return
	var sun := get_node_or_null("Sun") as DirectionalLight3D
	var world := get_node_or_null("WorldEnvironment") as WorldEnvironment
	if sun == null or world == null:
		push_warning("[forest] Sun or WorldEnvironment is missing")
		return
	var clouds := FastNoiseLite.new()
	clouds.seed = 5
	clouds.frequency = 0.012
	clouds.fractal_octaves = 5
	var noise_img := clouds.get_seamless_image(512, 512)
	noise_img.generate_mipmaps()
	var noise := ImageTexture.create_from_image(noise_img)
	var height_img := Image.create(MAP_SIZE, MAP_SIZE, false, Image.FORMAT_RF)
	for z in MAP_SIZE:
		for x in MAP_SIZE:
			height_img.set_pixel(x, z, Color(terrain.data.get_height(ORIGIN + Vector3(x, 0, z)), 0, 0))

	var pond: MeshInstance3D = PondScript.new()
	pond.name = "Pond"
	add_child(pond)
	var water := _ground(terrain, POND.x, POND.y) + Vector3(0.0, POND_DEPTH, 0.0)
	pond.global_position = water
	pond.setup((POND_R + 5.0) * 2.0, noise)

	var day: Node = DayNight.new()
	day.name = "DayNight"
	day.day_minutes = day_minutes
	day.night_minutes = night_minutes
	day.pond = pond
	day.shadow_materials = _shadow_materials
	add_child(day)
	if Engine.is_editor_hint():
		day.phase = preview_time
		_file_env = world.environment
	day.setup(self, sun, world, noise, ImageTexture.create_from_image(height_img), ORIGIN, MAP_SIZE, water, POND_R)
	if Engine.is_editor_hint():
		_live_env = world.environment
	print("[forest] day %.0f min, night %.0f min, pond at %s" % [day_minutes, night_minutes, water])


func _scatter_flowers(terrain: Terrain3D) -> void:
	if get_node_or_null("Flowers") != null:
		return
	var cards: Array[ArrayMesh] = FlowerCards.meshes(GRASS_REEDS)
	if cards.is_empty():
		push_warning("[forest] no flower cards in %s" % GRASS_REEDS)
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 88
	var lists: Array[Array] = []
	for i in cards.size():
		var bucket: Array[Transform3D] = []
		lists.append(bucket)
	for spot in Poisson.tile(FLOWERS_R * 2.2, 0.42, 88):
		var p := FLOWERS - Vector2.ONE * FLOWERS_R * 1.1 + spot
		var d := p.distance_to(FLOWERS)
		if d > FLOWERS_R:
			continue
		var edge := 1.0 - smoothstep(FLOWERS_R * 0.62, FLOWERS_R, d)
		if rng.randf() > 0.35 + edge * 0.65:
			continue
		lists[rng.randi() % cards.size()].append(_spread(rng, p.x, p.y, 0.72, 1.18, terrain))
	for spot in Poisson.tile(FLOWERS_R * 1.4, 0.28, 91):
		var p := FLOWERS - Vector2.ONE * FLOWERS_R * 0.7 + spot
		if p.distance_to(FLOWERS) > FLOWERS_R * 0.68:
			continue
		if rng.randf() < 0.25:
			continue
		lists[rng.randi() % cards.size()].append(_spread(rng, p.x, p.y, 0.62, 1.05, terrain))
	var holder := Node3D.new()
	holder.name = "Flowers"
	add_child(holder)
	var total := 0
	for i in cards.size():
		if lists[i].is_empty():
			continue
		_dress_plant(cards[i], FLOWER)
		var height := cards[i].get_aabb().size.y
		var plant_scale := 0.62 / maxf(height, 0.2)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = cards[i]
		mm.instance_count = lists[i].size()
		for n in lists[i].size():
			var placed: Transform3D = lists[i][n]
			var grown := Transform3D(placed.basis.scaled(Vector3.ONE * plant_scale), placed.origin)
			mm.set_instance_transform(n, grown)
			mm.set_instance_custom_data(n, Color(placed.origin.y, 0.0, 0.0, 0.0))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mmi.layers = NO_REFLECTION_LAYER
		mmi.visibility_range_end = FLOWER.fade_end + 8.0
		holder.add_child(mmi)
		total += lists[i].size()
	print("[forest] flowers=%d kinds=%d on meadow at %s" % [total, cards.size(), ORIGIN + Vector3(FLOWERS.x, 0.0, FLOWERS.y)])


const BLOCK_CELL := 4.0
## World obstacles the sheep walks around: x, z, radius.
var _blocks: Dictionary = {}


## Trees, bushes, rocks and stumps have no physics bodies, so animals query this list.
func _collect_blocks(terrain: Terrain3D) -> void:
	_blocks.clear()
	var holders := {
		"Spruce27m": 0.72,
		"Spruce14m": 0.55,
		"Spruce7m": 0.42,
		"Spruce6m": 0.38,
		"SpruceSapling": 0.26,
		"PhotoBushes": 0.85,
		"PineBushA": 0.7,
		"PineBushB": 0.72,
		"PineBushC": 0.68,
		"ClearingBushes": 0.8,
		"ClearingPines": 0.7,
	}
	for holder_name in holders:
		_collect_holder(str(holder_name), float(holders[holder_name]))
	if terrain != null and terrain.data != null:
		var prop_r := {1: 0.55, 2: 0.55, 4: 0.6, 5: 0.48, 6: 0.55}
		for region in terrain.data.get_regions_active(false, false):
			var inst: Dictionary = region.get_instances()
			for mesh_id in prop_r:
				if not inst.has(mesh_id):
					continue
				var cells: Dictionary = inst[mesh_id]
				for cell in cells:
					for xf in _instance_xforms(cells[cell]):
						var placed := xf as Transform3D
						var origin := _instance_world(placed.origin, terrain)
						var plant_scale := placed.basis.get_scale().y
						_add_block(origin.x, origin.z, float(prop_r[mesh_id]) * maxf(plant_scale, 0.6))
	var camper := get_node_or_null("Camper") as Node3D
	if camper:
		_add_block(camper.global_position.x, camper.global_position.z, 4.2)
		var car := camper.global_position + CAMPER_AXES * (CamperModel.CAR * CamperModel.UNIT)
		_add_block(car.x, car.z, 3.4)
	print("[forest] sheep blocks=%d" % _block_count())


func _instance_xforms(bucket: Variant) -> Array:
	var out: Array = []
	if bucket is Transform3D:
		out.append(bucket)
	elif bucket is Array:
		for item in bucket:
			if item is Transform3D:
				out.append(item)
			elif item is Array:
				for xf in item:
					if xf is Transform3D:
						out.append(xf)
	return out


func _instance_world(origin: Vector3, terrain: Terrain3D) -> Vector3:
	var h := terrain.data.get_height(origin)
	if not is_nan(h) and absf(h - origin.y) < 1.5:
		return origin
	return ORIGIN + Vector3(origin.x, 0.0, origin.z)


func _collect_holder(holder_name: String, radius: float) -> void:
	var holder := get_node_or_null(holder_name)
	if holder == null:
		return
	var seen := {}
	for child in holder.get_children():
		if not (child is MultiMeshInstance3D):
			continue
		var mmi := child as MultiMeshInstance3D
		if mmi.multimesh == null or mmi.visibility_range_begin > 0.01:
			continue
		var mm := mmi.multimesh
		for i in mm.instance_count:
			var origin := (mmi.global_transform * mm.get_instance_transform(i)).origin
			var key := Vector2i(int(round(origin.x * 2.0)), int(round(origin.z * 2.0)))
			if seen.has(key):
				continue
			seen[key] = true
			var plant_scale := mm.get_instance_transform(i).basis.get_scale().y
			_add_block(origin.x, origin.z, radius * clampf(plant_scale, 0.7, 1.4))


func _add_block(x: float, z: float, radius: float) -> void:
	var key := Vector2i(int(floor(x / BLOCK_CELL)), int(floor(z / BLOCK_CELL)))
	if not _blocks.has(key):
		_blocks[key] = []
	(_blocks[key] as Array).append(Vector3(x, z, radius))


func _block_count() -> int:
	var n := 0
	for key in _blocks:
		n += (_blocks[key] as Array).size()
	return n


func point_blocked(pos: Vector3, body_radius: float) -> bool:
	var reach := int(ceil((body_radius + 1.2) / BLOCK_CELL))
	var cx := int(floor(pos.x / BLOCK_CELL))
	var cz := int(floor(pos.z / BLOCK_CELL))
	for z in range(cz - reach, cz + reach + 1):
		for x in range(cx - reach, cx + reach + 1):
			var key := Vector2i(x, z)
			if not _blocks.has(key):
				continue
			for item in _blocks[key]:
				var block: Vector3 = item
				var dx := pos.x - block.x
				var dz := pos.z - block.y
				var need := block.z + body_radius
				if dx * dx + dz * dz < need * need:
					return true
	return false


func clear_point(pos: Vector3, body_radius: float) -> Vector3:
	var out := pos
	for i in 8:
		if not point_blocked(out, body_radius):
			return out
		var push := Vector3.ZERO
		var reach := int(ceil((body_radius + 1.2) / BLOCK_CELL))
		var cx := int(floor(out.x / BLOCK_CELL))
		var cz := int(floor(out.z / BLOCK_CELL))
		for z in range(cz - reach, cz + reach + 1):
			for x in range(cx - reach, cx + reach + 1):
				var key := Vector2i(x, z)
				if not _blocks.has(key):
					continue
				for item in _blocks[key]:
					var block: Vector3 = item
					var dx := out.x - block.x
					var dz := out.z - block.y
					var need := block.z + body_radius + 0.05
					var d2 := dx * dx + dz * dz
					if d2 < need * need:
						var d := sqrt(maxf(d2, 0.0001))
						push += Vector3(dx / d, 0.0, dz / d) * (need - d)
		if push.length() < 0.001:
			push = Vector3(0.4, 0.0, 0.0)
		out += push
	return out


func _spawn_sheep(terrain: Terrain3D) -> void:
	if get_node_or_null("Sheep") != null:
		return
	var sheep: Node3D = SheepScript.new()
	sheep.name = "Sheep"
	add_child(sheep)
	var pos := _ground(terrain, FLOWERS.x, FLOWERS.y)
	if pos == Vector3.INF:
		pos = ORIGIN + Vector3(FLOWERS.x, 0.0, FLOWERS.y)
	sheep.global_position = pos
	sheep.setup(terrain, pos, FLOWERS_R - 2.0)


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
	if terrain == null or terrain.data == null:
		return
	var pad := _ground(terrain, CLEARING.x, CLEARING.y)
	if pad == Vector3.INF:
		return
	var level := pad.y
	for z in range(int(CLEARING.y) - 12, int(CLEARING.y) + 13):
		for x in range(int(CLEARING.x) - 12, int(CLEARING.x) + 13):
			var distance := _site_distance(x, z)
			if distance >= 2.7:
				continue
			var pos := _ground(terrain, x, z)
			if pos == Vector3.INF:
				continue
			terrain.data.set_height(pos, lerpf(level, pos.y, smoothstep(1.15, 2.7, distance)))
	terrain.data.update_maps()
	if terrain.collision:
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
	for mi in camper.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED


func _spawn_walker(terrain: Terrain3D) -> void:
	if get_node_or_null("Walker") != null:
		return
	var old_cam := get_node_or_null("Camera3D") as Camera3D
	if old_cam:
		old_cam.current = false
	var walker: CharacterBody3D = load("res://player/forest_walker.tscn").instantiate()
	var body: CollisionShape3D = walker.get_node_or_null("CollisionShape3D")
	if body and body.shape:
		body.shape = body.shape.duplicate()
		if body.shape is CapsuleShape3D:
			(body.shape as CapsuleShape3D).radius = 0.29
	var center := ORIGIN + Vector3(CLEARING.x, 0, CLEARING.y)
	var stand := center + CAMPER_AXES * Vector3(-7.2, 0, 1.44)
	add_child(walker)
	var h := terrain.data.get_height(stand)
	if is_nan(h):
		stand.y = 1.05
	else:
		stand.y = h + 1.05
	walker.global_position = stand
	(walker.get_node("Camera3D") as Camera3D).cull_mask = 0xFFFFF & ~REFLECTION_ONLY_LAYER
	var look := center + CAMPER_AXES * Vector3(0, stand.y, 1.44)
	walker.look_at(look, Vector3.UP)
	if has_node("Camper/Door"):
		$Camper/Door.bind_player(walker)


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
	if Engine.is_editor_hint():
		return
	var packed := PackedScene.new()
	if packed.pack(self) != OK:
		push_error("[forest] pack failed")
		return
	print("[forest] saved ", ResourceSaver.save(packed, "res://maps/forest.tscn"))
