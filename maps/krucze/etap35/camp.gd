extends Node3D
const TABLE=preload("res://maps/krucze/etap35/meshes/picnic_near.res")
const STONES=[
	preload("res://maps/krucze/etap35/meshes/moss350_near.res"),
	preload("res://maps/krucze/etap35/meshes/moss351_near.res"),
	preload("res://maps/krucze/etap35/meshes/moss352_near.res"),
	preload("res://maps/krucze/etap35/meshes/moss353_near.res"),
	preload("res://maps/krucze/etap35/meshes/moss354_near.res"),
	preload("res://maps/krucze/etap35/meshes/moss355_near.res"),
]

func _mesh(resource:Mesh,at:Vector3)->MeshInstance3D:
	var part:=MeshInstance3D.new()
	part.mesh=resource
	part.position=at
	add_child(part)
	return part

func _box(body:StaticBody3D,at:Vector3,size:Vector3)->void:
	var part:=CollisionShape3D.new()
	var shape:=BoxShape3D.new()
	shape.size=size
	part.shape=shape
	part.position=at
	body.add_child(part)

func _ready()->void:
	var table:=_mesh(TABLE,Vector3(-142.35,22.242,133.65))
	table.rotation.y=.10
	var body:=StaticBody3D.new()
	body.name="Picnic"
	body.collision_layer=2
	body.collision_mask=4
	body.transform=table.transform
	add_child(body)
	_box(body,Vector3(0,.66,0),Vector3(1.24,.17,3.01))
	for side in [-1.,1.]:
		_box(body,Vector3(.94*side,.395,0),Vector3(.36,.12,3.01))
		_box(body,Vector3(0,.29,side*.95),Vector3(1.82,.58,.13))
	var rng:=RandomNumberGenerator.new()
	rng.seed=3511
	var center:=Vector3(-141.8,22.253,137.65)
	for i in 12:
		var theta:=i*TAU/12+rng.randf_range(-.035,.035)
		var rock:Mesh=STONES[(i*5+i/6)%6]
		var size:=rock.get_aabb().size
		var factor:=rng.randf_range(.338,.405)/maxf(size.x,size.z)
		var offset:=Vector3(cos(theta),0,sin(theta))*rng.randf_range(.585,.655)
		var stone:=_mesh(rock,center+offset-Vector3.UP*size.y*factor*.29)
		stone.scale=Vector3.ONE*factor
		stone.rotation.y=rng.randf_range(0,TAU)
