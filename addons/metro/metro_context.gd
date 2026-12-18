extends Control
const T=preload("res://addons/metro/metro_tokens.gd")
const Press=preload("res://addons/metro/metro_press.gd")
signal invoked(id:String)
var panel:=Control.new()
var body:=VBoxContainer.new()
var entry_focus:Control
var origin:=Rect2()
var target:=Vector2.ZERO
var ease:Tween
var level:=0.
var closing:=false
var reduced_motion:=false
func show_for(anchor:Control,commands:Array,reduce:=false) -> void:
	reduced_motion=reduce
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index=60
	mouse_filter=MOUSE_FILTER_STOP
	origin=anchor.get_global_rect()
	entry_focus=anchor
	var backdrop:=PanelContainer.new()
	panel.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.add_child(body)
	add_child(panel)
	var first:Button
	for c in commands:
		var b:=Button.new()
		b.name="Command_"+str(c.id)
		b.text=str(c.label)
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size=Vector2(126,44)
		body.add_child(b)
		Press.bind(b,func():return reduced_motion)
		b.pressed.connect(func():close(str(c.id)))
		if not first:first=b
	panel.size=backdrop.get_combined_minimum_size()
	var bounds:=get_viewport_rect().size
	var place:=origin.end.y+panel.size.y+7.<=bounds.y
	target=Vector2(clampf(origin.position.x,6.,maxf(6.,bounds.x-panel.size.x-6.)),clampf(origin.end.y if place else origin.position.y-panel.size.y,6.,maxf(6.,bounds.y-panel.size.y-6.)))
	if first:first.grab_focus()
	_animate(1.)
func _animate(to:float) -> void:
	if ease:ease.kill()
	if reduced_motion:_sample(to)
	else:
		ease=create_tween()
		ease.tween_method(_sample,level,to,.17*maxf(.32,absf(to-level))).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
func _sample(t:float) -> void:
	level=t
	panel.position=target+Vector2(0.,(1.-t)*11.)
	panel.modulate.a=t
func close(id:String="") -> void:
	if closing:return
	closing=true
	_animate(0.)
	if not reduced_motion:await ease.finished
	hide()
	if is_instance_valid(entry_focus) and entry_focus.is_inside_tree():entry_focus.grab_focus()
	if not id.is_empty():invoked.emit(id)
	queue_free()
func _gui_input(e:InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and not panel.get_global_rect().has_point(e.position):close()
func _input(e:InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
