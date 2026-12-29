extends SceneTree
var p
var t
var routes
const BASE := "res://maps/krucze/"
var args := OS.get_cmdline_user_args()
var OUT := BASE+"raport/etap31/"+("day/" if "--day" in args else "before_close/" if "--additional" in args else "clear/" if "--clear" in args else "before/" if "--base" in args else "nofog/" if "--nofog" in args else "trial/" if "--preview" in args else "balanced/" if "--balanced" in args else "after/")
var eye := 0.0
var manifest:FileAccess


func _initialize() -> void:
	if not "--capture" in OS.get_cmdline_user_args():
		printerr("Add -- --capture to write the stage 3 gallery")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	if "--thumbs" in args: DirAccess.make_dir_recursive_absolute(BASE+".build31/")
	call_deferred("_render")


func _render():
	root.scaling_3d_scale=1.0
	var scene=load(BASE+(".build31/preview" if "--preview" in args else "stage3" if "--base" in args else "jezioro_krucze")+".tscn").instantiate()
	if "--day" in args: scene.after_rain=false
	if "--balanced" in args:
		scene.get_node("Forest").quality=1
		scene.road_detail=1
	root.add_child(scene)
	if "--nofog" in args or "--clear" in args:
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
	if "--cover" in args:
		scene.get_node("WorldEnvironment").environment.fog_enabled=false
		await _measure_cover(scene)
		quit()
		return
	manifest=FileAccess.open(OUT+"cameras.csv",FileAccess.WRITE)
	manifest.store_line("frame,x,y,z,look_x,look_y,look_z,fov")
	await snap("camp",44)
	await look("shoreDark",Vector3(-38,eye,5),Vector3(-38,.14,-1))
	await look("bogDark",Vector3(-254,eye,316),Vector3(-257,.3,312))
	await look("branches",Vector3(-113,eye,96),Vector3(-113,1.19,93.83))
	await look("fern",Vector3(-113,eye,99.5),Vector3(-114.24,.46,98.89))
	await look("moss",Vector3(-189.94,eye,-116.98),Vector3(-190.64,.15,-117.62))
	await look("pinecones",Vector3(-205.94,eye,-119.98),Vector3(-206.34,.06,-120.68))
	await look("family",Vector3(-70,eye,152.6),Vector3(-70.45,.12,151.73))
	await look("oak",Vector3(-38,eye,110),Vector3(-32,3.8,104))
	await look("split",Vector3(-225,eye,-43),Vector3(-229,1.46,-43))
	await look("shade",Vector3(-111,eye,110.5),Vector3(-112.6,.9,109.97))
	await look("campbank",Vector3(-142,eye,120),Vector3(-143,1,107))
	await look("fronds",Vector3(-114.8,1.26,101.2),Vector3(-114.24,.44,98.89))
	await look("bark",Vector3(-197.01,eye,-122.65),Vector3(-198,1.29,-123))
	await look("light",Vector3(-175,eye,42),Vector3(-185,.6,25))
	await look("enclave",Vector3(-114,eye,96),Vector3(-116,1.44,91))
	if "--details" in args:
		quit()
		return
	if "--extra" in args:
		await _turns()
		quit()
		return
	await look("exit",Vector3(-137.5,eye,136.7),Vector3(-135,1,149))
	await look("thicket",Vector3(-109,eye,103),Vector3(-114,1,100))
	await along("route03",3,53,16)
	await along("landing",3,172,4)
	await absolute("approach",Vector3(-42.8,9.89,13.58),Vector3(-37,7.23,7))
	await absolute("pier",Vector3(-14.18,8.28,7.88),Vector3(-37,7.7,7.6))
	await absolute("boards",Vector3(-18.7,8.28,7.8),Vector3(-17.8,6.7,7.2))
	await absolute("pilings",Vector3(-22,6.35,12.8),Vector3(-15,6.51,7.93))
	await absolute("hub",Vector3(-249.2,10.87,320.6),Vector3(-251,9,315))
	await absolute("bogE",Vector3(-253,10.86,321.3),Vector3(-243,9.48,322.45))
	await absolute("bogW",Vector3(-245,11.02,321.86),Vector3(-254,9.51,321.5))
	await look("litter",Vector3(-160,eye,-117),Vector3(-161,0,-118))
	if "--short" in args:
		quit()
		return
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
		await look("start_motion",Vector3(-113,eye,99.42),Vector3(-113,1.13,92),45)
		for i in 13:
			await look("brush%02d"%i,Vector3(-113,eye,99-i*.347),Vector3(-113,1.13,92),6)
		await look("start_step",Vector3(-138,eye,143.5),Vector3(-118,0,148),45)
		for i in 12:
			await look("step%02d"%i,Vector3(-138,eye,144+i*.63),Vector3(-118,0,148),4)
	await _turns()
	p.camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	p.camera.size=1000
	p.global_position=Vector3(0,600,0)
	p.camera.global_transform=Transform3D(Basis(Vector3.RIGHT,-PI/2),Vector3(0,600,0))
	await snap("map")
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
	if label=="map":
		im=im.get_region(Rect2i((im.get_width()-im.get_height())/2,0,im.get_height(),im.get_height()))
		im.save_png(OUT+label+".png")
	else:
		im.save_jpg(OUT+label+".jpg",0.96)

	if "--preview" in args or "--thumbs" in args:
		im.resize(640,640 if label=="map" else 360,Image.INTERPOLATE_LANCZOS)
		im.save_png(BASE+".build31/"+label+".png")
	print(label," ",p.global_position)

