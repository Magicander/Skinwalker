extends SceneTree
## Offline Terrain3D adapter. Copy maps byte-for-byte before patching only selected texels.
const ROOT := "res://maps/krucze/"
const SOURCE := "res://maps/krucze/.build31/assets/"
const WORK := ROOT+".build31/"
const OUT := ROOT+"etap31/"
const NAMES := ["mud_forest","brown_mud_02","floor_pebbles_01","forest_leaves_02","leaves_forest_ground"]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if "--stage31" not in args:
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(WORK)
	var ok := true
	if "--read" in args:
		ok = _regions(false)
		var field := load(ROOT+"forest/field.res")
		for key in ["groups","instances","physics","variants"]:
			var f := FileAccess.open(WORK+"orig_"+key,FileAccess.WRITE)
			if key=="variants":
				f.store_string(JSON.stringify(field.get_meta(key)))
			else: f.store_buffer(field.get_meta(key).to_byte_array())
			f.close()
			print(key," ",field.get_meta(key).size())
	if ok and "--wood" in args: ok = _wood()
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
	var wet := FileAccess.open(WORK+"wetness",FileAccess.READ) if write else null
	var patches := FileAccess.open(WORK+"patches",FileAccess.READ) if write else null
	if write and not patches: return false
	for z in range(-3,3):
		for x in range(-3,3):
			var loc := Vector2i(x,z)
			var fn := Terrain3DUtil.location_to_filename(loc)
			var original: Terrain3DRegion = load(ROOT+"forest/terrain/"+fn)
			if not original or original.region_size!=256 or original.vertex_spacing!=1: return false
			if not write:
				raw.store_buffer(original.height_map.get_data().slice(0,262144))
				raw.store_buffer(original.control_map.get_data().slice(0,262144))
				continue
			var controls := original.control_map.get_data().to_int32_array()
			var colors := original.color_map.duplicate() as Image
			colors.clear_mipmaps()
			var patch := patches.get_buffer(262144)
			var humidity := wet.get_buffer(65536)
			if humidity.size()!=65536: return false
			if patch.size()!=262144: return false
			for i in 65536:
				var k := i*4
				if patch[k]==255: continue
				var replacement := Terrain3DUtil.enc_base(patch[k]) | Terrain3DUtil.enc_overlay(patch[k+1]) | Terrain3DUtil.enc_blend(patch[k+2])
				controls[i] = (controls[i] & 0x3fff) | replacement
				var c := colors.get_pixel(i%256,i>>8)
				var tint := patch[k+3]/200.0
				colors.set_pixel(i%256,i>>8,Color(c.r*tint,c.g*tint,c.b*tint,(maxf(c.a,.465) if humidity[i]==0 else .474-humidity[i]*.00067)))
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
	var assets: Terrain3DAssets = load(ROOT+"forest/ground/assets.tres").duplicate(true)
	var layers := assets.get_texture_list()
	if layers.size()!=15: return false
	for i in NAMES.size():
		var tex := Terrain3DTextureAsset.new()
		tex.id = i+15
		tex.name = "T"+str(i+15)+"_"+NAMES[i]
		tex.uv_scale = 1.0/[2.65,2.85,2.6,3.2,2.25][i]
		tex.albedo_color = [Color(0.74,0.73,0.71),Color(0.71,0.72,0.70),Color(0.75,0.76,0.72),Color(0.78,0.78,0.74),Color(0.75,0.76,0.76)][i]
		tex.roughness = .035 if i<2 else .18
		tex.detiling_rotation = 0.43
		tex.detiling_shift = 0.36
		var p := str(NAMES[i],"_2k/textures/",NAMES[i],"_")
		if not _pack(tex,[p+("diffuse_2k.jpg" if i==3 else "diff_2k.jpg"),p+"nor_gl_2k.png",p+"rough_2k.jpg",p+"ao_2k.jpg",p+"disp_2k.png"],OUT+"ground/"): return false
		layers.append(tex)
	assets.set_texture_list(layers)
	return ResourceSaver.save(assets,OUT+"ground/assets.tres")==OK


func _load_image(path: String) -> Image:
	var bytes := FileAccess.get_file_as_bytes(path if path.begins_with("res://") else SOURCE+path)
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
	var mud:=layer.name=="T15_mud_forest"
	var a := images[0]
	if out.ends_with("wood/"):
		var preview := a.duplicate() as Image
		preview.resize(384,384)
		preview.save_png(WORK+layer.name+".png")
	var n := images[1]
	var rough := images[2]
	var occ : Image = images[3] if images.size()>3 else null
	for y in 2048:
		for x in 2048:
			var c := a.get_pixel(x,y)
			# Preserve fine relief in the very low-key scan in the shadow of reeds.
			if mud:
				c.r=clampf(c.r*1.12+.099,0.,1.)
				c.g=clampf(c.g*1.14+.089,0.,1.)
				c.b=clampf(c.b*1.16+.077,0.,1.)
			c.a = occ.get_pixel(x,y).r if out.ends_with("wood/") else 0.33+0.34*images[4].get_pixel(x,y).r # restrained blend, no displacement
			a.set_pixel(x,y,c)
			var v := n.get_pixel(x,y)
			if occ and not out.ends_with("wood/"):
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


func _wood() -> bool:
	for id in ["rough_wood","weathered_planks","moss_wood","tree_bark_03"]:
		var p := str(id,"_2k/textures/",id,"_")
		if id in ["rough_wood","weathered_planks"]: p="res://assets/krucze/wood/"+p
		var tmp := Terrain3DTextureAsset.new()
		tmp.name=id
		if not _pack(tmp,[p+"diff_2k.jpg",p+"nor_gl_2k.png",p+"rough_2k.jpg",p+"ao_2k.jpg",p+"disp_2k.png"],OUT+"wood/"): return false
	return true
