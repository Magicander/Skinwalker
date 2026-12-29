@tool
extends Node3D
## Shared animal brain. See mechaniki_zwierzat.md.
## A species fills in its own calm behaviour; this file handles home, fear, ground and obstacles.

const CALM_AFTER := 5.0
const SCARE_RANGE := 16.0
const CLOSE_RANGE := 7.0

var home := Vector3.ZERO
var home_radius := 8.0
var roam_radius := 14.0
var terrain: Terrain3D
var player: Node3D
var body_radius := 0.42

var scared := false
var calm_left := 0.0
var yaw := 0.0
var _avoid_sign := 1.0
var _ground_y := NAN


func bind_world(ground: Terrain3D, center: Vector3, radius: float) -> void:
	terrain = ground
	home = center
	home_radius = radius
	roam_radius = radius + 6.0
	_find_player()


func tick_fear(delta: float) -> void:
	if _player_threatens():
		scared = true
		calm_left = CALM_AFTER
	elif scared:
		calm_left -= delta
		if calm_left <= 0.0:
			scared = false
			calm_left = 0.0
			on_calmed()


func outside_home() -> bool:
	return _flat(global_position).distance_to(_flat(home)) > home_radius


## Turns toward `dir` while walking. Never spins in place; a reverse is a loop.
## Trees, bushes and rocks are steered around instead of walked through.
func steer(dir: Vector3, delta: float, speed: float, turn_rate: float) -> bool:
	dir = _flat(dir)
	if dir.length() < 0.001:
		return true
	dir = dir.normalized()
	var want := atan2(-dir.x, -dir.z)
	var err := absf(angle_difference(yaw, want))
	var radius := 0.9
	if err > deg_to_rad(90.0):
		radius = 1.55
	elif err > deg_to_rad(40.0):
		radius = 1.2
	var rate := clampf(speed / maxf(radius, 0.2), 0.5, turn_rate)
	if err < deg_to_rad(16.0):
		rate = turn_rate
	yaw = rotate_toward(yaw, want, rate * delta)
	rotation.y = yaw
	var go := speed
	if err > deg_to_rad(80.0):
		go = speed * 0.9
	var forward := -global_transform.basis.z
	forward.y = 0.0
	if forward.length() > 0.001:
		var ahead := global_position + forward.normalized() * 1.15
		if _blocked(ahead):
			var around := _flat(ahead - global_position).rotated(Vector3.UP, _avoid_sign * 1.15)
			if around.length() > 0.001 and _blocked(global_position + around.normalized() * 0.9):
				_avoid_sign *= -1.0
				around = _flat(ahead - global_position).rotated(Vector3.UP, _avoid_sign * 1.15)
			if around.length() > 0.001:
				dir = (dir + around.normalized() * 1.4).normalized()
				want = atan2(-dir.x, -dir.z)
				yaw = rotate_toward(yaw, want, turn_rate * delta)
				rotation.y = yaw
				forward = -global_transform.basis.z
				forward.y = 0.0
		if forward.length() > 0.001:
			_step(forward.normalized() * go * delta)
	snap_ground()
	return err > deg_to_rad(18.0)


func face_point(goal: Vector3, delta: float, turn_rate: float) -> float:
	var to := _flat(goal) - _flat(global_position)
	if to.length() < 0.001:
		return 0.0
	var want := atan2(-to.x, -to.z)
	yaw = rotate_toward(yaw, want, turn_rate * delta)
	rotation.y = yaw
	_push_free()
	return absf(angle_difference(yaw, want))


func snap_ground() -> void:
	var h := ground_y(global_position)
	if is_nan(_ground_y):
		_ground_y = h
	elif absf(h - _ground_y) < 0.035:
		h = _ground_y
	else:
		_ground_y = lerpf(_ground_y, h, 0.35)
		h = _ground_y
	global_position.y = h


func ground_y(at: Vector3) -> float:
	if terrain == null or terrain.data == null:
		return at.y
	var h := terrain.data.get_height(at)
	if is_nan(h) or not is_finite(h):
		h = terrain.data.get_surface_height(at)
	return h if is_finite(h) else at.y


func on_calmed() -> void:
	pass


func place_clear(goal: Vector3) -> Vector3:
	var world := get_parent()
	if world != null and world.has_method("clear_point"):
		return world.clear_point(goal, body_radius)
	return goal


func _step(step: Vector3) -> void:
	var next := global_position + step
	if not _blocked(next):
		global_position = next
		return
	for mag in [0.7, 1.15, 1.7]:
		for s in [_avoid_sign, -_avoid_sign]:
			var side := step.rotated(Vector3.UP, s * mag)
			if not _blocked(global_position + side):
				global_position += side
				_avoid_sign = s
				return
	_push_free()


func _push_free() -> void:
	if not _blocked(global_position):
		return
	var world := get_parent()
	if world != null and world.has_method("clear_point"):
		var freed: Vector3 = world.clear_point(global_position, body_radius)
		global_position.x = freed.x
		global_position.z = freed.z


func _blocked(pos: Vector3) -> bool:
	var world := get_parent()
	if world != null and world.has_method("point_blocked"):
		return world.point_blocked(pos, body_radius)
	return false


func _find_player() -> void:
	if player != null:
		return
	var root := get_parent()
	if root == null:
		return
	player = root.get_node_or_null("Player") as Node3D
	if player == null:
		player = root.get_node_or_null("Walker") as Node3D
	if player == null and root.get_parent() != null:
		player = root.get_parent().get_node_or_null("Player") as Node3D
		if player == null:
			player = root.get_parent().get_node_or_null("Walker") as Node3D


func _player_threatens() -> bool:
	_find_player()
	if player == null:
		return false
	if player.has_method("is_crouching") and player.is_crouching():
		return false
	if player.has_method("is_sprinting"):
		if not player.is_sprinting():
			return false
	elif not Input.is_action_pressed("walk_sprint"):
		return false
	if "flying" in player and player.flying:
		return false
	var here := _flat(global_position)
	var there := _flat(player.global_position)
	var dist := here.distance_to(there)
	if dist > SCARE_RANGE:
		return false
	var vel := Vector3.ZERO
	if player is CharacterBody3D:
		vel = (player as CharacterBody3D).velocity
		vel.y = 0.0
	if vel.length() < 1.0:
		return false
	var toward := (here - there).normalized()
	return vel.normalized().dot(toward) > 0.25 or dist < CLOSE_RANGE


func _flat(p: Vector3) -> Vector3:
	return Vector3(p.x, 0.0, p.z)
