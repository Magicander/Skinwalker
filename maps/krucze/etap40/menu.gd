extends CanvasLayer
const Ridge=preload("res://maps/krucze/etap40/ridge.gd")
const SAVE="user://krucze_settings.cfg"
const DEFAULTS={"master":100,"music":15,"sfx":100,"sensitivity":1.0,"period":"current"}
const TITLES=["Do przodu","Do tyłu","W lewo","W prawo","Skok / wznoszenie","Sprint / szybki lot","Obniżanie lotu","Lot / lądowanie"]
const LABELS=["Obecna","Wieczór","Noc","Rano"]
const CAPTIONS=["Pochmurno po deszczu","Rdzawy zmierzch","Światło księżyca","Mgła nad wodą"]
const TEXT=Color("e9efe9")
const MUTE=Color("a7bdb7")
const ACCENT=Color("b3dac0")
const INK=Color("10201e")
var values:=DEFAULTS.duplicate()
var world
var player
var panel:Panel
var page:Control
var tabs:Array[Button]=[]
var keys:Array[Button]=[]
var times:Array[Button]=[]
var sliders:Dictionary={}
var ask:Panel
var swap:Button
var message:Label
var capture:=-1
var conflict:=-1
var section:=0
var dirty:=false
var delay:=0.
var previous_pause:=false
var mouse:int
var path:=SAVE
var resume:Button
var hint:Label

func setup(owner_level)->void:
	world=owner_level
	player=world.get_node("Player")
	process_mode=PROCESS_MODE_ALWAYS
	layer=50
	if owner_level.has_meta("settings_test"):
		path=owner_level.get_meta("settings_test")
	_load()
	world.get_node("Music").setup(values)
	world.get_node("Music").route_effects(world)
	player.sensitivity=values.sensitivity
	world.choose(values.period,true)
	_build()
	hide()

func _load()->void:
	var cfg:=ConfigFile.new()
	if not FileAccess.file_exists(path) or cfg.load(path)!=OK:return
	for key in DEFAULTS:
		var v=cfg.get_value("settings",key,DEFAULTS[key])
		if key=="period":
			if v is String and v in world.PERIODS:values[key]=v
		elif (v is float or v is int) and is_finite(v):
			values[key]=snappedf(clampf(v,.1,3.),.1) if key=="sensitivity" else clampi(roundi(v),0,100)
	var codes:=[]
	for i in player.ACTIONS.size():
		var code=cfg.get_value("keys",player.ACTIONS[i],player.DEFAULTS[i])
		if not code is int or code<=0 or code>=KEY_CODE_MASK or code==KEY_ESCAPE or code in codes or OS.get_keycode_string(code).is_empty():return
		codes.append(code)
	player.bind(codes)

func _save()->void:
	if not dirty:return
	var cfg:=ConfigFile.new()
	for key in values:cfg.set_value("settings",key,values[key])
	for i in player.ACTIONS.size():cfg.set_value("keys",player.ACTIONS[i],player.bindings[i])
	if cfg.save(path)==OK:dirty=false
	else:push_warning("Nie udało się zapisać ustawień Kruczego.")
	delay=0.

func _process(dt:float)->void:
	if visible:world._process(dt)
	if delay>0.:
		delay-=dt
		if delay<=0.:_save()

func _exit_tree()->void:
	if visible and world:
		get_tree().paused=previous_pause
		Input.mouse_mode=mouse
	if is_instance_valid(player):_save()

func toggle()->void:
	if visible:
		_cancel()
		_save()
		hide()
		get_tree().paused=previous_pause
		player.prevent_jump=true
		player.ignore_until=Engine.get_process_frames()+1
		Input.mouse_mode=mouse
	else:
		previous_pause=get_tree().paused
		mouse=Input.mouse_mode
		get_tree().paused=true
		player._toggle=false
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
		show()
		tabs[section].grab_focus()

func _input(e:InputEvent)->void:
	if not e is InputEventKey:return
	var code:=int(e.physical_keycode)
	if code==KEY_ESCAPE or e.keycode==KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if e.pressed and not e.echo:
			if capture>=0:_cancel()
			else:toggle()
		return
	if not visible:return
	if capture>=0 and conflict<0:
		get_viewport().set_input_as_handled()
		if not e.pressed or e.echo or not code:return
		conflict=player.bindings.find(code)
		if conflict<0 or conflict==capture:
			var codes:Array=player.bindings.duplicate()
			codes[capture]=code
			_set_keys(codes)
		else:
			message.text="„%s” używa klawisza %s.\nZamienić przypisania?"%[TITLES[conflict],player.key_name(code)]
			ask.show()
			swap.grab_focus()
		return
	if e.pressed and not e.echo and conflict<0:
		var focus:=get_viewport().gui_get_focus_owner()
		if code in [KEY_LEFT,KEY_RIGHT] and focus in tabs:
			_tab(posmod(section+(1 if code==KEY_RIGHT else -1),3))
			get_viewport().set_input_as_handled()

