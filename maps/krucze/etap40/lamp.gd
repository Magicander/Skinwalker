extends Node3D
var shade:=StandardMaterial3D.new()
var windows:=ShaderMaterial.new()
var light:=OmniLight3D.new()
var skin:MeshInstance3D
var coating:StandardMaterial3D

func _ready()->void:
	skin=get_node("../Model").find_children("*","MeshInstance3D")[0]
	coating=skin.get_active_material(0).duplicate()
	coating.cull_mode=BaseMaterial3D.CULL_DISABLED
	windows.shader=preload("res://maps/krucze/etap40/windows.gdshader")
	windows.set_shader_parameter("skin",coating.albedo_texture)
	position=Vector3(-.12,2.63,-.56)
	var fixture:=MeshInstance3D.new()
	var globe:=SphereMesh.new()
	globe.radius=.11
	globe.height=.13
	globe.radial_segments=16
	globe.rings=6
	shade.albedo_color=Color("#b09e7a")
	shade.emission=Color("#ffb16b")
	globe.material=shade
	fixture.mesh=globe
	fixture.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fixture)
	light.position.y=-.14
	light.light_color=Color("#ffab65")
	light.omni_range=1.08
	light.shadow_enabled=true
	light.light_cull_mask=1
	add_child(light)
	set_glow(0.)

func set_glow(power:float)->void:
	var on:=power>.0001
	light.visible=on
	light.light_energy=power*.24
	shade.emission_enabled=on
	shade.emission_energy_multiplier=power*1.35
	windows.set_shader_parameter("strength",power*.74)
	if on and not coating.next_pass:
		coating.next_pass=windows
		skin.set_surface_override_material(0,coating)
	elif not on and coating.next_pass:
		coating.next_pass=null
		skin.set_surface_override_material(0,null)
