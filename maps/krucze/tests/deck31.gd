extends "res://maps/krucze/tests/routes.gd"
## Real input and Jolt. No repositioning between the camp, pier tip and return.
var sections:Dictionary
var jumps:=0
var walked:=0.
var at_lip:=false


func _march(label:String, path:PackedVector2Array,sprint:=false,jump:=false) -> void:
	var air:=0
	var longest:=0
	var peak:=0.
	var old:=player.global_position
	if sprint: Input.action_press("walk_sprint")
	Input.action_press("walk_forward")
	for k in path.size():
		if jump and k==path.size()/2: Input.action_press("walk_jump")
		var arrived:=false
		for i in 160:
			var p:=player.global_position
			var d:=path[k]-Vector2(p.x,p.z)
			if d.length()<.127:
				arrived=true
				break
			player.rotation.y=atan2(-d.x,-d.y)
			await physics_frame
			walked+=old.distance_to(player.global_position)
			_check(not player.flying and old.distance_to(player.global_position)<.27,label+" discontinuity "+str(old))
			old=player.global_position
			air=0 if player.is_on_floor() else air+1
			longest=maxi(longest,air)
			if jump and k==path.size()/2: Input.action_release("walk_jump")
			var h:float=player._deck(old)
			if is_finite(h): peak=maxf(peak,old.y-h)
			if at_lip and t.data.get_surface_height(old)<5.59: _check(is_finite(h),label+" unsupported")
		if not arrived:
			_check(false,label+" stuck "+str(k)+" at "+str(player.global_position)+" target "+str(path[k]))
			break
	Input.action_release("walk_forward")
	Input.action_release("walk_jump")
	Input.action_release("walk_sprint")
	if jump:
		_check(peak>.72 and longest<79,label+" jump height "+str(peak))
		if peak>.72: jumps+=1
	else:_check(longest<10,label+" air "+str(longest))
	print(label," ",player.global_position," max air ",longest," peak above deck ",peak)


func _key_l() -> void:
	for down in [true,false]:
		var key:=InputEventKey.new()
		key.pressed=down
		key.physical_keycode=KEY_L
		Input.parse_input_event(key)
		Input.flush_buffered_events()
	await physics_frame


func _land_at(pos:Vector2,deck:bool) -> void:
	await _key_l()
	_check(player.flying,"L failed")
	player.global_position=Vector3(pos.x,101.,pos.y)
	await _key_l()
	for i in 145:
		await physics_frame
		if not player.flying and player.is_on_floor() and i>=18: break
	var p:=player.global_position
	var h:float=player._deck(p)
	_check(not player.flying and player.is_on_floor() and player.collision_mask==27,"L support")
	if deck: _check(absf(p.y-h)<.06 and pos.distance_to(Vector2(p.x,p.z))<.09,"L missed "+str(pos))
	else: _check((t.data.get_surface_height(p)>6. or is_finite(h)) and p.y>6.04,"Water landing")
	print("L ",pos," -> ",p)


func _axis(tag:String) -> PackedVector2Array:
	var pts:=PackedVector2Array()
	for i in range(0,sections[tag].size(),3):
		var a:Array=sections[tag][i]
		pts.append(Vector2(a[0],a[2]))
	var p:Array=sections[tag][-1]
	pts.append(Vector2(p[0],p[2]))
	return pts


