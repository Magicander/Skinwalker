extends "res://maps/krucze/etap36/forest.gd"

var heavy:Dictionary
var streams:Dictionary
var root_cells:Dictionary
var spare:Array[MeshInstance3D]=[]

func _ready()->void:
	var tags:PackedStringArray=field.get_meta("variants")
	for tag in ["tevy","george","picea22"]:
		heavy[tags.find(tag)]=true
	streams=field.get_meta("roots37")
	super._ready()

func _schedule(eye:Vector3)->void:
	super._schedule(eye)
	var center:=Vector2i(floori(eye.x/48.),floori(eye.z/48.))
	var keep:Dictionary
	var range_m:=27. if quality==0 else 21.
	for x in range(-1,2):
		for z in range(-1,2):
			var key:=center+Vector2i(x,z)
			if not streams.has(key):continue
			var pair:Array=streams[key]
			var origin:=Vector3(key.x*48,0,key.y*48)
			var box:AABB=pair[0].get_aabb()
			var p:=eye-origin
			var dist:=p.distance_to(p.clamp(box.position,box.end))
			var batch:MeshInstance3D=root_cells.get(key)
			if dist>range_m+(3. if batch else 0.):continue
			if not batch:
				if spare.is_empty():
					batch=MeshInstance3D.new()
					add_child(batch)
				else: batch=spare.pop_back()
				batch.position=origin
				root_cells[key]=batch
			var close:=dist<(12. if quality==0 else 9.)+(2. if batch.mesh==pair[0] else 0.)
			var target:Mesh=pair[0] if close else pair[1]
			if batch.mesh!=target:batch.mesh=target
			batch.cast_shadow=int(close and quality==0)
			keep[key]=true
	for key in root_cells.keys():
		if keep.has(key):continue
		var batch:MeshInstance3D=root_cells[key]
		batch.mesh=null
		spare.append(batch)
		root_cells.erase(key)

# Use the nearest stem, not the sector centre, for costly crown surfaces.
func _canopy(key:Vector3i,dist:float)->void:
	super._canopy(key,dist)
	var tier:int=active.get(key,2)
	if tier==2:return
	for i in cells[key]:
		var id:=groups[i+3]
		if not heavy.has(id):continue
		var batch:MultiMeshInstance3D=drawn[i]
		var mm:=batch.multimesh
		var close:=26. if quality==0 else 21.
		if mm.mesh==near_mesh[id]:close+=3.
		var nearest:=INF
		for row in range(groups[i+4],groups[i+4]+groups[i+5]):
			var j:=row*16
			nearest=minf(nearest,last.distance_squared_to(Vector3(data[j+3],data[j+7],data[j+11])))
		var target:Mesh=near_mesh[id] if tier==0 and nearest<close*close else mid_mesh[id]
		if mm.mesh!=target:mm.mesh=target
		batch.cast_shadow=int(nearest<(38.*38. if quality==0 else 29.*29.) and (tier==0 or quality==0))
