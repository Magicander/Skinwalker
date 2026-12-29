extends SceneTree
var p
var t
var routes
const BASE := "res://maps/krucze/"
var args := OS.get_cmdline_user_args()
var OUT := BASE+(".checks/" if "--preview" in args else "raport/etap3/"+("before/" if "--base" in args else "balanced/" if "--balanced" in args else "after/"))
var eye := 0.0


func _initialize() -> void:
	if not "--capture" in OS.get_cmdline_user_args():
		printerr("Add -- --capture to write the stage 3 gallery")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	if "--thumbs" in args: DirAccess.make_dir_recursive_absolute(BASE+".checks/")
	call_deferred("_render")


func _render():
	root.scaling_3d_scale=1.0
	var scene=load(BASE+(".checks/preview" if "--preview" in args else "stage2" if "--base" in args else "jezioro_krucze")+".tscn").instantiate()
	if "--balanced" in args: scene.get_node("Forest").quality=1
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
	eye=p.camera.position.y
	if "--extra" in args:
		await _turns()
		quit()
		return
	await snap("camp")
	await look("gap",Vector3(-139,eye,130),Vector3(-44,1,7))
	await look("first_water",Vector3(-112,eye,129),Vector3(-42,2,28))
	await look("return",Vector3(-135,eye,149),Vector3(-135,.9,134))
	await along("road",1,430,12)
	await along("shoulder",1,430,3,2.4)
	await along("birches",2,151,13)
	await along("ranger",2,266,16)
	await look("spruce",Vector3(-198,eye,-117),Vector3(-190,1,-141))
	await look("trunks",Vector3(-158,eye,-120),Vector3(-170,1,-125))
	await along("tower",4,172,13)
	await look("boulder",pt(4,168)+Vector3.UP*eye,Vector3(-354,1,-182))
	await along("descent",4,249,-22)
	await look("P2",Vector3(-40,eye,10),Vector3(397,3,-96))
	await look("shore",Vector3(-39,eye,10),Vector3(-34,0,6))
	await along("forest_lake",3,145,27)
	await look("pebbles",Vector3(-36,eye,21),Vector3(-34,0,18))
	await look("shallows",Vector3(-36,eye,22),Vector3(-33,0,28))
	await along("ridge",8,165,21)
	await along("shortcut",9,91,9)
	await look("boulder_top",pt(4,240)+Vector3.UP*eye,Vector3(-354,1,-182))
	await along("bend",3,64,16)
	await along("R05",5,103,10)
	await along("R06",6,66,21)
	await along("R07",7,83,15)
	await look("windthrow",Vector3(334,eye,103),Vector3(346,0,96))
	await look("trailside",Vector3(-106,eye,157),Vector3(-103,0,155))
	await look("anchor",Vector3(-251.4,eye,304.14),Vector3(-249,6,332))
	for a in [Vector3(-251.4,eye,304.14),Vector3(-235.11,eye,325.58),Vector3(-265,eye,326.3)]:
		await look("bog"+str(roundi(a.x)),a,Vector3(-250,1,320))
	await look("fly",Vector3(-136,40,198),Vector3(-80,10,35))
	await look("flight",Vector3(-224,40,-114),Vector3(-120,6,-172))
	await look("far",Vector3(92,142,344),Vector3(-49,20,-170))
	if "--motion" in args:
		for i in 12:
			await look("step%02d"%i,Vector3(-138,eye,144+i*.63),Vector3(-118,0,148),4)
	await _turns()
	p.camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	p.camera.size=1000
	p.global_position=Vector3(0,600,0)
	p.camera.global_transform=Transform3D(Basis(Vector3.RIGHT,-PI/2),Vector3(0,600,0))
	await snap("map")
	quit()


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
	var im=root.get_texture().get_image()
	if label=="map":
		im=im.get_region(Rect2i((im.get_width()-im.get_height())/2,0,im.get_height(),im.get_height()))
		im.save_png(OUT+label+".png")
	else:
		im.save_jpg(OUT+label+".jpg",0.96)

	if "--preview" in args or "--thumbs" in args:
		im.resize(640,640 if label=="map" else 360,Image.INTERPOLATE_LANCZOS)
		im.save_png(BASE+".checks/"+label+".png")
	print(label," ",p.global_position)

func _turns() -> void:
	await along("curve",1,751,21)
	await along("east_curve",1,1001,22)
	await look("reserve",Vector3(-232,eye,-73),Vector3(-267,0,-80))
	await look("panorama",Vector3(-290,eye,-286),Vector3(45,21,-86))
	await look("bog_close",Vector3(-242,eye,329),Vector3(-249,6,332))

