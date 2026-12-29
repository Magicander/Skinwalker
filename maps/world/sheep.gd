@tool
extends "res://maps/world/animal.gd"
## Sheep. The node origin is the body centre, so turning does not swing the model.

const SHEEP_GLB := "res://props/sheep_anim.glb"
const TARGET_HEIGHT := 1.15
const WALK_SPEED := 1.15
const FLEE_SPEED := 3.6
const TURN_WALK := 1.8
const TURN_FLEE := 2.8
const BLEND := 0.28
const HOOF_CLEAR := 0.02
const REST_SINK := 0.03
const EAT_GAIN := 1.0
const REST_GAIN := 2.0
const EAT_DRAIN_REST := 1.2
const EAT_STEP := 25.0
const SPOT_MIN := 2.8
const SPOT_MAX := 6.4

var _player_anim: AnimationPlayer
var _body: Node3D
var _skel: Skeleton3D
var _mesh: MeshInstance3D
var _state := "Idle"
var _timer := 1.0
var _goal := Vector3.ZERO
var _after_walk := "Graze"
var _body_base_y := 0.0
var eat := 0.0
var rest := 0.0
var _eat_until := 25.0
var _roam_left := 0
var _last_spot := Vector3.ZERO


func setup(ground: Terrain3D, center: Vector3, radius: float) -> void:
	bind_world(ground, center, radius)
	body_radius = 0.42
	if not ResourceLoader.exists(SHEEP_GLB):
		push_warning("[sheep] missing %s" % SHEEP_GLB)
		return
	_body = load(SHEEP_GLB).instantiate()
	add_child(_body)
	# The walk clip was authored backward.
	_body.rotation.y = PI
	_fit_size()
	for n in _body.find_children("*", "", true, false):
		if str(n.name).contains("Perimeter") or str(n.name).contains("Detection"):
			n.visible = false
		if n is PhysicalBoneSimulator3D:
			n.active = false
			n.process_mode = Node.PROCESS_MODE_DISABLED
		if n is CollisionShape3D:
			n.disabled = true
		if n is StaticBody3D:
			n.collision_layer = 0
			n.collision_mask = 0
		if n is MeshInstance3D:
			n.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			_lit(n)
	for n in _body.find_children("*", "MeshInstance3D", true, false):
		if n.mesh != null and n.visible and not str(n.name).contains("Perimeter"):
			_mesh = n
			break
	_skel = _body.find_child("Skeleton3D", true, false) as Skeleton3D
	_player_anim = _body.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _player_anim == null:
		var found := _body.find_children("*", "AnimationPlayer", true, false)
		if not found.is_empty():
			_player_anim = found[0]
	if _player_anim:
		_player_anim.speed_scale = 1.0
		for clip in _player_anim.get_animation_list():
			var anim := _player_anim.get_animation(clip)
			if anim and clip != "Death":
				anim.loop_mode = Animation.LOOP_LINEAR
		_player_anim.play("Idle")
		_player_anim.advance(0.0)
	_plant()
	snap_ground()
	_keep_hooves(0.0)
	print("[sheep] grazing near the camper")
	if Engine.is_editor_hint():
		set_process(false)
	else:
		_last_spot = global_position
		_refresh_eat_until()
		_begin_move("Graze")
		set_process(true)


func _lit(mi: MeshInstance3D) -> void:
	if mi.mesh == null:
		return
	for i in mi.mesh.get_surface_count():
		var mat := mi.get_active_material(i)
		if mat == null:
			mat = StandardMaterial3D.new()
		else:
			mat = mat.duplicate()
		if mat is BaseMaterial3D:
			var skin := mat as BaseMaterial3D
			skin.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
			skin.metallic = minf(skin.metallic, 0.08)
			skin.roughness = maxf(skin.roughness, 0.72)
			mi.set_surface_override_material(i, skin)


func _fit_size() -> void:
	var height := 0.0
	for mi in _body.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		var world: AABB = mi.global_transform * mi.mesh.get_aabb()
		height = maxf(height, world.size.y)
	if height < 0.001:
		return
	_body.scale *= TARGET_HEIGHT / height


