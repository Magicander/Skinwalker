extends SceneTree
var p
var t
var routes
const BASE := "res://maps/krucze/"
var args := OS.get_cmdline_user_args()
var OUT := BASE+"raport/etap34/"+("before/" if "--base" in args else "clear/" if "--clear" in args else "trial/" if "--preview" in args else "balanced/" if "--balanced" in args else "day/" if "--day" in args else "after/")
var eye := 0.0
var manifest:FileAccess


func _initialize() -> void:
	if not "--capture" in OS.get_cmdline_user_args():
		printerr("Add -- --capture to write the stage 3.4 gallery")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	if "--thumbs" in args: DirAccess.make_dir_recursive_absolute(BASE+".build34/")
	call_deferred("_render")


func _render():
	root.scaling_3d_scale=1.0
	var scene=load(BASE+("etap34/preview" if "--preview" in args else "stage31" if "--base" in args else "jezioro_krucze")+".tscn").instantiate()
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
	await snap("camp",44)
	var van=scene.get_node("Camper")
	await look("side",van.to_global(Vector3(-5,0,0))+Vector3.UP*(eye-van.position.y),Vector3(-135,1.42,134))
	await look("wheels",van.to_global(Vector3(-3.3,0,-1.7))+Vector3.UP*(eye-van.position.y),van.to_global(Vector3(-1,0,-.4))-van.position.y*Vector3.UP+Vector3.UP*.43)
	for k in 4:
		var v=Vector3.FORWARD.rotated(Vector3.UP,-k*PI*.5)
		var a=Vector3(-138.8431,0,138.3409)
		await look(["north","east","south","west"][k],a+Vector3.UP*eye,a+v*12+Vector3.UP*1.35)
	await look("back",Vector3(-130,eye,131),Vector3(-139,1.2,137))
	await look("R10",Vector3(-135,eye,149),Vector3(-136,.91,135))
	await look("exit",Vector3(-137.5,eye,136.7),Vector3(-135,1,149))
	await look("grass",Vector3(-141,eye,134),Vector3(-144,.38,132))
	await look("gap",Vector3(-139,eye,130),Vector3(-44,1,7))
	await look("trees",Vector3(-138,eye,126),Vector3(-149,3,118))
	await look("young",Vector3(-132,eye,141),Vector3(-118,2.1,140))
	await along("route03",3,53,16)
	await along("landing",3,172,4)
	await absolute("pier",Vector3(-14.18,8.28,7.88),Vector3(-37,7.7,7.6))
	await absolute("hub",Vector3(-249.2,10.87,320.6),Vector3(-251,9,315))
	await along("birches",2,151,13)
	await look("spruce",Vector3(-198,eye,-117),Vector3(-190,1,-141))
	await look("thicket",Vector3(-109,eye,103),Vector3(-114,1,100))
	await along("road",1,430,12)
	await along("tower",4,172,13)
	await look("fly",Vector3(-136,40,198),Vector3(-80,10,35))
	await look("flight",Vector3(-224,40,-114),Vector3(-120,6,-172))
	for h in [80,36,14,6]:
		await look("down"+str(h),Vector3(-148,h,149),Vector3(-135,1,134))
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
		im.save_png(BASE+".build34/"+label+".png")
	print(label," ",p.global_position)

