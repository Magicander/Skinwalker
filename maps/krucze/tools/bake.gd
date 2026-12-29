extends SceneTree
## Offline Terrain3D 1.1. Use --headless --script .../bake.gd -- --stage2 for roads.
## The separate --bake flag rebuilds and replaces the original stage 1 regions.
## The PNG is strictly for visual comparison. All positions below use atlas metres.

const ROOT := "res://maps/krucze/"
const REF := "res://krucze_ref/"
const LIBRARY := "res://Environment/ForestAssetLibrary/Terrain3D/ForestTerrainTextures.tres"
const WIDTH := 1001
const HALF := 500
const WATER := 6.0
const SIDE := 256
const RANGE := 3  # Six regions across, 268 m of terrain beyond the play area.
const SHORE_RECT := Rect2i(462, 197, 410, 451)
const LAYERS := ["T0_ForestFloor", "T1_Moss", "T2_Grass", "T3_DarkSoil",
	"T4_Mud", "T5_Granite", "T6_MossyStone", "T7_Snow"]
enum { FLOOR_LITTER, MOSS, GRASS, SOIL, MUD, GRANITE, STONE }

var atlas: Dictionary
var heights: PackedFloat32Array
var wet: PackedByteArray
var distance: PackedFloat32Array
var bog: Vector4
var campsite: Vector2
var macro := _noise(281, 0.012, 4)
var patches := _noise(421, 0.044, 3)
var grain := _noise(509, 0.16, 2)


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if "--stage2" in args:
		if "--bake" in args or not _read_atlas():
			printerr("Choose only --stage2 and check the atlas.")
			quit(1)
			return
		_shore_distance()
		call_deferred("_stage2")
		return
	if not "--bake" in args:
		printerr("No files written. Use -- --stage2 for roads or -- --bake to replace stage 1.")
		quit(1)
		return
	if not _read_atlas():
		printerr("Invalid Krucze input. Expected a 1001 x 1001 raster with metre spacing.")
		quit(1)
		return
	var started := Time.get_ticks_msec()
	_shore_distance()
	_shape_ground()
	_grade_passes()
	_report_routes()
	if not _save_library() or not _save_water():
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ROOT + "terrain"))
	var field := _extend()
	for rz in range(-RANGE, RANGE):
		for rx in range(-RANGE, RANGE):
			if not _save_region(Vector2i(rx, rz), field):
				quit(1)
				return
	print("Krucze baked in %.2f s" % ((Time.get_ticks_msec() - started) / 1000.0))
	quit()


func _noise(seed_value: int, frequency: float, octaves: int) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = frequency
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = octaves
	return noise


func _read_atlas() -> bool:
	atlas = JSON.parse_string(FileAccess.get_file_as_string(REF + "atlas_01.json"))
	heights = FileAccess.get_file_as_bytes(REF + "height.f32").to_float32_array()
	wet = FileAccess.get_file_as_bytes(REF + "lake.u8")
	if atlas.get("origin") != "NW" or atlas.get("size_m") != 1000 or atlas.get("step_m") != 5:
		return false
	if heights.size() != WIDTH * WIDTH or wet.size() != heights.size():
		return false
	var count := 0
	for z in WIDTH:
		for x in WIDTH:
			var i := z * WIDTH + x
			if not is_finite(heights[i]) or wet[i] > 1:
				return false
			if wet[i]:
				if heights[i] != WATER or not SHORE_RECT.has_point(Vector2i(x, z)):
					return false
				count += 1
			if x % 5 == 0 and z % 5 == 0:
				if absf(heights[i] - atlas.heights_zx[z / 5][x / 5]) > 0.0051:
					return false
				if wet[i] != atlas.water_zx[z / 5][x / 5]:
					return false
	var b: Array = atlas.bog
	bog = Vector4(b[0], b[1], b[2], b[3])
	var camp: Array = atlas.locations[0]
	campsite = Vector2(camp[0], camp[1])
	print("Lake samples: ", count)
	return count > 0 and campsite == Vector2(365, 634)


