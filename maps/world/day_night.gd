@tool
extends Node
## Day and night. phase 0 = sunrise on the left, 0.5 = noon, 1 = sunset on the right,
## 1..2 = night with moon and stars. The mood gets darker the later it is.

const START_PHASE := 0.05
const NOON_HEIGHT := deg_to_rad(52.0)
const MOON_HEIGHT := deg_to_rad(44.0)
## The light moves in tiny steps, so shadow edges do not crawl every frame.
const STEP_SECONDS := 0.2
const FAST_FORWARD := 60.0

# phase, sky top, sky horizon, sun colour, sun energy, ambient colour, ambient energy,
# fog colour, fog density, ground mist, haze, clouds, saturation
const KEYS := [
	[0.00, Color(0.20, 0.29, 0.46), Color(0.95, 0.62, 0.42), Color(1.0, 0.60, 0.34), 1.3, Color(0.58, 0.57, 0.66), 0.80, Color(0.82, 0.67, 0.56), 0.0040, 0.110, 0.0060, 0.32, 1.10],
	[0.14, Color(0.21, 0.41, 0.70), Color(0.80, 0.83, 0.84), Color(1.0, 0.88, 0.70), 2.1, Color(0.62, 0.70, 0.76), 0.72, Color(0.74, 0.79, 0.80), 0.0030, 0.055, 0.0050, 0.30, 1.12],
	[0.40, Color(0.24, 0.41, 0.64), Color(0.72, 0.78, 0.81), Color(1.0, 0.95, 0.86), 1.9, Color(0.60, 0.67, 0.72), 0.68, Color(0.66, 0.71, 0.73), 0.0040, 0.025, 0.0045, 0.45, 1.02],
	[0.62, Color(0.27, 0.35, 0.46), Color(0.60, 0.65, 0.68), Color(1.0, 0.91, 0.78), 1.35, Color(0.50, 0.56, 0.62), 0.58, Color(0.52, 0.57, 0.60), 0.0065, 0.045, 0.0060, 0.66, 0.90],
	[0.82, Color(0.19, 0.24, 0.34), Color(0.58, 0.48, 0.42), Color(1.0, 0.70, 0.44), 1.1, Color(0.40, 0.43, 0.52), 0.46, Color(0.42, 0.40, 0.41), 0.0090, 0.070, 0.0070, 0.58, 0.86],
	[0.96, Color(0.09, 0.12, 0.24), Color(0.66, 0.30, 0.17), Color(1.0, 0.36, 0.16), 0.8, Color(0.27, 0.30, 0.43), 0.42, Color(0.21, 0.17, 0.19), 0.0120, 0.095, 0.0080, 0.45, 0.88],
	[1.06, Color(0.035, 0.055, 0.13), Color(0.27, 0.15, 0.17), Color(0.8, 0.25, 0.15), 0.0, Color(0.22, 0.27, 0.44), 1.25, Color(0.075, 0.075, 0.115), 0.0150, 0.115, 0.0090, 0.30, 0.72],
	[1.22, Color(0.005, 0.008, 0.020), Color(0.018, 0.026, 0.044), Color(0.8, 0.25, 0.15), 0.0, Color(0.12, 0.17, 0.29), 0.62, Color(0.016, 0.022, 0.034), 0.0180, 0.135, 0.0100, 0.20, 0.60],
	[1.80, Color(0.004, 0.006, 0.016), Color(0.013, 0.019, 0.034), Color(0.8, 0.3, 0.2), 0.0, Color(0.11, 0.155, 0.27), 0.45, Color(0.012, 0.017, 0.028), 0.0200, 0.150, 0.0110, 0.24, 0.55],
	[1.94, Color(0.05, 0.08, 0.16), Color(0.26, 0.18, 0.19), Color(1.0, 0.45, 0.25), 0.0, Color(0.26, 0.29, 0.40), 0.30, Color(0.17, 0.15, 0.18), 0.0100, 0.135, 0.0080, 0.28, 0.85],
	[2.00, Color(0.20, 0.29, 0.46), Color(0.95, 0.62, 0.42), Color(1.0, 0.60, 0.34), 1.3, Color(0.58, 0.57, 0.66), 0.80, Color(0.82, 0.67, 0.56), 0.0040, 0.110, 0.0060, 0.32, 1.10],
]

