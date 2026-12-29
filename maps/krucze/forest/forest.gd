extends Node3D
## Static Jolt sectors are independent of the visible level of detail.
## Only local MultiMesh batches change, all transforms come from the offline bake.
@export_enum("Wysokie", "Zrównoważone") var quality: int = 0
@export var field: Resource

const DETAIL := 20
const TREE := 32
const RANGES := {"sward":35,"grass":34,"bent":34,"tuft":40,"moss":19,"pebble":22,"slate":23,
	"twigs":18,"heath":41,"fern":51,"bracken":56,"brush":52,"shrub":80,"pinebush":72,
	"reeds":88,"seedling":85,"surface_root":39,"roots":80,"log":100,"fallen":112,
	"stump":78,"stump2":78,"erratic":144,"granite":106}
const STONES := ["roots","erratic","granite"]
const LOGS := ["fallen","log"]
var variants: PackedStringArray
var near_mesh: Array
var mid_mesh: Array
var groups: PackedInt32Array
var data: PackedFloat32Array
var bodies: Dictionary
var shapes: Dictionary
var cells: Dictionary
var active: Dictionary
var previous: Dictionary
var last_dir := Vector3.ZERO
var next: Dictionary
var pending: Array[Vector3i]
var pool: Array[MultiMeshInstance3D]
var last := Vector3.INF
var profile := -1
var drawn: Dictionary
var lod_grass: Dictionary


func _ready() -> void:
	variants=field.get_meta("variants")
	near_mesh=field.get_meta("near")
	mid_mesh=field.get_meta("mid")
	groups=field.get_meta("groups")
	data=field.get_meta("instances")
	_setup_physics(field.get_meta("physics"))
	if DisplayServer.get_name()=="headless":
		set_process(false)
		return
	for i in range(0,groups.size(),7):
		var key := Vector3i(groups[i+1],groups[i],groups[i+2])
		if not cells.has(key): cells[key]=[]
		cells[key].append(i)
		if groups[i+3]==variants.size():
			_draw(i,2,false)
	var camera := get_viewport().get_camera_3d()
	if camera:
		_schedule(camera.global_position)
		_flush(0)


func _exit_tree() -> void:
	for body in bodies.values(): PhysicsServer3D.free_rid(body)
	bodies.clear()
	shapes.clear()


func _setup_physics(rows: PackedFloat32Array) -> void:
	var space := get_world_3d().space
	for i in range(0,rows.size(),19):
		var pos := Vector3(rows[i+3],rows[i+7],rows[i+11])
		var sector := Vector2i(floori(pos.x/TREE),floori(pos.z/TREE))
		var center := Vector3(sector.x*TREE,0,sector.y*TREE)
		if not bodies.has(sector):
			var body := PhysicsServer3D.body_create()
			PhysicsServer3D.body_set_mode(body,PhysicsServer3D.BODY_MODE_STATIC)
			PhysicsServer3D.body_set_collision_layer(body,2)
			PhysicsServer3D.body_set_collision_mask(body,4)
			PhysicsServer3D.body_set_state(body,PhysicsServer3D.BODY_STATE_TRANSFORM,Transform3D(Basis.IDENTITY,center))
			bodies[sector]=body
		var basis := Basis(Vector3(rows[i],rows[i+4],rows[i+8]).normalized(),
			Vector3(rows[i+1],rows[i+5],rows[i+9]).normalized(),
			Vector3(rows[i+2],rows[i+6],rows[i+10]).normalized())
		var r := rows[i+12]
		var w := rows[i+13]
		var h := rows[i+14]
		var d := rows[i+15]
		var tag := variants[int(rows[i+18])]
		var shape: Shape3D
		if tag in STONES:
			# Shared, quantized convex hulls with a narrower crown.
			var size := Vector3i(roundi(w*5),roundi(h*5),roundi(d*5))
			if not shapes.has(size):
				var points := PackedVector3Array()
				for y in [0.12,0.54,0.88]:
					for a in 7:
						var t: float = a*TAU/7+y*.48
						var f := .43 if y<.6 else .29
						points.append(Vector3(cos(t)*f,y,sin(t)*f)*Vector3(size)*.2)
				var hull := ConvexPolygonShape3D.new()
				hull.points=points
				shapes[size]=hull
			shape=shapes[size]
		else:
			if tag in LOGS:
				pos+=basis.y*h*(.41 if tag=="fallen" else .48)
				basis=Basis(-basis.y,basis.x,basis.z)
				h=w*.90
			else:
				h=minf(4.0,h*.84)
				pos+=basis.y*h*.5
			var size := Vector2i(maxi(2,roundi(r*50)),maxi(2,roundi(h*20)))
			if not shapes.has(size):
				var cylinder := CylinderShape3D.new()
				cylinder.radius=size.x*.02
				cylinder.height=size.y*.05
				shapes[size]=cylinder
			shape=shapes[size]
		PhysicsServer3D.body_add_shape(bodies[sector],shape.get_rid(),Transform3D(basis,pos-center))
	for body in bodies.values(): PhysicsServer3D.body_set_space(body,space)


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if not cam: return
	var eye := cam.global_position
	if quality!=profile or eye.distance_squared_to(last)>9.0: _schedule(eye)
	if pending.size(): _flush(840)


