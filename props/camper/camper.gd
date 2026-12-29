extends Node3D

# Dimensions below are in GLB units. Keep physics bodies at unit scale.
const UNIT := 0.60
const CAR := Vector3(1.779, 0, 9.818)
const CAR_YAW := 0.378

@onready var shell: StaticBody3D = $Shell


func _ready() -> void:
	$Model.scale = Vector3.ONE * UNIT
	var leaf: Node3D = $"Model/Drzwi wejściowe"
	# The authored origin lies on the hinge. Keep glass, trim and curtains attached.
	$Door.position = leaf.position * UNIT
	leaf.reparent($Door, true)

	# Continuous wall panels include the fixed windows. Split only at the entrance.
	_box(Vector3(0, 1.095, -0.66), Vector3(4.44, 0.27, 9.76))
	_box(Vector3(0, 4.55, -1.08), Vector3(4.44, 0.16, 8.22))
	_box(Vector3(2.23, 2.8, -0.72), Vector3(0.2, 3.6, 9.8))
	_box(Vector3(-2.2, 2.8, -1.925), Vector3(0.22, 3.6, 7.37))
	_box(Vector3(-2.2, 2.8, 3.58), Vector3(0.22, 3.6, 1.08))
	_box(Vector3(-2.2, 4.42, 2.4), Vector3(0.22, 0.36, 1.28))
	_box(Vector3(0, 2.8, -5.59), Vector3(4.44, 3.6, 0.32))
	_box(Vector3(0, 2.0, 4.14), Vector3(4.44, 2.0, 0.43))
	_box(Vector3(0, 3.74, 3.55), Vector3(4.44, 2.05, 0.26), Basis(Vector3.RIGHT, -0.59))
	_box(Vector3(0, 0.81, 4.91), Vector3(0.5, 0.37, 1.85))

	# Ramp top runs from just below grade to the finished floor.
	var slope := Basis(Vector3.BACK, atan2(1.31, 1.78))
	_box(Vector3(-3.09, 0.575, 2.4) - slope.y * 0.1,
			Vector3(2.21, 0.2, 1.28), slope)

	var yaw := Basis(Vector3.UP, CAR_YAW)
	_box(CAR + yaw.y * 1.48, Vector3(3.43, 1.8, 9.05), yaw)
	_box(CAR + yaw * Vector3(0, 3, -1.27), Vector3(3.06, 1.3, 5.85), yaw)
	for side in [-1.0, 1.0]:
		_box(Vector3(side * 2.13, 0.85, -1.43), Vector3(0.69, 1.7, 1.75))
		for axle in [-2.01, 3.02]:
			_box(CAR + yaw * Vector3(side * 1.46, 0.78, axle),
					Vector3(0.55, 1.56, 1.56), yaw)


func _box(center: Vector3, size: Vector3, axes := Basis.IDENTITY) -> void:
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size * UNIT
	collider.shape = box
	collider.transform = Transform3D(axes, center * UNIT)
	shell.add_child(collider)
