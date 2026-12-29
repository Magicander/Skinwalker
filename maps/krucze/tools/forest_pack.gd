extends SceneTree
## The resource includes all draw buffers and explicit dependencies for export.
const BASE := "res://maps/krucze/"
const W := BASE+".checks/"
const DIR := BASE+"forest/meshes/"


func _initialize() -> void:
	if "--stage3" not in OS.get_cmdline_user_args():
		quit(2)
		return
	var field := Resource.new()
	var variants: Array = JSON.parse_string(FileAccess.get_file_as_string(W+"variants.json"))
	var close: Array[Mesh] = []
	var medium: Array[Mesh] = []
	for id in variants:
		close.append(_sward() if id=="sward" else load(DIR+id+"_near.res"))
		var path: String = DIR+id+"_mid.res"
		medium.append(_sward(2) if id=="sward" else load(path) if ResourceLoader.exists(path) else null)
	close.append(_crown())
	field.set_meta("variants",PackedStringArray(variants))
	field.set_meta("near",close)
	field.set_meta("mid",medium)
	field.set_meta("groups",FileAccess.get_file_as_bytes(W+"groups").to_int32_array())
	field.set_meta("physics",FileAccess.get_file_as_bytes(W+"colliders").to_float32_array())
	field.set_meta("instances",FileAccess.get_file_as_bytes(W+"buffers").to_float32_array())
	field.set_meta("checks",JSON.parse_string(FileAccess.get_file_as_string(BASE+"raport/etap3/scatter.json")).hashes)
	print(field.get_meta("groups").size()/7," groups / ",field.get_meta("instances").size()/16," transforms")
	quit(ResourceSaver.save(field,BASE+"forest/field.res",ResourceSaver.FLAG_COMPRESS))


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
func _sward(stride := 1) -> ArrayMesh:
	# Several fans of individually curved tapering blades, one shared scanned blade texture.
	var rng := RandomNumberGenerator.new()
	rng.seed=3317
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 12:
		var phi := i*2.39996
		var point := Vector3(cos(phi),0,sin(phi))*sqrt(i/12.)*.32
		var scale := rng.randf_range(.66,1.15)
		for j in 8:
			var a := j*TAU/8+rng.randf_range(-.32,.32)+phi
			var out := Vector3(cos(a),0,sin(a))
			var width := Vector3(-sin(a),0,cos(a))*rng.randf_range(.005,.012)
			var h := rng.randf_range(.088,.28)*scale
			var stem := point+out*rng.randf_range(.005,.057)
			var curve := out*rng.randf_range(.02,.135)
			if j%stride!=0: continue
			width*=1. if stride==1 else 1.33
			var base := stem-Vector3.UP*.032
			var mid := stem+curve*.29+Vector3.UP*(h*.62)
			var tip := stem+curve+Vector3.UP*h
			var pts := [base-width,base+width,mid-width*.74,mid+width*.74,tip]
			for idx in [0,2,1,1,2,3,2,4,3]:
				st.set_normal((out+Vector3.UP*.88).normalized())
				st.set_uv([Vector2(.23,.91),Vector2(.76,.91),Vector2(.22,.5),Vector2(.76,.5),Vector2(.48,.085)][idx])
				st.add_vertex(pts[idx])
	st.index()
	var mat: ShaderMaterial=load(DIR+"m16_0.tres").duplicate()
	mat.set_shader_parameter("tint",Vector3(.61,.74,.56))
	mat.set_shader_parameter("wind",.012)
	mat.set_shader_parameter("root_length",.092)
	mat.set_shader_parameter("cutoff",.12)
	st.set_material(mat)
	var mesh := st.commit()
	mesh.custom_aabb=mesh.get_aabb().grow(.035)
	return mesh