func _shore_distance() -> void:
	# Two chamfer sweeps. The waterline lies halfway between opposite samples.
	distance.resize(wet.size())
	distance.fill(2000.0)
	for step in [1, -1]:
		var start := 1 if step > 0 else WIDTH - 2
		var stop := WIDTH - 1 if step > 0 else 0
		for z in range(start, stop, step):
			for x in range(start, stop, step):
				var i: int = z * WIDTH + x
				var left: int = i - step
				var above: int = i - WIDTH * step
				if wet[i] != wet[left] or wet[i] != wet[above]:
					distance[i] = 0.5
				else:
					var d := minf(distance[left], distance[above]) + 1.0
					if wet[i] != wet[above - 1] or wet[i] != wet[above + 1]:
						d = minf(d, 0.7071)
					else:
						d = minf(d, minf(distance[above - 1], distance[above + 1]) + 1.4142)
					distance[i] = minf(d, distance[i])
	# Sub-metre shoreline reconstruction without flipping any cell's land/water sign.
	var signed := distance.duplicate()
	for i in signed.size():
		if not wet[i]:
			signed[i] = -signed[i]
	for z in range(SHORE_RECT.position.y, SHORE_RECT.end.y):
		for x in range(SHORE_RECT.position.x, SHORE_RECT.end.x):
			var i := z * WIDTH + x
			if distance[i] > 4:
				continue
			var sum := signed[i] * 4.0
			sum += 2.0 * (signed[i-1] + signed[i+1] + signed[i-WIDTH] + signed[i+WIDTH])
			sum += signed[i-WIDTH-1] + signed[i-WIDTH+1] + signed[i+WIDTH-1] + signed[i+WIDTH+1]
			distance[i] = maxf(0.10, sum / 16.0 * (1 if wet[i] else -1))


func _marsh(x: float, z: float, noise: float) -> float:
	var r := Vector2((x - bog.x) / bog.z, (z - bog.y) / bog.w).length()
	return 1.0 - smoothstep(0.38, 1.15, r + 0.38 * noise)


func _shape_ground() -> void:
	var source := heights.duplicate()
	var level := source[int(campsite.y) * WIDTH + int(campsite.x)]
	for z in range(1, WIDTH - 1):
		for x in range(1, WIDTH - 1):
			var i := z * WIDTH + x
			var d := distance[i]
			var n := macro.get_noise_2d(x, z)
			if wet[i]:
				var basin := maxf(0, d - 4.0)
				var depth := 0.105 * minf(d, 4.0)
				depth += (6.6 + 0.8 * n) * (1.0 - exp(-basin * 0.035))
				heights[i] = WATER - depth
				continue
			var h := source[i]
			# Remove isolated curvature spikes, leaving the long ridge profile intact.
			var mean := (source[i-1] + source[i+1] + source[i-WIDTH] + source[i+WIDTH]) * 0.25
			h = lerpf(h, mean, smoothstep(0.009, 0.095, absf(h - mean)) * 0.75)
			var slope := Vector2(source[i+1] - source[i-1], source[i+WIDTH] - source[i-WIDTH]).length() * 0.5
			var p := patches.get_noise_2d(x, z)
			var rock := smoothstep(0.30, 0.85, slope)
			h += rock * (p * 0.26 + grain.get_noise_2d(x, z) * 0.085)
			var peat := _marsh(x, z, n)
			h -= peat * (0.37 * smoothstep(-0.02, 0.42, p) - 0.11 * n)
			# A narrow damp lip on dry samples, no raster expansion of the lake.
			h = lerpf(WATER + minf(0.22, 0.105 * d), h, smoothstep(0.35, 3.8, d))
			h = maxf(h, WATER + 0.035)
			var r := Vector2(x, z).distance_to(campsite)
			heights[i] = lerpf(level, h, smoothstep(4.5, 10.5, r))
	# Keep the atlas survey marks at their measured elevations.
	for loc in atlas.locations:
		var i := int(loc[1]) * WIDTH + int(loc[0])
		heights[i] = source[i]