## Puts the standing pelvis on the node and the hooves on the ground.
## Foot bones sit above the hoof mesh, so the mesh itself is what gets planted.
func _plant() -> void:
	if _skel == null:
		return
	if _skel:
		_skel.force_update_all_bone_transforms()
	var pelvis := _bone("becken_02")
	if is_finite(pelvis.y):
		_body.global_position.x += global_position.x - pelvis.x
		_body.global_position.z += global_position.z - pelvis.z
	var low := _lowest_mesh()
	if is_finite(low.y):
		_body.global_position.y += global_position.y + HOOF_CLEAR - low.y
	_body_base_y = _body.position.y


func _bone(bone_name: String) -> Vector3:
	var i := _skel.find_bone(bone_name)
	return _skel.global_transform * _skel.get_bone_global_pose(i).origin


## Lowest skinned point of the sheep, in world space.
func _lowest_mesh() -> Vector3:
	var best := Vector3(global_position.x, INF, global_position.z)
	if _mesh == null or _mesh.mesh == null or _skel == null or _mesh.skin == null:
		return best
	var skin := _mesh.skin
	var arrays := _mesh.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones = arrays[Mesh.ARRAY_BONES]
	var weights = arrays[Mesh.ARRAY_WEIGHTS]
	if bones == null or weights == null:
		return best
	var stride := 8 if bones.size() >= verts.size() * 8 else 4
	for i in verts.size():
		var p := Vector3.ZERO
		var wsum := 0.0
		for b in stride:
			var w: float = weights[i * stride + b]
			if w <= 0.0001:
				continue
			var bind_i: int = bones[i * stride + b]
			var bone_i := skin.get_bind_bone(bind_i)
			if bone_i < 0:
				bone_i = _skel.find_bone(str(skin.get_bind_name(bind_i)))
			if bone_i < 0:
				continue
			p += w * (_skel.get_bone_global_pose(bone_i) * skin.get_bind_pose(bind_i) * verts[i])
			wsum += w
		if wsum <= 0.0001:
			continue
		if absf(wsum - 1.0) > 0.02:
			p /= wsum
		var world := _skel.global_transform * p
		if world.y < best.y:
			best = world
	return best


## Standing offset stays fixed while walking, so hoof animation cannot bounce the body.
## Only lying settles the belly into the grass.
func _keep_hooves(delta: float) -> void:
	if _body == null:
		return
	if _state != "Rest":
		_body.position.y = move_toward(_body.position.y, _body_base_y, maxf(delta, 0.0) * 2.4)
		return
	if _skel == null:
		return
	_skel.force_update_all_bone_transforms()
	var low := _lowest_mesh()
	var ground := global_position.y
	if terrain != null:
		ground = ground_y(low)
	var want := ground - REST_SINK
	if absf(low.y - want) > 0.002:
		_body.global_position.y += want - low.y


func _process(delta: float) -> void:
	if _player_anim == null:
		return
	tick_fear(delta)
	if scared:
		_flee(delta)
		_keep_hooves(delta)
		return
	if outside_home() and _state != "Return":
		_begin_return()
	_timer -= delta
	match _state:
		"Walk", "Return":
			var to := Vector3(_goal.x, 0.0, _goal.z) - Vector3(global_position.x, 0.0, global_position.z)
			if to.length() < 0.45:
				_arrive()
			else:
				steer(to, delta, WALK_SPEED, TURN_WALK)
		"Eat_Drink":
			_tick_eat(delta)
		"Rest":
			_tick_rest(delta)
	snap_ground()
	_keep_hooves(delta)


func on_calmed() -> void:
	if outside_home():
		_begin_return()
	else:
		_resume_needs()


func _flee(delta: float) -> void:
	_state = "Flee"
	_play("Run")
	var away := global_position - (player.global_position if player else home)
	away.y = 0.0
	if away.length() < 0.05:
		away = Vector3(1, 0, 0)
	steer(away, delta, FLEE_SPEED, TURN_FLEE)
	var next := global_position
	var span := home_radius + 8.0
	next.x = clampf(next.x, home.x - span, home.x + span)
	next.z = clampf(next.z, home.z - span, home.z + span)
	global_position = next
	snap_ground()


