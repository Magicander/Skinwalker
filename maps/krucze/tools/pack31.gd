extends SceneTree
## The resource includes all draw buffers and explicit dependencies for export.
const BASE := "res://maps/krucze/"
const W := BASE+".build31/"
const DIR := BASE+"etap31/meshes/"


func _initialize() -> void:
	if "--stage31" not in OS.get_cmdline_user_args():
		quit(2)
		return
	var field := Resource.new()
	var variants: Array = JSON.parse_string(FileAccess.get_file_as_string(W+"variants.json"))
	var close: Array[Mesh] = []
	var medium: Array[Mesh] = []
	var original:=load(BASE+"forest/field.res")
	var saved: PackedStringArray=original.get_meta("variants")
	for i in variants.size():
		var id:String=variants[i]
		var path:=DIR+id+"_mid.res"
		var low:Mesh
		var mesh:Mesh
		if i<saved.size():
			assert(saved[i]==id)
			mesh=original.get_meta("near")[i]
			low=original.get_meta("mid")[i]
		else:
			mesh=load(DIR+id+"_near.res")
			if ResourceLoader.exists(path): low=load(path)
		if id.begins_with("pine_") or id.begins_with("spruce_") or id in ["log","snag","fallen","stump","split","oak"]:
			mesh=_bark(mesh)
		close.append(mesh)
		medium.append(low)
	close.append(_crown())
	field.set_meta("variants",PackedStringArray(variants))
	field.set_meta("near",close)
	field.set_meta("mid",medium)
	field.set_meta("bounds",FileAccess.get_file_as_bytes(W+"bounds").to_float32_array())
	field.set_meta("groups",FileAccess.get_file_as_bytes(W+"groups").to_int32_array())
	field.set_meta("physics",FileAccess.get_file_as_bytes(W+"colliders").to_float32_array())
	field.set_meta("instances",FileAccess.get_file_as_bytes(W+"buffers").to_float32_array())
	field.set_meta("checks",JSON.parse_string(FileAccess.get_file_as_string(W+"scatter.json")).hashes)
	print(field.get_meta("groups").size()/7," groups / ",field.get_meta("instances").size()/16," transforms")
	quit(ResourceSaver.save(field,BASE+"etap31/field.res",ResourceSaver.FLAG_COMPRESS))


func _crown() -> ArrayMesh:
	# Two folded profiles with a convex crown made from the overhead capture.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for plane in 3:
		var nx := 6 if plane==2 else 3
		var ny := 6 if plane==2 else 1
		for j in ny:
			for i in nx:
				for v in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(0,1)]:
					var uv: Vector2 = (Vector2(i,j)+v)/Vector2(nx,ny)
					var point := uv-Vector2(.5,.5)
					var pos := Vector3(point.x,uv.y,.09*sin(TAU*uv.x))
					if plane==1: pos=pos.rotated(Vector3.UP,PI*.5)
					if plane==2:
						var r := minf(1.,point.length()*1.88)
						var branch := .058*sin(uv.x*27.+uv.y*13.)*r
						pos=Vector3(point.x,.971-.43*pow(r,1.52)+branch,point.y)
					st.set_uv(uv.clamp(Vector2(.009,.009),Vector2(.991,.991)))
					st.set_uv2(Vector2(float(plane==2),0))
					st.add_vertex(pos)
	st.index()
	var mat := ShaderMaterial.new()
	mat.shader=load(BASE+"forest/crown.gdshader")
	mat.set_shader_parameter("silhouettes",load(DIR+"crowns.res"))
	st.set_material(mat)
	return st.commit()


var bark:Dictionary={}
func _bark(src:Mesh) -> Mesh:
	var copy:Mesh=src.duplicate()
	for i in src.get_surface_count():
		var m:=src.surface_get_material(i) as ShaderMaterial
		if not m or not m.shader.resource_path.ends_with("/wood.gdshader"): continue
		if not bark.has(m):
			var mat:=ShaderMaterial.new()
			mat.shader=load(BASE+"etap31/bark.gdshader")
			for key in ["diffuse_map","bump","tint","root_length"]:
				mat.set_shader_parameter(key,m.get_shader_parameter(key))
			mat.set_shader_parameter("bark_tex",load(BASE+"etap31/wood/tree_bark_03_albedo.res"))
			mat.set_shader_parameter("bark_relief",load(BASE+"etap31/wood/tree_bark_03_normal.res"))
			bark[m]=mat
		copy.surface_set_material(i,bark[m])
	return copy
