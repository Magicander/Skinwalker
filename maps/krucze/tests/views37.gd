extends SceneTree
var p
var t
var routes
const BASE := "res://maps/krucze/"
var args := OS.get_cmdline_user_args()
var OUT := BASE+".build37/"
var eye := 0.0
var manifest:FileAccess


func _initialize() -> void:
	if not "--capture" in OS.get_cmdline_user_args():
		printerr("Add -- --capture to write the stage 3.6 views")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	if "--thumbs" in args: DirAccess.make_dir_recursive_absolute(BASE+".build37/")
	call_deferred("_render")


func _render():
	root.scaling_3d_scale=1.0
	var scene=load(BASE+("etap37/preview" if "--preview" in args else "stage31" if "--base" in args else "jezioro_krucze")+".tscn").instantiate()
	if "--day" in args: scene.after_rain=false
	if "--balanced" in args:
		scene.get_node("Forest").quality=1
		scene.road_detail=1
	root.add_child(scene)
	if "--clear" in args:
		scene.get_node("WorldEnvironment").environment.fog_enabled=false
	p=scene.get_node("Player")
	p.set_process_unhandled_input(false)
	t=scene.get_node("Terrain3D")
	var src="res://krucze_ref_02/trasy.json"
	if not FileAccess.file_exists(src): src="res://Krucze_Etap2/krucze_ref_02/trasy.json"
	routes=JSON.parse_string(FileAccess.get_file_as_string(src)).routes
	for i in 12: await physics_frame
	p.set_physics_process(false)
	print("Atlas ",t.material.get_shader_param("road_atlas")," overrides ", t.material.shader_override_enabled)
	eye=p.camera.position.y
	manifest=FileAccess.open(OUT+"cameras.csv",FileAccess.WRITE)
	manifest.store_line("frame,x,y,z,look_x,look_y,look_z,fov")
	await look("p0",Vector3(-133,38,142),Vector3(-133,0,141),48)
	await look("clones",Vector3(32,eye,-233.5),Vector3(25.5,5,-237),45)
	await look("young",Vector3(400,eye,-383),Vector3(392,5,-390),45)
	await along("road",1,430,12)
	await look("root",Vector3(-356.45,eye,130.9),Vector3(-358.25,.25,129.65),48)
	await look("far",Vector3(-126,62,185),Vector3(-70,6,74),48)
	manifest.close()
	quit()

func absolute(label,at,target):
	p.global_position=at-Vector3.UP*eye
	p.camera.look_at(target)
	await snap(label,36)


func pt(k,i):
	var a=routes[k-1].axis[i]
	return Vector3(a[0]-500,0,a[1]-500)


func along(label,k,i,steps,side=0.):
	await look(label,pt(k,i)+Vector3.UP*eye,pt(k,i+steps)+(pt(k,i+steps)-pt(k,i)).normalized().cross(Vector3.UP)*side)


func look(label,at,target,wait=24):
	at.y+=t.data.get_surface_height(at)
	target.y+=t.data.get_surface_height(target)
	p.global_position=at-Vector3.UP*eye
	p.camera.look_at(target)
	await snap(label,wait)


func snap(label,wait=24):
	for k in wait: await process_frame
	await RenderingServer.frame_post_draw
	var c:Vector3=p.camera.global_position
	var d:Vector3=-p.camera.global_basis.z
	manifest.store_line("%s,%.5f,%.5f,%.5f,%.6f,%.6f,%.6f,%.1f"%[label,c.x,c.y,c.z,d.x,d.y,d.z,p.camera.fov])
	var im=root.get_texture().get_image()

	if "--preview" in args or "--thumbs" in args:
		im.resize(800,450,Image.INTERPOLATE_LANCZOS)
		im.save_png(BASE+".build37/"+label+".png")
	print(label," ",p.global_position)