func _slope(x: int, z: int) -> float:
	var i := clampi(z, 1, WIDTH - 2) * WIDTH + clampi(x, 1, WIDTH - 2)
	return Vector2(heights[i+1] - heights[i-1], heights[i+WIDTH] - heights[i-WIDTH]).length() * 0.5


func _grade_passes() -> void:
	# Local, round shoulders around steep traverses. No texture follows a polyline.
	var weight := PackedFloat32Array()
	weight.resize(heights.size())
	for route in atlas.roads + atlas.trails:
		for k in range(1, route.size()):
			var a := Vector2(route[k-1][0], route[k-1][1])
			var b := Vector2(route[k][0], route[k][1])
			var steps := ceili(a.distance_to(b) / 2.0)
			for j in steps + 1:
				var pos := Vector2i(a.lerp(b, float(j) / steps).round())
				var factor := smoothstep(0.635, 0.9, _slope(pos.x, pos.y))
				if factor < 0.01:
					continue
				for z in range(maxi(0, pos.y - 24), mini(WIDTH, pos.y + 25)):
					for x in range(maxi(0, pos.x - 24), mini(WIDTH, pos.x + 25)):
						var d := Vector2i(x, z).distance_to(pos)
						var i := z * WIDTH + x
						weight[i] = maxf(weight[i], factor * (1.0 - smoothstep(5, 24, d)))
	var source := heights.duplicate()
	for i in weight.size():
		if weight[i] == 0 or distance[i] < 15:
			continue
		var sum := 0.0
		var total := 0.0
		for dz in range(-18, 19, 3):
			for dx in range(-18, 19, 3):
				var w := exp(-(dx * dx + dz * dz) / 210.0)
				var x := clampi(i % WIDTH + dx, 0, WIDTH - 1)
				var z := clampi(i / WIDTH + dz, 0, WIDTH - 1)
				sum += source[z * WIDTH + x] * w
				total += w
		heights[i] = lerpf(source[i], sum / total, weight[i] * 0.94)


func _report_routes() -> void:
	for route in atlas.roads + atlas.trails:
		var peak := 0.0
		var where := Vector2i.ZERO
		for k in range(1, route.size()):
			var a := Vector2(route[k-1][0], route[k-1][1])
			var b := Vector2(route[k][0], route[k][1])
			var steps := ceili(a.distance_to(b) * 2)
			for j in steps + 1:
				var pos := Vector2i(a.lerp(b, float(j) / steps).round())
				var slope := rad_to_deg(atan(_slope(pos.x, pos.y)))
				if slope > peak:
					peak = slope
					where = pos
		print("Route ", route[0], " max slope: %.2f degrees at " % peak, where)

func _save_library() -> bool:
	var assets: Terrain3DAssets = load(LIBRARY).duplicate(true)
	var scales := [0.20, 0.30, 0.23, 0.16, 0.24, 0.12, 0.16, 0.13]
	var tints := ["727873", "959372", "ede4f6", "716358", "c6c1ae", "93948b", "efe9d4", "ffffff"]
	var layers := assets.get_texture_list()
	if layers.size() != LAYERS.size():
		return false
	for layer in layers:
		var id := int(layer.id)
		if layer.name != LAYERS[id]:
			push_error("Unexpected ground texture: " + layer.name)
			return false
		layer.albedo_color = Color.from_string(tints[id], Color.WHITE)
		layer.uv_scale = scales[id]
		layer.detiling_rotation = 0.23 if id == GRANITE else 0.44
		layer.detiling_shift = 0.38
		layer.roughness = 0.32 if id == MUD else 0.55
	return ResourceSaver.save(assets, ROOT + "ground.tres") == OK


