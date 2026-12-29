extends RefCounted
## Shared by the forest and by the tool that bakes tree pictures, so both use the same frame.


## Front view rectangle around a model, centred on its trunk.
static func bounds(model: Node3D) -> Rect2:
	var to_model := model.global_transform.affine_inverse()
	var low := INF
	var high := -INF
	var half := 0.0
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		var box: AABB = (to_model * mi.global_transform) * mi.mesh.get_aabb()
		low = minf(low, box.position.y)
		high = maxf(high, box.end.y)
		half = maxf(half, maxf(maxf(absf(box.position.x), absf(box.end.x)), maxf(absf(box.position.z), absf(box.end.z))))
	return Rect2(-half, low, half * 2.0, high - low)
