extends SceneTree
## --headless --fixed-fps 60 --script res://maps/krucze/tests/routes.gd
const ROOT := "res://maps/krucze/"
const ROAD := ROOT+"roads/"
const CAMP := Vector2(-135,134)
var t: Terrain3D
var player: CharacterBody3D
var mask: Image
var lookup: Image
var sheet: Image
var failures := 0
var network := {}
var pads: Array = []
var survey := 0
var samples := 0


func _initialize() -> void:
	call_deferred("_test")


func _check(ok: bool, label: String) -> void:
	if not ok:
		if failures<12: push_error(label)
		failures+=1


func _height(p: Vector2) -> float:
	return t.data.get_surface_height(Vector3(p.x,0,p.y))


func _image(name: String) -> Image:
	return load(ROAD+name+".res").get_image()


func _covered(p: Vector2) -> bool:
	return mask.get_pixelv(Vector2i(p.round())+Vector2i(500,500)).r>0.5


func _check_sites() -> void:
	var y := _height(CAMP)
	var ring := [0.0,0.0]
	var limits := [12,25]
	var low := [INF,INF]
	var high := [-INF,-INF]
	for x in range(-25,26):
		for z in range(-25,26):
			var d := Vector2(x,z)
			if d.length()>25: continue
			var h := _height(CAMP+d)
			var k := 0 if d.length()<=12 else 1
			low[k]=minf(low[k],h)
			high[k]=maxf(high[k],h)
			ring[k]=maxf(ring[k],absf(h-y))
			if k==0: _check(_covered(CAMP+d),"Camp not protected")
			if d.length()<4.0: _check(absf(h-y)<0.001,"Wheel apron changed")
	for i in 2:
		print("Camp ring to ",limits[i]," m  min ",low[i]," max ",high[i]," peak delta ",ring[i])
	_check(ring[0] <= 0.15 and ring[1] < 0.65, "Camp relief")
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ROAD+"sites.json"))
	var markers := current_scene.get_node("Atlas")
	_check(manifest.sites.size()==8 and markers.get_child_count()==8, "Missing reservations")
	for s in manifest.sites:
		var marker: Marker3D = markers.get_node(s.id+"_"+s.name)
		var c := Vector2(s.center[0],s.center[2])
		_check(absf(_height(c)-s.center[1])<0.003 and _covered(c),"Marker "+s.id)
		if not s.has("pad"): continue
		var point := Vector2(s.pad.center[0],s.pad.center[2])
		var half := Vector2(s.pad.size_m[0],s.pad.size_m[1])*0.5
		pads.append([point,half])
		var m: Marker3D = marker.get_node("Fundament")
		for x in int(half.x*4+1):
			for z in int(half.y*4+1):
				var p := point-half+Vector2(x,z)*0.5
				_check(_covered(p) and _height(p)>6 and absf(_height(p)-m.global_position.y)<0.003,"Foundation "+s.id)
	_check(pads.size()==5,"Missing pads")


func _page(page: Color, channel: int) -> Vector2i:
	if channel==2: return Vector2i(page.b8-1,page.a8-1)*68
	return Vector2i(page.r8-1,page.g8-1+channel)*68


func _texel(p: Vector2, drive: bool) -> Vector2i:
	var x := Vector2i(((p+Vector2(512,512))*4.0).round())
	var page := lookup.get_pixelv(x/64)
	var at := _page(page,0 if drive else 2)
	if at.x<0: return Vector2i(-1,-1)
	return at+x%64+Vector2i(2,2)


func _seams() -> void:
	# Two neighbouring pages store the same halo. Check both sides including the
	# corners of Terrain3D regions, independent of the current view distance.
	var pairs := 0
	var boundaries := 0
	var mismatch := 0
	for z in 64:
		for x in 64:
			var page := lookup.get_pixel(x,z)
			if page.r8==0 and page.b8==0: continue
			for axis in [Vector2i.RIGHT,Vector2i.DOWN]:
				var key: Vector2i = Vector2i(x,z)+axis
				if key.x>=64 or key.y>=64: continue
				var next := lookup.get_pixelv(key)
				if next.r8==0 and next.b8==0: continue
				if (key.x if axis.x else key.y)%16==0: boundaries+=1
				pairs+=1
				for band in 3:
					var a := _page(page,band)
					var b := _page(next,band)
					if a.x<0 or b.x<0: continue
					for i in 64:
						for j in [1,2,3]:
							var offset: Vector2i = Vector2i(axis.y,axis.x)*(i+2)+axis*j
							if sheet.get_pixelv(a+axis*64+offset)!=sheet.get_pixelv(b+offset):
								mismatch+=1
	print("Sector neighbour pairs ",pairs," region crossings ",boundaries," halo mismatches ",mismatch)
	_check(boundaries>0 and mismatch==0,"Discontinuity in atlas halo")


