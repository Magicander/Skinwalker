extends "res://maps/krucze/player.gd"
## Only the walking skin belongs to layer 8. Posts, rails and stops are on layer 16.
const DECK := 8
var _probe := PhysicsRayQueryParameters3D.new()


func _deck(p: Vector3) -> float:
	if not ((absf(p.x+26.)<16. and absf(p.z-8.)<5.) or (absf(p.x+230.)<65. and absf(p.z-318.)<47.)):
		return -INF
	_probe.collision_mask=DECK
	_probe.from=Vector3(p.x,24.,p.z)
	_probe.to=Vector3(p.x,LAKE,p.z)
	var hit := get_world_3d().direct_space_state.intersect_ray(_probe)
	if hit.is_empty() or hit.normal.y<LAND_NORMAL or not hit.collider.is_in_group("walkable_deck"):
		return -INF
	return hit.position.y


func _support(p: Vector3) -> Vector3:
	var h := _deck(p)
	if not is_finite(h): return super._support(p)
	p.y=h+LAND_CLEARANCE
	for side in CONTACTS:
		var q: Vector3=p+side*.31
		var floor_y:=_deck(q)
		if not is_finite(floor_y): floor_y=terrain.data.get_surface_height(q)
		if not is_finite(floor_y) or absf(floor_y-h)>.28: return -Vector3.INF
	_clearance.transform=Transform3D(Basis.IDENTITY,p+collider.position)
	if not get_world_3d().direct_space_state.intersect_shape(_clearance,1).is_empty(): return -Vector3.INF
	return p


func _next_site() -> Vector3:
	if _fallback==0 and _ring==0 and is_finite(_deck(global_position)):
		var p := _support(global_position)
		if p.is_finite():
			_ring=1
			return p
	return super._next_site()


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
	var top := _deck(p)
	if is_finite(top) and p.y>=top-.09:
		if is_on_floor() and absf(p.y-top)<.07 and get_floor_normal().y>LAND_NORMAL:
			last_safe=p
	elif height<LAKE-WADING and is_finite(height):
		# Preserve vertical movement during jumps. Reject only the step off the lip.
		p.x=before.x
		p.z=before.z
		velocity.x=0.
		velocity.z=0.
		var old_top:=_deck(before)
		if is_finite(old_top) and p.y<old_top:
			p.y=old_top+.002
			velocity.y=maxf(velocity.y,0.)
		elif not is_finite(old_top) and terrain.data.get_surface_height(before)<LAKE-WADING:
			p=last_safe
			velocity=Vector3.ZERO
	elif not is_finite(height) or p.y < height - 0.4:
		_enter_flight()
		_begin_landing(true)
		return
	elif is_on_floor() and height > LAKE + 0.25 and get_floor_normal().y > LAND_NORMAL:
		last_safe = p
	global_position = p
