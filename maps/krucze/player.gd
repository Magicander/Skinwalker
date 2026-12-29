extends CharacterBody3D
## Only the Krucze scene uses this controller. Positions refer to capsule feet.

const LIMIT := 500.0
const LAKE := 6.0
const WADING := 0.40
const SKY_LIMIT := LAKE + 600.0
const WALK := 4.6
const SPRINT := 8.2
const JUMP := 4.8
const FLY := 18.0
const FAST_FLY := 60.0
const MOUSE := 0.0022
const WALK_PITCH := 1.2
const FLIGHT_PITCH := deg_to_rad(89.0)
const GROUND_MASK := 1
const LAND_NORMAL := 0.80 # Leave margin below the 45 degree walk limit.
const SEARCH_BUDGET := 1024
const LAND_CLEARANCE := 0.125
const CONTACTS := [Vector3.ZERO, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]

@onready var terrain: Terrain3D = $"../Terrain3D"
@onready var camera: Camera3D = $Camera3D
@onready var collider: CollisionShape3D = $CollisionShape3D
@onready var focus: Marker3D = $LandingFocus
@onready var hud: CanvasLayer = $HUD
@onready var mode: Label = $HUD/Panel/Column/Mode
@onready var readings: Label = $HUD/Panel/Column/Readings
@onready var spawn := global_position
@onready var last_safe := spawn
@onready var walking_layer := collision_layer
@onready var walking_mask := collision_mask

var flying := false
var landing := false
var _pitch := 0.0
var _toggle := false
var _starting := true
var _hud_time := 0.0
var _ring := 0
var _sample := 0
var _candidate := Vector3.INF
var _waiting := 0
var _fallback := 0
var _ground_ray := PhysicsRayQueryParameters3D.new()
var _clearance := PhysicsShapeQueryParameters3D.new()


func _ready() -> void:
	for pair in [["walk_left", KEY_A], ["walk_right", KEY_D], ["walk_forward", KEY_W],
			["walk_back", KEY_S], ["walk_jump", KEY_SPACE], ["walk_sprint", KEY_SHIFT],
			["krucze_descend", KEY_CTRL]]:
		if not InputMap.has_action(pair[0]):
			var key := InputEventKey.new()
			key.physical_keycode = pair[1]
			InputMap.add_action(pair[0])
			InputMap.action_add_event(pair[0], key)
	_ground_ray.collision_mask = GROUND_MASK
	_clearance.shape = collider.shape
	_clearance.collision_mask = walking_mask
	_clearance.exclude = [get_rid()]
	terrain.set_camera(camera)
	terrain.collision_target = self
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * MOUSE)
		var limit := FLIGHT_PITCH if flying else WALK_PITCH
		_pitch = clampf(_pitch - event.relative.y * MOUSE, -limit, limit)
		camera.rotation.x = _pitch
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED
		elif event.physical_keycode == KEY_L:
			_toggle = true


func _physics_process(delta: float) -> void:
	if _starting:
		var floor_point := _support(spawn)
		if not floor_point.is_finite():
			return
		global_position = floor_point
		last_safe = floor_point
		_starting = false
	if _toggle:
		_toggle = false
		if not flying or landing:
			_enter_flight()
		else:
			_begin_landing()
	if landing:
		_find_landing()
	elif flying:
		_fly(delta)
	else:
		_walk(delta)
	if flying:
		_update_hud(delta)