var day_minutes := 30.0
var night_minutes := 15.0
var phase := START_PHASE
var sun: DirectionalLight3D
var moon: DirectionalLight3D
var env: Environment
var pond: Node
## Tree shadow quads that have to face the light.
var shadow_materials: Array[ShaderMaterial] = []

var _sky_mat: ShaderMaterial
var _mist_mat: ShaderMaterial
var _pending := 0.0


func setup(forest: Node3D, sun_light: DirectionalLight3D, world: WorldEnvironment, noise: Texture2D, heights: Texture2D, origin: Vector3, map_size: float, pond_pos: Vector3, pond_radius: float) -> void:
	sun = sun_light
	_set_quality()
	if not Engine.is_editor_hint():
		get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
		get_viewport().size_changed.connect(_fit_resolution)
		_fit_resolution()
	_style_light(sun, 0.55)
	moon = DirectionalLight3D.new()
	moon.name = "Moon"
	forest.add_child(moon)
	_style_light(moon, 0.9)
	moon.light_color = Color(0.56, 0.68, 0.95)

	_sky_mat = ShaderMaterial.new()
	_sky_mat.shader = preload("res://maps/world/world_shader.gd").fetch("res://maps/world/sky.gdshader")
	_sky_mat.set_shader_parameter("noise_tex", noise)
	var sky := Sky.new()
	sky.sky_material = _sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL

	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 4.0
	# Ambient occlusion: dark contact under trees, bushes and the camper.
	env.ssao_enabled = true
	env.ssao_radius = 1.4
	env.ssao_intensity = 2.6
	env.ssao_power = 1.6
	env.ssao_detail = 0.4
	env.ssao_light_affect = 0.12
	# Volumetric light. Density comes from the mist volume below.
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.0
	env.volumetric_fog_anisotropy = 0.62
	env.volumetric_fog_length = 72.0
	env.volumetric_fog_detail_spread = 2.0
	env.volumetric_fog_ambient_inject = 0.55
	env.volumetric_fog_sky_affect = 0.35
	env.volumetric_fog_temporal_reprojection_enabled = true
	env.volumetric_fog_temporal_reprojection_amount = 0.92
	# Distance fog takes over where the volume ends.
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_energy = 1.0
	env.fog_sun_scatter = 0.12
	env.fog_aerial_perspective = 0.25
	env.fog_sky_affect = 0.12
	env.glow_enabled = true
	env.glow_intensity = 0.45
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.1
	env.adjustment_enabled = true
	world.environment = env

	_mist_mat = ShaderMaterial.new()
	_mist_mat.shader = preload("res://maps/world/world_shader.gd").fetch("res://maps/world/mist.gdshader")
	_mist_mat.set_shader_parameter("height_map", heights)
	_mist_mat.set_shader_parameter("noise_tex", noise)
	_mist_mat.set_shader_parameter("map_origin", Vector2(origin.x, origin.z))
	_mist_mat.set_shader_parameter("map_size", map_size)
	_mist_mat.set_shader_parameter("pond", pond_pos)
	_mist_mat.set_shader_parameter("pond_radius", pond_radius)
	var mist := FogVolume.new()
	mist.name = "Mist"
	mist.shape = RenderingServer.FOG_VOLUME_SHAPE_WORLD
	mist.material = _mist_mat
	forest.add_child(mist)
	apply()


func jump_to(new_phase: float) -> void:
	phase = fposmod(new_phase, 2.0)
	apply()


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or env == null:
		return
	var speed := FAST_FORWARD if Input.is_physical_key_pressed(KEY_T) else 1.0
	# First sunset comes exactly day_minutes after the game starts.
	var rate := (1.0 - START_PHASE) / (day_minutes * 60.0) if phase < 1.0 else 1.0 / (night_minutes * 60.0)
	phase = fposmod(phase + delta * rate * speed, 2.0)
	_pending += delta * speed
	if _pending >= STEP_SECONDS:
		_pending = 0.0
		apply()


