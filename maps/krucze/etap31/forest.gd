extends "res://maps/krucze/forest/forest.gd"
## Same pool, cells, queue, physics and hysteresis as stage 3. Radii include sector half diagonal.
var limits:=PackedFloat32Array()
var near_limits:=PackedFloat32Array()
var dense:=PackedByteArray()


var extents:PackedFloat32Array
var contact_range:=PackedFloat32Array()

func _ready() -> void:
	extents=field.get_meta("bounds")
	for tag in field.get_meta("variants"):
		var name_id:String=tag
		var radius:float=RANGES.get(name_id,0.)
		var close:=0.
		var large:=false
		if name_id.begins_with("bush") or name_id.begins_with("shade"):
			large=true
			radius=70.
			close=28.
		elif name_id.begins_with("rush"):
			large=true
			radius=63.
		elif name_id.begins_with("broad"):
			radius=53.
		elif name_id=="polypody" or name_id.begins_with("sun"):
			radius=43.
			close=29.
		elif name_id=="sward":
			close=24.
		elif name_id=="tor":
			radius=51.
			close=20.
			large=true
		elif name_id in ["shingle","cone"] or name_id.begins_with("fungus"):
			radius=28.
		elif radius==0.:
			radius=35.
		
		contact_range.append(radius-14. if large else radius-13.)
		limits.append(radius)
		near_limits.append(close)
		dense.append(int(large or radius>=60.))
	super._ready()


func _canopy(key: Vector3i, dist: float) -> void:
	var old: int = active.get(key,2)
	var limit := (81. if quality==0 else 71.)+(6.0 if old<2 else 0.)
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
			drawn[i].cast_shadow=int(quality==0 and dist<67.)
		else:
			_draw(i,tier,tier==0 or (quality==0 and dist<67.))



func _floor_cover(key: Vector3i, dist: float) -> void:
	for i in cells[key]:
		var id:=groups[i+3]
		var radius:=limits[id]
		var cutoff:=radius
		var distance:=dist
		var j:int=(i/7)*4
		# Tight bounding spheres for the sparse new batches, including hysteresis on sector crossings.
		if extents[j+3]>=0.:
			if dist<104.:
				var pos:=Vector3(extents[j],extents[j+1],extents[j+2])
				distance=maxf(0.,last.distance_to(pos)-extents[j+3])
			cutoff=contact_range[id]+3.5
			if quality and not dense[id]:cutoff=maxf(13.,cutoff*.78)
		elif quality and not dense[id]:
			cutoff=maxf(22.,radius*.82)
		if distance>cutoff+(4. if drawn.has(i) else 0.):
			_release(i)
			lod_grass.erase(i)
			continue
		var shadow := (dense[id] or (quality==0 and radius>42)) and variants[id]!="reeds" and dist<(38. if quality==0 else 26.)
		var lod:=0
		if mid_mesh[id] and distance>near_limits[id]+(4. if lod_grass.get(i,1)==0 else 0.): lod=1
		if not drawn.has(i) or lod_grass.get(i)!=lod:
			lod_grass[i]=lod
			_draw(i,lod,shadow)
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
		if quality and groups[i]==DETAIL and not dense[id]:
			n=ceili(n*.66)
		var offset := 16*groups[i+4]
		mm.instance_count=n
		mm.buffer=data.slice(offset,offset+16*n)
		batch.multimesh=mm
		batch.visible=true
		drawn[i]=batch
	else: batch.multimesh.mesh=mesh
	batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


