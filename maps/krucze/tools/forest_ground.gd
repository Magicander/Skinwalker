extends SceneTree
## Offline Terrain3D adapter. Copy maps byte-for-byte before patching only selected texels.
const ROOT := "res://maps/krucze/"
const SOURCE := "res://assets/krucze/forest/textures/"
const WORK := ROOT+".checks/"
const OUT := ROOT+"forest/"
const NAMES := ["forrest_ground_03","forest_ground_06","forest_floor","forest_ground_04","river_small_rocks"]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if "--stage3" not in args:
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(WORK)
	var ok := true
	if "--read" in args: ok = _regions(false)
	if ok and "--layers" in args: ok = _layers()
	if ok and "--write" in args: ok = _regions(true)
	quit(0 if ok else 1)


func _regions(write: bool) -> bool:
	var mask: Image = load(ROOT+"roads/exclude.res").get_image()
	if mask.get_size()!=Vector2i(1001,1001) or mask.get_format()!=Image.FORMAT_L8: return false
	var raw := FileAccess.open(WORK+"regions",FileAccess.WRITE if not write else FileAccess.READ)
	if not raw: return false
	if not write:
		raw.store_buffer(mask.get_data().slice(0,1002001))
		for name in ["index","corridors"]:
			var tex: Image=load(ROOT+"roads/"+name+".res").get_image()
			tex.convert(Image.FORMAT_RGBA8)
			var atlas := FileAccess.open(WORK+name,FileAccess.WRITE)
			atlas.store_32(tex.get_width())
			atlas.store_32(tex.get_height())
			atlas.store_buffer(tex.get_data())
			atlas.close()
			print(name," ",tex.get_size())
	var patches := FileAccess.open(WORK+"patches",FileAccess.READ) if write else null
	if write and not patches: return false
	for z in range(-3,3):
		for x in range(-3,3):
			var loc := Vector2i(x,z)
			var fn := Terrain3DUtil.location_to_filename(loc)
			var original: Terrain3DRegion = load(ROOT+"terrain_stage2/"+fn)
			if not original or original.region_size!=256 or original.vertex_spacing!=1: return false
			if not write:
				raw.store_buffer(original.height_map.get_data().slice(0,262144))
				raw.store_buffer(original.control_map.get_data().slice(0,262144))
				continue
			var controls := original.control_map.get_data().to_int32_array()
			var colors := original.color_map.duplicate() as Image
			colors.clear_mipmaps()
			var patch := patches.get_buffer(262144)
			if patch.size()!=262144: return false
			for i in 65536:
				var k := i*4
				if patch[k]==255: continue
				var replacement := Terrain3DUtil.enc_base(patch[k]) | Terrain3DUtil.enc_overlay(patch[k+1]) | Terrain3DUtil.enc_blend(patch[k+2])
				controls[i] = (controls[i] & 0x3fff) | replacement
				var c := colors.get_pixel(i%256,i>>8)
				var tint := patch[k+3]/200.0
				colors.set_pixel(i%256,i>>8,Color(c.r*tint,c.g*tint,c.b*tint,maxf(c.a,.465)))
			colors.generate_mipmaps()
			var region := Terrain3DRegion.new()
			region.region_size = 256
			region.location = loc
			region.vertex_spacing = 1
			region.height_map = original.height_map.duplicate()
			region.control_map = Image.create_from_data(256,256,false,Image.FORMAT_RF,controls.to_byte_array())
			region.color_map = colors
			region.sanitize_maps()
			region.calc_height_range()
			region.modified = true
			if region.save(OUT+"terrain/"+fn,false,Terrain3D.COMPRESS_NONE)!=OK: return false
	raw.close()
	print("Terrain3D 36/36 regions ", "baked" if write else "sampled")
	return true


func _layers() -> bool:
	var assets: Terrain3DAssets = load(ROOT+"roads/ground.tres").duplicate(true)
	var layers := assets.get_texture_list()
	if layers.size()!=10: return false
	for i in NAMES.size():
		var tex := Terrain3DTextureAsset.new()
		tex.id = i+10
		tex.name = "T"+str(i+10)+"_"+NAMES[i]
		tex.uv_scale = 1.0/[2.65,2.85,2.6,3.2,2.25][i]
		tex.albedo_color = [Color(0.74,0.73,0.71),Color(0.71,0.72,0.70),Color(0.75,0.76,0.72),Color(0.78,0.78,0.74),Color(0.75,0.76,0.76)][i]
		tex.roughness = 0.29 if i==1 else 0.18
		tex.detiling_rotation = 0.43
		tex.detiling_shift = 0.36
		var p := str(NAMES[i],"_2k/textures/",NAMES[i],"_")
		if not _pack(tex,[p+"diff_2k.jpg",p+"nor_gl_2k.png",p+"rough_2k.jpg",p+"ao_2k.jpg",p+"disp_2k.png"],OUT+"ground/"): return false
		layers.append(tex)
	assets.set_texture_list(layers)
	return ResourceSaver.save(assets,OUT+"ground/assets.tres")==OK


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
			c.a = 0.33+0.34*images[4].get_pixel(x,y).r # restrained blend, no displacement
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
