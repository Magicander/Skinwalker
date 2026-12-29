extends SceneTree
## Build two independently editable scenes with shared wood and one walkable surface each.
const BASE := "res://maps/krucze/"
const DIR := BASE+"etap31/"
const W := BASE+".build31/"
var materials: Array[Material]


func _initialize() -> void:
	if "--stage31" not in OS.get_cmdline_user_args():
		quit(2)
		return
	for id in ["weathered_planks","rough_wood"]:
		var mat := ShaderMaterial.new()
		mat.shader=load(DIR+"wood/timber.gdshader")
		mat.set_shader_parameter("boards",id=="weathered_planks")
		for pair in [["grain",id+"_albedo"],["fibres",id+"_normal"],["lichen","moss_wood_albedo"],["growth","moss_wood_normal"]]:
			mat.set_shader_parameter(pair[0],load(DIR+"wood/"+pair[1]+".res"))
		var path:String= DIR+"wood/"+id+".tres"
		if ResourceSaver.save(mat,path)!=OK:
			quit(1)
			return
		materials.append(load(path))
	var iron := StandardMaterial3D.new()
	iron.roughness=.78
	iron.metallic=.23
	iron.albedo_color=Color("633823")
	materials.append(iron)
	quit(0 if _build("P2") and _build("P5") else 1)


func _build(id: String) -> bool:
	var desc: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(W+id+".json"))
	var input:=FileAccess.open(W+id+".bin",FileAccess.READ)
	var scene:=Node3D.new()
	scene.name=id
	var chunks: Dictionary={}
	for row in desc.parts:
		var kind:=int(row[1])
		var key:String=row[0]+("_Iron" if kind==2 else "")
		var n:=int(row[2])
		var data:=input.get_buffer(56*n).to_float32_array()
		var st:=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for j in range(0,data.size(),14):
			st.set_normal(Vector3(data[j+3],data[j+4],data[j+5]))
			st.set_uv(Vector2(data[j+6],data[j+7]))
			st.set_uv2(Vector2(data[j+8],data[j+9]))
			st.set_color(Color(data[j+10],data[j+11],data[j+12],data[j+13]))
			st.add_vertex(Vector3(data[j],data[j+1],data[j+2]))
		var lods: Dictionary={}
		if kind==0:
			# Keep top, soffit and edges at distance. Discard chamfers beyond the close range.
			var far:=PackedInt32Array()
			for begin in range(0,n,60):
				for off in [0,6,18,30,42,54]:
					for k in 6: far.append(begin+off+k)
			lods[.023]=far
		else: st.index()
		st.generate_tangents()
		if not chunks.has(key): chunks[key]=ArrayMesh.new()
		var mesh: ArrayMesh=chunks[key]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,st.commit_to_arrays(),[],lods)
		mesh.surface_set_material(mesh.get_surface_count()-1,materials[kind])
	for key in chunks:
		var path:String=DIR+"wood/"+key+".res"
		if ResourceSaver.save(chunks[key],path,ResourceSaver.FLAG_COMPRESS)!=OK: return false
		var m:=MeshInstance3D.new()
		m.name=key
		m.mesh=load(path)
		if key.ends_with("_Iron"):
			m.visibility_range_end=14.
			m.visibility_range_end_margin=2.
			m.cast_shadow=0
		scene.add_child(m)
		m.owner=scene
	for key in ["walk","barrier"]:
		var body:=StaticBody3D.new()
		body.name=key
		body.collision_layer=8 if key=="walk" else 16
		body.collision_mask=4
		scene.add_child(body)
		body.owner=scene
		if key=="walk": body.add_to_group("walkable_deck",true)
		var shape:=ConcavePolygonShape3D.new()
		shape.set_faces(input.get_buffer(int(desc[key])*12).to_vector3_array())
		shape.backface_collision=true
		var path:String=DIR+"wood/"+id+"_"+key+".res"
		if ResourceSaver.save(shape,path,ResourceSaver.FLAG_COMPRESS)!=OK: return false
		var collider:=CollisionShape3D.new()
		collider.shape=load(path)
		body.add_child(collider)
		collider.owner=scene
	var packed:=PackedScene.new()
	var ok:=input.get_position()==input.get_length() and packed.pack(scene)==OK and ResourceSaver.save(packed,DIR+id+".tscn")==OK
	print(id," modules ",chunks.size()," posts ",desc.posts," planks ",desc.boards," result ",ok)
	scene.free()
	return ok
