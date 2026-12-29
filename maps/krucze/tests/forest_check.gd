extends "res://maps/krucze/tests/routes.gd"
## Full data, physics, access and repeat-load regressions. Requires the source reference pack.
const REPORT := ROOT+".build37/"
var forest: Node3D
var landscape: Dictionary
var walkways: Dictionary
var branch_axes: Dictionary
var tree_pos := Vector3.INF
var anchors := {}
var clearance := PhysicsShapeQueryParameters3D.new()
var masks:=FileAccess.get_file_as_bytes(ROOT+"raport/etap34/masks")

func _masked(p:Vector2,grass:bool)->bool:
	var q:=Vector2i(p.round())+Vector2i(500,500)
	return masks[(3 if grass else 2)*1002001+q.y*1001+q.x]!=0

var precision := 0.0


func _doc(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func _start(quality: int) -> void:
	var scene := "jezioro_krucze" if not "--preview" in OS.get_cmdline_user_args() else "etap37/preview"
	var level: Node3D = load(ROOT+scene+".tscn").instantiate()
	var surfaces:Terrain3DAssets=level.get_node("Terrain3D").assets
	var layers:=surfaces.get_texture_list()
	_check(layers.size()==20,"Installed terrain layers")
	for i in layers.size():
		_check(layers[i].id==i and layers[i].albedo_texture and layers[i].normal_texture,"Layer "+str(i))
	forest=level.get_node("Forest")
	forest.set("quality",quality)
	root.add_child(level)
	current_scene=level
	player=level.get_node("Player")
	t=level.get_node("Terrain3D")
	mask=_image("exclude")
	lookup=_image("index")
	sheet=_image("corridors")
	for i in 16: await physics_frame
	_check(level.find_children("Forest","Node3D",false,false).size()==1,"Duplicate Forest")
	_check(player.collision_mask==27 and player.collision_layer==4,"Collision layers")
	clearance.shape=player.collider.shape
	clearance.collision_mask=2
	clearance.exclude=[player.get_rid()]
	var bodies: Dictionary=forest.get("bodies")
	var shapes := 0
	var hulls := 0
	var attached: Dictionary={}
	for body in forest.get("nearby").values(): attached[body]=true
	_check(attached.size()>0 and attached.size()<bodies.size(),"Sector streaming")
	for body in bodies.values():
		var count := PhysicsServer3D.body_get_shape_count(body)
		_check(count>0 and PhysicsServer3D.body_get_collision_layer(body)==2 and
			PhysicsServer3D.body_get_collision_mask(body)==4 and
			PhysicsServer3D.body_get_space(body)==(player.get_world_3d().space if body in attached else RID()),"Wrong body or layer")
		shapes+=count
		for i in count:
			var shape := PhysicsServer3D.body_get_shape(body,i)
			var kind := PhysicsServer3D.shape_get_type(shape)
			var xf := PhysicsServer3D.body_get_shape_transform(body,i)
			_check(xf.is_finite() and is_equal_approx(xf.basis.determinant(),1.),"Invalid shape transform")
			if kind==PhysicsServer3D.SHAPE_CONVEX_POLYGON:
				hulls+=1
				_check(PhysicsServer3D.shape_get_data(shape).size()>=7,"Empty hull")
			else:
				_check(kind==PhysicsServer3D.SHAPE_CYLINDER,"Unexpected shape")
				var dims: Dictionary=PhysicsServer3D.shape_get_data(shape)
				_check(dims.radius>0 and dims.height>0,"Invalid cylinder")
	_check(shapes==int(landscape.shapes),"Shape count")
	print("Load ",quality,": ",bodies.size()," Jolt sectors, ",shapes," shapes, ",hulls," convex hulls")
	for z in range(-3,3):
		for x in range(-3,3):
			var fn := Terrain3DUtil.location_to_filename(Vector2i(x,z))
			var orig: Terrain3DRegion=load(ROOT+"terrain_stage2/"+fn)
			var current: Terrain3DRegion=load(ROOT+"etap31/terrain/"+fn)
			_check(orig.height_map.get_data()==current.height_map.get_data(),"Changed terrain "+fn)
			var a := orig.control_map.get_data().to_int32_array()
			var b := current.control_map.get_data().to_int32_array()
			for i in a.size():
				if a[i]==b[i]: continue
				var pixel := Vector2i(x*256+i%256+500,z*256+(i>>8)+500)
				if not Rect2i(0,0,1001,1001).has_point(pixel) or mask.get_pixelv(pixel).r>.5:
					_check(false,"Changed protected control "+str(pixel))
					break


func _clear(pos: Vector3) -> bool:
	clearance.transform=Transform3D(Basis.IDENTITY,pos+Vector3.UP*.94)
	return player.get_world_3d().direct_space_state.intersect_shape(clearance,1).is_empty()


func _survey_p5() -> void:
	var f := FileAccess.open(REPORT+"P5.csv",FileAccess.WRITE)
	f.store_line("branch,distance_m,x,y,z,left_x,left_y,left_z,right_x,right_y,right_z,y_minus3,y_plus3,slope_pct,axis_error_m")
	for label in walkways.branches:
		var way: Array=walkways.branches[label]
		var axis: PackedVector2Array=network[label.left(3)]
		var samples3 := PackedVector2Array()
		var meters := 0.
		var highest := 0.
		var diff := 0.
		var entry := 0.
		var last_y := 0.
		var last_l := 0.
		for j in range(1,way.size()):
			var a := Vector2(way[j-1][0],way[j-1][1])
			var b := Vector2(way[j][0],way[j][1])
			var normal := (b-a).normalized().orthogonal()
			var count := ceili(a.distance_to(b))
			for k in range(0 if j==1 else 1,count+1):
				var u := float(k)/count
				var p := a.lerp(b,u)
				var s := meters+a.distance_to(b)*u
				var closest := INF
				for l in range(1,axis.size()):
					closest=minf(closest,p.distance_to(Geometry2D.get_closest_point_to_segment(p,axis[l-1],axis[l])))
				diff=maxf(diff,closest)
				var y := _height(p)
				var left := p+.7*normal
				var right := p-.7*normal
				var grade := 100*(y-last_y)/(s-last_l) if s>0 else 0.
				if j>=way.size()-2: entry=maxf(entry,absf(grade))
				highest=maxf(highest,absf(grade))
				f.store_line("%s,%.4f,%.4f,%.5f,%.4f,%.4f,%.5f,%.4f,%.4f,%.5f,%.4f,%.5f,%.5f,%.3f,%.4f"%
					[label,s,p.x,y,p.y,left.x,_height(left),left.y,right.x,_height(right),right.y,
					_height(p+3*normal),_height(p-3*normal),grade,closest])
				_check(y>6 and s-last_l<=1.00001,"P5 flooded or undersampled")
				for m in range(-6,7):
					var q := p+normal*(m*.5)
					_check(_clear(Vector3(q.x,_height(q),q.y)),"P5 obstructed "+str(q))
				samples3.append(p)
				last_y=y
				last_l=s
			meters+=a.distance_to(b)
		branch_axes[label]=samples3
		_check(diff<.12,"P5 route displaced "+label)
		print("P5 ",label," length %.3f samples %d max grade %.2f%% last two sections %.2f%% axis diff %.4f m" % [meters,samples3.size(),highest,entry,diff])
	f.close()


func _blocked(p:Vector2,id:int,stem:bool,tag:String)->bool:
	if (id>=12000000 and id<12100000) or (id>=2000000 and id<2200000 and landscape.extra.has(tag)):
		if _height(p)<=6.:return true
		var road:=_texel(p,true)
		if road.x>=0:
			var c:=sheet.get_pixelv(road)
			if c.g>.5 and absf(c.r-.5)*8.-c.g*3.<=0.:return true
		var trail:=_texel(p,false)
		return trail.x>=0 and sheet.get_pixelv(trail).r>=.5
	if id>=14500000:return _masked(p,true)
	if stem and id>=40000 and id<40100:return _masked(p,false)
	return _covered(p)

func _footprints() -> void:
	var field: Resource = forest.get("field")
	var cols: PackedFloat32Array = field.get_meta("physics")
	var names: PackedStringArray = field.get_meta("variants")
	var medium: Array = field.get_meta("mid")
	var occupied := {}
	var measured := {}
	var stem_count := 0
	var max_depth := 0.
	var old := Vector3(-198,0,-117)
	for i in range(0,cols.size(),19):
		var pos := Vector3(cols[i+3],cols[i+7],cols[i+11])
		var id := int(cols[i+16])
		var tag := names[int(cols[i+18])]
		var p := Vector2(pos.x,pos.z)
		var r := cols[i+12]
		var terrain_y := _height(p)
		var b := int(cols[i+17])
		var code := str(b)+"/"+tag
		measured[code]=measured.get(code,0)+1
		_check(not occupied.has(p) and pos.is_finite() and r>0 and terrain_y>6,"Duplicate or submerged "+code)
		occupied[p]=true
		var radius := .5*Vector2(cols[i+13],cols[i+15]).length()
		if medium[int(cols[i+18])]!=null:
			radius = r+.22
			stem_count+=1
			var depth := terrain_y-pos.y
			max_depth=maxf(max_depth,depth)
			_check(depth>0.0 and depth<.75 and b>0,"Stem elevation "+str(pos))
			if id!=20001 and p.distance_to(Vector2(old.x,old.z))<precision and r>.16:
				precision=p.distance_to(Vector2(old.x,old.z))
				tree_pos=pos
			if id==20001: anchors["P5"]=pos
		for j in 17:
			var s := p if j==16 else p+Vector2.from_angle(PI*j/8)*radius
			_check(maxf(absf(s.x),absf(s.y))<500 and not _blocked(s,id,true,tag),"Intrusion "+tag+" "+str(s))
		_check(p.distance_to(Vector2(-141,138))>r+2.4,"Camp apron")
		_check(not _clear(Vector3(pos.x,terrain_y,pos.z)) or cols[i+14]<.6 or tag=="roots","Missing collision "+tag+str(pos))
	_check(stem_count==int(landscape.planted)+1 and anchors.has("P5"),"Stem count")
	print("Checked ",stem_count," trees (including P5), deepest embed %.3f m. Variants by zone "%max_depth,measured)


func _gravel(p:Vector2) -> bool:
	if not Rect2(-144,141,17,10).has_point(p) or p.distance_to(Vector2(-141,138))<4.94: return false
	var road:=_texel(p,true)
	if road.x>=0:
		var c:=sheet.get_pixelv(road)
		if c.g>.5 and absf(c.r-.5)*8.-c.g*3.<=.31: return false
	var trail:=_texel(p,false)
	return trail.x<0 or (.5-sheet.get_pixelv(trail).r)*4.>.31


func _buffers() -> void:
	var field: Resource = forest.get("field")
	var table: PackedInt32Array=field.get_meta("groups")
	var records: PackedFloat32Array=field.get_meta("instances")
	var names: PackedStringArray=field.get_meta("variants")
	var counts := {}
	var visits := {}
	var by_variant := {}
	var cursor := 0
	var far := 0
	var out_of_bounds := 0
	for k in range(0,table.size(),7):
		var id := table[k+3]
		_check(cursor==table[k+4] and table[k+5]>0,"Empty or overlapping batch")
		if not by_variant.has(id): by_variant[id]=[]
		by_variant[id].append(k)
		cursor+=table[k+5]
	_check(cursor*16==records.size(),"Buffer length")
	for id in by_variant:
		visits.clear()
		for k in by_variant[id]:
			var width := table[k]
			for j in range(table[k+4],table[k+4]+table[k+5]):
				var i := j*16
				var x := records[i+3]
				var z := records[i+11]
				for l in range(16):
					if not is_finite(records[i+l]): _check(false,"NaN in buffer")
				if floori(x/width)!=table[k+1] or floori(z/width)!=table[k+2]:
					out_of_bounds+=1
				if id==names.size():
					far+=1
					continue
				var key := int(records[i+15])
				if visits.has(key): _check(false,"Duplicate ID "+str(key))
				visits[key]=true
				if absf(x)>500 or absf(z)>500: out_of_bounds+=1
				var tag := names[id]
				if tag!="sward":
					if _blocked(Vector2(x,z),key,width==32,tag):
						var p:=Vector2(x,z)
						_check(tag=="shingle" and _gravel(p),"Excluded "+tag)
				if absf(x+250)<90 and absf(z-320)<55:
					var d := INF
					for line in branch_axes.values():
						d=minf(d,Vector2(x,z).distance_to(Geometry2D.get_closest_point_to_segment(Vector2(x,z),line[0],line[-1])))
					if d<3: _check(false,"P5 "+tag)
		if id!=names.size():
			counts[names[id]]=visits.size()
			var expected := int(landscape.instances[names[id]])-int(landscape.zones["-1"].get(names[id],0))
			_check(expected==visits.size(),"Lost instances "+names[id])
	_check(far==12450+int(landscape.physical_trees) and counts.size()==168,"Crown or variant totals")
	var notes := {}
	var total := 0
	for area in landscape.notes:
		for detail in landscape.notes[area]:
			var n := int(landscape.notes[area][detail])
			var reason: String=detail.split("/")[1] if detail.begins_with("skip/") else "substitution"
			notes[reason]=notes.get(reason,0)+n
			if reason!="substitution": total+=n
	_check(out_of_bounds==0 and total==int(landscape.omitted) and int(landscape.physical_trees)==19202-int(landscape.thinned)+int(landscape.new_stems),"Ownership / totals")
	print("In bounds ",counts,". Far ",far,". Out of bounds ",out_of_bounds)
	print("Planted ",landscape.planted," omitted ",total," actions ",notes)
	var bounds:PackedFloat32Array=field.get_meta("bounds")
	_check(bounds.size()*7==table.size()*4,"Bad range bounds")
	var saved: Dictionary=field.get_meta("checks")
	for file in saved:
		_check(saved[file]==landscape.hashes[file],"Stale "+file)
		var path := ROOT+".build37/"+str(file)
		if FileAccess.file_exists(path): _check(FileAccess.get_sha256(path)==saved[file],"Nonrepeatable "+file)
	for item in [["bounds",bounds.to_byte_array()],["buffers",records.to_byte_array()],["groups",table.to_byte_array()],["colliders",field.get_meta("physics").to_byte_array()]]:
		var hash_ctx := HashingContext.new()
		hash_ctx.start(HashingContext.HASH_SHA256)
		hash_ctx.update(item[1])
		_check(hash_ctx.finish().hex_encode()==saved[item[0]],"Runtime mismatch "+str(item[0]))
	print("Verified binary hashes ",saved)


# _walk checks each waypoint over 90 ticks. Use the same metre spacing as the road data.
func _loop(id: String, path: PackedVector2Array) -> void:
	var axis := PackedVector2Array([path[0]])
	for i in range(1,path.size()):
		var n := ceili(path[i-1].distance_to(path[i]))
		for j in n: axis.append(path[i-1].lerp(path[i],float(j+1)/n))
	await _walk(id,axis)


func _walks() -> void:
	Input.action_press("walk_sprint")
	await _loop("Camper loop",PackedVector2Array([Vector2(-140,138),Vector2(-130,138),Vector2(-130,129),Vector2(-140,129),Vector2(-140,138)]))
	Input.action_release("walk_sprint")
	await _walk("R10",network["R10"])
	for id in ["R06","R07"]:
		Input.action_press("walk_sprint")
		await _walk("Sprint "+id,network[id])
		Input.action_release("walk_sprint")
	for id in branch_axes: await _walk(id,branch_axes[id])
	for site in _doc(ROAD+"sites.json").sites:
		if not site.has("pad"): continue
		var point := Vector2(site.pad.center[0],site.pad.center[2])
		var half := Vector2(site.pad.size_m[0],site.pad.size_m[1])*.5
		await _loop(site.id+" pad",PackedVector2Array([point-half,point+Vector2(half.x,-half.y),point+half,point+Vector2(-half.x,half.y),point-half]))
	await _walk("Off trail",PackedVector2Array([Vector2(-158,-120),Vector2(-159,-121),Vector2(-161,-122),Vector2(-162,-123),Vector2(-163,-124)]))


func _toggle_l() -> void:
	for down in [true,false]:
		var key := InputEventKey.new()
		key.physical_keycode=KEY_L
		key.pressed=down
		Input.parse_input_event(key)
		Input.flush_buffered_events()
	await physics_frame


func _flight() -> void:
	player.set_process_unhandled_input(true)
	for target in [tree_pos,Vector3(-256,0,-256),Vector3(175,0,-97)]:
		await _toggle_l()
		_check(player.flying,"L start")
		player.rotation.y=-PI*.5
		player.camera.rotation.x=0.
		player.global_position=Vector3(target.x-90,205,target.z)
		Input.action_press("walk_sprint")
		Input.action_press("walk_forward")
		for i in 90: await physics_frame
		Input.action_release("walk_forward")
		Input.action_release("walk_sprint")
		var end: Vector3=player.global_position
		_check(absf(end.x-target.x)<.05,"Fast flight")
		await _toggle_l()
		for j in 160:
			await physics_frame
			if not player.flying and player.is_on_floor(): break
		var pos: Vector3=player.global_position
		_check(not player.flying and player.is_on_floor() and _clear(pos),"Landing interrupted")
		_check(absf(t.data.get_surface_height(pos)-pos.y)<.22 and pos.y>=6,"Landing height")
		print("L from ",end," at 60 m/s -> ",pos)
	player.set_process_unhandled_input(false)


func _test() -> void:
	var folder := "res://krucze_ref_03/"
	if not FileAccess.file_exists(folder+"kladka.json"): folder="res://Krucze_Etap3/krucze_ref_03/"
	landscape=_doc(REPORT+"scatter.json")
	walkways=_doc(folder+"kladka.json")
	var src := "res://krucze_ref_02/trasy.json"
	if not FileAccess.file_exists(src): src="res://Krucze_Etap2/krucze_ref_02/trasy.json"
	for route in _doc(src).routes:
		var axis := PackedVector2Array()
		for point in route.axis: axis.append(Vector2(point[0]-500,point[1]-500))
		network[route.id]=axis
	await _start(0)
	# Inspect every collider, then restore streamed physics before walking.
	for body in forest.get("bodies").values():
		PhysicsServer3D.body_set_space(body,player.get_world_3d().space)
	await physics_frame
	_survey_p5()
	precision=100.
	_footprints()
	_buffers()
	for key in forest.get("bodies"):
		if not forest.get("nearby").has(key):
			PhysicsServer3D.body_set_space(forest.get("bodies")[key],RID())
	var picnic:=current_scene.get_node("Camp/Picnic") as StaticBody3D
	for x in [-.94,0.,.94]:
		var origin:=picnic.to_global(Vector3(x,0,0))
		var query:=PhysicsRayQueryParameters3D.create(origin+Vector3.UP*2.,origin,2)
		var hit:=picnic.get_world_3d().direct_space_state.intersect_ray(query)
		_check(hit.get("collider")==picnic,"Bench or tabletop")
	await _walk("Fire",PackedVector2Array([Vector2(-138.8431,138.3409),Vector2(-139.7,138.),Vector2(-140.5,137.65)]))
	await _walk("Table aisle",PackedVector2Array([Vector2(-140.5,137.65),Vector2(-140.,136.),Vector2(-140.,134.),Vector2(-140.,132.)]))
	await _walks()
	await _flight()
	current_scene.queue_free()
	for i in 6: await physics_frame
	await _start(1)
	await _flight()
	print("Forest failures: ",failures)
	quit(1 if failures>0 else 0)
