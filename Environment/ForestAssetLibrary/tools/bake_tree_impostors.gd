extends SceneTree
## Renders every spruce to a transparent picture used for distant trees.
## godot --path <project> --script res://Environment/ForestAssetLibrary/tools/bake_tree_impostors.gd

const Impostor := preload("res://maps/world/impostor.gd")
const SRC := "res://Environment/ForestAssetLibrary/Trees/NorwaySpruce/source/"
const OUT := "res://Environment/ForestAssetLibrary/Trees/NorwaySpruce/impostors/"


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for file in ["spruce_6m_juvenile", "spruce_7m_forest", "spruce_14m_damaged", "spruce_27m_old"]:
		var view := SubViewport.new()
		view.own_world_3d = true
		view.transparent_bg = true
		view.msaa_3d = Viewport.MSAA_4X
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(view)
		var model: Node3D = load(SRC + file + ".glb").instantiate()
		view.add_child(model)
		for mi in model.find_children("*", "MeshInstance3D", true, false):
			mi.lod_bias = 16.0
			for i in mi.mesh.get_surface_count():
				var mat := mi.mesh.surface_get_material(i).duplicate() as BaseMaterial3D
				mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
				if mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
					mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
					mat.alpha_scissor_threshold = 0.45
				mi.set_surface_override_material(i, mat)
		await process_frame
		var rect := Impostor.bounds(model)
		var height := 2048
		view.size = Vector2i(maxi(int(height * rect.size.x / rect.size.y), 64), height)
		var cam := Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.keep_aspect = Camera3D.KEEP_HEIGHT
		cam.size = rect.size.y
		cam.position = Vector3(0.0, rect.get_center().y, 40.0)
		cam.far = 90.0
		view.add_child(cam)
		cam.current = true
		var env := Environment.new()
		env.background_mode = Environment.BG_COLOR
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color.WHITE
		env.ambient_light_energy = 0.55
		cam.environment = env
		var light := DirectionalLight3D.new()
		light.rotation_degrees = Vector3(-60, 25, 0)
		light.light_energy = 0.7
		light.shadow_enabled = true
		light.directional_shadow_max_distance = 90.0
		view.add_child(light)
		for f in 8:
			await process_frame
		await RenderingServer.frame_post_draw
		var img := view.get_texture().get_image()
		img.resize(img.get_width() / 4, img.get_height() / 4, Image.INTERPOLATE_LANCZOS)
		img.fix_alpha_edges()
		var err := img.save_png(ProjectSettings.globalize_path(OUT + file + ".png"))
		print("[bake] ", file, " ", img.get_size(), " frame ", rect, " err ", err)
		view.queue_free()
	quit()
