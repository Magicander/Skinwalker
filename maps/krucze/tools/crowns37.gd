extends SceneTree
## Capture the actual final assets in independent orthographic projections.
const BASE := "res://maps/krucze/"
const W := BASE+".build37/"
const DIR := BASE+"etap37/meshes/"
const A := 256
var vp: SubViewport
var camera: Camera3D
var tree: MeshInstance3D


func _initialize() -> void:
	if "--stage37" not in OS.get_cmdline_user_args(): quit(2)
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
	var atlas := (load(BASE+"etap35/meshes/crowns.res") as Texture2D).get_image()
	atlas.decompress()
	atlas.clear_mipmaps()
	atlas.convert(Image.FORMAT_RGBA8)
	var enlarged:=Image.create_empty(A*8,A*15,false,Image.FORMAT_RGBA8)
	enlarged.blit_rect(atlas,Rect2i(Vector2i.ZERO,atlas.get_size()),Vector2i.ZERO)
	atlas=enlarged
	for id in lib.meshes:
		if not lib.meshes[id].tree: continue
		tree.mesh=load(DIR+id+"_near.res")
		var box := tree.mesh.get_aabb()
		var width := 2.04*maxf(maxf(absf(box.position.x),absf(box.end.x)),maxf(absf(box.position.z),absf(box.end.z)))
		var height := maxf(box.end.y*1.04,width*2.)
		var tile := Vector2i((cells.size()+35)%8,(cells.size()+35)/8)*Vector2i(A,3*A)
		cells[id]=[(cells.size()+35),height,width,box.end.y]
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
		print((cells.size()+35)," crowns captured")
		quit(ResourceSaver.save(texture,DIR+"crowns.res"))
