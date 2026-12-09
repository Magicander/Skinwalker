extends CharacterBody3D
## Simple WASD walk + mouse look. Stays on the Terrain3D forest tile.

const WALK_SPEED := 4.6
const SPRINT_SPEED := 8.2
const JUMP_VELOCITY := 4.8
const MOUSE_SENS := 0.0022
const PITCH_MIN := -1.2
const PITCH_MAX := 1.2
const MAP_MIN := -60.0
const MAP_MAX := 60.0

@onready var cam: Camera3D = $Camera3D

var _pitch := 0.0
var _spawn := Vector3(8.0, 3.0, 18.0)
var _terrain: Terrain3D


func _ready() -> void:
	_ensure_action("walk_left", KEY_A)
	_ensure_action("walk_right", KEY_D)
	_ensure_action("walk_forward", KEY_W)
	_ensure_action("walk_back", KEY_S)
	_ensure_action("walk_sprint", KEY_SHIFT)
	_ensure_action("walk_jump", KEY_SPACE)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	cam.current = true
	_terrain = get_parent().get_node_or_null("Terrain3D") as Terrain3D
	_spawn = global_position
	_snap_to_ground(true)


func _ensure_action(action: String, key: Key) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	InputMap.action_add_event(action, ev)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * MOUSE_SENS)
		_pitch = clampf(_pitch - event.relative.y * MOUSE_SENS, PITCH_MIN, PITCH_MAX)
		cam.rotation.x = _pitch
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta
	if Input.is_action_just_pressed("walk_jump") and is_on_floor():
		velocity.y = JUMP_VELOCITY

	var input_dir := Input.get_vector("walk_left", "walk_right", "walk_forward", "walk_back")
	var speed := SPRINT_SPEED if Input.is_action_pressed("walk_sprint") else WALK_SPEED
	var wish := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
	if wish.length() > 0.01:
		velocity.x = wish.x * speed
		velocity.z = wish.z * speed
	else:
		velocity.x = move_toward(velocity.x, 0.0, speed)
		velocity.z = move_toward(velocity.z, 0.0, speed)

	move_and_slide()
	_keep_on_map()


func _keep_on_map() -> void:
	var p := global_position
	p.x = clampf(p.x, MAP_MIN, MAP_MAX)
	p.z = clampf(p.z, MAP_MIN, MAP_MAX)
	if p.x != global_position.x or p.z != global_position.z:
		velocity.x = 0.0
		velocity.z = 0.0
	global_position = p
	if p.y < -8.0:
		_snap_to_ground(true)
		return
	_snap_to_ground(false)


func _snap_to_ground(force: bool) -> void:
	if _terrain == null:
		return
	var h: float = _terrain.data.get_height(global_position)
	if is_nan(h):
		global_position = _spawn
		velocity = Vector3.ZERO
		return
	if force or global_position.y < h - 0.4:
		global_position.y = h + 1.05
		velocity.y = 0.0
		_spawn = global_position
