extends "res://maps/krucze/tests/benchmark.gd"
## Same daylight, camera, routes and native viewport across stages. Run with V-Sync off.
var terrain: Terrain3D
var round_id: int
var forest: Node
const T := 1000000.0


func _test() -> void:
	var args := OS.get_cmdline_user_args()
	if "--samples" in args: DirAccess.make_dir_recursive_absolute("res://maps/krucze/.build34/")
	root.scaling_3d_scale = 1.0
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	var name := "stage31" if "--base" in args else "jezioro_krucze"
	if "--preview" in args: name = "etap34/preview"
	var begin := Time.get_ticks_usec()
	var level: Node3D = load("res://maps/krucze/"+name+".tscn").instantiate()
	if "--balanced" in args: level.set("road_detail",1)
	forest=level.get_node_or_null("Forest")
	if forest:
		forest.set("quality",1 if "--balanced" in args else 0)
	root.add_child(level)
	current_scene=level
	player=level.get_node("Player")
	player.set_process_unhandled_input(false)
	terrain=level.get_node("Terrain3D")
	var added := Time.get_ticks_usec()
	await RenderingServer.frame_post_draw
	print("START ",name," ",args," ",root.size," ",root.scaling_3d_scale," FOV ",player.camera.fov," load_ms ",(added-begin)*0.001," first_ms ",(Time.get_ticks_usec()-begin)*0.001)
	for i in 12: await physics_frame
	var spawn: Vector3 = player.global_position
	var yaw := player.rotation.y
	player.set_physics_process(false)
	var quick := "--quick" in args
	for k in (1 if quick else 4):
		round_id=k
		player.global_position=spawn
		player.rotation.y=yaw
		player.camera.rotation.x=0
		await _measure("camp",1.25)
		await _measure("spruce",1.4,Vector3(-198,0,-117),Vector3(-198,0,-117),-0.18)
		await _measure("turn",2,Vector3(-160,0,-120),Vector3(-160,0,-120),-0.08,TAU)
		await _measure("sprint",4.4,Vector3(-89.731,0,164.09),Vector3(-55.501,0,175.50),-0.12)
		await _measure("marsh",1.25,Vector3(-251,0,308.7),Vector3(-250.99,0,308.8),-0.11)
		await _measure("shore",1.25,Vector3(-40,0,10),Vector3(-39.9,0,9.98),-0.08)
		await _measure("brush",1.5,Vector3(-109,0,103),Vector3(-114,0,100),-.06)
		await _measure("R03",3,Vector3(-106.7,0,112.4),Vector3(-102.2,0,100.95),-.1)
		await _measure("P2",3,Vector3(-27,6.70,7.886),Vector3(-14.3,6.70,7.886),-.19)
		await _measure("P5",3,Vector3(-250.53,8.98,314.05),Vector3(-251.59,9.49,302.15),-.14)
		var a:=Vector3(-310,105,52)
		var b:=Vector3(-118,105,-92)
		await _measure("fly",4.0,a,b,-0.5)
		await _measure("return",4.0,b,a,-0.5)
		await _measure("map",1.25,Vector3(0,605,0),Vector3(0,605,0),-1.55)
		print("MEM ",k," video_MiB ",Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/1048576.0,
			" static_MiB ",Performance.get_monitor(Performance.MEMORY_STATIC)/1048576.0," nodes ",Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	quit()


func _pose(a:Vector3,b:Vector3,x:float,pitch:float,spin:float) -> void:
	if a==Vector3.INF: return
	var p:=a.lerp(b,x)
	if p.y==0:
		p.y+=maxf(6.0,terrain.data.get_surface_height(p))
	player.global_position=p
	player.rotation.y = (-0.5 if a==b else atan2(a.x-b.x,a.z-b.z))+spin*x
	player.camera.rotation.x=pitch


func _measure(label:String,duration:float,a:=Vector3.INF,b:=Vector3.INF,pitch:=0.0,spin:=0.0) -> void:
	_pose(a,b,0,pitch,spin)
	if round_id>0: await _frames(24)
	var ms:=PackedFloat64Array()
	var gpu:=PackedFloat64Array()
	var draws:=PackedInt32Array()
	var prim:=PackedInt32Array()
	var slow:=0
	var first:=Engine.get_frames_drawn()
	var start:=Time.get_ticks_usec()
	var previous:=start
	while previous-start<duration*T:
		_pose(a,b,float(previous-start)/(duration*T),pitch,spin)
		await process_frame
		var now:=Time.get_ticks_usec()
		var dt:=(now-previous)*0.001
		if dt>33: slow+=1
		ms.append(dt)
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
		draws.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		prim.append(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		previous=now
	var frames:=Engine.get_frames_drawn()-first
	var scratch := "res://maps/krucze/.build34/"
	var profile := ("baseB" if forest.quality==1 else "base") if "--base" in OS.get_cmdline_user_args() else "high" if forest.quality==0 else "balanced"
	if "--samples" in OS.get_cmdline_user_args():
		var raw := FileAccess.open(scratch+profile+"_"+str(round_id)+"_"+label+".f64",FileAccess.WRITE)
		raw.store_buffer(ms.to_byte_array())
		raw.close()
	ms.sort()
	draws.sort()
	prim.sort()
	gpu.sort()
	var n:=ms.size()
	print("BENCH ",round_id,",",label,",%.2f,%.2f,%.2f,%.2f,%.2f,%d,%d,%d,%.2f,%d" % [
		T*frames/(previous-start),ms[n/2],ms[ceili(0.95*n)-1],ms[ceili(0.99*n)-1],ms[n-1],
		slow,draws[n/2],prim[n/2],gpu[n/2],frames])