func _save_water() -> bool:
	# Two channels aligned with raster texel centres. R = depth / 8, G = signed coast.
	var field := Image.create(SHORE_RECT.size.x, SHORE_RECT.size.y, false, Image.FORMAT_RG8)
	for z in field.get_height():
		for x in field.get_width():
			var i := (z + SHORE_RECT.position.y) * WIDTH + x + SHORE_RECT.position.x
			var d := distance[i] if wet[i] else -distance[i]
			field.set_pixel(x, z, Color(maxf(0, WATER - heights[i]) / 8.0, clampf(0.5 + d / 16.0, 0, 1), 0))
	if ResourceSaver.save(ImageTexture.create_from_image(field), ROOT + "shore.res", ResourceSaver.FLAG_COMPRESS) != OK:
		return false
	var ripples := _noise(914, 0.047, 4).get_seamless_image(256, 256)
	ripples.bump_map_to_normal_map(4.0)
	ripples.generate_mipmaps(true)
	return ResourceSaver.save(ImageTexture.create_from_image(ripples), ROOT + "ripples.res", ResourceSaver.FLAG_COMPRESS) == OK


func _extend() -> PackedFloat32Array:
	# One guard sample around all regions for seam-free slope normals.
	var extent := SIDE * RANGE
	var stride := extent * 2 + 2
	var result := PackedFloat32Array()
	result.resize(stride * stride)
	for row in stride:
		var z := row - extent - 1 + HALF
		var sz := clampi(z, 0, WIDTH - 1)
		for col in stride:
			var x := col - extent - 1 + HALF
			var sx := clampi(x, 0, WIDTH - 1)
			var h := heights[sz * WIDTH + sx]
			if sx != x or sz != z:
				var delta := Vector2(x - sx, z - sz)
				var d := delta.length()
				var inner := heights[(sz - signi(z - sz)) * WIDTH + sx - signi(x - sx)]
				var relief := macro.get_noise_2d(x * 0.41, z * 0.41)
				var hill := 33.0 + 32.0 * relief + 4.0 * macro.get_noise_2d(x * 1.5, z * 1.5)
				# Continue the border derivative, then transition to an independent
				# low-frequency landform instead of extending each column into a rib.
				var tangent := (h - inner) * 7.0 * (1.0 - exp(-d / 7.0))
				var blur := clampi(roundi(d * 0.23), 1, 24)
				var edge := h
				for offset in [-blur, -blur / 2, blur / 2, blur]:
					var u := clampi(sx + offset, 0, WIDTH - 1) if sx == x else sx
					var v := clampi(sz + offset, 0, WIDTH - 1) if sz == z else sz
					edge += heights[v * WIDTH + u]
				var w := smoothstep(0, 65, d)
				h = lerpf(h + tangent, edge * 0.2 + 9.0 * macro.get_noise_2d(x, z), w)
				h = lerpf(h, hill, smoothstep(0, 141 + 39 * relief, d))
				h = lerpf(h, 18.0, smoothstep(632, 762, maxi(absi(x - HALF), absi(z - HALF))))
			result[row * stride + col] = h
	return result


