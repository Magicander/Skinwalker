extends RefCounted
## Offline second pass. Input is the saved, possibly hand-edited first stage.
const ROOT := "res://maps/krucze/"
const OUT := ROOT + "roads/"
const W := 1001
const CAMP := Vector2(365, 634)
const SITE_PADS := { # Atlas X, Z, width, length. Keep clear of the travelled surface.
	"P1": [202, 214, 7, 7], "P3": [875, 393, 26, 14], "P4": [284, 433, 12, 8],
	"P6": [561, 143, 8, 6], "P7": [722, 734, 8, 6]
}
const Field = preload("res://maps/krucze/tools/road_field.gd")
const Surfaces = preload("res://maps/krucze/tools/surfaces.gd")

var base: SceneTree
var plan: Dictionary
var raw := PackedFloat32Array()
var h := PackedFloat32Array()
var protection := PackedFloat32Array()
var clearing := PackedFloat32Array()
var pad := PackedFloat32Array()
var site_id := PackedByteArray()
var reserve := Image.create(W, W, false, Image.FORMAT_L8)
var field := Field.new()
var sites: Array = []
var filtered := 0


func run(first: SceneTree) -> bool:
	var start := Time.get_ticks_msec()
	base = first
	var src := "res://krucze_ref_02/trasy.json"
	if not FileAccess.file_exists(src):
		src = "res://Krucze_Etap2/krucze_ref_02/trasy.json"
	plan = JSON.parse_string(FileAccess.get_file_as_string(src))
	if plan.get("routes", []).size() != 10 or plan.get("sites", []).size() != 8:
		return false
	for dir in ["roads", "terrain_stage2"]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ROOT + dir))
	if not _load_original():
		return false
	# Geography comes first, independent of paths or their materials.
	_quiet_ripples()
	_campsite()
	_reservations()
	field.prepare(plan.routes, h)
	_grade()
	if not _validate_heights():
		return false
	print("Geography ready. Filtered ", filtered, " samples. Time ", Time.get_ticks_msec()-start, " ms")
	if not field.bake(OUT):
		return false
	if not _write_regions() or not _write_sites():
		return false
	if not Surfaces.new().save_assets(first, OUT):
		return false
	print("Krucze stage 2 baked in %.2f s" % ((Time.get_ticks_msec() - start) / 1000.0))
	return true


func _original(loc: Vector2i) -> Terrain3DRegion:
	return load(ROOT + "terrain/" + Terrain3DUtil.location_to_filename(loc))


func _load_original() -> bool:
	raw.resize(W * W)
	protection.resize(W * W)
	clearing.resize(W * W)
	pad.resize(W * W)
	site_id.resize(W * W)
	for z in range(-2, 2):
		for x in range(-2, 2):
			var region := _original(Vector2i(x,z))
			if not region or region.region_size != 256 or region.vertex_spacing != 1.0:
				return false
			var data := region.height_map.get_data().to_float32_array()
			for row in 256:
				var iz := z * 256 + row + 500
				if iz < 0 or iz >= W: continue
				for col in 256:
					var ix := x * 256 + col + 500
					if ix >= 0 and ix < W:
						raw[iz * W + ix] = data[row * 256 + col]
	h = raw.duplicate()
	for i in raw.size():
		if not is_finite(raw[i]) or (raw[i] < 6.0) != bool(base.wet[i]):
			push_error("Unexpected stage 1 lake or missing terrain at " + str(i))
			return false
		# Keep the entire wet margin, not just underwater samples.
		protection[i] = 0.0 if base.wet[i] else smoothstep(5.0,12.0,base.distance[i])
	for location in base.atlas.locations:
		for z in range(location[1]-6, location[1]+7):
			for x in range(location[0]-6, location[0]+7):
				var i: int = z * W + x
				protection[i] *= smoothstep(0.5, 6.0, Vector2(x, z).distance_to(Vector2(location[0], location[1])))
	return true


