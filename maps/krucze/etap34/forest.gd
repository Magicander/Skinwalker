extends "res://maps/krucze/etap31/forest.gd"

func _ready() -> void:
	super._ready()
	for id in ["clearing","clumps"]:
		var i:=variants.find(id)
		near_limits[i]=14.
		contact_range[i]=27.

func _canopy(key: Vector3i, dist: float) -> void:
	var old: int = active.get(key,2)
	var limit := (72. if quality==0 else 65.)+(6.0 if old<2 else 0.)
	var close := (40. if quality==0 else 35.)+(4.0 if old==0 else 0.)
	var tier := 0 if dist<=close else 1 if dist<=limit else 2
	if old==tier and tier!=1: return
	active[key]=tier
	for i in cells[key]:
		var id := groups[i+3]
		if id==variants.size():
			drawn[i].visible=tier==2
		elif tier==2: _release(i)
		elif old==tier:
			drawn[i].cast_shadow=int(quality==0 and dist<54.)
		else:
			_draw(i,tier,tier==0 or (quality==0 and dist<54.))

