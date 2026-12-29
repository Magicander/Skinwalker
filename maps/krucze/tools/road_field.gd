extends RefCounted
## Sparse 16 m sectors, 4 samples per metre. The two-pixel gutter is baked
## from the same world coordinates in both neighbours, including across regions.
const SCALE := 4
const SIZE := 16
const BORDER := 2
const STEP := SIZE * SCALE + 2 * BORDER
const COLUMNS := 24
const ORIGIN := Vector2(-12,-12) # 64 * 16 m centred on atlas [500,500]
const W := 1001
const PERIOD := 5.6
const EXITS := [Vector2(130,694),Vector2(240,707),Vector2(365,649),Vector2(598,699),
	Vector2(723,725),Vector2(905,552),Vector2(897,404),Vector2(571,146),Vector2(268,427),
	Vector2(408,360),Vector2(469,248)]
var routes: Array[Dictionary] = []
var chunks := {}
var lookup := Image.create(64,64,false,Image.FORMAT_RG8)
var sheet: Image
var band: int
var noise := FastNoiseLite.new()


func prepare(data: Array, heights: PackedFloat32Array) -> void:
	noise.seed = 8503
	noise.frequency = 0.076
	noise.fractal_octaves = 3
	for k in data.size():
		var route: Dictionary = data[k]
		var axis := PackedVector2Array()
		for p in route.axis:
			axis.append(Vector2(p[0],p[1]))
		# Continue the entrance into the technical margin instead of a cut at X = -500.
		if k == 0:
			axis.insert(0,axis[0]+(axis[0]-axis[1]).normalized()*10.0)
		var dist := PackedFloat32Array()
		var half := PackedFloat32Array()
		var tangents := PackedVector2Array()
		var wet := PackedFloat32Array()
		var marks := PackedFloat32Array()
		var road := k < 2
		var length := 0.0
		for j in axis.size():
			var p := axis[j]
			if j > 0: length += p.distance_to(axis[j-1])
			var tangent := (axis[mini(j+2,axis.size()-1)]-axis[maxi(0,j-2)]).normalized()
			var n := noise.get_noise_2dv(p)
			var n2 := noise.get_noise_2dv(p*0.35+Vector2(217,70))
			dist.append(length)
			tangents.append(tangent)
			half.append(route.width_m*0.5*(1.0+clampf(n*0.14+n2*0.12,-0.105,0.105)))
			var y := heights[clampi(roundi(p.y),0,1000)*W+clampi(roundi(p.x),0,1000)]
			var damp := 1.0-smoothstep(10,38,y)
			wet.append(smoothstep(0.33,0.89,damp*0.66+n2*0.54+n*0.42))
			var junction := 1.0
			if road:
				for x in EXITS:
					junction = minf(junction, smoothstep(1.7,7.7,p.distance_to(x)))
				var bend := (axis[mini(j+4,axis.size()-1)]-p).normalized().dot((p-axis[maxi(0,j-4)]).normalized())
				junction *= _bend_wear(bend)
			marks.append(junction)
		var desc := {"axis":axis, "half":half, "s":dist, "road":road, "dir":tangents,"wet":wet,"marks":marks}
		routes.append(desc)
		for j in axis.size()-1:
			var margin := Vector2.ONE*(5.2 if road else 3.8)
			var lo := Vector2i(((axis[j].min(axis[j+1])-margin-ORIGIN)/SIZE).floor()).max(Vector2i.ZERO)
			var hi := Vector2i(((axis[j].max(axis[j+1])+margin-ORIGIN)/SIZE).floor()).min(Vector2i(63,63))
			for z in range(lo.y,hi.y+1):
				for x in range(lo.x,hi.x+1):
					var key := Vector2i(x,z)
					if not chunks.has(key): chunks[key]=[]
					chunks[key].append(Vector2i(k,j))


func _bend_wear(bend: float) -> float:
	return 0.64 + 0.36 * smoothstep(0.69,0.995,bend)


func bake(out: String) -> bool:
	band = ceili(float(chunks.size())/COLUMNS)*STEP
	sheet = Image.create(COLUMNS*STEP,3*band,false,Image.FORMAT_RGBA8)
	var index := 0
	for key in chunks:
		var col := index % COLUMNS
		var row := index / COLUMNS
		var offset := Vector2i(col,row)*STEP
		lookup.set_pixelv(key,Color((col+1)/255.0,(row+1)/255.0,0))
		_sector(ORIGIN+Vector2(key)*SIZE-Vector2.ONE*0.5,offset,chunks[key])
		index += 1
	# Retain the uniform layout offline for the 1 m control-map pass. At runtime,
	# pack only occupied bands. Tyre direction always sits directly below its road.
	var pages := Image.create(64,64,false,Image.FORMAT_RGBA8)
	var lanes: Array[Vector2i] = []
	var trails: Array[Vector2i] = []
	for key in chunks:
		var types := 0
		for id in chunks[key]:
			types |= 1 if id.x<2 else 2
			if types==3: break
		if types&1: lanes.append(key)
		if types&2: trails.append(key)
	var rows := 2*ceili(float(lanes.size())/COLUMNS)
	var compact := Image.create(COLUMNS*STEP,(rows+ceili(float(trails.size())/COLUMNS))*STEP,false,Image.FORMAT_RGBA8)
	for layer in 2:
		var keys: Array[Vector2i] = lanes if layer==0 else trails
		for k in keys.size():
			var key := keys[k]
			var loc := lookup.get_pixelv(key)
			var pos := Vector2i(loc.r8-1,loc.g8-1)*STEP
			var target := Vector2i(k%COLUMNS, 2*(k/COLUMNS) if layer==0 else rows+k/COLUMNS)
			var page := pages.get_pixelv(key)
			var size := Vector2i(STEP,STEP)
			if layer==0:
				page.r8=target.x+1
				page.g8=target.y+1
				compact.blit_rect(sheet,Rect2i(pos,size),target*STEP)
				compact.blit_rect(sheet,Rect2i(pos+Vector2i(0,band),size),target*STEP+Vector2i(0,STEP))
			else:
				page.b8=target.x+1
				page.a8=target.y+1
				compact.blit_rect(sheet,Rect2i(pos+Vector2i(0,2*band),size),target*STEP)
			pages.set_pixelv(key,page)
	print("Road sectors ",chunks.size(),", packed atlas ",compact.get_size())
	for pair in [[pages,"index"],[compact,"corridors"]]:
		if ResourceSaver.save(ImageTexture.create_from_image(pair[0]),out+pair[1]+".res",ResourceSaver.FLAG_COMPRESS)!=OK:
			return false
	return true


