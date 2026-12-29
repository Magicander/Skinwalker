extends "res://maps/krucze/tests/bench34.gd"

func _test()->void:
	root.scaling_3d_scale=1.
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	var level=load("res://maps/krucze/jezioro_krucze.tscn").instantiate()
	level.set_meta("settings_test","user://krucze_benchmark_test.cfg")
	root.add_child(level)
	player=level.get_node("Player")
	player.set_process_unhandled_input(false)
	terrain=level.get_node("Terrain3D")
	forest=level.get_node("Forest")
	for i in 20:await physics_frame
	player.set_physics_process(false)
	print("Native ",root.size," scale ",root.scaling_3d_scale," quality ",forest.quality)
	for period in ["current","night"]:
		level.choose(period,true)
		await _frames(55)
		await _measure(period,3.)
	level.queue_free()
	await _frames(14)
	quit()
