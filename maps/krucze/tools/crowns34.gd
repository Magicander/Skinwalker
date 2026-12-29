extends SceneTree
## Capture the actual final assets in independent orthographic projections.
const BASE := "res://maps/krucze/"
const W := BASE+".build34/"
const DIR := BASE+"etap34/meshes/"
const A := 256
var vp: SubViewport
var camera: Camera3D
var tree: MeshInstance3D


func _initialize() -> void:
	if "--stage34" not in OS.get_cmdline_user_args(): quit(2)
	else: call_deferred("_run")


func _photo(top: bool, height: float, width: float) -> Image:
	vp.size = Vector2i(640,640 if top else 1280)
	camera.size = width if top else height
	camera.position=Vector3(0,55,0) if top else Vector3(0,height*.5,55)
	camera.rotation.x=-PI*.5 if top else 0.0
	vp.render_target_update_mode=SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var im := vp.get_texture().get_image()
	im.convert(Image.FORMAT_RGBA8)
	im.fix_alpha_edges()
	im.resize(A,A if top else 2*A,Image.INTERPOLATE_LANCZOS)
	return im


func _run() -> void:
	vp = SubViewport.new()
	vp.own_world_3d=true
	vp.transparent_bg=true
	vp.size=Vector2i(640,1280)
	root.add_child(vp)
	camera = Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	vp.add_child(camera)
	var sky := Environment.new()
	sky.background_mode=Environment.BG_COLOR
	sky.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_color=Color(.87,.91,1.)
	sky.ambient_light_energy=.62
	camera.environment=sky
	var sun := DirectionalLight3D.new()
	sun.rotation=Vector3(-.72,-.65,0.)
	sun.light_energy=1.35
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=80.
	vp.add_child(sun)
	tree=MeshInstance3D.new()
	vp.add_child(tree)
	var lib: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(W+"library.json"))
	var cells := {}
	var atlas := (load(BASE+"etap31/meshes/crowns.res") as Texture2D).get_image()
	atlas.decompress()
	atlas.clear_mipmaps()
	atlas.convert(Image.FORMAT_RGBA8)
	# Source crown slots 0–4 are the five birches. Reproject the actual toned bark,
	# leaving leaves untouched and using exactly the original camera and bounds.
	for i in 5:
		var tag:="birch"+str(i+1)
		tree.mesh=load(BASE+"forest/meshes/"+tag+"_near.res").duplicate()
		var changed:=0
		for surface in tree.mesh.get_surface_count():
			var m:=tree.mesh.surface_get_material(surface) as ShaderMaterial
			if not m or not m.shader.resource_path.ends_with("/wood.gdshader"): continue
			var copy:ShaderMaterial=m.duplicate()
			copy.set_shader_parameter("tint",m.get_shader_parameter("tint")*.80)
			tree.mesh.surface_set_material(surface,copy)
			changed+=1
		if changed==0:
			push_error("Missing birch bark "+tag)
			quit(1)
			return
		var b:=tree.mesh.get_aabb()
		var w:=2.04*maxf(maxf(absf(b.position.x),absf(b.end.x)),maxf(absf(b.position.z),absf(b.end.z)))
		var h:=maxf(b.end.y*1.04,w*2.)
		var tile:=Vector2i(i*A,0)
		var side:=await _photo(false,h,w)
		var top:=await _photo(true,h,w)
		atlas.blit_rect(side,Rect2i(Vector2i.ZERO,side.get_size()),tile)
		atlas.blit_rect(top,Rect2i(Vector2i.ZERO,top.get_size()),tile+Vector2i(0,2*A))
		print("Reprojected ",tag," bark ",changed)
	for id in lib.meshes:
		if not lib.meshes[id].tree: continue
		tree.mesh=load(DIR+id+"_near.res")
		var box := tree.mesh.get_aabb()
		var width := 2.04*maxf(maxf(absf(box.position.x),absf(box.end.x)),maxf(absf(box.position.z),absf(box.end.z)))
		var height := maxf(box.end.y*1.04,width*2.)
		var tile := Vector2i((cells.size()+20)%8,(cells.size()+20)/8)*Vector2i(A,3*A)
		cells[id]=[(cells.size()+20),height,width,box.end.y]
		var side := await _photo(false,height,width)
		var overhead := await _photo(true,height,width)
		atlas.blit_rect(side,Rect2i(Vector2i.ZERO,side.get_size()),tile)
		atlas.blit_rect(overhead,Rect2i(Vector2i.ZERO,overhead.get_size()),tile+Vector2i(0,2*A))
	var json := FileAccess.open(W+"atlas.json",FileAccess.WRITE)
	json.store_string(JSON.stringify(cells))
	json.close()
	atlas.fix_alpha_edges()
	var preview := atlas.duplicate() as Image
	preview.resize(1024,1536)
	preview.save_png(W+"crowns.png")
	atlas.generate_mipmaps()
	if atlas.compress(Image.COMPRESS_BPTC)!=OK: quit(1)
	else:
		var texture := ImageTexture.create_from_image(atlas)
		print((cells.size()+20)," crowns captured")
		quit(ResourceSaver.save(texture,DIR+"crowns.res"))