func _quiet_ripples() -> void:
	# Two scales of curvature discriminate short, repeated undulations from long slopes.
	# Dampen only where curvature changes sign nearby. Keep cliffs and peat hollows.
	var fine := PackedFloat32Array()
	fine.resize(h.size())
	for z in range(4,W-4):
		for x in range(4,W-4):
			var i := z * W + x
			fine[i] = (raw[i-4] + raw[i+4] + raw[i-4*W] + raw[i+4*W]) * 0.25 - raw[i]
	for z in range(10,W-10):
		for x in range(10,W-10):
			var i := z * W + x
			if protection[i] <= 0.0 or absf(fine[i]) < 0.034: continue
			var opp := (fine[i-6] + fine[i+6] + fine[i-6*W] + fine[i+6*W]) * 0.25
			var strength := smoothstep(0.045,0.17,absf(fine[i] - opp))
			if strength <= 0: continue
			var slope := Vector2(raw[i+1]-raw[i-1],raw[i+W]-raw[i-W]).length() * 0.5
			strength *= (1.0 - smoothstep(0.27,0.54,slope)) * protection[i]
			strength *= smoothstep(0,10,mini(mini(x,z),1000-maxi(x,z))-10)
			strength *= 1.0 - 0.82 * base._marsh(x, z, 0)
			if strength < 0.01: continue
			var diag := (raw[i-3*W-3]+raw[i-3*W+3]+raw[i+3*W-3]+raw[i+3*W+3]) * 0.25 - raw[i]
			h[i] += strength * clampf((fine[i] + diag) * 0.31, -0.17, 0.17)
			filtered += 1


func _campsite() -> void:
	var y := raw[634 * W + 365]
	for z in range(584,685):
		for x in range(315,416):
			var i := z * W + x
			var d := Vector2(x,z) - CAMP
			var r := d.length()
			if r >= 50.0: continue
			var a := d.angle()
			var n: float = base.patches.get_noise_2d(x,z)
			var g: float = base.grain.get_noise_2d(x,z)
			var apron := 1.0 - smoothstep(3,8,d.distance_to(Vector2(-6,4)))
			var shape := 0.52*sin(3*a+1.4) + 0.26*cos(5*a) + 0.5*n
			var relief := (0.13*n + 0.038*g + 0.002*d.x) * (1.0 - 0.64*apron)
			relief = clampf(relief, -0.095, 0.095) * smoothstep(4,9,r)
			var gentle := smoothstep(12.5, 25.0+shape*1.6, r)
			var shoulder := tanh((h[i]-y)*0.43)*0.50 + 0.12*n
			var land := y + relief + gentle * shoulder
			var merge := smoothstep(26+shape*2.7, 48+shape*2.0, r)
			h[i] = lerpf(land, h[i], merge)
			protection[i] *= smoothstep(12,26,r)


