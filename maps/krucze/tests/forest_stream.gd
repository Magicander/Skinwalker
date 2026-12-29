extends SceneTree
## Fixed 60 Hz simulation. Count changes at 1 m per frame, independently of wall FPS.
var failures := 0
var peak := 0
var lag := 0
var player: CharacterBody3D
var woods: Node
var visited := {}


func _initialize() -> void:
	call_deferred("_test")


func _leg(a: Vector3,b: Vector3) -> void:
	player.rotation.y=atan2(a.x-b.x,a.z-b.z)
	player.camera.rotation.x=-.38
	var steps := ceili(a.distance_to(b))
	for i in steps:
		player.global_position=a.lerp(b,float(i)/steps)
		await process_frame
		peak=maxi(peak,woods.drawn.size())
		lag=maxi(lag,woods.pending.size())
		var pos := player.global_position
		var cell := Vector3i(floori(pos.x/32),32,floori(pos.z/32))
		if not visited.has(cell): visited[cell]=true
		if i%12==0:
			# Only one of the close/mid batches or the full group of crowns is visible.
			for key in woods.active:
				var tier: int=woods.active[key]
				for index in woods.cells[key]:
					var far: bool=woods.groups[index+3]==woods.variants.size()
					var live: bool=woods.drawn.has(index) and woods.drawn[index].visible
					if live!=(far==(tier==2)): failures+=1


func _test() -> void:
	root.scaling_3d_scale=1.
	var scene: Node3D=load("res://maps/krucze/jezioro_krucze.tscn").instantiate()
	root.add_child(scene)
	current_scene=scene
	woods=scene.get_node("Forest")
	player=scene.get_node("Player")
	player.set_process_unhandled_input(false)
	for i in 12: await physics_frame
	player.set_physics_process(false)
	var a := Vector3(-310,105,52)
	var b := Vector3(-118,105,-92)
	for run in 6:
		if run==3: woods.quality=1
		await _leg(a,b)
		await _leg(b,a)
		for j in 28: await process_frame
		if not woods.pending.is_empty(): failures+=1
		print("Leg pair ",run," quality ",woods.quality," batches ",woods.drawn.size(),
			" cache ",woods.pool.size()," object nodes ",Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
			" static MiB ",Performance.get_monitor(Performance.MEMORY_STATIC)/1048576.,
			" video MiB ",Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/1048576.)
	woods.quality=0
	for j in 32: await process_frame
	if woods.profile!=0 or not woods.pending.is_empty(): failures+=1
	print("240 m x 12 at fixed 60 Hz, sectors ",visited.size()," peak batches ",peak,
		" max pending cells ",lag," stream failures ",failures)
	quit(1 if failures>0 else 0)
