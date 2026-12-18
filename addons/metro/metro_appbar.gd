extends PanelContainer
const T=preload("res://addons/metro/metro_tokens.gd")
const Round=preload("res://addons/metro/metro_round_button.gd")
const Press=preload("res://addons/metro/metro_press.gd")
signal command(id:String)
var expanded:=false
var reduced_motion:=false
var more_title:="More commands"
var labels:Array[Label]=[]
var menu:=VBoxContainer.new()
var touch_menu:=false
var menu_scroll:ScrollContainer
var tray:=Control.new()
var actions:=HBoxContainer.new()
var toggle:Button
var reveal:=0.
var tween:Tween
var touch_start:=Vector2.ZERO
var tracking_touch:=false
func _ready() -> void:
	var layout:=VBoxContainer.new()
	add_child(layout)
	layout.add_child(actions)
	layout.add_child(tray)
	tray.clip_contents=true
	if touch_menu:
		menu_scroll=ScrollContainer.new()
		menu_scroll.name="TouchOverflowScroll"
		menu_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
		menu_scroll.follow_focus=true
		tray.add_child(menu_scroll)
		menu_scroll.add_child(menu)
		menu.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		resized.connect(_paint)
	else:tray.add_child(menu)
	tray.hide()
	actions.add_theme_constant_override("separation",15)
	tray.resized.connect(_paint)
	menu.minimum_size_changed.connect(_paint)
func setup(primary:Array,overflow:Array=[]) -> void:
	for c in actions.get_children():
		actions.remove_child(c)
		c.queue_free()
	for c in menu.get_children():
		menu.remove_child(c)
		c.queue_free()
	labels.clear()
	for item in primary.slice(0,4):
		var v:=VBoxContainer.new()
		actions.add_child(v)
		var b:=Round.new()
		b.name="Bar_"+str(item.id)
		b.reduced_motion=reduced_motion
		b.icon=T.icon(str(item.get("icon","list")))
		var ink:=get_theme_color("font_color","Button")
		for key in ["icon_normal_color","icon_hover_color","icon_pressed_color","icon_focus_color","icon_hover_pressed_color"]:
			b.add_theme_color_override(key,ink)
		b.tooltip_text=str(item.label)
		b.accessibility_name=str(item.label)
		b.pressed.connect(func():
			set_expanded(false)
			command.emit(str(item.id)))
		b.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
		v.add_child(b)
		var lab:=T.label(str(item.label),12,ink)
		v.add_child(lab)
		lab.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		lab.visible=expanded
		labels.append(lab)
	var spacer:=Control.new()
	spacer.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	actions.add_child(spacer)
	toggle=Button.new()
	toggle.name="BarOverflow"
	toggle.text="•••"
	toggle.tooltip_text=more_title
	toggle.accessibility_name=more_title
	toggle.flat=true
	actions.add_child(toggle)
	Press.bind(toggle,func():return reduced_motion)
	toggle.pressed.connect(func():set_expanded(not expanded))
	for item in overflow:
		var b:=Button.new()
		b.name="Overflow_"+str(item.id)
		if touch_menu:b.custom_minimum_size.y=44.
		b.text=str(item.label)
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		b.flat=true
		b.pressed.connect(func():
			set_expanded(false)
			command.emit(str(item.id)))
		menu.add_child(b)
		Press.bind(b,func():return reduced_motion)
func set_expanded(v:bool) -> void:
	if expanded==v:return
	expanded=v
	if tween:tween.kill()
	if v:tray.show()
	menu.mouse_behavior_recursive=Control.MOUSE_BEHAVIOR_ENABLED if v else Control.MOUSE_BEHAVIOR_DISABLED
	menu.focus_behavior_recursive=Control.FOCUS_BEHAVIOR_ENABLED if v else Control.FOCUS_BEHAVIOR_DISABLED
	for l in labels:l.visible=v
	if reduced_motion:
		_sample(1. if v else 0.)
		if not expanded:tray.hide()
	else:
		tween=create_tween()
		tween.tween_method(_sample,reveal,1. if v else 0.,.20*maxf(.22,absf(float(v)-reveal))).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.finished.connect(func():if not expanded:tray.hide())
func _sample(v:float) -> void:
	reveal=v
	_paint()
func _paint() -> void:
	var h:=menu.get_combined_minimum_size().y
	if is_instance_valid(menu_scroll):
		var shown:=minf(h,maxf(88.,get_viewport_rect().size.y*.54))
		menu_scroll.size=Vector2(tray.size.x,shown)
		menu_scroll.position.y=(1.-reveal)*minf(30.,shown)
		tray.custom_minimum_size.y=shown*reveal
	else:
		menu.size=Vector2(tray.size.x,h)
		menu.position.y=(1.-reveal)*minf(35.,h)
		tray.custom_minimum_size.y=h*reveal
	menu.modulate.a=smoothstep(0.,.82,reveal)
func _input(e:InputEvent) -> void:
	if not is_visible_in_tree() or mouse_behavior_recursive==Control.MOUSE_BEHAVIOR_DISABLED:return
	if e is InputEventMouseButton and e.pressed and expanded and not get_global_rect().has_point(e.position):
		set_expanded(false)
	if e is InputEventScreenTouch:
		if e.pressed:
			tracking_touch=get_global_rect().has_point(e.position)
			touch_start=e.position
		elif tracking_touch:
			tracking_touch=false
			var diff:Vector2=e.position-touch_start
			if diff.y<-32. and absf(diff.y)>absf(diff.x)*1.5:set_expanded(true)