func _capture(i:int)->void:
	_cancel()
	capture=i
	keys[i].text="Naciśnij klawisz"
	hint.text="Esc   Anuluj przypisanie"

func _cancel()->void:
	if capture>=0 and is_instance_valid(keys[capture]):
		keys[capture].text=player.key_name(player.bindings[capture])
		if visible:keys[capture].grab_focus()
	ask.hide()
	capture=-1
	conflict=-1
	hint.text="Esc   Powrót do gry"

func _swap()->void:
	var codes:Array=player.bindings.duplicate()
	codes[conflict]=codes[capture]
	codes[capture]=player.bindings[conflict]
	_set_keys(codes)

func _set_keys(codes:Array)->void:
	player.bind(codes)
	_cancel()
	for i in keys.size():keys[i].text=player.key_name(codes[i])
	dirty=true
	_save()

func _style(bg:Color,radius:=8,edge:=Color.TRANSPARENT)->StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=bg
	s.set_corner_radius_all(radius)
	if edge.a>0.:
		s.set_border_width_all(1)
		s.border_color=edge
	return s

func _put(parent:Node,c:Control,x:float,y:float,w:float,h:float):
	parent.add_child(c)
	c.position=Vector2(x,y)
	c.size=Vector2(w,h)
	return c

func _label(parent:Node,title:String,x:int,y:int,w:int,h:int,px:int,col:=TEXT)->Label:
	var l:Label=_put(parent,Label.new(),x,y,w,h)
	l.text=title
	l.add_theme_font_size_override("font_size",px)
	l.add_theme_color_override("font_color",col)
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return l

func _button(parent:Node,title:String,x:int,y:int,w:int,h:int,callback:Callable,primary:=false)->Button:
	var b:Button=_put(parent,Button.new(),x,y,w,h)
	b.text=title
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size",15 if primary else 14)
	var bg:=ACCENT if primary else Color("203332")
	b.add_theme_stylebox_override("normal",_style(bg,7))
	b.add_theme_stylebox_override("hover",_style(Color("d3f0d9") if primary else Color("304744"),7))
	b.add_theme_stylebox_override("pressed",_style(Color("87baa0") if primary else Color("38574d"),7))
	b.add_theme_stylebox_override("focus",_style(Color.TRANSPARENT,7,Color("d4ebce")))
	for state in ["font_color","font_hover_color","font_focus_color","font_pressed_color"]:
		b.add_theme_color_override(state,INK if primary else TEXT)
	b.pressed.connect(callback)
	return b

func _ridge(parent:Control,i:int,x:int,y:int,w:int,h:int)->void:
	var art=Ridge.new()
	art.variant=i
	art.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_put(parent,art,x,y,w,h)

func _build()->void:
	var screen:=Control.new()
	add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var veil:=ColorRect.new()
	screen.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.color=Color(.012,.026,.03,.115)
	panel=_put(screen,Panel.new(),0,0,466,644)
	panel.set_anchors_preset(Control.PRESET_CENTER_LEFT,true)
	panel.position=Vector2(36,screen.size.y*.5-322.)
	var bg:=_style(Color("101d1ef5"),14,Color("49605b"))
	bg.shadow_color=Color(0,0,0,.4)
	bg.shadow_size=20
	panel.add_theme_stylebox_override("panel",bg)
	_ridge(panel,2,10,10,446,98)
	_label(panel,"J E Z I O R O   K R U C Z E",29,23,250,20,12,ACCENT)
	_label(panel,"Pauza",27,39,280,56,36)
	for i in 3:
		tabs.append(_button(panel,["Dźwięk","Sterowanie","Pora dnia"][i],24+i*141,119,136,39,_tab.bind(i)))
	page=_put(panel,Control.new(),26,174,414,362)
	var divider:=ColorRect.new()
	divider.color=Color("354a46")
	_put(panel,divider,26,542,414,1)
	_button(panel,"Przywróć domyślne",26,560,202,43,_reset)
	resume=_button(panel,"Wznów",238,560,202,43,toggle,true)
	hint=_label(panel,"Esc   Powrót do gry",26,607,414,29,12,MUTE)
	hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	ask=_put(panel,Panel.new(),0,0,466,644)
	ask.add_theme_stylebox_override("panel",_style(Color("0b1618f7"),14))
	message=_label(ask,"",24,218,418,94,17)
	message.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	swap=_button(ask,"Zamień",42,334,185,42,_swap,true)
	var cancel:=_button(ask,"Anuluj",239,334,185,42,_cancel)
	for b in [swap,cancel]:
		var other:Button=swap if b==cancel else cancel
		for prop in ["focus_next","focus_previous","focus_neighbor_left","focus_neighbor_right","focus_neighbor_bottom","focus_neighbor_top"]:
			b.set(prop,b.get_path_to(other))
	ask.hide()
	_tab(0)

