extends "res://maps/krucze/roads/detail.gd"
## Local to the new map. Disable to compare with the earlier daylight.
@export var after_rain := true
var weather:Environment
var last_eye:=Vector3.INF


func _ready() -> void:
	super._ready()
	if not after_rain:
		set_process(false)
		return
	weather=$WorldEnvironment.environment.duplicate(true)
	$WorldEnvironment.environment=weather
	var clouds:=ShaderMaterial.new()
	clouds.shader=preload("res://maps/krucze/etap31/overcast.gdshader")
	weather.background_energy_multiplier=.72
	weather.sky=Sky.new()
	weather.sky.sky_material=clouds
	weather.ambient_light_energy=.62
	weather.fog_light_color=Color(.52,.604,.642)
	weather.fog_light_energy=.44
	weather.fog_sun_scatter=.028
	weather.fog_aerial_perspective=.27
	weather.fog_sky_affect=.07
	weather.fog_depth_begin=5.6
	weather.fog_depth_curve=1.39
	var sun:DirectionalLight3D=$Sun
	sun.light_energy=.72
	sun.light_color=Color(.965,.973,1.)
	sun.rotation=Vector3(-.49,-.69,0.)
	sun.shadow_opacity=.72
	sun.shadow_blur=1.65
	_process(0.)


func _process(_delta:float)->void:
	var cam:=get_viewport().get_camera_3d()
	if not cam: return
	var eye:=cam.global_position
	if eye.distance_squared_to(last_eye)<.49: return
	last_eye=eye
	var h:=maxf(6.,$Terrain3D.data.get_surface_height(eye))
	var coast:=(1.-smoothstep(7.,13.,h))*smoothstep(-86.,-41.,eye.x)
	var marsh:=1.-smoothstep(38.,102.,Vector2(eye.x+250,eye.z-320).length())
	var air:=smoothstep(8.,145.,eye.y-h)
	weather.fog_depth_end=lerpf(lerpf(82.+62.*coast,60.,marsh),1570.,air)
	weather.fog_density=lerpf(.994,.88,air)
	weather.fog_height=9.18
	weather.fog_height_density=.045*marsh*(1.-air)