func apply() -> void:
	var i := 0
	while i < KEYS.size() - 2 and phase >= KEYS[i + 1][0]:
		i += 1
	var a: Array = KEYS[i]
	var b: Array = KEYS[i + 1]
	var t := smoothstep(0.0, 1.0, (phase - a[0]) / (b[0] - a[0]))
	var k := []
	for n in range(a.size()):
		k.append(lerp(a[n], b[n], t))

	var sun_dir := _arc(phase, NOON_HEIGHT)
	var moon_dir := _arc(phase - 1.0, MOON_HEIGHT)
	var night := smoothstep(-0.05, -0.30, sun_dir.y)
	var sun_up := smoothstep(-0.03, 0.10, sun_dir.y)
	var moon_up := smoothstep(0.02, 0.22, moon_dir.y) * night

	_aim(sun, sun_dir)
	sun.light_color = k[3]
	sun.light_energy = k[4] * sun_up
	sun.light_volumetric_fog_energy = lerpf(0.75, 1.6, smoothstep(0.05, 0.35, sun_dir.y))
	sun.visible = sun.light_energy > 0.005
	_aim(moon, moon_dir)
	moon.light_energy = 0.3 * moon_up
	moon.light_volumetric_fog_energy = 1.3
	moon.visible = moon.light_energy > 0.003 and not sun.visible
	var caster := sun_dir if sun.visible else moon_dir
	for mat in shadow_materials:
		mat.set_shader_parameter("light_dir", caster)

	env.ambient_light_color = k[5]
	env.ambient_light_energy = k[6]
	env.fog_light_color = k[7]
	env.fog_density = k[8]
	env.adjustment_saturation = k[12]
	_mist_mat.set_shader_parameter("ground_density", k[9])
	_mist_mat.set_shader_parameter("haze_density", k[10])

	_sky_mat.set_shader_parameter("sun_dir", sun_dir)
	_sky_mat.set_shader_parameter("moon_dir", moon_dir)
	_sky_mat.set_shader_parameter("top_color", k[1])
	_sky_mat.set_shader_parameter("horizon_color", k[2])
	_sky_mat.set_shader_parameter("sun_color", k[3])
	_sky_mat.set_shader_parameter("sun_power", sun_up)
	_sky_mat.set_shader_parameter("cloud_cover", k[11])
	_sky_mat.set_shader_parameter("night", night)
	_sky_mat.set_shader_parameter("star_turn", phase * 0.9)

	if pond:
		pond.set_fallback(k[2])
		var mirror: Environment = pond.env
		if mirror:
			mirror.sky = env.sky
			mirror.ambient_light_color = env.ambient_light_color
			mirror.ambient_light_energy = env.ambient_light_energy
			mirror.fog_light_color = env.fog_light_color
			# No volumetric mist in the mirror, so its plain fog is a bit thicker.
			mirror.fog_density = env.fog_density * 1.6
			mirror.fog_sky_affect = env.fog_sky_affect


## Direction to the light: rises on the left (-X), sets on the right (+X), seen from the start.
func _arc(p: float, top: float) -> Vector3:
	var ang := p * PI
	return Vector3(-cos(ang), sin(ang) * sin(top), -sin(ang) * cos(top)).normalized()


func _aim(light: DirectionalLight3D, to_light: Vector3) -> void:
	var up := Vector3.UP if absf(to_light.y) < 0.98 else Vector3.RIGHT
	light.global_transform = Transform3D(Basis.looking_at(-to_light, up), Vector3.ZERO)


func _style_light(light: DirectionalLight3D, angular_size: float) -> void:
	light.shadow_enabled = true
	# A light with a real angular size gives shadows that get softer with distance.
	light.light_angular_distance = angular_size
	light.shadow_blur = 1.3
	light.shadow_opacity = 0.92
	light.shadow_bias = 0.06
	light.shadow_normal_bias = 1.4
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	light.directional_shadow_split_1 = 0.22
	light.directional_shadow_blend_splits = true
	light.directional_shadow_max_distance = 80.0
	light.directional_shadow_fade_start = 0.85
	light.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY


## The 3D picture is drawn at about 700 lines in big windows and sharpened with FSR.
func _fit_resolution() -> void:
	var lines := float(get_window().size.y)
	if lines < 1.0:
		return
	get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if lines > 720.0 else Viewport.SCALING_3D_MODE_BILINEAR
	get_viewport().scaling_3d_scale = clampf(700.0 / lines, 0.5, 0.8)


func _set_quality() -> void:
	RenderingServer.directional_shadow_atlas_set_size(4096, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM)
	RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_MEDIUM, true, 0.5, 2, 45.0, 70.0)
	RenderingServer.sub_surface_scattering_set_quality(RenderingServer.SUB_SURFACE_SCATTERING_QUALITY_LOW)
	RenderingServer.sub_surface_scattering_set_scale(0.05, 0.02)
	RenderingServer.environment_set_volumetric_fog_volume_size(80, 64)
	RenderingServer.environment_set_volumetric_fog_filter_active(true)
