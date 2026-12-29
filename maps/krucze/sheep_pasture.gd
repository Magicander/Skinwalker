extends Node3D
## Sheep by the Krucze camper. Trailer is an OBB we walk around; trees use physics layer 2.

const SheepScript := preload("res://maps/world/sheep.gd")
const HOME := Vector3(-130.4, 0.0, 132.6)
const HOME_R := 8.5
const LAKE := 6.4
const TREE_MASK := 2
const VAN_PAD := 0.85


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	await get_tree().physics_frame
	await get_tree().physics_frame
	var terrain := get_parent().get_node_or_null("Terrain3D") as Terrain3D
	if terrain == null:
		push_warning("[sheep] no Terrain3D on jezioro")
		return
	var pos := HOME
	if point_blocked(pos, 0.55):
		pos = clear_point(pos, 0.55)
	pos.y = _height(terrain, pos)
	var sheep: Node3D = SheepScript.new()
	sheep.name = "Sheep"
	add_child(sheep)
	sheep.global_position = pos
	sheep.setup(terrain, pos, HOME_R)
	print("[krucze] sheep at %s" % sheep.global_position)


func point_blocked(pos: Vector3, radius: float) -> bool:
	if _in_van(pos, radius):
		return true
	var terrain := get_parent().get_node_or_null("Terrain3D") as Terrain3D
	var h := _height(terrain, pos)
	if h < LAKE:
		return true
	var space := get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = radius
	q.shape = ball
	q.transform = Transform3D(Basis.IDENTITY, Vector3(pos.x, h + maxf(radius, 0.35) + 0.25, pos.z))
	q.collision_mask = TREE_MASK
	q.collide_with_areas = false
	return not space.intersect_shape(q, 1).is_empty()


func clear_point(goal: Vector3, radius: float) -> Vector3:
	if not point_blocked(goal, radius):
		return goal
	var from := _van_center()
	var away := Vector3(goal.x - from.x, 0.0, goal.z - from.z)
	if away.length() < 0.05:
		away = Vector3(1, 0, 0)
	away = away.normalized()
	for ring in range(1, 12):
		var dist := 0.45 * float(ring)
		var try := goal + away * dist
		if not point_blocked(try, radius):
			return try
		for k in 6:
			var ang := TAU * float(k) / 6.0
			try = goal + Vector3(cos(ang), 0.0, sin(ang)) * dist
			if not point_blocked(try, radius):
				return try
	return goal


func _in_van(pos: Vector3, radius: float) -> bool:
	var van := get_parent().get_node_or_null("Camper") as Node3D
	if van == null:
		return false
	var local := van.global_transform.affine_inverse() * pos
	var pad := radius + VAN_PAD
	# Body 2.62 x 5.45 plus hitch sticking out +Z.
	return absf(local.x) < 1.31 + pad and local.z > -3.25 - pad and local.z < 3.35 + pad


func _van_center() -> Vector3:
	var van := get_parent().get_node_or_null("Camper") as Node3D
	if van == null:
		return HOME
	return van.global_position


func _height(terrain: Terrain3D, pos: Vector3) -> float:
	if terrain == null or terrain.data == null:
		return pos.y
	var h := terrain.data.get_height(pos)
	if is_nan(h) or not is_finite(h):
		h = terrain.data.get_surface_height(pos)
	return h if is_finite(h) else pos.y
