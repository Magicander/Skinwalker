extends SceneTree
var p
var t
var routes
const BASE := "res://maps/krucze/"
var args := OS.get_cmdline_user_args()
var OUT := BASE+".build36/"
var eye := 0.0
var manifest:FileAccess


func _initialize() -> void:
	if not "--capture" in OS.get_cmdline_user_args():
		printerr("Add -- --capture to write the stage 3.6 views")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	if "--thumbs" in args: DirAccess.make_dir_recursive_absolute(BASE+".build36/")
	call_deferred("_render")


func _render():
	root.scaling_3d_scale=1.0
	var scene=load(BASE+("etap36/preview" if "--preview" in args else "stage31" if "--base" in args else "jezioro_krucze")+".tscn").instantiate()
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
	var outline:=Line2D.new()
	root.add_child(outline)
	outline.width=2.2
	outline.default_color=Color.GREEN_YELLOW
	outline.closed=true
	p.global_position=Vector3(-133,60,142)
	p.camera.look_at(Vector3(-133,22,141))
	for pair in [[-121.89,133.62],[-120.58,138.41],[-121.42,143.43],[-122.81,146.51],[-127.39,150.27],[-133.81,154.19],[-140.69,157.86],[-144.17,157.84],[-145.03,155.7],[-144.03,152.57],[-140.78,144.7],[-141.42,141.81],[-144.44,137.62],[-144.97,134.62],[-142.56,129.08],[-138.19,126.41],[-133.56,125.14],[-128.19,126.68],[-124.42,129.49]]:
		var q:=Vector3(pair[0],0,pair[1])
		q.y=t.data.get_surface_height(q)
		outline.add_point(p.camera.unproject_position(q))
	await snap("p0",48)
	outline.queue_free()
	await look("ring",Vector3(-144,eye,139.5),Vector3(-139,.66,135.8))
	await along("road",1,430,12)
	await look("aerial",pt(1,430)+Vector3.UP*33,pt(1,449))
	await along("route03",3,53,16)
	await look("spruce",Vector3(-198,eye,-117),Vector3(-190,1,-141))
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
	im.save_jpg(OUT+label+".jpg",0.96)

	if "--preview" in args or "--thumbs" in args:
		im.resize(640,360,Image.INTERPOLATE_LANCZOS)
		im.save_png(BASE+".build36/"+label+".png")
	print(label," ",p.global_position)