func _reservations() -> void:
	for k in plan.sites.size():
		var s: Dictionary = plan.sites[k]
		var c := Vector2(s.center[0],s.center[1])
		var radii := Vector2(s.radii_m[0],s.radii_m[1])
		var out := {"id":s.id,"name":s.name,"center":_world(c),"radii_m":s.radii_m}
		var spec: Array = SITE_PADS.get(s.id,[])
		var origin := Vector2.ZERO
		var half := Vector2.ZERO
		var y := 0.0
		if not spec.is_empty():
			origin = Vector2(spec[0],spec[1])
			half = Vector2(spec[2],spec[3])*0.5
			# Use the area mean to balance cut and fill.
			var count := 0
			for iz in range(-floori(half.y),floori(half.y)+1):
				for ix in range(-floori(half.x),floori(half.x)+1):
					y += h[(int(origin.y)+iz)*W+int(origin.x)+ix]
					count += 1
			y /= count
			out.pad = {"center":[origin.x-500,y,origin.y-500],"size_m":[spec[2],spec[3]]}
		sites.append(out)
		for z in range(int(c.y)-62,int(c.y)+63):
			for x in range(int(c.x)-62,int(c.x)+63):
				var i := z * W + x
				var p := Vector2(x,z)
				var d := (p-c)/radii
				var a := d.angle()
				var border: float = 1.0 + 0.07*cos(a*3+float(k)) + 0.15*base.patches.get_noise_2d(x,z) + 0.045*sin(a*7)
				var amount := 1.0 - smoothstep(border-0.18,border+0.14,d.length())
				if not spec.is_empty():
					var gap := ((p-origin).abs()-half.ceil()).max(Vector2.ZERO).length()
					var reach := 9.0 if k in [3,4] else 4.0
					if gap < reach:
						var w := 1.0-smoothstep(0,reach,gap)
						h[i] = lerpf(h[i], y, w)
						pad[i] = w
						amount = maxf(amount,w)
				if amount > 0:
					site_id[i] = k
					clearing[i] = amount
				if d.length() < border + 2.5 / minf(radii.x,radii.y) or pad[i] > 0.04:
					reserve.set_pixel(x,z,Color.WHITE)


func _world(v: Vector2) -> Array:
	return [v.x-500,h[int(v.y)*W+int(v.x)],v.y-500]

func _grade() -> void:
	# Round road shoulders. Filter the grade along the axis, ease crossfall inside
	# the bed, retain some crown. No digging into cliffs or grading the bank.
	var weight := PackedFloat32Array()
	var delta := PackedFloat32Array()
	weight.resize(h.size())
	delta.resize(h.size())
	for route in field.routes:
		var road: bool = route.road
		var axis: PackedVector2Array = route.axis
		var level := PackedFloat32Array()
		for p in axis: level.append(_bilinear(p))
		for j in axis.size()-1:
			var a := axis[j]
			var ab := axis[j+1]-a
			var inv := 1.0 / maxf(ab.length_squared(),0.00001)
			var span: float = route.half[j]
			var reach := span + (5.5 if road else 2.4)
			var start := _average(level,j,road)
			var end := _average(level,j+1,road)
			for z in range(maxi(0,floori(a.y-reach-1)), mini(W,ceili(a.y+reach+2))):
				for x in range(maxi(0,floori(a.x-reach-1)), mini(W,ceili(a.x+reach+2))):
					var i := z*W+x
					if protection[i] <= 0 or pad[i] >= 1: continue
					var ap := Vector2(x,z)-a
					var t := clampf(ap.dot(ab)*inv,0,1)
					var d := (ap-ab*t).length()
					if d > reach: continue
					var w := 1.0-smoothstep(span*0.60,reach,d)
					if w <= weight[i]: continue
					var crown := (0.023 if road else 0.012) * (1-smoothstep(0,span,d))
					var diff := lerpf(start,end,t)+crown-h[i]
					var cap := 0.72 if road else 0.24
					delta[i] = cap*tanh(diff/cap)*(0.80 if road else 0.51)
					weight[i] = w
	for z in range(1,W-1):
		for x in range(1,W-1):
			var i := z*W+x
			if weight[i] <= 0: continue
			var smooth_delta := (delta[i-1]+delta[i+1]+delta[i-W]+delta[i+W])*0.25
			h[i] += lerpf(delta[i], smooth_delta, 0.44)*weight[i]*protection[i]*(1-pad[i])


func _average(a: PackedFloat32Array, i: int, road: bool) -> float:
	var n := 4 if road else 2
	var value := 0.0
	for k in range(-n,n+1):
		value += a[clampi(i+k,0,a.size()-1)] * (n+1-absi(k))
	return value / float((n+1)*(n+1))


func _bilinear(p: Vector2) -> float:
	var i := floori(p.y)*W + floori(p.x)
	return lerpf(lerpf(h[i],h[i+1],fposmod(p.x,1)),lerpf(h[i+W],h[i+W+1],fposmod(p.x,1)),fposmod(p.y,1))


