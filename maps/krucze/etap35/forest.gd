extends "res://maps/krucze/etap34/forest.gd"

var sector_origin:=Vector2i(-999,-999)
var nearby:Dictionary
@onready var walker:=get_node_or_null("../Player") as Node3D

func _ready() -> void:
	super._ready()
	for i in variants.size():
		var tag:=variants[i]
		if tag in ["sap35","brush35"]:
			dense[i]=1
			limits[i]=58.
			near_limits[i]=17.
			contact_range[i]=42.
		elif tag.begins_with("fern35"):
			near_limits[i]=12.
			contact_range[i]=23.
		elif tag.begins_with("moss35") or tag.begins_with("crag35"):
			near_limits[i]=10.
			contact_range[i]=26.
	nearby=bodies.duplicate()
	process_physics_priority=-50
	_physics_process(0.)

func _physics_process(_dt:float) -> void:
	if not walker: return
	var p:=walker.global_position
	var center:=Vector2i(floori(p.x/TREE),floori(p.z/TREE))
	if center==sector_origin: return
	sector_origin=center
	var space:=get_world_3d().space
	var wanted:Dictionary
	# Keep fallback spawn and a generous margin for flight and landing searches.
	for x in range(-8,9):
		for z in range(-8,9):
			var key:=center+Vector2i(x,z)
			if bodies.has(key): wanted[key]=bodies[key]
	for x in range(-6,-3):
		for z in range(3,6):
			var key:=Vector2i(x,z)
			if bodies.has(key): wanted[key]=bodies[key]
	for key in nearby:
		if not wanted.has(key): PhysicsServer3D.body_set_space(nearby[key],RID())
	for key in wanted:
		if not nearby.has(key): PhysicsServer3D.body_set_space(wanted[key],space)
	nearby=wanted
