extends SceneTree
const MAP="res://maps/krucze/jezioro_krucze.tscn"
var cfg:="user://krucze_qa_"+str(OS.get_process_id())+".cfg"
var failed:=0
var scene
var p
var ui
var music
func _initialize():call_deferred("test")
func check(ok,label):
	if not ok:
		failed+=1
		printerr("FAIL ",label)
func key(code,down=true):
	var e=InputEventKey.new()
	e.physical_keycode=code
	e.keycode=code
	e.pressed=down
	Input.parse_input_event(e)
	Input.flush_buffered_events()
func tap(code):
	key(code)
	key(code,false)
func ticks(n):
	for i in n:await physics_frame
func launch():
	scene=load(MAP).instantiate()
	scene.set_meta("settings_test",cfg)
	root.add_child(scene)
	p=scene.get_node("Player")
	ui=scene.get_node("Settings")
	music=scene.get_node("Music")
	await ticks(18)
func close_map():
	scene.queue_free()
	await create_timer(.14,true,false,true).timeout
	for i in 5:await process_frame
func test():
	var count=AudioServer.bus_count
	var had=InputMap.has_action("krucze_flight")
	check(not FileAccess.file_exists(cfg),"test path")
	await launch()
	check(p.is_on_floor() and scene.period=="current","spawn")
	check(music.available.size()==3 and music.players.size()==2,"playlist")
	var serial=music.serial
	var start=p.position
	tap(KEY_ESCAPE)
	await ticks(4)
	check(paused and ui.visible and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE,"pause")
	var age=music.age
	key(KEY_W)
	await ticks(9)
	key(KEY_W,false)
	check(p.position==start and music.age>age and music.serial==serial,"music pause")
	for i in 3:
		var bar=ui.sliders[["master","music","sfx"][i]]
		bar.value=0.
		check(AudioServer.is_bus_mute(AudioServer.get_bus_index(music.buses[i])),"mute")
	ui._reset()
	check(is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(music.buses[1]))),.15),"level")
	ui.sliders.music.value=26
	ui._tab(1)
	ui._capture(0)
	tap(KEY_ESCAPE)
	check(paused and ui.capture<0,"escape cancel")
	ui._capture(0)
	tap(KEY_S)
	check(ui.ask.visible and ui.conflict==1,"conflict")
	tap(KEY_ENTER)
	await process_frame
	check(p.bindings[0]==KEY_S and p.bindings[1]==KEY_W,"swap")
	ui._reset()
	check(p.bindings==p.DEFAULTS,"reset")
	ui._capture(7)
	tap(KEY_F)
	ui._capture(0)
	tap(KEY_I)
	ui.sliders.sensitivity.value=1.7
	check(p.bindings[0]==KEY_I and p.bindings[7]==KEY_F,"binding")
	ui._tab(2)
	ui._time(2)
	await ticks(10)
	check(scene.state.y>0. and scene.state.y<1.,"transition in pause")
	var current=scene.state
	ui._time(1)
	check(scene.state==current,"no jump")
	ui._time(3)
	scene._process(3.)
	check(scene.state==Vector3.BACK and not scene.get_node("Camper/Lamp").light.visible,"morning")
	ui._reset()
	scene._process(3.)
	check(scene.state==Vector3.ZERO and is_equal_approx(scene.weather.ambient_light_energy,.62) and is_equal_approx(scene.get_node("Sun").light_energy,.72),"day restoration")
	ui._time(2)
	scene._process(3.)
	check(scene.get_node("Camper/Lamp").light.visible and music.serial==serial,"night no restart")
	tap(KEY_ESCAPE)
	await ticks(5)
	check(not paused and not ui.visible,"resume")
	var pitch=p._pitch
	var yaw=p.rotation.y
	var e=InputEventMouseMotion.new()
	e.relative=Vector2(12.,10.)
	p._unhandled_input(e)
	check(is_equal_approx(p.rotation.y,yaw-12*.0022*1.7) and is_equal_approx(p.camera.rotation.x,pitch-.0374),"sensitivity")
	key(KEY_I)
	await ticks(6)
	check(p.position.distance_to(start)>.2,"walk")
	key(KEY_SHIFT)
	await ticks(6)
	check(p.velocity.length()>7.,"sprint")
	key(KEY_I,false)
	key(KEY_SHIFT,false)
	tap(KEY_L)
	await ticks(2)
	check(not p.flying,"old binding disabled")
	tap(KEY_F)
	await ticks(4)
	var initial_yaw=p.rotation.y
	p._unhandled_input(e)
	check(is_equal_approx(p.rotation.y,initial_yaw-12*.0022*1.7),"flight sensitivity")
	e.relative=Vector2(0.,-2200.)
	p._unhandled_input(e)
	check(is_equal_approx(p._pitch,p.FLIGHT_PITCH),"flight pitch limit")
	check(p.flying and "F  lądowanie" in p.get_node("HUD/Panel/Column/Keys").text,"flight hud")
	key(KEY_SPACE)
	await ticks(10)
	key(KEY_SPACE,false)
	var high=p.position
	check(high.y>start.y+1.,"ascend")
	tap(KEY_ESCAPE)
	await ticks(4)
	check(paused and p.position==high,"freeze flight")
	tap(KEY_ESCAPE)
	await ticks(4)
	key(KEY_CTRL)
	await ticks(3)
	key(KEY_CTRL,false)
	check(p.position.y<high.y,"descend")
	tap(KEY_F)
	await ticks(100)
	check(not p.flying and p.is_on_floor(),"landing")
	var order=[music.last]
	for i in 6:
		var prev=music.active
		var ending=music.players[prev]
		ending.seek(ending.stream.get_length()-8.8)
		music.age=12.
		for attempt in 45:
			await process_frame
			if music.active!=prev:break
		if music.active==prev:print("stalled ",ending.playing," position ",ending.get_playback_position()," length ",ending.stream.get_length()," paused ",paused)
		check(music.active!=prev and music.serial==serial+i+1,"tail "+str(i))
		order.append(music.last)
		music.age=music.span*.5
		music._process(0.)
		var sum_power=0.
		for j in 2:sum_power+=pow(music.players[j].volume_linear/music.gains[j],2)
		check(abs(sum_power-1.)<.02,"crossfade")
		music._process(10.)
		check(not ending.playing,"previous stopped")
	for j in [0,3]:
		var part=order.slice(j,j+3)
		part.sort()
		check(part==[0,1,2] and order[j+2]!=order[j+3],"shuffle")
	print("Queue ",order)
	var n=music.serial
	var slot=music.active
	music.players[slot].stop()
	music.players[slot].finished.emit()
	music.players[slot].finished.emit()
	check(music.serial==n+1,"fallback guard")
	tap(KEY_ESCAPE)
	await close_map()
	check(not paused and AudioServer.bus_count==count and InputMap.has_action("krucze_flight")==had,"cleanup")
	await launch()
	check(scene.period=="night" and scene.state==Vector3.UP and p.bindings[0]==KEY_I and is_equal_approx(p.sensitivity,1.7) and ui.values.music==26,"saved")
	check(AudioServer.bus_count==count+3 and scene.find_children("Music","Node",false,false).size()==1,"single player")
	await close_map()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(cfg))
	print("Krucze 4.0 failures ",failed)
	quit(int(failed>0))