func _test() -> void:
	var src:="res://krucze_ref_02/trasy.json"
	if not FileAccess.file_exists(src): src="res://Krucze_Etap2/krucze_ref_02/trasy.json"
	for route in JSON.parse_string(FileAccess.get_file_as_string(src)).routes:
		var pts:=PackedVector2Array()
		for q in route.axis: pts.append(Vector2(q[0]-500,q[1]-500))
		network[route.id]=pts
	sections=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"raport/etap31/sections.json"))
	var scene:Node3D=load(ROOT+(".build31/preview" if "--preview" in OS.get_cmdline_user_args() else "jezioro_krucze")+".tscn").instantiate()
	root.add_child(scene)
	current_scene=scene
	player=scene.get_node("Player")
	t=scene.get_node("Terrain3D")
	for i in 18:await physics_frame
	_check_barriers()
	var spawn:=player.global_position
	var probes:=0
	var max_error:=0.
	for tag in sections:
		for i in range(1,sections[tag].size()-1):
			var row:Array=sections[tag][i]
			var a:=Vector3(row[5],row[6],row[7])
			var b:=Vector3(row[8],row[9],row[10])
			for f in [.03,.25,.5,.75,.97]:
				var p:=a.lerp(b,f)
				var h:float=player._deck(p)
				max_error=maxf(max_error,absf(h-p.y))
				_check(absf(h-p.y)<.022,"Uncovered deck "+str(p))
				probes+=1
			if tag!="hub" and tag!="head" and i>6 and i<sections[tag].size()-6:
				for f in [-.05,1.05]:
					_check(not is_finite(player._deck(a.lerp(b,f))),"Invisible projection "+str(a))
	print("Deck probes ",probes," max error ",max_error)
	var path:PackedVector2Array=network.R10.duplicate()
	path.reverse()
	path.append_array(network.R03)
	path.append_array(_axis("P2"))
	path.append(Vector2(-12.31,7.886))
	at_lip=true
	await _march("spawn-R10-R03-P2",path)
	_check(player.global_position.x>-12.5,"Head missing")
	for i in 35:
		player.rotation.y+=TAU/35.
		await physics_frame
	path.reverse()
	path.append(Vector2(spawn.x,spawn.z))
	await _march("P2-R03-R10-spawn",path,true)
	_check(player.global_position.distance_to(spawn)<.18,"Spawn return")
	await _land_at(Vector2(-12.28,7.9),true)
	player.rotation.y=-PI/2
	Input.action_press("walk_forward")
	for i in 48:await physics_frame
	Input.action_release("walk_forward")
	_check(player.global_position.x> -12.06 and player.global_position.x< -11.85 and player.is_on_floor(),"Edge safety")
	await _march("Jump P2",PackedVector2Array([Vector2(-13,7.89),Vector2(-14,7.89),Vector2(-17,7.89),Vector2(-18,7.89),Vector2(-25,7.89)]),true,true)
	await _land_at(Vector2(-13.5,15.),false)
	await _land_at(Vector2(-31,7.886),true)
	var trail:=_axis("P2")
	trail.reverse()
	while trail[0].x> -31.:trail.remove_at(0)
	trail.append_array(network.R05.slice(0,14))
	await _march("P2-R05",trail)
	at_lip=false
	await _land_at(Vector2(-250,320),true)
	var arms:=["R06_N","R06_E","R07_W"]
	for start in arms:
		for finish in arms:
			if start==finish:continue
			var back:=_axis(start)
			var to:=_axis(finish)
			var entry:=back[-1]+(back[-1]-back[-3]).normalized()*1.7
			await _land_at_ground(entry)
			back.reverse()
			back.append(Vector2(-250,320))
			back.append_array(to)
			back.append(to[-1]+(to[-1]-to[-3]).normalized()*1.7)
			await _march(start+" -> "+finish,back,start!="R07_W")
	await _land_at(Vector2(-250,320),true)
	await _march("Jump P5",_axis("R06_N"),false,true)
	print("Deck traversal ",walked," m, ",jumps," jumps. Failures ",failures)
	quit(1 if failures>0 else 0)


func _land_at_ground(p:Vector2) -> void:
	await _land_at(p,false)
	_check(Vector2(player.global_position.x,player.global_position.z).distance_to(p)<.12,"Access to P5 approach")

func _check_barriers() -> void:
	# Probe from the centreline at hand height. Posts must block the capsule, never act as floor.
	var space:=player.get_world_3d().direct_space_state
	for arm in ["P2","R06_N","R06_E","R07_W"]:
		var hits:=0
		var gaps:=0
		for row in sections[arm]:
			var center:=Vector3(row[0],row[1]+.81,row[2])
			var edge:=Vector3(row[8],row[9]+.81,row[10])
			for sign in [-1.,1.]:
				var aim:Vector3=center+(edge-center)*sign*1.35
				var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(center,aim,16))
				if hit.is_empty():
					gaps+=1
					continue
				hits+=1
				_check(center.distance_to(hit.position)>.60,"Handrail blocks centre "+arm)
				_check(not hit.collider.is_in_group("walkable_deck"),"Rail marked as walkable")
		_check(hits>5 and gaps>hits,arm+" broken or excessive rails")
		print(arm," barrier probes ",hits," open ",gaps)
	for x in [-15.2276,-12.0876]:
		for z in [5.396,10.376]:
			var tip:=Vector3(x,8.35,z)
			var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(tip,tip+Vector3.DOWN*1.65,16))
			_check(not hit.is_empty() and not player._support(tip).is_finite(),"Pile landing "+str(tip))
