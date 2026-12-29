extends SceneTree
## Run from the project root with --headless --fixed-fps 60 --script res://maps/krucze/tests/check34.gd
const LEVEL := "res://maps/krucze/jezioro_krucze.tscn"
const REF := "res://krucze_ref/"
var player: CharacterBody3D
var terrain: Terrain3D
var failures := 0


func _initialize() -> void:
	call_deferred("_test")


func _check(condition: bool, label: String) -> void:
	if not condition:
		push_error(label)
		failures += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _key(code: Key, down := true, repeat := false) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = down
	ev.echo = repeat
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _toggle() -> void:
	_key(KEY_L)
	_key(KEY_L, false)
	await _frames(1)


func _start() -> void:
	var start := Time.get_ticks_usec()
	var level: Node3D = load("res://maps/krucze/etap34/preview.tscn" if "--preview" in OS.get_cmdline_user_args() else LEVEL).instantiate()
	root.add_child(level)
	current_scene = level
	player = level.get_node("Player")
	terrain = level.get_node("Terrain3D")
	var added := Time.get_ticks_usec()
	await _frames(1)
	for i in 90:
		if player.is_on_floor():
			break
		await _frames(1)
	print("Load + add %.1f ms, first floor contact %.1f ms" % [
		(added - start) / 1000.0, (Time.get_ticks_usec() - start) / 1000.0])
	_check(player.is_on_floor() and not player.flying and not player.hud.visible, "Ground start")
	_check(terrain.collision.is_dynamic_mode() and terrain.data.get_region_count() == 36, "Terrain config")
	_check(not ResourceLoader.has_cached("res://props/camper/camper.tscn"), "Unwanted camper scene")
	var van: Node3D = level.get_node("Camper")
	_check(van.get_node("Model").scene_file_path == "res://props/camper.glb", "Wrong camper")
	_check(van.scale.is_equal_approx(Vector3.ONE) and van.get_node("Model").scale.is_equal_approx(Vector3.ONE*6.608),"Model scale")
	var dims:=[Vector3(2.6208,2.3856,5.4544),Vector3(2.2848,.8288,.8512),Vector3(.4032,.616,.9632)]
	for j in 3:
		var col:CollisionShape3D=van.get_node(["Body","Wheels","Hitch"][j])
		_check(col.scale.is_equal_approx(Vector3.ONE) and col.shape.size.is_equal_approx(dims[j]),"Box dimensions")
	var box:=AABB()
	var tires:=[Vector3.INF,Vector3.INF]
	for mi in van.get_node("Model").find_children("*","MeshInstance3D",true,false):
		var local:Transform3D=van.global_transform.affine_inverse()*mi.global_transform
		for j in mi.mesh.get_surface_count():
			for v in mi.mesh.surface_get_arrays(j)[Mesh.ARRAY_VERTEX]:
				var q:Vector3=local*v
				box=box.expand(q)
				var idx:=int(q.x>0)
				if absf(q.x)>.65 and absf(q.z+.45)<.5 and q.y<tires[idx].y:tires[idx]=q
	print("Camper extent ",box.size," tyres ",tires)
	for tip in tires:
		var pt:=van.to_global(tip)
		var below:=_ray(pt)
		print("Contact delta ",pt.y-below.position.y)
		_check(absf(pt.y-below.position.y)<.003,"Tyre geometry")
	var field=level.get_node("Forest").field
	var tint_count:=0
	for tier in ["near","mid"]:
		for i in 5:
			var model:Mesh=field.get_meta(tier)[i]
			var matched:=false
			for surface in model.get_surface_count():
				var material:=model.surface_get_material(surface) as ShaderMaterial
				if material==null or not material.shader.resource_path.ends_with("/wood.gdshader"): continue
				var tint:Vector3=material.get_shader_parameter("tint")
				_check(tint.is_equal_approx(Vector3(.656,.656,.624)),tier+" birch tint "+str(tint))
				matched=true
			if matched:tint_count+=1
	print("Birch shaded meshes ",tint_count)
	_check(tint_count==10,"Birch materials")
	for wheel in [Vector3(-0.88, 0, -0.40), Vector3(0.94, 0, -0.41), Vector3(0.06, 0, 2.56)]:
		var point := van.to_global(wheel*1.12)
		var hit := _ray(point)
		_check(not hit.is_empty() and absf(point.y - hit.position.y) < 0.003, "Camper support")
	var eye: Camera3D = player.camera
	var sight := (van.to_global(Vector3(-1.16, 1.41, 1.5)*1.12) - eye.global_position).normalized()
	_check(sight.dot(-eye.global_basis.z) > 0.92, "Door outside central view")


