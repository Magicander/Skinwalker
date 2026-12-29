extends SceneTree
## Convert the normalized glTF streams to exportable Godot resources.
const BASE := "res://maps/krucze/"
const W := BASE+".build35/"
const DIR := BASE+"etap35/meshes/"
var textures: Dictionary
var materials: Dictionary
var library: Dictionary


func _initialize() -> void:
	if "--stage35" not in OS.get_cmdline_user_args():
		quit(2)
		return
	library = JSON.parse_string(FileAccess.get_file_as_string(W+"library.json"))
	for id in library.materials:
		if "--cached" in OS.get_cmdline_user_args() and ResourceLoader.exists(DIR+id+".tres"):
			materials[id]=load(DIR+id+".tres")
		elif not _material(id):
			quit(1)
			return
	var info := FileAccess.open(W+"meshes.tsv",FileAccess.WRITE)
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
	var shared:=BASE+"etap34/meshes/"+token.get_basename()+".res"
	if ResourceLoader.exists(shared):return load(shared)
	if textures.has(token): return textures[token]
	var data := FileAccess.get_file_as_bytes(W+token)
	var im := Image.new()
	var result := im.load_png_from_buffer(data) if token.ends_with(".png") else im.load_jpg_from_buffer(data)
	if result!=OK: return null
	im.convert(Image.FORMAT_RGBA8)
	if token==library.materials.m2_0.image:
		var alpha:=Image.load_from_file(W+"alpha.png")
		alpha.convert(Image.FORMAT_RGBA8)
		assert(alpha.get_size()==im.get_size())
		var pixels:=im.get_data()
		var mask:=alpha.get_data()
		for j in range(0,pixels.size(),4):pixels[j+3]=mask[j]
		im.set_data(im.get_width(),im.get_height(),false,Image.FORMAT_RGBA8,pixels)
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
	var leaf := bool(m.cut)
	mat.shader=load(BASE+("etap34/needles.gdshader" if leaf else "forest/wood.gdshader"))
	var image := _image(m.image,2048,false)
	if not image: return false
	mat.set_shader_parameter("diffuse_map",image)
	var tint:=Vector3(.80,.77,.71)
	if leaf:
		tint=[Vector3(.70,.81,.76),Vector3(.66,.77,.71),Vector3(.68,.76,.71),Vector3(.67,.66,.48),Vector3(.72,.74,.57)][source]
		mat.set_shader_parameter("grass",source==2)
		mat.set_shader_parameter("cutoff",.37 if source==2 else .35)
	else:
		var normal := _image(m.normal,2048,true)
		if not normal:return false
		mat.set_shader_parameter("bump",normal)
		mat.set_shader_parameter("root_length",.55)
	if source>=3 and m.rough!="":
		mat.shader=load(BASE+"etap35/surface.gdshader")
		mat.set_shader_parameter("arm",_image(m.rough,2048,false))
		mat.set_shader_parameter("diffuse_map",image)
		mat.set_shader_parameter("bump",_image(m.normal,2048,true))
	mat.set_shader_parameter("tint",tint)
	var path := DIR+id+".tres"
	if ResourceSaver.save(mat,path)!=OK: return false
	materials[id]=load(path)
	return true
