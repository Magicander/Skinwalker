extends MeshInstance3D
## Forest pond with a planar reflection: every frame a second camera, mirrored
## below the water, renders the scene into a texture used by the water shader.

const REFLECTION_ONLY_LAYER := 1 << 2
const NO_REFLECTION_LAYER := 1 << 1
const MAX_DISTANCE := 70.0
const RESOLUTION := 0.5

var radius := 10.0
var env: Environment

var _view: SubViewport
var _cam: Camera3D
var _mat: ShaderMaterial


func setup(size: float, noise: Texture2D) -> void:
	radius = size * 0.5
	var plane := PlaneMesh.new()
	plane.size = Vector2(size, size)
	mesh = plane
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://maps/world/world_shader.gd").fetch("res://maps/world/water.gdshader")
	_mat.set_shader_parameter("noise_tex", noise)
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layers = NO_REFLECTION_LAYER
	if Engine.is_editor_hint():
		return

	_view = SubViewport.new()
	_view.name = "Reflection"
	_view.use_hdr_2d = true
	_view.msaa_3d = Viewport.MSAA_DISABLED
	_view.positional_shadow_atlas_size = 0
	_view.mesh_lod_threshold = 6.0
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	_cam = Camera3D.new()
	_cam.cull_mask = 0xFFFFF & ~NO_REFLECTION_LAYER
	# Own light environment: no SSAO or volumetrics are paid for twice.
	env = Environment.new()
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.fog_enabled = true
	_cam.environment = env
	_view.add_child(_cam)
	_cam.current = true
	_mat.set_shader_parameter("reflection_tex", _view.get_texture())
	# After the player and its camera have moved.
	process_priority = 1000


func set_fallback(color: Color) -> void:
	_mat.set_shader_parameter("fallback_color", color)


func _process(_delta: float) -> void:
	if _view == null:
		return
	var main := get_viewport().get_camera_3d()
	if main == null or not _seen_by(main):
		_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	var want := Vector2i(Vector2(get_viewport().get_visible_rect().size) * RESOLUTION)
	want = want.max(Vector2i(64, 64))
	if _view.size != want:
		_view.size = want
	_cam.fov = main.fov
	_cam.near = main.near
	_cam.far = main.far
	var xf := main.global_transform.orthonormalized()
	var water := global_position.y
	var pos := xf.origin
	pos.y = 2.0 * water - pos.y
	# Mirror every axis; flip the up axis to keep a proper (not inside-out) rotation.
	var flip := Vector3(1.0, -1.0, 1.0)
	_cam.global_transform = Transform3D(Basis(xf.basis.x * flip, -(xf.basis.y * flip), xf.basis.z * flip), pos)
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_mat.set_shader_parameter("has_reflection", 1.0)


func _seen_by(cam: Camera3D) -> bool:
	if cam.global_position.y <= global_position.y:
		return false
	if cam.global_position.distance_to(global_position) > MAX_DISTANCE:
		return false
	for plane in cam.get_frustum():
		if plane.distance_to(global_position) > radius * 1.42:
			return false
	return true
