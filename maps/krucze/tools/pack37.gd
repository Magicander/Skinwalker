extends SceneTree
## The resource includes all draw buffers and explicit dependencies for export.
const BASE := "res://maps/krucze/"
const W := BASE+".build37/"


func _initialize() -> void:
	if "--stage37" not in OS.get_cmdline_user_args():
		quit(2)
		return
	var field := Resource.new()
	var variants: Array = JSON.parse_string(FileAccess.get_file_as_string(W+"variants.json"))
	var original:=load(BASE+"etap36/field.res")
	var saved:PackedStringArray=original.get_meta("variants")
	assert(PackedStringArray(variants.slice(0,saved.size()))==saved)
	var a:Array=original.get_meta("near").duplicate()
	var b:Array=original.get_meta("mid").duplicate()
	a.pop_back()
	for tag in variants.slice(saved.size()):
		a.append(load(DIR+tag+"_near.res"))
		b.append(load(DIR+tag+"_mid.res"))
	a.append(_crown())
	field.set_meta("variants",PackedStringArray(variants))
	field.set_meta("near",a)
	field.set_meta("mid",b)
	field.set_meta("roots37",_roots())
	if not "--cached" in OS.get_cmdline_user_args():_soil()
	field.set_meta("bounds",FileAccess.get_file_as_bytes(W+"bounds").to_float32_array())
	field.set_meta("groups",FileAccess.get_file_as_bytes(W+"groups").to_int32_array())
	field.set_meta("physics",FileAccess.get_file_as_bytes(W+"colliders").to_float32_array())
	field.set_meta("instances",FileAccess.get_file_as_bytes(W+"buffers").to_float32_array())
	field.set_meta("checks",JSON.parse_string(FileAccess.get_file_as_string(W+"scatter.json")).hashes)
	print(field.get_meta("groups").size()/7," groups / ",field.get_meta("instances").size()/16," transforms")
	quit(ResourceSaver.save(field,BASE+"etap37/field.res",ResourceSaver.FLAG_COMPRESS))



const DIR:=BASE+"etap37/meshes/"

func _roots()->Dictionary:
	var cells:Dictionary={}
	var builders:Dictionary={}
	var fp:=FileAccess.open(W+"roots",FileAccess.READ)
	var bark:=load(DIR+"m0_3.tres")
	while fp.get_position()<fp.get_length():
		var x:=fp.get_32()
		var z:=fp.get_32()
		var key:=Vector2i(x,z)
		var sector:=Vector2i(floori(key.x/2.),floori(key.y/2.))
		if not builders.has(sector):builders[sector]=[SurfaceTool.new(),SurfaceTool.new()]
		var offset:=Vector3(key.x-2*sector.x,0,key.y-2*sector.y)*24.
		for lod in 2:
			var n:=fp.get_32()
			var count:=fp.get_32()
			var streams:=[]
			streams.resize(Mesh.ARRAY_MAX)
			streams[Mesh.ARRAY_VERTEX]=fp.get_buffer(n*12).to_vector3_array()
			streams[Mesh.ARRAY_NORMAL]=fp.get_buffer(n*12).to_vector3_array()
			streams[Mesh.ARRAY_TEX_UV]=fp.get_buffer(n*8).to_vector2_array()
			streams[Mesh.ARRAY_INDEX]=fp.get_buffer(count*4).to_int32_array()
			var st:SurfaceTool=builders[sector][lod]
			var vertices:PackedVector3Array=streams[Mesh.ARRAY_VERTEX]
			var normals:PackedVector3Array=streams[Mesh.ARRAY_NORMAL]
			var uv:PackedVector2Array=streams[Mesh.ARRAY_TEX_UV]
			if not st.get_meta("count",0):st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var start:int=st.get_meta("count",0)
			for i in n:
				st.set_normal(normals[i])
				st.set_uv(uv[i])
				st.add_vertex(vertices[i]+offset)
			for idx in streams[Mesh.ARRAY_INDEX]:st.add_index(idx+start)
			st.set_meta("count",start+n)
	for key in builders:
		var pair:Array[Mesh]=[]
		for st in builders[key]:
			st.set_material(bark)
			st.generate_tangents()
			pair.append(st.commit())
		cells[key]=pair
	print("Root sectors ",cells.size())
	return cells

func _soil():
	var m:=Image.create_from_data(2048,2048,false,Image.FORMAT_RGBA8,FileAccess.get_file_as_bytes(W+"mask"))
	ResourceSaver.save(ImageTexture.create_from_image(m),DIR+"patch.res",ResourceSaver.FLAG_COMPRESS)
	var diffuse:=Image.load_from_file(W+"roots_diff_2k.jpg")
	var normal:=Image.load_from_file(W+"roots_nor_gl_2k.png")
	var rough:=Image.load_from_file(W+"roots_rough_2k.jpg")
	var ao:=Image.load_from_file(W+"roots_ao_2k.jpg")
	var height:=Image.load_from_file(W+"roots_disp_2k.png")
	for im in [diffuse,normal]: im.convert(Image.FORMAT_RGBA8)
	for im in [rough,ao,height]: im.convert(Image.FORMAT_L8)
	var d:=diffuse.get_data()
	var n:=normal.get_data()
	var r:=rough.get_data()
	var o:=ao.get_data()
	var h:=height.get_data()
	for i in r.size():
		d[i*4+3]=h[i]
		n[i*4+2]=o[i]
		n[i*4+3]=r[i]
	for token in ["soil","relief"]:
		var tex:=Image.create_from_data(2048,2048,false,Image.FORMAT_RGBA8,d if token=="soil" else n)
		tex.generate_mipmaps()
		tex.compress(Image.COMPRESS_BPTC)
		ResourceSaver.save(ImageTexture.create_from_image(tex),DIR+token+".res")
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
	mat.shader=load(BASE+"etap35/crown.gdshader")
	mat.set_shader_parameter("silhouettes",load(DIR+"crowns.res"))
	st.set_material(mat)
	return st.commit()



