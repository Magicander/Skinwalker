extends RefCounted
## Pack original CC0 maps only during an explicit bake. Terrain3D 1.1 uses
## colour/height (sRGB RGB) and GL normal * AO factor / roughness (linear).
const SOURCE := "res://assets/krucze/roads/"
const G := "Gravel033_2K-PNG/Gravel033_2K-PNG_"
const M := "aerial_mud_1_2k.gltf~/textures/aerial_mud_1_"
const ROOT := "res://maps/krucze/"


func save_assets(tree: SceneTree, out: String) -> bool:
	var wind := FastNoiseLite.new()
	wind.seed = 674
	wind.frequency = 0.045
	wind.fractal_octaves = 5
	var mottling := wind.get_seamless_image(512,512)
	mottling.generate_mipmaps()
	if ResourceSaver.save(ImageTexture.create_from_image(mottling),out+"grain.res",ResourceSaver.FLAG_COMPRESS)!=OK:
		return false
	var assets: Terrain3DAssets = load(ROOT+"ground.tres").duplicate(true)
	var layers := assets.get_texture_list()
	if layers.size() != 8: return false
	for k in 2:
		var texture := Terrain3DTextureAsset.new()
		texture.id = 8+k
		texture.name = "T8_Gravel033" if k==0 else "T9_AerialMud1"
		texture.uv_scale = 1.0/2.7 if k==0 else 1.0/5.6
		texture.albedo_color = Color(0.69,0.61,0.51) if k==0 else Color.WHITE
		texture.roughness = 0.04
		texture.detiling_rotation = 0.31 if k==0 else 0.0
		texture.detiling_shift = 0.28 if k==0 else 0.0
		var paths := [G+"Color.png",G+"NormalGL.png",G+"Roughness.png",G+"AmbientOcclusion.png"] if k==0 else [M+"diff_2k.jpg",M+"nor_gl_2k.jpg",M+"rough_2k.jpg"]
		if not _pack(texture,paths,out):
			return false
		layers.append(texture)
	assets.set_texture_list(layers)
	if ResourceSaver.save(assets,out+"ground.tres")!=OK: return false
	# Generate the stock override for the installed Terrain3D version. Patch only
	# material output. Mesh morphing and normal reconstruction remain native.
	var terrain := Terrain3D.new()
	terrain.material = load(ROOT+"terrain_material.tres").duplicate(true)
	terrain.assets = load(ROOT+"ground.tres").duplicate(true)
	terrain.free_editor_textures = false
	terrain.collision_mode = 0
	terrain.mesh_size = 48
	terrain.mesh_lods = 6
	tree.root.add_child(terrain)
	terrain.material.shader_override_enabled = true
	var source := terrain.material.shader_override.code
	tree.root.remove_child(terrain)
	terrain.free()
	var hook := "// Apply PBR"
	if not source.contains(hook) or not source.contains("void fragment()"):
		push_error("Unsupported Terrain3D shader template")
		return false
	source=source.replace("void fragment()", '#include "res://maps/krucze/roads/detail.gdshaderinc"\n\nvoid fragment()')
	var call := "krucze_surface(v_vertex, v_camera_pos, base_ddx.xz, base_ddy.xz, mat.albedo_height.rgb, normal_map, mat.normal_map_depth, roughness, specular, mat.ao);"
	source=source.replace(hook,call+"\n\t"+hook)
	var f := FileAccess.open(out+"terrain.gdshader",FileAccess.WRITE)
	if not f: return false
	f.store_string(source)
	f.close()
	return true


func _load_image(path: String) -> Image:
	var bytes := FileAccess.get_file_as_bytes(SOURCE+path)
	var im := Image.new()
	var result := im.load_png_from_buffer(bytes) if path.ends_with(".png") else im.load_jpg_from_buffer(bytes)
	if result != OK or im.get_size()!=Vector2i(2048,2048):
		push_error("Expected a 2K map at "+path)
		return null
	im.convert(Image.FORMAT_RGBA8)
	return im


func _pack(layer: Terrain3DTextureAsset, paths: Array, out: String) -> bool:
	var images: Array[Image] = []
	for p in paths:
		var im := _load_image(p)
		if not im: return false
		images.append(im)
	var a := images[0]
	var n := images[1]
	var rough := images[2]
	var occ : Image = images[3] if images.size()>3 else null
	for y in 2048:
		for x in 2048:
			var c := a.get_pixel(x,y)
			c.a = 0.50 # neutral height, no displacement
			a.set_pixel(x,y,c)
			var v := n.get_pixel(x,y)
			if occ:
				v = (v-Color(0.5,0.5,0.5))*((occ.get_pixel(x,y).r+1.0)*0.5)+Color(0.5,0.5,0.5)
			v.a = rough.get_pixel(x,y).r
			n.set_pixel(x,y,v)
	for im in [a,n]:
		im.generate_mipmaps()
		if im.compress(Image.COMPRESS_BPTC)!=OK: return false
		var file := out+layer.name+("_albedo.res" if im==a else "_normal.res")
		if ResourceSaver.save(ImageTexture.create_from_image(im),file)!=OK: return false
		if im==a: layer.albedo_texture = load(file)
		else: layer.normal_texture = load(file)
	print("2K BC7 ",layer.name)
	return true

