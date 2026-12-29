extends "res://maps/krucze/etap35/forest.gd"

var willow_id:int

func _ready()->void:
	willow_id=field.get_meta("variants").find("willow")
	super._ready()
	# Keep the taller silhouettes through the first aerial transition.
	for tag in ["sap35","brush35"]:
		var id:=variants.find(tag)
		limits[id]=78.
		contact_range[id]=60. if quality==0 else 52.

func _canopy(key:Vector3i,dist:float)->void:
	super._canopy(key,dist)
	if active.get(key,2)!=0:return
	# A sector may have all its willows on the opposite bank. Inspect only
	# this batch when the streaming queue advances, never the whole field.
	for i in cells[key]:
		if groups[i+3]!=willow_id:continue
		var mm:MultiMesh=drawn[i].multimesh
		var limit:=24. if quality==0 else 19.
		if mm.mesh==near_mesh[willow_id]:limit+=3.
		var target:Mesh=mid_mesh[willow_id]
		for row in range(groups[i+4],groups[i+4]+groups[i+5]):
			var j:=row*16
			var foot:=Vector3(data[j+3],data[j+7],data[j+11])
			if last.distance_squared_to(foot)<limit*limit:
				target=near_mesh[willow_id]
				break
		if mm.mesh!=target:mm.mesh=target
		break