func _ray(point: Vector3) -> Dictionary:
	return player.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(point + Vector3.UP * 3, point + Vector3.DOWN * 3, 1))


func _survey() -> void:
	var atlas: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(REF + "atlas_01.json"))
	var mask := FileAccess.get_file_as_bytes(REF + "lake.u8")
	var source := FileAccess.get_file_as_bytes(REF + "height.f32").to_float32_array()
	var lake: MeshInstance3D = current_scene.get_node("Lake")
	var shader: ShaderMaterial = lake.mesh.material
	var field: Image = shader.get_shader_parameter("shore").get_image()
	var size: Vector2 = lake.mesh.size
	var rect := Rect2i(Vector2i(Vector2(lake.position.x, lake.position.z) + Vector2.ONE * 500.5 - size * 0.5), Vector2i(size))
	var mismatch := 0
	var water := 0
	var deepest := 0.0
	var sum := 0.0
	var peak := 0.0
	for z in 1001:
		for x in 1001:
			var h := terrain.data.get_height(Vector3(x - 500, 0, z - 500))
			var i := z * 1001 + x
			var covered := rect.has_point(Vector2i(x, z)) and field.get_pixel(x - rect.position.x, z - rect.position.y).g > 0.5
			if not is_finite(h) or (mask[i] == 1) != (h < 6.0) or covered != (mask[i] == 1):
				mismatch += 1
			if mask[i]:
				water += 1
				deepest = maxf(deepest, 6 - h)
			else:
				sum += absf(h - source[i])
				peak = maxf(peak, absf(h - source[i]))
	print("Water ", water, ", max depth %.3f, mismatches %d, dry height MAE %.4f, max %.3f m" % [
		deepest, mismatch, sum / (1002001 - water), peak])
	_check(mismatch == 0 and lake.position.y == 6 and deepest > 5, "Lake registration")
	for loc in atlas.locations:
		var v := Vector3(loc[0]-500, 0, loc[1]-500)
		v.y = terrain.data.get_height(v)
		print(loc[2], " ", v)
		_check(absf(v.y - source[int(loc[1]) * 1001 + int(loc[0])]) < 0.01, loc[2])
	var worst := 0.0
	var routes: Array = atlas.roads + atlas.trails
	for loop in atlas.loops:
		routes.append(loop[1])
	for route in routes:
		for k in range(1, route.size()):
			var a := Vector3(route[k-1][0]-500, 0, route[k-1][1]-500)
			var b := Vector3(route[k][0]-500, 0, route[k][1]-500)
			var steps := ceili(a.distance_to(b) * 2)
			for j in steps + 1:
				var p := a.lerp(b, float(j) / steps).floor()
				var h := terrain.data.get_height(p)
				var east := terrain.data.get_height(p + Vector3.RIGHT)
				var south := terrain.data.get_height(p + Vector3.BACK)
				var se := terrain.data.get_height(p + Vector3.RIGHT + Vector3.BACK)
				_check(minf(minf(h, east), minf(south, se)) > 6, "Wet future route")
				var grad := Vector2(maxf(absf(h-east), absf(south-se)), maxf(absf(h-south), absf(east-se)))
				worst = maxf(worst, rad_to_deg(atan(grad.length())))
	print("Maximum slope bound over ", routes.size(), " corridors: %.2f degrees" % worst)
	_check(worst < rad_to_deg(player.floor_max_angle), "Steep corridor")


func _land(pos: Vector3, max_distance: float) -> void:
	_check(player.flying, "Flight expected")
	player.global_position = pos
	await _toggle()
	for i in 140:
		if not player.flying:
			break
		await _frames(1)
	_check(not player.flying and not player.hud.visible and player.velocity.is_zero_approx(), "Restore walking")
	var p := player.global_position
	var d := Vector2(p.x - pos.x, p.z - pos.z).length()
	print("Land ", pos, " -> ", p, " moved %.2f m" % d)
	_check(d <= max_distance and terrain.data.get_surface_height(p) > 6, "Dry landing nearby")
	await _frames(16)
	_check(player.is_on_floor() and player.get_floor_normal().y > 0.79, "Slope / support after landing")
	_check(absf(player.global_position.y - p.y) < 0.25, "Excess fall on landing")