func _survey(route: Dictionary, axis: PackedVector2Array) -> void:
	var length := 0.0
	var peak := Vector3.ZERO
	var min_alt := INF
	var drive: bool = route.kind=="road"
	for j in axis.size()-1:
		var a := axis[j]
		var b := axis[j+1]
		var heading := a.direction_to(b)
		var normal := heading.orthogonal()
		var step := a.distance_to(b)
		length+=step
		_check(step<=1.05 and step>0.0001,route.id+" gap")
		var n := ceili(step/0.4)
		for k in n+1:
			var p := a.lerp(b,float(k)/n)
			var pix := _texel(p,drive)
			_check(pix.x>=0,route.id+" missing sector")
			if pix.x<0: continue
			var channel := sheet.get_pixelv(pix)
			if drive:
				_check(channel.g*3>1.5 and absf(channel.r-0.5)*8 < 0.23,"Track registration "+route.id)
			else:
				_check(channel.r>0.48,"Footpath registration "+route.id+" "+str(p))
			for pad in pads:
				_check(((p-pad[0]).abs()-pad[1]).max(Vector2.ZERO).length()>route.width_m*0.55,"Pad collision")
			_check(p.distance_to(CAMP)>route.width_m*0.55+3.1,"Too close to trailer")
			var along := absf(_height(p+heading*0.5)-_height(p-heading*0.5))
			var across := absf(_height(p+normal*0.5)-_height(p-normal*0.5))
			var slope := 0.0
			for r in [-0.5,-0.23,0.0,0.23,0.5]:
				var v: Vector2 = p+normal*r*float(route.width_m)
				if absf(v.x)>500: continue
				min_alt=minf(min_alt,_height(v))
				_check(_covered(v),"Mask gap "+route.id+" "+str(v))
				var ground := Vector3(v.x,0,v.y)
				var grad := t.data.get_normal(ground)
				slope=maxf(slope,acos(clampf(grad.y,0.0,1.0)))
				samples+=1
			peak=peak.max(Vector3(atan(along),atan(across),slope))
			survey+=1
	_check(absf(length-route.length_m)<1.5,route.id+" length")
	_check(maxf(maxf(peak.x,peak.y),peak.z)<player.floor_max_angle,route.id+" steep")
	_check(min_alt>6.0,route.id+" water")
	print("%s %.2f m  min Y %.2f  along %.2f  cross %.2f  normal %.2f deg"%[route.id,length,min_alt,rad_to_deg(peak.x),rad_to_deg(peak.y),rad_to_deg(peak.z)])

func _walk(id: String, axis: PackedVector2Array) -> void:
	# Use the actual controller, including its 45-degree Jolt floor limit.
	player._enter_flight()
	player.global_position = Vector3(axis[0].x,200,axis[0].y)
	player._begin_landing()
	for i in 120:
		await physics_frame
		if not player.flying and player.is_on_floor(): break
	_check(player.is_on_floor() and not player.flying,id+" start landing")
	Input.action_press("walk_forward")
	var max_air := 0
	var air := 0
	var furthest := 0.0
	for j in range(1,axis.size()):
		var arrived := false
		for i in 90:
			var p := Vector2(player.global_position.x,player.global_position.z)
			var delta := axis[j]-p
			if delta.length()<0.18:
				arrived=true
				break
			furthest=maxf(furthest,p.distance_to(Geometry2D.get_closest_point_to_segment(p,axis[j-1],axis[j])))
			player.rotation.y=atan2(-delta.x,-delta.y)
			await physics_frame
			air=0 if player.is_on_floor() else air+1
			max_air=maxi(max_air,air)
		if not arrived or player.flying:
			_check(false,id+" blocked at "+str(j)+" "+str(player.global_position))
			break
	Input.action_release("walk_forward")
	_check(furthest < 0.45 and max_air<12,id+" poor support")
	print("Walk ",id,"  deviation %.3f m  consecutive ticks off ground %d" % [furthest,max_air])


func _test() -> void:
	var src := "res://krucze_ref_02/trasy.json"
	if not FileAccess.file_exists(src): src = "res://Krucze_Etap2/krucze_ref_02/trasy.json"
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(src))
	var material: Terrain3DMaterial = load(ROOT+"etap37/ground.tres")
	var original: Terrain3DMaterial = load(ROAD+"ground_material.tres")
	var settings:Dictionary=material.get("_shader_parameters")
	var reference:Dictionary=original.get("_shader_parameters")
	for key in reference:
		_check(settings.get(key)==reference[key],"Changed terrain parameter "+str(key))
	for token in ["soil","patch","relief"]:
		_check(settings.get(StringName("root_"+token))==load(ROOT+"etap37/meshes/"+token+".res"),"Missing root texture "+token)
	# The headless RenderingServer has no shader uniforms. Check the saved bindings too.
	_check(material.shader_override_enabled and material.shader_override!=null and
		material.get("_shader_parameters").get(&"road_atlas")==load(ROAD+"corridors.res"),"Saved road override")
	var level: Node3D = load(ROOT+"jezioro_krucze.tscn").instantiate()
	root.add_child(level)
	current_scene=level
	player = level.get_node("Player")
	player.set_process_unhandled_input(false)
	t = level.get_node("Terrain3D")
	mask = _image("exclude")
	lookup = _image("index")
	sheet = _image("corridors")
	for i in 14: await physics_frame
	_check(t.material==material, "Wrong terrain material")
	if DisplayServer.get_name()!="headless":
		_check(t.material.get_shader_param("road_atlas") != null, "Live road override")
	_check(mask.get_size()==Vector2i(1001,1001),"Invalid exclusion dimensions")
	_check_sites()
	_seams()
	for route in plan.routes:
		var axis := PackedVector2Array()
		for coord in route.axis:
			axis.append(Vector2(coord[0]-500,coord[1]-500))
		network[route.id]=axis
		_survey(route,axis)
	_check(network.size()==10,"Missing routes")
	for id in network:
		var axis: PackedVector2Array = network[id]
		for p in [axis[0],axis[-1]]:
			if (id=="R01" and p==axis[0]) or (id=="R10" and p==axis[-1]):
				continue
			var shared := false
			for other in network:
				if id!=other and network[other].has(p):
					shared=true
					break
			_check(shared,id+" disconnected")
		if not "--survey-only" in OS.get_cmdline_user_args():
			if "--reverse" in OS.get_cmdline_user_args(): axis.reverse()
			await _walk(id,axis)
	print("Survey ",survey," / ",samples," points. Stage 2 failures: ", failures)
	quit(1 if failures>0 else 0)