func _sector(origin: Vector2, dest: Vector2i, list: Array) -> void:
	# Two independent distance minima. At a junction the shader combines them once.
	var best := PackedFloat32Array()
	best.resize(STEP*STEP*2)
	best.fill(100.0)
	var hit := PackedInt32Array()
	hit.resize(best.size())
	hit.fill(-1)
	var along := PackedFloat32Array()
	along.resize(best.size())
	for id in list.size():
		var key: Vector2i = list[id]
		var route: Dictionary = routes[key.x]
		var j := key.y
		var a: Vector2 = route.axis[j]
		var b: Vector2 = route.axis[j+1]
		var ab := b-a
		var inv := 1.0/maxf(0.00001,ab.length_squared())
		var road: bool = route.road
		var margin := Vector2.ONE * (4.6 if road else 3.2)
		var lo := Vector2i(((a.min(b)-margin-origin)*SCALE).floor()).max(Vector2i.ZERO)
		var hi := Vector2i(((a.max(b)+margin-origin)*SCALE).ceil()).min(Vector2i(STEP-1,STEP-1))
		for z in range(lo.y, hi.y+1):
			var row := z*STEP + (0 if road else STEP*STEP)
			for x in range(lo.x,hi.x+1):
				var i := row+x
				var d := origin + Vector2(x,z)/SCALE - a
				var t := clampf(d.dot(ab)*inv,0,1)
				var ds := (d-ab*t).length_squared()
				if ds < best[i]:
					hit[i] = id
					along[i] = t
					best[i] = ds
	for i in hit.size():
		if hit[i] < 0: continue
		var key: Vector2i = list[hit[i]]
		var j := key.y
		var k := key.x
		var r: Dictionary = routes[k]
		var t := along[i]
		var pixel := Vector2i(i%STEP,(i/STEP)%STEP)
		var p := origin+Vector2(pixel)/SCALE
		var uv := dest+pixel
		var half := lerpf(r.half[j],r.half[j+1],t)
		var d := sqrt(best[i])
		var moist := lerpf(r.wet[j],r.wet[j+1],t)
		var n := noise.get_noise_2dv(p*1.65)
		if r.road:
			if d > 4.4: continue
			var dir: Vector2 = r.dir[j].lerp(r.dir[j+1],t).normalized()
			var center: Vector2 = r.axis[j].lerp(r.axis[j+1],t)
			var side := d * (-1.0 if dir.cross(p-center)<0.0 else 1.0)
			var phase := lerpf(r.s[j],r.s[j+1],t)*TAU/PERIOD
			var mark := lerpf(r.marks[j],r.marks[j+1],t)
			# Width also distinguishes vehicle routes (separate non-overlapping ranges).
			sheet.set_pixelv(uv,Color(clampf(0.5+side/8,0,1),half/3,mark,moist))
			sheet.set_pixel(uv.x,uv.y+band,Color(dir.x*0.5+0.5,dir.y*0.5+0.5,0.5+0.5*cos(phase),0.5+0.5*sin(phase)))
		else:
			var rock := 0.0
			var damp := 0.0
			var wear := 0.86
			match k:
				2: wear = 0.98
				3,7:
					rock = smoothstep(-0.25,0.52,noise.get_noise_2dv(p*0.71)+n*0.36+(0.10 if k==3 else 0.0))
					wear = 0.9-0.44*rock
				4: damp = 0.45+moist*0.32
				5,6:
					damp = clampf(0.80+n*0.36,0,1)
					wear = 0.93 if k==5 else 0.77
				8: wear = 0.76
				9: wear = 0.68
			var along_m := lerpf(r.s[j],r.s[j+1],t)
			var taper := smoothstep(0,4,minf(along_m,float(r.s[-1])-along_m))
			var normal: Vector2 = r.dir[j].lerp(r.dir[j+1],t).normalized().orthogonal()
			var center: Vector2 = r.axis[j].lerp(r.axis[j+1],t)
			var wander := noise.get_noise_2dv(center*0.64)*0.39*taper
			d = (p-center-wander*normal).length()
			var edge := half-d+0.20*n+0.082*noise.get_noise_2dv(p*5.7)
			sheet.set_pixel(uv.x,uv.y+2*band,Color(clampf(0.5+edge/4,0,1),rock,damp,clampf(wear+0.16*n,0.30,1)))


func address(x: int,z: int) -> Vector2i:
	var p := Vector2i(x+12,z+12)
	if p.x<0 or p.y<0 or p.x>=1024 or p.y>=1024: return Vector2i(-1,-1)
	var idx := lookup.get_pixelv(p/SIZE)
	if idx.r8 == 0: return Vector2i(-1,-1)
	return Vector2i(idx.r8-1,idx.g8-1)*STEP+(p%SIZE)*SCALE+Vector2i(BORDER,BORDER)

