extends SceneTree
const W="res://maps/krucze/.build40/"
var scene
var p
var ui
func _initialize():call_deferred("run")
func pose(x,z,tx,y,tz):
	var terrain=scene.get_node("Terrain3D")
	var pos=Vector3(x,0,z)
	pos.y=terrain.data.get_surface_height(pos)
	p.global_position=pos
	p.camera.look_at(Vector3(tx,y,tz))
func snap(tag,n=16):
	for i in n:await process_frame
	await RenderingServer.frame_post_draw
	var im=root.get_texture().get_image()
	if im.get_width()>1280:im.resize(960,540,Image.INTERPOLATE_LANCZOS)
	im.save_png(W+tag+".png")
func run():
	scene=load("res://maps/krucze/jezioro_krucze.tscn").instantiate()
	scene.set_meta("settings_test","user://krucze_visual_test.cfg")
	root.add_child(scene)
	p=scene.get_node("Player")
	ui=scene.get_node("Settings")
	for i in 16:await physics_frame
	p.set_physics_process(false)
	pose(-141.,137.1,-134.,24.1,135.3)
	for tag in scene.PERIODS:
		if tag=="current" and "--review" in OS.get_cmdline_user_args():continue
		scene.choose(tag,true)
		await snap(tag,28)
		if tag=="night":
			var old=p.global_position
			var rot=p.camera.global_basis
			pose(-105.768,109.746,-101.,22.,96.)
			if not "--review" in OS.get_cmdline_user_args():await snap("path")
			p.global_position=scene.get_node("Camper").to_global(Vector3(.5,1.43,.93))-p.camera.position
			p.camera.look_at(scene.get_node("Camper").to_global(Vector3(-.12,2.6,-.56)))
			await snap("inside")
			p.global_position=old
			p.camera.global_basis=rot
	pose(-25.,7.88,80.,9.,-31.)
	p.global_position.y=6.7
	await snap("lake")
	pose(-141.,137.1,-134.,24.1,135.3)
	ui.toggle()
	for i in 3:
		ui._tab(i)
		await snap("menu"+str(i),4)
	ui.toggle()
	scene.queue_free()
	for i in 8:await process_frame
	quit()