func _tick_eat(delta: float) -> void:
	eat = minf(100.0, eat + EAT_GAIN * delta)
	if eat < _eat_until:
		return
	_last_spot = global_position
	if eat >= 100.0:
		_begin_move("Rest")
	else:
		_refresh_eat_until()
		_begin_move("Graze")


func _tick_rest(delta: float) -> void:
	rest = minf(100.0, rest + REST_GAIN * delta)
	eat = maxf(0.0, eat - EAT_DRAIN_REST * delta)
	if rest >= 100.0:
		_begin_roam()


func _refresh_eat_until() -> void:
	_eat_until = minf(100.0, floor(eat / EAT_STEP) * EAT_STEP + EAT_STEP)


func _resume_needs() -> void:
	if eat < 100.0:
		_refresh_eat_until()
		_begin_move("Graze")
	elif rest < 100.0:
		_begin_rest()
	else:
		_begin_roam()


func _arrive() -> void:
	_last_spot = global_position
	match _after_walk:
		"Return":
			_resume_needs()
		"Rest":
			_begin_rest()
		"Roam":
			_roam_left -= 1
			if _roam_left <= 0:
				_refresh_eat_until()
				_begin_move("Graze")
			else:
				_begin_move("Roam")
		_:
			_begin_eat()


func _begin_move(kind: String) -> void:
	var from_rest := _state == "Rest"
	_after_walk = kind
	match kind:
		"Rest":
			_goal = _pick_goal_away(1.6, 3.6)
		"Roam":
			_goal = _pick_goal_away(3.2, SPOT_MAX)
		"Return":
			_goal = _pick_goal(0.0, home_radius * 0.35)
		_:
			_goal = _pick_goal_away(SPOT_MIN, SPOT_MAX)
	_state = "Walk"
	_play("Walk", 0.55 if from_rest else 0.34)
	_timer = 12.0


func _begin_return() -> void:
	_begin_move("Return")


func _begin_eat() -> void:
	_refresh_eat_until()
	_state = "Eat_Drink"
	_play("Eat_Drink")
	_timer = 40.0


func _begin_rest() -> void:
	if rest >= 100.0:
		rest = 0.0
	_state = "Rest"
	_play("Rest")
	_timer = 80.0


func _begin_roam() -> void:
	_roam_left = randi_range(2, 3)
	_begin_move("Roam")


func _pick_goal(dist_min: float, dist_max: float) -> Vector3:
	for i in 10:
		var ang := randf() * TAU
		var dist := randf_range(dist_min, dist_max)
		var goal := home + Vector3(cos(ang) * dist, 0.0, sin(ang) * dist)
		goal = place_clear(goal)
		if not _blocked(goal) and not _blocked((_flat(global_position) + _flat(goal)) * 0.5):
			return goal
	return place_clear(home)


func _pick_goal_away(dist_min: float, dist_max: float) -> Vector3:
	var sides: Array[float] = [1.0, -1.0]
	if randf() < 0.5:
		sides = [-1.0, 1.0]
	for side in sides:
		for i in 7:
			var peel := randf_range(deg_to_rad(50.0), deg_to_rad(115.0))
			var ang := yaw + side * peel
			var dist := randf_range(dist_min, dist_max)
			var goal := global_position + Vector3(-sin(ang) * dist, 0.0, -cos(ang) * dist)
			var from_home := Vector2(goal.x - home.x, goal.z - home.z)
			if from_home.length() > home_radius * 0.92:
				from_home = from_home.normalized() * home_radius * randf_range(0.35, 0.8)
				goal = Vector3(home.x + from_home.x, 0.0, home.z + from_home.y)
			goal = place_clear(goal)
			if _blocked(goal) or _blocked((_flat(global_position) + _flat(goal)) * 0.5):
				continue
			var away := Vector2(goal.x - global_position.x, goal.z - global_position.z).length()
			if away < dist_min * 0.65:
				continue
			return goal
	return _pick_goal(home_radius * 0.25, home_radius * 0.9)


func _play(clip: String, blend: float = BLEND) -> void:
	if _player_anim == null or not _player_anim.has_animation(clip):
		return
	if _player_anim.current_animation == clip and _player_anim.is_playing():
		return
	_player_anim.play(clip, blend)
