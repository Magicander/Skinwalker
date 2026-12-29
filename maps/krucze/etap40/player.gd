extends "res://maps/krucze/etap31/deck_player.gd"

const ACTIONS=["walk_forward","walk_back","walk_left","walk_right","walk_jump","walk_sprint","krucze_descend","krucze_flight"]
const DEFAULTS=[KEY_W,KEY_S,KEY_A,KEY_D,KEY_SPACE,KEY_SHIFT,KEY_CTRL,KEY_L]
var initial:Dictionary={}
var bindings:Array=[]
var sensitivity:=1.
var previous_mouse:int
var prevent_jump:=false
var ignore_until:=-1

func _ready()->void:
	previous_mouse=Input.mouse_mode
	for action in ACTIONS:
		if InputMap.has_action(action):initial[action]=InputMap.action_get_events(action)
	super._ready()
	if not InputMap.has_action("krucze_flight"):InputMap.add_action("krucze_flight")
	bind(DEFAULTS)

func key_name(code:int)->String:
	return {KEY_SPACE:"Spacja",KEY_SHIFT:"Shift",KEY_CTRL:"Ctrl",KEY_ALT:"Alt"}.get(code,OS.get_keycode_string(code))

func bind(keys:Array)->void:
	bindings=keys.duplicate()
	for i in ACTIONS.size():
		var action:String=ACTIONS[i]
		Input.action_release(action)
		for e in InputMap.action_get_events(action):
			if e is InputEventKey:InputMap.action_erase_event(action,e)
		var key:=InputEventKey.new()
		key.physical_keycode=keys[i]
		InputMap.action_add_event(action,key)
	_hints()

func _hints()->void:
	var k:=bindings.map(key_name)
	var hint:Label=$HUD/Panel/Column/Keys
	hint.text=("%s  kontynuuj lot"%k[7]) if landing else "%s %s %s %s  ruch    %s / %s  góra / dół    %s  szybciej    %s  lądowanie"%k
	hint.custom_minimum_size.x=530.
	hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART

func _update_hud(dt:float)->void:
	if _hud_time<=dt:_hints()
	super._update_hud(dt)

func _unhandled_input(event:InputEvent)->void:
	if event is InputEventMouseMotion:
		if Engine.get_process_frames()<=ignore_until:return
		var motion:=event.duplicate() as InputEventMouseMotion
		motion.relative*=sensitivity
		super._unhandled_input(motion)
	elif event.is_action_pressed("krucze_flight",false):_toggle=true

func _physics_process(dt:float)->void:
	# The key used to activate Resume may also be bound to jump.
	if prevent_jump:
		prevent_jump=false
		if Input.is_action_just_pressed("walk_jump"):return
	super._physics_process(dt)

func _exit_tree()->void:
	for action in ACTIONS:
		Input.action_release(action)
		if initial.has(action):
			InputMap.action_erase_events(action)
			for e in initial[action]:InputMap.action_add_event(action,e)
		else:InputMap.erase_action(action)
	Input.mouse_mode=previous_mouse