func _validate_heights() -> bool:
	for i in h.size():
		if not is_finite(h[i]) or ((base.wet[i] or base.distance[i] < 5) and raw[i] != h[i]) or (h[i] < 6.0) != bool(base.wet[i]):
			push_error("Shore or height mismatch at " + str(i))
			return false
	for s in sites:
		if not s.has("pad"): continue
		var pos := Vector2(s.pad.center[0]+500,s.pad.center[2]+500)
		var half := Vector2(s.pad.size_m[0],s.pad.size_m[1])*0.5
		for route in field.routes:
			for i in route.axis.size():
				var gap: float = ((route.axis[i]-pos).abs()-half).max(Vector2.ZERO).length()
				if gap < route.half[i]+0.8:
					push_error("Reservation overlaps a path at " + s.name)
					return false
	return true


func _write_sites() -> bool:
	var manifest := {"coordinates":"Godot [X,Y,Z] in m, -Z north, size [X,Z], aligned to axes",
		"sites":sites, "camp_apron":{"center":_world(Vector2(359,638)),"radius_m":2.4}}
	var f := FileAccess.open(OUT+"sites.json",FileAccess.WRITE)
	if not f: return false
	f.store_string(JSON.stringify(manifest,"  ",false,true)+"\n")
	f.close()
	var markers := Node3D.new()
	markers.name = "Rezerwy"
	for s in sites:
		var point := Marker3D.new()
		point.name = s.id+"_"+s.name
		point.position = Vector3(s.center[0],s.center[1],s.center[2])
		point.set_meta("radii_m",Vector2(s.radii_m[0],s.radii_m[1]))
		markers.add_child(point)
		point.owner = markers
		if s.has("pad"):
			var foundation := Marker3D.new()
			foundation.name = "Fundament"
			var c: Array = s.pad.center
			foundation.position = Vector3(c[0],c[1],c[2])-point.position
			foundation.set_meta("size_m",Vector2(s.pad.size_m[0],s.pad.size_m[1]))
			point.add_child(foundation)
			foundation.owner = markers
	var packed := PackedScene.new()
	var result := packed.pack(markers)
	markers.free()
	if result != OK or ResourceSaver.save(packed, OUT+"reservations.tscn") != OK:
		return false
	return ResourceSaver.save(ImageTexture.create_from_image(reserve),OUT+"exclude.res",ResourceSaver.FLAG_COMPRESS)==OK