func _save_region(location: Vector2i, field: PackedFloat32Array) -> bool:
	var elevation := PackedFloat32Array()
	var control := PackedInt32Array()
	elevation.resize(SIDE * SIDE)
	control.resize(SIDE * SIDE)
	var colors := Image.create(SIDE, SIDE, false, Image.FORMAT_RGBA8)
	var stride := SIDE * RANGE * 2 + 2
	for row in SIDE:
		var z := location.y * SIDE + row + HALF
		for col in SIDE:
			var x := location.x * SIDE + col + HALF
			var i := row * SIDE + col
			var j := (z - HALF + SIDE * RANGE + 1) * stride + x - HALF + SIDE * RANGE + 1
			var h := field[j]
			elevation[i] = h
			var slope := Vector2(field[j+1] - field[j-1], field[j+stride] - field[j-stride]).length() * 0.5
			var n := macro.get_noise_2d(x, z)
			var p := patches.get_noise_2d(x, z)
			var fine := grain.get_noise_2d(x, z)
			var height_factor := smoothstep(47.0, 132.0, h)
			var marsh := _marsh(x, z, n)
			var coast := 0.0
			if x >= 0 and x < WIDTH and z >= 0 and z < WIDTH:
				var cell := z * WIDTH + x
				coast = 1.0 if wet[cell] else 1.0 - smoothstep(0, maxf(2.0, 6.1 + 5.2 * n + 3.8 * p + 1.25 * fine), distance[cell])
			var moisture := maxf(coast, marsh * clampf(0.56 + 0.73 * p + 0.29 * n, 0, 1))
			var exposure := slope + 0.14 * height_factor + n * 0.12 + p * 0.13 + fine * 0.07
			var stone := smoothstep(0.33, 0.87, exposure)
			var base := GRASS
			var overlay := FLOOR_LITTER
			var mix_weight := clampf(0.36 + n * 0.52 + p * 0.41 + fine * 0.23, 0.0, 1.0)
			if coast > 0.0:
				var strand := clampf(0.55 + 0.48 * n + 0.36 * p + 0.35 * fine, 0.12, 0.97)
				if coast > 0.69:
					base = SOIL
					overlay = MUD
					mix_weight = strand * smoothstep(0.69, 1.0, coast)
				else:
					overlay = SOIL
					mix_weight = smoothstep(0, 0.69, coast)
			elif marsh > 0.1:
				if moisture > 0.28:
					base = MOSS
					overlay = MUD
					mix_weight = smoothstep(0.28, 0.94, moisture + 0.08 * fine)
				else:
					overlay = MOSS
					mix_weight = smoothstep(0.04, 0.28, moisture)
			elif stone > 0.1:
				overlay = STONE
				mix_weight = smoothstep(0.1, 0.87, stone)
				if stone >= 0.87:
					base = STONE
					overlay = GRANITE
					mix_weight = smoothstep(0.7, 1.18, exposure + 0.08 * height_factor)
			elif n + 0.55 * p > 0.48:
				base = FLOOR_LITTER
				overlay = SOIL
				mix_weight = 0.64 * smoothstep(0.48, 0.90, n + 0.55 * p + fine * 0.14)
			# Fade into the first library layer, also used by Terrain3D beyond its regions.
			var fringe := smoothstep(580, 748, maxi(absi(x - HALF), absi(z - HALF)) + 36 * n)
			if fringe > 0:
				if overlay != FLOOR_LITTER:
					base = GRASS
					overlay = FLOOR_LITTER
				mix_weight = lerpf(mix_weight, 1.0, fringe)
			control[i] = (Terrain3DUtil.enc_base(base) | Terrain3DUtil.enc_overlay(overlay)
				| Terrain3DUtil.enc_blend(roundi(255.0 * mix_weight)))
			# Soften hollows and catch more sky light on exposed crests.
			var curvature := 0.0
			if x >= -240 and x < WIDTH + 240 and z >= -240 and z < WIDTH + 240:
				curvature = h - (field[j-17] + field[j+17] + field[j-17*stride] + field[j+17*stride]) * 0.25
			var tone := clampf(0.91 + 0.155 * n + 0.075 * p + 0.045 * fine - 0.08 * moisture + clampf(curvature * 0.049, -0.115, 0.085), 0.55, 1)
			var warmth := clampf(0.05 + 0.12 * n + 0.04 * height_factor, 0, 0.18) * (1.0 - stone)
			var tint := Color(tone, tone * (1 - warmth * 0.84), tone * (1 - warmth * 0.80), 0.5 - moisture * 0.21)
			colors.set_pixel(col, row, tint.lerp(Color(1, 1, 1, 0.5), fringe))
	var region := Terrain3DRegion.new()
	region.region_size = SIDE
	region.location = location
	region.vertex_spacing = 1
	region.height_map = Image.create_from_data(SIDE, SIDE, false, Image.FORMAT_RF, elevation.to_byte_array())
	region.control_map = Image.create_from_data(SIDE, SIDE, false, Image.FORMAT_RF, control.to_byte_array())
	colors.generate_mipmaps()
	region.color_map = colors
	region.sanitize_maps()
	region.calc_height_range()
	region.modified = true
	var file := ROOT + "terrain/" + Terrain3DUtil.location_to_filename(location)
	return region.save(file, false, Terrain3D.COMPRESS_NONE) == OK

func _stage2() -> void:
	var second = load(ROOT + "tools/stage2.gd").new()
	quit(0 if second.run(self) else 1)
