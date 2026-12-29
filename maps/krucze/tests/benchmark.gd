extends SceneTree
## GPU test. Use --resolution 1920x1080 --disable-vsync and optionally -- --native.
var player: CharacterBody3D


func _initialize() -> void:
	call_deferred("_test")


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _sample(label: String, seconds: int) -> void:
	var times := PackedFloat64Array()
	var gpu := PackedFloat64Array()
	var calls := PackedInt32Array()
	var frame0 := Engine.get_frames_drawn()
	var start := Time.get_ticks_usec()
	var last := start
	while last - start < seconds * 1000000:
		await process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) * 0.001)
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
		calls.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		last = now
	var n := times.size()
	var drawn := Engine.get_frames_drawn() - frame0
	times.sort()
	gpu.sort()
	calls.sort()
	print("%s | drawn %d/%d | %.2f FPS | p50 %.2f ms | p99 %.2f ms | worst %.2f ms | GPU p50 %.2f ms p99 %.2f ms | draws p50 %d max %d" % [
		label, drawn, n, 1e6 * drawn / (last - start), times[n / 2], times[ceili(0.99*n) - 1],
		times[n-1], gpu[n/2], gpu[ceili(0.99*n)-1], calls[n/2], calls[n-1]])


func _test() -> void:
	if "--native" in OS.get_cmdline_user_args():
		root.scaling_3d_scale = 1.0
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	print("Viewport ", root.size, " 3D scale ", root.scaling_3d_scale)
	var start := Time.get_ticks_usec()
	var args := OS.get_cmdline_user_args()
	var path := "res://maps/krucze/jezioro_krucze.tscn"
	if "--original" in args:
		path = "res://maps/krucze/stage1.tscn"
	if "--stage3" in args: path = "res://maps/krucze/stage3.tscn"
	var level: Node3D = load(path).instantiate()
	if level.has_node("Forest"):
		level.get_node("Forest").quality=1 if "--balanced" in args else 0
	if "--balanced" in args:
		level.set("road_detail", 1)
	elif "--high" in args:
		level.set("road_detail", 0)
	root.add_child(level)
	current_scene = level
	player = level.get_node("Player")
	player.set_process_unhandled_input(false)
	var added := Time.get_ticks_usec()
	await RenderingServer.frame_post_draw
	print("Load + add %.1f ms | first render callback %.1f ms" % [
		(added - start) / 1000.0, (Time.get_ticks_usec() - start) / 1000.0])
	await _frames(90)
	await _sample("Camper", 3)
	player._toggle = true
	await physics_frame
	await physics_frame
	player.global_position = Vector3(-40, 7.47, 10)
	player.rotation.y = -PI * 0.5
	player.camera.rotation.x = -0.08
	await _frames(60)
	await _sample("Shore", 3)
	player.global_position = Vector3(0, 605, 0)
	player.camera.rotation.x = -1.55
	player.rotation.y = 0
	await _frames(60)
	await _sample("Aerial", 3)
	player.global_position = Vector3(-310, 260, 310)
	player.rotation.y = -PI * 0.25
	player.camera.rotation.x = -0.39
	await _frames(45)
	Input.action_press("walk_sprint")
	Input.action_press("walk_forward")
	await _sample("Rapid flight", 6)
	Input.action_release("walk_forward")
	Input.action_release("walk_sprint")
	print("End position ", player.global_position)
	# Same dry, straight portion of R01 in both scenes. Wait for Jolt before walking.
	player.global_position = Vector3(-89.731, 90.0, 164.09)
	player.rotation.y = -PI * 0.5 - atan(1.0 / 3.0)
	player._pitch = -0.29
	player.camera.rotation.x = player._pitch
	player._toggle = true
	await physics_frame
	for i in 120:
		await physics_frame
		if not player.flying and player.is_on_floor():
			break
	if player.flying or not player.is_on_floor():
		push_error("No ground for walk benchmark")
		quit(1)
		return
	await _frames(65)
	Input.action_press("walk_forward")
	await _sample("Walking R01", 6)
	Input.action_release("walk_forward")
	print("Walk end ", player.global_position, " VRAM monitor MiB ", Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0)
	quit()
