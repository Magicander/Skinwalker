extends SceneTree
## Convert the normalized glTF streams to exportable Godot resources.
const BASE := "res://maps/krucze/"
const W := BASE+".checks/"
const DIR := BASE+"forest/meshes/"
var textures: Dictionary
var materials: Dictionary
var library: Dictionary


func _initialize() -> void:
	if "--stage3" not in OS.get_cmdline_user_args():
		quit(2)
		return
	library = JSON.parse_string(FileAccess.get_file_as_string(W+"library.json"))
	for id in library.materials:
		if "--cached" in OS.get_cmdline_user_args() and ResourceLoader.exists(DIR+id+".tres"):
			materials[id]=load(DIR+id+".tres")
		elif not _material(id):
			quit(1)
			return
	var info := FileAccess.open(BASE+"raport/etap3/meshes.tsv",FileAccess.WRITE)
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
	var leaf := bool(m.cut) or source in [6,8,12,16,17,18,19,20,21]
	mat.shader=load(BASE+"forest/"+("foliage" if leaf else "wood")+".gdshader")
	var image := _image(m.image,2048 if source in [0,11,7,9,40] else 1024,false)
	if not image: return false
	mat.set_shader_parameter("diffuse_map",image)
	var tint := Vector3(0.82,0.82,0.78)
	if leaf:
		tint = Vector3(0.62,0.66,0.57)
		if source==11: tint=Vector3(0.67,0.71,0.64)
		if source==0: tint=Vector3(0.67,0.66,0.52)
		if source in [24,26,28,30]: tint=Vector3(0.72,0.81,0.76)
		if source==16: tint=Vector3(0.76,0.67,0.51)
		if source==17: tint=Vector3(0.8,0.68,0.53)
		mat.set_shader_parameter("cutoff",.32 if source in [24,26,28,30,11] else .4)
		mat.set_shader_parameter("wind",{6:.013,16:.021,17:.065,19:.009,20:.012}.get(source,0.0))
		mat.set_shader_parameter("root_length",{6:.10,16:.18,17:.65,18:.012,19:.13,8:.11}.get(source,.65))
	else:
		if m.normal!="":
			var normal := _image(m.normal,2048 if source in [0,11] else 1024,true)
			if not normal: return false
			mat.set_shader_parameter("bump",normal)
		mat.set_shader_parameter("root_length",.55 if source<33 else .19)
	mat.set_shader_parameter("tint",tint)
	var path := DIR+id+".tres"
	if ResourceSaver.save(mat,path)!=OK: return false
	materials[id]=load(path)
	return true
