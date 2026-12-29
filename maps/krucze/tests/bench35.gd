extends "res://maps/krucze/tests/bench34.gd"

func _measure(label:String,duration:float,a:=Vector3.INF,b:=Vector3.INF,pitch:=0.0,spin:=0.0) -> void:
	if label not in ["camp","R03","spruce","brush","sprint","fly","P2","P5"]: return
	_pose(a,b,0.,pitch,spin)
	await _frames(48)
	await super._measure(label,duration,a,b,pitch,spin)