func _slider(key:String,title:String,y:int)->void:
	var sensitivity:=key=="sensitivity"
	_label(page,title,2,y,300,26,16)
	var value:=_label(page,"",310,y,100,26,16,ACCENT)
	value.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var bar:HSlider=_put(page,HSlider.new(),2,y+30,408,25)
	sliders[key]=bar
	bar.min_value=.1 if sensitivity else 0.
	bar.max_value=3. if sensitivity else 100.
	bar.step=.1 if sensitivity else 1.
	bar.value=values[key]
	bar.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	for prop in ["slider","grabber_area","grabber_area_highlight"]:
		var fill:=_style(Color("38504b") if prop=="slider" else ACCENT,3)
		fill.content_margin_top=3.
		fill.content_margin_bottom=3.
		bar.add_theme_stylebox_override(prop,fill)
	bar.add_theme_stylebox_override("focus",_style(Color.TRANSPARENT,6,ACCENT))
	var update:=func(v:float):
		value.text=("%.1f ×"%v).replace(".",",") if sensitivity else "%d%%"%roundi(v)
	update.call(bar.value)
	bar.value_changed.connect(func(v:float):
		update.call(v)
		values[key]=v
		if sensitivity:player.sensitivity=v
		else:world.get_node("Music").set_levels(values)
		dirty=true
		delay=.45 if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) else 0.
	)
	bar.drag_ended.connect(func(_changed):_save())

func _tab(i:int)->void:
	_cancel()
	section=i
	sliders.clear()
	keys.clear()
	times.clear()
	for child in page.get_children():
		page.remove_child(child)
		child.queue_free()
	for j in 3:
		tabs[j].add_theme_stylebox_override("normal",_style(Color("345349") if i==j else Color("1b2b2c"),7))
		tabs[j].add_theme_color_override("font_color",ACCENT if i==j else MUTE)
	if visible:tabs[i].grab_focus()
	if i==0:
		_label(page,"G Ł O Ś N O Ś Ć",2,4,360,22,12,MUTE)
		_slider("master","Głośność ogólna",45)
		_slider("music","Muzyka",136)
		_slider("sfx","Efekty i otoczenie",227)
		_label(page,"Zmiany usłyszysz również podczas pauzy.",2,315,411,28,13,MUTE)
	elif i==1:
		_slider("sensitivity","Czułość myszy",0)
		for j in TITLES.size():
			_label(page,TITLES[j],2,65+j*37,245,32,14)
			keys.append(_button(page,player.key_name(player.bindings[j]),249,65+j*37,163,32,_capture.bind(j)))
	else:
		for j in 4:
			var b:=_button(page,"",0,3+j*90,414,81,_time.bind(j))
			times.append(b)
			_ridge(b,j,8,7,111,67)
			_label(b,LABELS[j],136,12,227,29,18)
			_label(b,CAPTIONS[j],136,41,227,25,13,MUTE)
			var mark:=_label(b,"●",374,21,32,36,19,ACCENT)
			mark.name="Mark"
		_highlight()

func _highlight()->void:
	for j in times.size():
		var on:bool=values.period==world.PERIODS[j]
		times[j].get_node("Mark").visible=on
		times[j].add_theme_stylebox_override("normal",_style(Color("2c483e") if on else Color("1c3030"),8,ACCENT if on else Color.TRANSPARENT))

func _time(i:int)->void:
	values.period=world.PERIODS[i]
	world.choose(values.period)
	_highlight()
	dirty=true
	_save()

func _reset()->void:
	_cancel()
	if section==2:_time(0)
	else:
		for key in sliders:sliders[key].value=DEFAULTS[key]
		if section==1:_set_keys(player.DEFAULTS)
		_save()