func _walk(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta
	elif Input.is_action_just_pressed("walk_jump"):
		velocity.y = JUMP
	var axes := Input.get_vector("walk_left", "walk_right", "walk_forward", "walk_back")
	var speed := SPRINT if Input.is_action_pressed("walk_sprint") else WALK
	var wish := (basis * Vector3(axes.x, 0, axes.y)).normalized() * speed
	velocity.x = wish.x
	velocity.z = wish.z
	var before := global_position
	move_and_slide()
	var p := global_position
	p.x = clampf(p.x, -LIMIT, LIMIT)
	p.z = clampf(p.z, -LIMIT, LIMIT)
	var height := terrain.data.get_surface_height(p)
	# Dry atlas cells are above the lake. Reject a step into deep water even mid-jump.
	if not is_finite(height) or p.y < height - 0.4:
		_enter_flight()
		_begin_landing(true)
		return
	if height < LAKE - WADING:
		p.x = before.x
		p.z = before.z
		velocity.x = 0
		velocity.z = 0
	elif is_on_floor() and height > LAKE + 0.25 and get_floor_normal().y > LAND_NORMAL:
		last_safe = p
	global_position = p


func _enter_flight() -> void:
	flying = true
	landing = false
	collision_mask = 0
	collision_layer = 0
	terrain.collision_target = self
	velocity = Vector3.ZERO
	hud.visible = true
	_hud_time = 0.0


func _fly(delta: float) -> void:
	var axes := Input.get_vector("walk_left", "walk_right", "walk_forward", "walk_back")
	var up := Input.get_axis("krucze_descend", "walk_jump")
	var direction := camera.global_basis * Vector3(axes.x, 0, axes.y) + Vector3.UP * up
	var speed := FAST_FLY if Input.is_action_pressed("walk_sprint") else FLY
	var p := global_position + direction.normalized() * speed * delta
	p.x = clampf(p.x, -LIMIT, LIMIT)
	p.z = clampf(p.z, -LIMIT, LIMIT)
	var h := terrain.data.get_surface_height(p)
	if is_finite(h):
		p.y = clampf(p.y, maxf(h, LAKE) + 1.0, SKY_LIMIT)
		global_position = p


func _begin_landing(recover := false) -> void:
	landing = true
	_ring = 0
	_sample = 0
	_candidate = Vector3.INF
	_fallback = 1 if recover else 0
	_hud_time = 0.0


func _find_landing() -> void:
	# Bounded search in expanding rings. Never move the camera to a speculative site.
	if not _candidate.is_finite():
		_candidate = _next_site()
		if not _candidate.is_finite():
			return
		focus.global_position = _candidate
		terrain.collision_target = focus
		_waiting = 0
		return
	var point := _support(_candidate)
	if point == Vector3.INF: # Streaming may still be catching up with a long flight.
		_waiting += 1
		if _waiting < 30:
			return
	if not point.is_finite():
		_candidate = Vector3.INF
		return
	global_position = point
	last_safe = point
	velocity = Vector3.ZERO
	collision_layer = walking_layer
	collision_mask = walking_mask
	terrain.collision_target = self
	_pitch = clampf(_pitch, -WALK_PITCH, WALK_PITCH)
	camera.rotation.x = _pitch
	landing = false
	flying = false
	hud.visible = false


func _next_site() -> Vector3:
	if _fallback == 1:
		_fallback = 2
		return last_safe
	if _fallback == 2:
		return spawn
	for attempt in SEARCH_BUDGET:
		var radius := _ring * 0.5 if _ring < 16 else 8.0 + (_ring - 16) * 1.5
		if radius > 220.0:
			_fallback = 1
			break
		var count := maxi(1, ceili(TAU * radius / (0.50 if radius <= 8.0 else 1.5)))
		var angle := TAU * _sample / count
		var p := global_position + Vector3(cos(angle), 0, sin(angle)) * radius
		_sample += 1
		if _sample >= count:
			_sample = 0
			_ring += 1
		if absf(p.x) > LIMIT or absf(p.z) > LIMIT:
			continue
		p.y = terrain.data.get_surface_height(p)
		if not is_finite(p.y) or p.y < LAKE + 0.12:
			continue
		if terrain.data.get_normal(p).y < LAND_NORMAL:
			continue
		# Reject solid props before moving the collision focus (e.g. over the van).
		# The shape is checked again against the actual hit height after streaming.
		_clearance.transform = Transform3D(Basis.IDENTITY, p + collider.position + Vector3.UP * LAND_CLEARANCE)
		if get_world_3d().direct_space_state.intersect_shape(_clearance, 1).is_empty():
			return p
	return Vector3.INF


func _support(p: Vector3) -> Vector3:
	# +INF = wait for terrain physics. -INF = reject site and continue searching.
	var space := get_world_3d().direct_space_state
	var center_y := terrain.data.get_surface_height(p)
	if not is_finite(center_y):
		return Vector3.INF
	p.y = center_y
	for axis in CONTACTS:
		var probe: Vector3 = p + axis * 0.33
		_ground_ray.from = probe + Vector3.UP
		_ground_ray.to = probe + Vector3.DOWN
		var hit := space.intersect_ray(_ground_ray)
		if hit.is_empty():
			return Vector3.INF
		if hit.normal.y < LAND_NORMAL or hit.position.y < LAKE + 0.06:
			return -Vector3.INF
		if axis == Vector3.ZERO:
			p.y = hit.position.y
		elif absf(hit.position.y - p.y) > 0.28:
			return -Vector3.INF
	# Lift just enough for the round bottom to clear inclined surfaces.
	p.y += LAND_CLEARANCE
	_clearance.transform = Transform3D(Basis.IDENTITY, p + collider.position)
	if not space.intersect_shape(_clearance, 1).is_empty():
		return -Vector3.INF
	return p


func _update_hud(delta: float) -> void:
	_hud_time -= delta
	if _hud_time > 0:
		return
	_hud_time = 0.12
	var p := global_position
	var h := terrain.data.get_surface_height(p)
	var surface := "wodą" if h < LAKE else "gruntem"
	mode.text = ("LĄDOWANIE" if landing else "LOT") + "    ·    JEZIORO KRUCZE"
	readings.text = "X %.1f    Y %.1f    Z %.1f    |    %.1f m nad %s    |    %d FPS" % [
		p.x, p.y, p.z, p.y - maxf(h, LAKE), surface, Engine.get_frames_per_second()]
