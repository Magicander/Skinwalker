extends AnimatableBody3D

const DURATION := 0.7
const OPEN_ANGLE := deg_to_rad(100.0)

@onready var prompt: Label = $HUD/Prompt
@onready var panel: CollisionShape3D = $CollisionShape3D
@onready var half: Vector3 = panel.shape.size * 0.5
var walker: CharacterBody3D
var ray: RayCast3D
var radius: float
var opening := false
var progress := 0.0
var requested := false


func bind_player(player: CharacterBody3D) -> void:
	walker = player
	radius = walker.get_node("CollisionShape3D").shape.radius
	ray = RayCast3D.new()
	ray.target_position = Vector3.FORWARD * 2.0
	ray.add_exception(walker)
	ray.enabled = false
	walker.get_node("Camera3D").add_child(ray)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_E:
		requested = true


func _physics_process(delta: float) -> void:
	if not is_instance_valid(ray):
		return
	var aimed := false
	if ray.global_position.distance_squared_to(global_position) < 16.0:
		ray.force_raycast_update()
		aimed = ray.get_collider() == self
	if requested and aimed:
		opening = not opening
	requested = false
	prompt.visible = aimed
	if aimed:
		prompt.text = "[E] Zamknij drzwi" if opening else "[E] Otwórz drzwi"

	var next := move_toward(progress, 1.0 if opening else 0.0, delta / DURATION)
	if next == progress:
		return
	var angle := OPEN_ANGLE * smoothstep(0.0, 1.0, next)
	# Pause before contact. Reversing or walking away always frees the leaf.
	var offset := global_basis.inverse() * (walker.global_position - global_position)
	var future := offset.rotated(Vector3.UP, rotation.y - angle)
	var clearance := _clearance(future)
	if clearance < radius + 0.025 and clearance < _clearance(offset):
		return
	progress = next
	rotation.y = angle


func _clearance(point: Vector3) -> float:
	var p := point - panel.position
	return Vector2(maxf(absf(p.x) - half.x, 0), maxf(absf(p.z) - half.z, 0)).length()