func _motion() -> void:
	var p := player.global_position
	Input.action_press("walk_forward")
	await _frames(105)
	Input.action_release("walk_forward")
	var local := (current_scene.get_node("Camper") as Node3D).to_local(player.global_position)
	_check(local.x < -1.5904 and local.x > -1.9404, "Walking through camper")
	p = player.global_position
	Input.action_press("walk_back")
	await _frames(50)
	Input.action_release("walk_back")
	_check(player.global_position.distance_to(p) > 3 and absf(player.global_position.x) > 60, "Walking beyond 60 m")
	p = player.global_position
	Input.action_press("walk_jump")
	await _frames(15)
	Input.action_release("walk_jump")
	_check(player.global_position.y > p.y + 0.65, "Jump")
	await _frames(55)
	await _toggle()
	_key(KEY_L, true, true)
	_key(KEY_L, false)
	await _frames(2)
	_check(player.flying and player.hud.visible and player.collision_mask == 0, "L and keyboard repeat")
	p = player.global_position
	Input.action_press("walk_jump")
	await _frames(60)
	Input.action_release("walk_jump")
	_check(absf(player.global_position.y - p.y - 18.0) < 0.01, "Ascent speed")
	Input.action_press("krucze_descend")
	await _frames(10)
	Input.action_release("krucze_descend")
	_check(absf(player.global_position.y - p.y - 15.0) < 0.01, "Descent speed")
	player.global_position = Vector3(-499, 240, 499)
	player.rotation = Vector3.ZERO
	player.camera.rotation = Vector3.ZERO
	Input.action_press("walk_sprint")
	Input.action_press("walk_forward")
	Input.action_press("walk_right")
	var initial := player.global_position
	var max_error := 0.0
	for j in 1450:
		await _frames(1)
		if j == 59:
			_check(absf(player.global_position.distance_to(initial) - 60) < 0.02, "Diagonal speed")
		if j % 4 == 0:
			var point := player.global_position
			point.y = terrain.data.get_surface_height(point)
			var hit := _ray(point)
			_check(not hit.is_empty(), "Missing dynamic collision at " + str(point))
			if not hit.is_empty():
				max_error = maxf(max_error, absf(hit.position.y - point.y))
	for action in ["walk_sprint", "walk_forward", "walk_right"]:
		Input.action_release(action)
	print("Diagonal max ray / bilinear difference %.3f m" % max_error)
	_check(max_error < 0.18 and player.global_position.is_equal_approx(Vector3(500,240,-500)), "Diagonal / map bounds")
	player.global_position = Vector3(-505, 999, 512)
	await _frames(1)
	_check(player.global_position == Vector3(-500,606,500), "Flight ceiling and opposite corner")
	player.global_position = Vector3(175, 0, -97)
	await _frames(1)
	_check(player.global_position.y == 7, "Lake altitude")
	await _land(Vector3(175, 205, -97), 135)
	await _toggle()
	await _land(Vector3(415, 150, -344), 40)
	await _toggle()
	await _land(Vector3(-135, 250, 134), 4.0)
	await _toggle()
	await _land(Vector3(-256, 200, -256), 1.0)
	await _toggle()
	await _land(Vector3(-40, 100, 10), 1.0)
	player.rotation.y = -PI * 0.5
	Input.action_press("walk_forward")
	Input.action_press("walk_sprint")
	await _frames(180)
	Input.action_release("walk_sprint")
	Input.action_release("walk_forward")
	var bed := terrain.data.get_surface_height(player.global_position)
	print("Wading stop ", player.global_position, " bed ", bed)
	_check(not player.flying and bed >= 5.599 and bed < 6.0, "Deep water guard")


func _test() -> void:
	await _start()
	_survey()
	await _motion()
	current_scene.queue_free()
	await _frames(3)
	await _start()
	await _frames(2)
	player.global_position = Vector3(12, -30, -220)
	await _frames(35)
	_check(player.is_on_floor() and player.global_position.distance_to(player.spawn) < 0.50, "Recovery")
	print("Krucze checks: ", failures, " failures")
	quit(1 if failures else 0)