func _schedule(eye: Vector3) -> void:
	if profile!=quality and profile!=-1:
		for i in drawn.keys():
			if groups[i+3]==variants.size(): drawn[i].visible=true
			else: _release(i)
		active.clear()
		lod_grass.clear()
	if last.is_finite(): last_dir=(eye-last).limit_length(4.)
	profile=quality
	last=eye
	next.clear()
	pending.clear()
	for size in [TREE,DETAIL]:
		var radius := 4 if size==TREE else 8
		var cx := floori(eye.x/size)
		var cz := floori(eye.z/size)
		for x in range(cx-radius,cx+radius+1):
			for z in range(cz-radius,cz+radius+1):
				var key := Vector3i(x,size,z)
				if not cells.has(key): continue
				var start: int=cells[key][0]
				var delta := Vector3((x+.5)*size,groups[start+6],(z+.5)*size)-eye-last_dir*.55
				delta.y *= .78
				var dist := delta.length()
				if dist>(119.0 if size==TREE else 161.0): continue
				next[key]=dist
				pending.append(key)
	for key in previous:
		if not next.has(key): pending.append(key)
	previous.merge(next,true)


func _flush(budget: int) -> void:
	var begin := Time.get_ticks_usec()
	while pending.size()>0:
		var key: Vector3i = pending.pop_back()
		var dist: float = next.get(key,10000.)
		if key.y==TREE: _canopy(key,dist)
		else: _floor_cover(key,dist)
		if dist>=10000.: previous.erase(key)
		if budget and Time.get_ticks_usec()-begin>budget: break


func _canopy(key: Vector3i, dist: float) -> void:
	var old: int = active.get(key,2)
	var limit := (96. if quality==0 else 76.)+(6.0 if old<2 else 0.)
	var close := (43. if quality==0 else 38.)+(4.0 if old==0 else 0.)
	var tier := 0 if dist<=close else 1 if dist<=limit else 2
	if old==tier and tier!=1: return
	active[key]=tier
	for i in cells[key]:
		var id := groups[i+3]
		if id==variants.size():
			drawn[i].visible=tier==2
		elif tier==2: _release(i)
		elif old==tier:
			drawn[i].cast_shadow=int(quality==0 and dist<84.)
		else:
			_draw(i,tier,tier==0 or (quality==0 and dist<84.))


func _floor_cover(key: Vector3i, dist: float) -> void:
	for i in cells[key]:
		var name_id := variants[groups[i+3]]
		var radius: float = RANGES[name_id]
		if quality and radius<91: radius*=.79
		if dist>radius+(5. if drawn.has(i) else 0.):
			_release(i)
			lod_grass.erase(i)
		else:
			var shadow := name_id!="reeds" and (radius>65 or (quality==0 and radius>42)) and dist<58.
			var lod := 0
			if name_id=="sward":
				if dist>(23. if quality==0 else 20.)+(3. if lod_grass.get(i,1)==0 else 0.): lod=1
				if lod_grass.get(i,-1)!=lod:
					lod_grass[i]=lod
					_draw(i,lod,shadow)
			if not drawn.has(i): _draw(i,lod,shadow)
			else: drawn[i].cast_shadow=int(shadow)


func _draw(i: int,tier: int,shadow: bool) -> void:
	var id := groups[i+3]
	var mesh: Mesh = mid_mesh[id] if tier==1 else near_mesh[id]
	var batch: MultiMeshInstance3D = drawn.get(i)
	if not batch:
		if pool.size(): batch=pool.pop_back()
		else:
			batch=MultiMeshInstance3D.new()
			add_child(batch)
		var mm := MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_colors=tier!=2
		mm.use_custom_data=tier==2
		mm.mesh=mesh
		var n := groups[i+5]
		if quality and groups[i]==DETAIL and RANGES[variants[id]]<60:
			n=ceili(n*.66)
		var offset := 16*groups[i+4]
		mm.instance_count=n
		mm.buffer=data.slice(offset,offset+16*n)
		batch.multimesh=mm
		batch.visible=true
		drawn[i]=batch
	else: batch.multimesh.mesh=mesh
	batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _release(i: int) -> void:
	if not drawn.has(i): return
	var batch: MultiMeshInstance3D=drawn[i]
	batch.visible=false
	batch.multimesh=null
	drawn.erase(i)
	pool.append(batch)

