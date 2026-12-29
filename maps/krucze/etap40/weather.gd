extends "res://maps/krucze/etap34/weather.gd"

const PERIODS=["current","evening","night","morning"]
# Pitch, azimuth, light energy, shadow opacity, blur, ambient, background,
# fog energy, scatter, aerial perspective, sky mix, start, curve and lamp.
const PROFILES=[
	[-.146,1.88,.41,.83,1.94,.45,.69,.19,.022,.36,.065,4.,1.32,.68],
	[-.393,2.25,.295,.82,1.9,.34,.54,.092,.008,.18,.06,4.2,1.41,1.],
	[-.213,-1.69,.55,.72,2.2,.56,.81,.41,.057,.32,.4,1.8,1.23,0.]
]
var original:Array
var state:=Vector3.ZERO
var origin:=Vector3.ZERO
var target:=Vector3.ZERO
var elapsed:=3.
var period:="current"
var sky_mat:ShaderMaterial
var fog_colors:Array
var sun_colors:Array
var lake:ShaderMaterial
var water:Array

func _ready()->void:
	super._ready()
	var sun:DirectionalLight3D=$Sun
	original=[sun.rotation.x,sun.rotation.y,sun.light_energy,sun.shadow_opacity,sun.shadow_blur,
		weather.ambient_light_energy,weather.background_energy_multiplier,weather.fog_light_energy,
		weather.fog_sun_scatter,weather.fog_aerial_perspective,weather.fog_sky_affect,weather.fog_depth_begin,
		weather.fog_depth_curve,0.]
	sun_colors=[sun.light_color,Color("#ffac89"),Color("#c1d5ed"),Color("#dedfd4")]
	fog_colors=[weather.fog_light_color,Color("#778190"),Color("#657589"),Color("#a3b1b1")]
	sky_mat=weather.sky.sky_material
	sky_mat.shader=preload("res://maps/krucze/etap40/sky.gdshader")
	lake=$Lake.get_active_material(0).duplicate()
	$Lake.set_surface_override_material(0,lake)
	water=[lake.get_shader_parameter("shallows"),lake.get_shader_parameter("deep")]
	$Settings.setup(self)

func choose(name_id:String,instant:=false)->void:
	var i:=PERIODS.find(name_id)
	if i<0:return
	period=name_id
	origin=state
	target=Vector3.ZERO
	if i>0:target[i-1]=1.
	elapsed=3. if instant else 0.
	if instant:
		state=target
		_apply()

func _value(index:int)->float:
	var x:float=original[index]
	for i in 3:x+=state[i]*(PROFILES[i][index]-original[index])
	return x

func _color(colors:Array)->Color:
	var col:Color=colors[0]
	for i in 3:col+=(colors[i+1]-colors[0])*state[i]
	return col

func _apply()->void:
	var sun:DirectionalLight3D=$Sun
	sun.rotation=Vector3(_value(0),_value(1),0)
	sun.light_energy=_value(2)
	sun.light_color=_color(sun_colors)
	sun.shadow_opacity=_value(3)
	sun.shadow_blur=_value(4)
	weather.ambient_light_energy=_value(5)
	weather.background_energy_multiplier=_value(6)
	weather.fog_light_color=_color(fog_colors)
	weather.fog_light_energy=_value(7)
	weather.fog_sun_scatter=_value(8)
	weather.fog_aerial_perspective=_value(9)
	weather.fog_sky_affect=_value(10)
	weather.fog_depth_begin=_value(11)
	weather.fog_depth_curve=_value(12)
	$Camper/Lamp.set_glow(_value(13))
	sky_mat.set_shader_parameter("hours",state)
	var tint:=_color([Color.WHITE,Color(.35,.29,.29),Color(.06,.085,.112),Color(.62,.69,.68)])
	if $Forest.distant:$Forest.distant.set_shader_parameter("light_tint",Vector3(tint.r,tint.g,tint.b))
	var wet:=_color([Color.WHITE,Color(.81,.71,.72),Color(.45,.5,.53),Color(.77,.83,.8)])
	for i in 2:
		var token:= "shallows" if i==0 else "deep"
		var color:Color=water[i] if water[i]!=null else (Color(.31,.48,.445) if i==0 else Color(.068,.204,.239))
		lake.set_shader_parameter(token,water[i] if state==Vector3.ZERO else color*wet)
	last_eye=Vector3.INF
	_fog()

func _fog()->void:
	var previous:=last_eye
	super._process(0.)
	if previous==last_eye or not last_eye.is_finite() or state==Vector3.ZERO:return
	var h:=maxf(6.,$Terrain3D.data.get_surface_height(last_eye))
	var air:=smoothstep(8.,145.,last_eye.y-h)
	var hollow:=1.-smoothstep(8.,36.,h)
	var factor:=state.dot(Vector3(.15,.08,.21+.265*hollow))
	weather.fog_depth_end*=1.-factor*(1.-.84*air)
	weather.fog_height_density+=state.z*.028*hollow*(1.-air)
	weather.fog_density=lerpf(weather.fog_density,1.,state.z*(1.-air))

func _process(dt:float)->void:
	if elapsed>=3.:
		_fog()
		return
	elapsed=minf(3.,elapsed+dt)
	state=origin.lerp(target,smoothstep(0.,3.,elapsed)) if elapsed<3. else target
	_apply()
