extends Node

@export var tracks:Array[AudioStream]
# Whole-file stereo RMS -17.50, -22.69, -12.63 dBFS. Leave headroom for equal-power overlap.
const TRIM=[-5.20,0.,-10.06]
const FADE=9.0
var players:Array[AudioStreamPlayer]=[]
var queue:Array[int]=[]
var available:Array[int]=[]
var rng=RandomNumberGenerator.new()
var buses:Array[StringName]=[]
var active:=-1
var last:=-1
var age:=0.
var span:=5.
var previous_gain:=0.
var gains:=[0.,0.]
var serial:=0
var disabled:Dictionary={}

func setup(levels:Dictionary)->void:
	process_mode=PROCESS_MODE_ALWAYS
	rng.randomize()
	for token in ["Mix","Muzyka","Efekty"]:
		var id:=AudioServer.bus_count
		AudioServer.add_bus()
		var label:=StringName("Krucze "+token+" "+str(get_instance_id()))
		AudioServer.set_bus_name(id,label)
		AudioServer.set_bus_send(id,&"Master" if buses.is_empty() else buses[0])
		buses.append(label)
	set_levels(levels)
	for i in 2:
		var p:=AudioStreamPlayer.new()
		p.bus=buses[1]
		p.volume_linear=0.
		players.append(p)
		add_child(p)
		p.finished.connect(_ended.bind(i))
	for i in 3:
		if i>=tracks.size() or not tracks[i] is AudioStreamMP3 or tracks[i].get_length()<=0.:
			_skip(i)
			continue
		var copy:AudioStreamMP3=tracks[i].duplicate()
		copy.loop=false
		tracks[i]=copy
		available.append(i)
	_next()

# Only route sound emitters belonging to this map. The original campground
# has no extra players, so nothing is synthesized for the effects channel.
func route_effects(parent:Node)->void:
	for child in parent.get_children():
		if child==self:continue
		if child is AudioStreamPlayer3D or child is AudioStreamPlayer or child is AudioStreamPlayer2D:
			if child.bus==&"Master":child.bus=buses[2]
		route_effects(child)

func _skip(i:int)->void:
	if disabled.has(i):return
	disabled[i]=true
	push_warning("Krucze — pominięto niedostępne nagranie "+str(i+1))
	available.erase(i)
	queue.erase(i)

func set_levels(levels:Dictionary)->void:
	for i in buses.size():
		var idx:=AudioServer.get_bus_index(buses[i])
		var amplitude:float=levels[["master","music","sfx"][i]]*.01
		AudioServer.set_bus_mute(idx,amplitude<=0.)
		AudioServer.set_bus_volume_db(idx,linear_to_db(maxf(.00001,amplitude)))

func _take()->int:
	if queue.is_empty():
		queue.assign(available)
		for j in range(queue.size()-1,0,-1):
			var k:=rng.randi_range(0,j)
			var tmp:=queue[k]
			queue[k]=queue[j]
			queue[j]=tmp
		if queue.size()>1 and queue[0]==last:
			var first:int=queue.pop_front()
			queue.insert(rng.randi_range(1,queue.size()),first)
	return queue.pop_front()

func _next(duration:=5.,offset:=0.)->void:
	while not available.is_empty():
		var id:=_take()
		var slot:=1 if active==0 else 0
		var p:=players[slot]
		p.stop()
		p.stream=tracks[id]
		p.volume_linear=0.
		p.play(offset)
		if not p.playing:
			_skip(id)
			continue
		previous_gain=players[active].volume_linear if active>=0 else 0.
		gains[slot]=db_to_linear(TRIM[id])
		active=slot
		last=id
		age=0.
		span=clampf(duration,.02,maxf(.02,(p.stream.get_length()-offset)*.45))
		serial+=1
		return
	set_process(false)

func _ended(slot:int)->void:
	if slot==active:_next(2.)

func _process(dt:float)->void:
	if active<0:return
	var now:=players[active]
	if not now.playing:return
	var tail:=players[1-active]
	age+=dt
	var t:=clampf(age/span,0.,1.)
	if t<1. or tail.playing or now.volume_linear==0.:
		now.volume_linear=gains[active]*sin(t*PI*.5)
		if tail.playing:
			tail.volume_linear=previous_gain*cos(t*PI*.5)
			if t>=1.:tail.stop()
	else:
		now.volume_linear=gains[active]
	var remaining:=now.stream.get_length()-now.get_playback_position()
	if remaining<=FADE and age>=span:_next(maxf(.02,remaining))

func _exit_tree()->void:
	for p in players:
		if is_instance_valid(p):
			p.stop()
			p.stream=null
			p.bus=&"Master"
	buses.reverse()
	for bus in buses:
		var idx:=AudioServer.get_bus_index(bus)
		if idx>0:AudioServer.remove_bus(idx)
