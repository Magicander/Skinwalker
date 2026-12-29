extends SceneTree
## Offline Terrain3D adapter. Read the prior stage without writing any terrain tiles.
const ROOT := "res://maps/krucze/"

const WORK := ROOT+".build34/"




func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if "--stage34" not in args:
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(WORK)
	var ok := true
	if "--read" in args:
		ok = _regions()
		var field := load(ROOT+"etap31/field.res")
		for key in ["groups","instances","physics","variants"]:
			var f := FileAccess.open(WORK+"orig_"+key,FileAccess.WRITE)
			if key=="variants":
				f.store_string(JSON.stringify(field.get_meta(key)))
			else: f.store_buffer(field.get_meta(key).to_byte_array())
			f.close()
			print(key," ",field.get_meta(key).size())
		for m in field.get_meta("near")[0].get_surface_count():
			var mat=field.get_meta("near")[0].surface_get_material(m)
			print(mat,mat.shader.resource_path,mat.get_shader_parameter("tint"))
	quit(0 if ok else 1)

func _regions() -> bool:
	var mask: Image = load(ROOT+"roads/exclude.res").get_image()
	if mask.get_size()!=Vector2i(1001,1001) or mask.get_format()!=Image.FORMAT_L8: return false
	var raw := FileAccess.open(WORK+"regions",FileAccess.WRITE)
	if not raw: return false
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
	for z in range(-3,3):
		for x in range(-3,3):
			var loc := Vector2i(x,z)
			var fn := Terrain3DUtil.location_to_filename(loc)
			var original: Terrain3DRegion = load(ROOT+"etap31/terrain/"+fn)
			if not original or original.region_size!=256 or original.vertex_spacing!=1: return false
			raw.store_buffer(original.height_map.get_data().slice(0,262144))
			raw.store_buffer(original.control_map.get_data().slice(0,262144))
	raw.close()
	return true