func _turns() -> void:
	await along("curve",1,751,21)
	await along("east_curve",1,1001,22)
	await look("reserve",Vector3(-232,eye,-73),Vector3(-267,0,-80))
	await look("panorama",Vector3(-290,eye,-286),Vector3(45,21,-86))
	await look("bog_close",Vector3(-242,eye,329),Vector3(-249,6,332))


func _measure_cover(scene:Node3D) -> void:
	var probe:=MeshInstance3D.new()
	var shape:=CapsuleMesh.new()
	shape.height=1.77
	shape.radius=.27
	probe.mesh=shape
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=Color(1.,0.,1.)
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	probe.material_override=mat
	probe.cast_shadow=0
	scene.add_child(probe)
	var log_file:=FileAccess.open(OUT+"visibility.csv",FileAccess.WRITE)
	log_file.store_line("site,eye,metres,visible_pixels,reference_pixels,visible_fraction")
	for sample in [["thicket",Vector3(-113,0,98),Vector3(0,0,-1)],["cross",Vector3(-111,0,98),Vector3(-1,0,-.8)],["spruce",Vector3(-198,0,-117),Vector3(.4,0,-1)],["light",Vector3(-105.77,0,109.75),Vector3(.39,0,-1)],["lake",Vector3(-39,0,9),Vector3(1,0,-.04)]]:
		for h in [1.26,1.58,1.81]:
			var a:Vector3=sample[1]
			a.y=t.data.get_surface_height(a)+h
			p.global_position=a-Vector3.UP*eye
			for d in [6.,12.,24.,42.,60.]:
				var b:Vector3=a+sample[2].normalized()*d
				b.y=maxf(6.7,t.data.get_surface_height(b))+.89
				probe.global_position=b
				p.camera.look_at(b)
				if d==6.:
					for k in 28: await process_frame
				var visible:=await _count(mat,false,d)
				var total:=await _count(mat,true,d)
				log_file.store_line("%s,%.2f,%d,%d,%d,%.4f"%[sample[0],h,d,visible,total,float(visible)/maxi(1,total)])
	log_file.close()
	probe.free()
	print("75 human silhouettes tested without fog")


func _count(mat:StandardMaterial3D,overlay:bool,d:float)->int:
	mat.no_depth_test=overlay
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA if overlay else BaseMaterial3D.TRANSPARENCY_DISABLED
	for k in 2: await process_frame
	await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	var center:=im.get_size()/2
	var count:=0
	var r:=ceili(350./d)
	for x in range(center.x-r,center.x+r):
		for y in range(center.y-r*3,center.y+r*3):
			var c:=im.get_pixel(x,y)
			if c.r>.57 and c.b>.57 and c.g<.19:count+=1
	return count