func _write_regions() -> bool:
	for rz in range(-3,3):
		for rx in range(-3,3):
			var loc := Vector2i(rx,rz)
			var original := _original(loc)
			var heights := original.height_map.get_data().to_float32_array()
			var controls := original.control_map.get_data().to_int32_array()
			var colors := original.color_map.duplicate() as Image
			colors.clear_mipmaps()
			for row in 256:
				var z := rz*256+500+row
				if z<0 or z>1000: continue
				for col in 256:
					var x := rx*256+500+col
					if x < -11 or x>1000: continue
					var j := row*256+col
					var i := z*W+maxi(0,x)
					if x>=0: heights[j]=h[i]
					if base.wet[i]: continue
					var pos := field.address(x,z)
					if pos.x < 0 and clearing[i] <= 0.0: continue
					var road := Color(0,0,0,0)
					var path := Color(0,0,0,0)
					if pos.x>=0:
						road = field.sheet.get_pixelv(pos)
						path = field.sheet.get_pixel(pos.x,pos.y+2*field.band)
					var offset := absf(road.r-0.5)*8.0
					var drive := 3.0*road.g-offset
					var edge := (path.r-0.5)*4.0
					if x>=0 and (drive > -2.0 or edge > -1.62):
						reserve.set_pixel(x,z,Color.WHITE)
					if base.distance[i]<2 or (drive < -0.85 and edge < -0.62 and clearing[i]<=0): continue
					var n: float = base.patches.get_noise_2d(x,z)
					var f: float = base.grain.get_noise_2d(x,z)
					var shade := colors.get_pixel(col,row)
					var grass := 2
					var top := 0
					var blend := 0.0
					var site := site_id[i]
					if clearing[i]>0:
						var worn := clampf(0.52+0.78*n+0.42*f,0.07,0.98)*clearing[i]
						if site in [2,5]:
							grass=1
							top=4 if site==5 else 3
							blend=worn*0.7
						elif site==3:
							var yard := clampf(clearing[i]+0.24*n+0.23*f,0.0,1.0)
							if yard < 0.69:
								top=3
								blend=smoothstep(0.08,0.69,yard)
							else:
								grass=3
								top=8
								blend=clampf(0.62+0.36*n+0.22*f,0.14,0.90)*smoothstep(0.69,0.98,yard)
						else:
							if site==0:
								var r := Vector2(x,z).distance_to(Vector2(361,637))
								worn=maxf(worn,(1-smoothstep(2.0,7.4+n*2.0,r))*(0.78+f*0.25))
							top=3 if n+f*0.3>0.06 or pad[i]>0.25 else 0
							blend=maxf(worn*0.84,pad[i]*0.64)
						shade=shade.lerp(Color(0.95,0.91,0.865,0.5),clearing[i]*0.32)
					if edge > -0.60 and drive < 0.0:
						var use := smoothstep(-0.65,0.42,edge+f*0.24)
						grass=1 if path.b>0.45 else 2
						top=6 if path.g>0.5 else 3
						blend=use*(0.46+path.a*0.40)
						if path.b>0.52 and edge<0.03:
							top=4
							blend=0.56*use
						shade=shade.lerp(Color(0.94,0.9,0.84,0.49),use*0.72)
					if drive > -0.85 and (edge < 0 or drive>=0):
						var rural := road.g*3<1.947
						var use := smoothstep(-0.8,0.65,drive+n*0.18+f*0.25)
						grass=2
						top=3
						blend=use*0.90
						if site==3 and clearing[i]>0.56:
							grass=3
							top=8
							blend=clampf(0.5+0.4*n+0.21*f,0.14,0.80)
						if drive>0.45:
							grass=3
							top=0 if rural else 8
							blend=smoothstep(0.45,0.95,drive)*clampf(0.46+n*0.34+f*0.32,0.13,0.78)
							if offset<0.56 and road.b>0.28 and (site!=3 or clearing[i]<0.5):
								top=2
								blend=(1-smoothstep(0.10,0.56,offset))*road.b*clampf(0.29+n*0.3+float(rural)*0.20,0.02,0.8)
						var wheel := 1.0-smoothstep(0.06,0.38,absf(offset-0.775))
						var tone := 0.96 - 0.06*road.a-0.085*wheel*road.b-0.055*float(rural)
						shade=shade.lerp(Color(tone,tone*0.965,tone*0.92,0.5-road.a*0.028),use)
					if blend>0 or grass!=2:
						controls[j] = Terrain3DUtil.enc_base(grass)|Terrain3DUtil.enc_overlay(top)|Terrain3DUtil.enc_blend(clampi(roundi(blend*255),0,255))
						colors.set_pixel(col,row,shade)
			colors.generate_mipmaps()
			var region := Terrain3DRegion.new()
			region.region_size = 256
			region.location = loc
			region.vertex_spacing = 1
			region.height_map = Image.create_from_data(256,256,false,Image.FORMAT_RF, heights.to_byte_array())
			region.control_map = Image.create_from_data(256,256,false,Image.FORMAT_RF,controls.to_byte_array())
			region.color_map = colors
			region.sanitize_maps()
			region.calc_height_range()
			region.modified = true
			var file := ROOT+"terrain_stage2/"+Terrain3DUtil.location_to_filename(loc)
			if region.save(file,false,Terrain3D.COMPRESS_NONE) != OK: return false
	return true

