extends SceneTree
## Convert the normalized glTF streams to exportable Godot resources.
const BASE := "res://maps/krucze/"
const W := BASE+".build31/"
const DIR := BASE+"etap31/meshes/"
var textures: Dictionary
var materials: Dictionary
var library: Dictionary


func _initialize() -> void:
	if "--stage31" not in OS.get_cmdline_user_args():
		quit(2)
		return
	library = JSON.parse_string(FileAccess.get_file_as_string(W+"library.json"))
	for id in library.materials:
		if "--cached" in OS.get_cmdline_user_args() and ResourceLoader.exists(DIR+id+".tres"):
			materials[id]=load(DIR+id+".tres")
		elif not _material(id):
			quit(1)
			return
	var info := FileAccess.open(BASE+"raport/etap31/meshes.tsv",FileAccess.WRITE)
	info.store_line("mesh\ttier\ttriangles\tsurfaces\tminXYZ\tsizeXYZ\tradius")
	for key in library.meshes:
		var record: Dictionary = library.meshes[key]
		for tier in ["near","mid"]:
			if not record.has(tier): continue
			var file := FileAccess.open(W+key+"_"+tier,FileAccess.READ)
			var mesh := ArrayMesh.new()
			var faces := 0
			for surface in record[tier]:
				var id: String = surface[0]
				var count := int(surface[1])
				var triangles := int(surface[2])
				var arrays := []
				arrays.resize(Mesh.ARRAY_MAX)
				arrays[Mesh.ARRAY_VERTEX] = file.get_buffer(count*12).to_vector3_array()
				arrays[Mesh.ARRAY_NORMAL] = file.get_buffer(count*12).to_vector3_array()
				arrays[Mesh.ARRAY_TEX_UV] = file.get_buffer(count*8).to_vector2_array()
				arrays[Mesh.ARRAY_INDEX] = file.get_buffer(triangles*12).to_int32_array()
				var st := SurfaceTool.new()
				st.create_from_arrays(arrays)
				st.set_material(materials[id])
				st.generate_tangents()
				st.commit(mesh)
				faces += triangles
			file.close()
			var box := mesh.get_aabb()
			mesh.custom_aabb = box.grow(0.12)
			info.store_line("%s\t%s\t%d\t%d\t%s\t%s\t%.3f"%[key,tier,faces,mesh.get_surface_count(),box.position,box.size,record.radius])
			if ResourceSaver.save(mesh,DIR+key+"_"+tier+".res",ResourceSaver.FLAG_COMPRESS)!=OK:
				quit(1)
				return
	info.close()
	print(library.meshes.size()," variants, ",textures.size()," shared textures, ",materials.size()," materials")
	quit()


func _image(token: String, size: int, normal: bool) -> Texture2D:
	if textures.has(token): return textures[token]
	var data := FileAccess.get_file_as_bytes(W+token)
	var im := Image.new()
	var result := im.load_png_from_buffer(data) if token.ends_with(".png") else im.load_jpg_from_buffer(data)
	if result!=OK: return null
	im.convert(Image.FORMAT_RGBA8)
	if not normal:
		print(token, " ", im.get_size()," alpha ",im.detect_alpha())
		var small := im.duplicate() as Image
		small.resize(160,160)
		small.save_png(W+"sample_"+token.get_basename()+".png")
	if im.detect_alpha()!=Image.ALPHA_NONE: im.fix_alpha_edges()
	var ratio := float(size)/maxi(im.get_width(),im.get_height())
	if ratio<1.0: im.resize(roundi(im.get_width()*ratio),roundi(im.get_height()*ratio),Image.INTERPOLATE_LANCZOS)
	im.generate_mipmaps(normal)
	if im.compress(Image.COMPRESS_BPTC)!=OK: return null
	var file := DIR+token.get_basename()+".res"
	if ResourceSaver.save(ImageTexture.create_from_image(im),file)!=OK: return null
	textures[token]=load(file)
	return textures[token]


func _material(id: String) -> bool:
	var m: Dictionary = library.materials[id]
	var source := int(m.source)
	var mat := ShaderMaterial.new()
	if source==5:
		var cone := StandardMaterial3D.new()
		cone.albedo_color=Color("684328")
		cone.roughness=.94
		cone.vertex_color_use_as_albedo=true
		materials[id]=cone
		return true
	var leaf := bool(m.cut) and source not in [2,16]
	mat.shader=load(BASE+("etap31/leaves.gdshader" if leaf else "forest/wood.gdshader"))
	var image := _image(m.image,2048 if source in [0,1,6,7,10] else 1024,false)
	if not image: return false
	mat.set_shader_parameter("diffuse_map",image)
	var tint := Vector3(.73,.73,.68)
	if leaf:
		tint=Vector3(.58,.65,.53)
		if source==11: tint=Vector3(.81,.76,.64)
		if source==7: tint=Vector3(.59,.62,.41)
		mat.set_shader_parameter("cutoff",.32)
		mat.set_shader_parameter("wind",{0:.023,1:.019,7:.011,8:.009,10:.041,11:.035}.get(source,0.0))
		mat.set_shader_parameter("root_length",{0:.56,1:.41,7:.29,8:.13,10:3.4,11:.42}.get(source,.65))
	else:
		if m.normal!="":
			var normal := _image(m.normal,2048 if source in [0,6,10] else 1024,true)
			if not normal: return false
			mat.set_shader_parameter("bump",normal)
		mat.set_shader_parameter("root_length",.47 if source in [0,6,10] else .057)
		if source in [14,15]: tint=Vector3(.53,.48,.41)
		if source==3: tint=Vector3(.49,.48,.46)
	mat.set_shader_parameter("tint",tint)
	var path := DIR+id+".tres"
	if ResourceSaver.save(mat,path)!=OK: return false
	materials[id]=load(path)
	return true
