extends SceneTree
var p
var t
var routes
const OUT := "res://maps/krucze/raport/etap2/"


func _initialize() -> void:
	if not "--capture" in OS.get_cmdline_user_args():
		printerr("Add -- --capture to write the stage 2 gallery")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	call_deferred("_render")


func _render():
	root.scaling_3d_scale=1.0
	var scene=load("res://maps/krucze/jezioro_krucze.tscn").instantiate()
	root.add_child(scene)
	p=scene.get_node("Player")
	p.set_process_unhandled_input(false)
	t=scene.get_node("Terrain3D")
	var src="res://krucze_ref_02/trasy.json"
	if not FileAccess.file_exists(src): src="res://Krucze_Etap2/krucze_ref_02/trasy.json"
	routes=JSON.parse_string(FileAccess.get_file_as_string(src)).routes
	for i in 12: await physics_frame
	p.set_physics_process(false)
	print("Atlas ",t.material.get_shader_param("road_atlas")," overrides ", t.material.shader_override_enabled)
	await snap("camp")
	await look("access",Vector3(-138,1.58,138),Vector3(-135,0,149))
	await look("cross",Vector3(-142,13,157),Vector3(-135,0,141))
	await along("road",1,430,10)
	await along("down",1,430,2)
	await along("wet",1,227,4)
	await along("tread",1,224,1)
	await along("curve",1,1500,15)
	await along("sharp",1,753,10)
	await along("turn",1,1268,14)
	await along("mud",1,209,4)
	await along("low",1,594,7)
	await along("lake",1,1090,12)
	await along("distant",1,566,33)
	await along("shallow",1,435,35)
	await along("ranger",2,151,9)
	await along("pier",3,152,11)
	await along("ridge",4,375,7)
	await along("coast",5,15,7)
	await along("bog",6,155,7)
	await along("west",7,83,7)
	await along("east",8,80,7)
	await along("shortcut",9,44,6)
	for offset in [24,42,55,90,120,145]:
		await look("lod"+str(offset),Vector3(-100,offset,160),Vector3(-93,0,164))
	await look("aerial",Vector3(-210,126,370),Vector3(85,10,-90))
	await look("sawmill",Vector3(359,67,-46),Vector3(393,0,-103))
	p.camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	p.camera.size=1000
	p.global_position=Vector3(0,600,0)
	p.camera.global_transform=Transform3D(Basis(Vector3.RIGHT,-PI/2),Vector3(0,600,0))
	await snap("map")
	quit()


func pt(k,i):
	var a=routes[k-1].axis[i]
	return Vector3(a[0]-500,0,a[1]-500)


func along(label,k,i,steps):
	await look(label,pt(k,i)+Vector3.UP*1.58,pt(k,i+steps))


func look(label,at,target):
	at.y+=t.data.get_surface_height(at)
	target.y+=t.data.get_surface_height(target)
	p.global_position=at-Vector3.UP*1.58
	p.camera.look_at(target)
	await snap(label)


func snap(label):
	for k in 20: await process_frame
	var im=root.get_texture().get_image()
	if label=="map":
		im=im.get_region(Rect2i((im.get_width()-im.get_height())/2,0,im.get_height(),im.get_height()))
		im.save_png(OUT+label+".png")
	else:
		im.save_jpg(OUT+label+".jpg",0.96)

	print(label," ",p.global_position)
