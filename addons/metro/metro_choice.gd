extends Button
## A lightweight, keyboard-accessible XAML-style drop-down. The same reveal
## parameter drives opening and dismissing, including mid-animation toggles.
const Press=preload("res://addons/metro/metro_press.gd")
signal item_selected(index:int)
var selected:=0
var item_count:int:
	get:return items.size()
var items:Array[String]=[]
var reduced_motion:=false
var expanded:=false
var panel:=Panel.new()
var scroll:=ScrollContainer.new()
var rows:=VBoxContainer.new()
var track:=0.
var tween:Tween
var row_height:=36.
var menu_height:=0.
var flipped:=false
var run_generation:=0
var compact_full_list:=true
var list_threshold:=5
func _ready() -> void:
	alignment=HORIZONTAL_ALIGNMENT_LEFT
	pressed.connect(func():set_expanded(not expanded))
	Press.bind(self,func():return reduced_motion)
	panel.top_level=true
	panel.z_index=25
	add_child(panel)
	panel.hide()
	panel.clip_contents=true
	panel.add_child(scroll)
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_child(rows)
	rows.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation",0)
	resized.connect(_layout)
	for i in items.size():_make_row(i)
	_refresh()
func _process(_dt:float) -> void:
	if panel.visible and is_visible_in_tree():_layout()
func add_item(value:String) -> void:
	items.append(value)
	if is_node_ready():_make_row(items.size()-1)
	_refresh()
func _make_row(i:int) -> void:
	var b:=Button.new()
	b.name="Choice_%d"%i
	b.text=items[i]
	b.alignment=HORIZONTAL_ALIGNMENT_LEFT
	b.flat=true
	b.custom_minimum_size.y=row_height
	b.pressed.connect(func():
		select(i)
		grab_focus()
		set_expanded(false)
		item_selected.emit(i))
	Press.bind(b,func():return reduced_motion)
	rows.add_child(b)
func select(i:int) -> void:
	if i<0 or i>=item_count:return
	selected=i
	_refresh()
func _refresh() -> void:
	text=("%s    ▾"%items[selected]) if not items.is_empty() else ""
	accessibility_name=items[selected] if not items.is_empty() else ""
	for i in rows.get_child_count():
		var row:Button=rows.get_child(i)
		row.text=("%s   ✓"%items[i]) if i==selected else items[i]
func set_expanded(v:bool) -> void:
	if v==expanded or item_count==0:return
	if tween:tween.kill()
	run_generation+=1
	var generation:=run_generation
	expanded=v
	panel.mouse_behavior_recursive=Control.MOUSE_BEHAVIOR_ENABLED if v else Control.MOUSE_BEHAVIOR_DISABLED
	if v:
		panel.show()
		_layout()
		if selected>=7:scroll.set_deferred("scroll_vertical",roundi(selected*row_height))
	if reduced_motion:
		_draw_track(1. if v else 0.)
		if not v:panel.hide()
		return
	if v and is_zero_approx(track):_draw_track(.17)
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		if generation!=run_generation or not is_inside_tree():return
	tween=create_tween()
	tween.tween_method(_draw_track,track,1. if v else 0.,(.17 if v else .13)*maxf(.22,pow(absf(float(v)-track),.65))).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.finished.connect(func():if not expanded:panel.hide())
func _draw_track(value:float) -> void:
	track=value
	_layout()
func _layout() -> void:
	if not panel.visible:return
	var r:=get_global_rect()
	var bounds:=get_viewport_rect().size
	var full:=compact_full_list and item_count>list_threshold and bounds.x<600.
	var ideal:=minf(bounds.y-30. if full else 270.,item_count*row_height+4.)
	var below:=bounds.y-r.end.y-8.
	var above:=r.position.y-8.
	flipped=below<ideal and above>below
	menu_height=ideal if full else minf(ideal,maxf(row_height+4.,above if flipped else below))
	var h:=menu_height*track
	var w:=bounds.x-16. if full else minf(bounds.x-16.,maxf(124.,r.size.x))
	panel.position=Vector2(8.,15.+(1.-track)*28.) if full else Vector2(clampf(r.position.x,8.,maxf(8.,bounds.x-w-8.)),r.position.y-h if flipped else r.end.y)
	panel.size=Vector2(w,h)
	panel.modulate.a=track
	scroll.position=Vector2(2.,2.+(1.-track)*(-8. if flipped else 8.))
	scroll.size=Vector2(w-4.,menu_height-4.)
func _input(e:InputEvent) -> void:
	if not expanded or not is_visible_in_tree():return
	if e.is_action_pressed("ui_cancel"):
		grab_focus()
		set_expanded(false)
		get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton and e.pressed and not panel.get_global_rect().has_point(e.position) and not get_global_rect().has_point(e.position):
		set_expanded(false)
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("ui_down") or e.is_action_pressed("ui_up"):
		var from:=rows.get_children().find(get_viewport().gui_get_focus_owner())
		var to:=selected if from<0 else posmod(from+(1 if e.is_action_pressed("ui_down") else -1),item_count)
		var row:Button=rows.get_child(to)
		row.grab_focus()
		scroll.ensure_control_visible(row)
		get_viewport().set_input_as_handled()
