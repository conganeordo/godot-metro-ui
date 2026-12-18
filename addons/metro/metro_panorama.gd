extends Control
const T=preload("res://addons/metro/metro_tokens.gd")
signal changed(index: int)
var sections:=HBoxContainer.new()
var scroller:=ScrollContainer.new()
var backdrop:=TextureRect.new()
var current:=0
var extent:=0.
var reduced_motion:=false
var motion: Tween
var drag_start:=Vector2.ZERO
var initial_scroll:=0
var dragging:=false
var wrap_enabled:=false
var logical:Array[Control]=[]
var trailing:=Control.new()
var parallax_shift:=0.
var mouse_pan_enabled:=false
var pointer_index:=-2
var gesture_axis:=0
var content_gutter:=14.
const VERTICAL_GUTTER:=13.
const GAP:=24.
const WIDE_HEADING_INSET:=28.
const WIDE_HEADING_RATE:=.88

func _ready() -> void:
	clip_contents=true
	custom_minimum_size=Vector2(0,260)
	backdrop.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	backdrop.mouse_filter=MOUSE_FILTER_IGNORE
	add_child(backdrop)
	var wash:=ColorRect.new()
	wash.color=Color(0.,.05,.09,.32)
	wash.mouse_filter=MOUSE_FILTER_IGNORE
	add_child(wash)
	wash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(scroller)
	scroller.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroller.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroller.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroller.add_child(sections)
	sections.add_theme_constant_override("separation",int(GAP))
	sections.add_child(trailing)
	scroller.get_h_scroll_bar().value_changed.connect(_parallax)
	resized.connect(_layout)
	visibility_changed.connect(func():
		if not is_visible_in_tree():_end_pointer(drag_start,true))
	get_window().focus_exited.connect(func():_end_pointer(drag_start,true))
func set_image(image: Texture2D) -> void:
	backdrop.texture=image
## A section narrower than the viewport travels with its title. A section wider
## than the viewport can be panned within; its own title moves at a slower rate.
func add_section(heading: String,content: Control,width_ratio:=.81) -> void:
	var card:=VBoxContainer.new()
	card.set_meta("width_ratio",clampf(width_ratio,.50,2.5))
	sections.add_child(card)
	sections.move_child(card,trailing.get_index())
	logical.append(card)
	var headline:=T.label(heading,32,Color.WHITE,true)
	var title_rail:=Control.new()
	title_rail.mouse_filter=MOUSE_FILTER_IGNORE
	title_rail.custom_minimum_size.y=headline.get_combined_minimum_size().y
	card.add_child(title_rail)
	title_rail.add_child(headline)
	card.set_meta("heading",headline)
	card.add_child(content)
	_layout()
func _width(card:Control) -> float:
	return card.get_combined_minimum_size().x
func _left_of(card:Control) -> float:
	var x:=0.
	for sibling in sections.get_children():
		if sibling==card:break
		x+=_width(sibling)+GAP
	return x
func _inner_width() -> float:
	return maxf(1.,size.x-2.*content_gutter)
func _room(card:Control) -> float:
	return maxf(0.,_width(card)-_inner_width())
func _lead_in(card:Control) -> float:
	return minf(_inner_width()*.27,maxf(WIDE_HEADING_INSET,8.+_room(card)*(1.-WIDE_HEADING_RATE)))
func _fit_trailing() -> void:
	trailing.custom_minimum_size.x=maxf(0.,_inner_width()-_width(sections.get_child(trailing.get_index()-1))-GAP) if trailing.get_index()>0 else 0.
func _layout() -> void:
	var old_left:=_left_of(logical[current]) if not logical.is_empty() else 0.
	var carried:=maxf(0.,scroller.scroll_horizontal-old_left)
	content_gutter=clampf(roundf(size.x*.052),12.,28.)
	scroller.offset_left=content_gutter
	scroller.offset_right=-content_gutter
	scroller.offset_top=VERTICAL_GUTTER
	scroller.offset_bottom=-VERTICAL_GUTTER
	extent=maxf(174.,_inner_width()*.81)
	for c in logical:
		c.custom_minimum_size.x=maxf(174.,_inner_width()*float(c.get_meta("width_ratio")))
		var title:Label=c.get_meta("heading")
		title.add_theme_font_size_override("font_size",27 if _inner_width()<370. else 32)
		var text_height:=maxf(title.get_minimum_size().y,title.get_theme_font("font").get_height(title.get_theme_font_size("font_size")))
		title.size=Vector2(minf(_width(c),_inner_width()),ceilf(text_height))
		var title_rail:Control=title.get_parent()
		title_rail.custom_minimum_size.y=ceilf(text_height)+9.
	_fit_trailing()
	backdrop.size=Vector2(size.x*1.24,size.y)
	if not logical.is_empty() and not dragging:
		_seek_after_layout.call_deferred(logical[current],carried)
	_parallax(scroller.scroll_horizontal)
func _seek_after_layout(card:Control,offset:float) -> void:
	if not is_instance_valid(card) or logical.is_empty() or card!=logical[current] or dragging:return
	if motion and motion.is_running():return
	scroller.scroll_horizontal=roundi(_left_of(card)+clampf(offset,0.,_room(card)))
func _parallax(v:float) -> void:
	backdrop.position.x=-size.x*.12-tanh((v+parallax_shift)*.45/maxf(1.,size.x))*size.x*.105
	for card in logical:
		var title:Label=card.get_meta("heading")
		var room:=_room(card)
		title.position.x=0. if room<=0. else _lead_in(card)+clampf(v-_left_of(card),0.,room)*WIDE_HEADING_RATE
func select(index: int) -> void:
	if logical.is_empty():return
	current=clampi(index,0,logical.size()-1)
	_scroll_to(current)
func step(direction:int) -> void:
	if logical.size()<2 or direction==0:return
	if not wrap_enabled:
		select(current+direction)
		return
	var dest:=posmod(current+direction,logical.size())
	if motion:motion.kill()
	var before_index:=logical[current].get_index()
	var before_left:=_left_of(logical[current])
	var target_index:=logical[dest].get_index()
	if (direction>0 and target_index<before_index) or (direction<0 and target_index>before_index):
		if direction>0:sections.move_child(logical[dest],trailing.get_index()-1)
		else:sections.move_child(logical[dest],0)
		_fit_trailing()
		var change:=roundi(_left_of(logical[current])-before_left)
		parallax_shift-=change
		scroller.scroll_horizontal+=change
	current=dest
	_scroll_to(current)
func _scroll_to(index:int,offset:=0.,emit:=true) -> void:
	var x:=roundi(_left_of(logical[index])+clampf(offset,0.,_room(logical[index])))
	if motion:motion.kill()
	if reduced_motion:scroller.scroll_horizontal=x
	else:
		motion=create_tween()
		motion.tween_property(scroller,"scroll_horizontal",x,.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if emit:changed.emit(current)
func _begin_pointer(pos:Vector2,index:int) -> void:
	pointer_index=index
	drag_start=pos
	initial_scroll=scroller.scroll_horizontal
	gesture_axis=0
	dragging=true
func _move_pointer(pos:Vector2) -> void:
	var delta:=pos-drag_start
	if gesture_axis==0 and delta.length()>8.:
		gesture_axis=1 if absf(delta.x)>absf(delta.y)*1.14 else -1
		if gesture_axis==1:
			if motion:motion.kill()
			initial_scroll=scroller.scroll_horizontal
	if gesture_axis!=1:return
	var wanted:=float(initial_scroll)-delta.x
	if not logical.is_empty():
		var card:=logical[current]
		var left:=_left_of(card)
		var room:=_room(card)
		if _sweeps_wide(left,room,delta.x):
			wanted=clampf(wanted,left-14.,left+room+14.)
	scroller.scroll_horizontal=roundi(wanted)
	get_viewport().set_input_as_handled()
func _sweeps_wide(left:float,room:float,delta:float) -> bool:
	if room<=0.:return false
	var origin:=initial_scroll-left
	return (origin>7. and origin<room-7.) or (origin<=7. and delta<0.) or (origin>=room-7. and delta>0.)

func _end_pointer(pos:Vector2,canceled:bool) -> void:
	if not dragging:return
	dragging=false
	pointer_index=-2
	if logical.is_empty() or gesture_axis!=1:return
	var l:=_left_of(logical[current])
	var room:=_room(logical[current])
	var delta:=pos.x-drag_start.x
	var landing:=initial_scroll-delta-l
	if canceled:
		_scroll_to(current,initial_scroll-l,false)
	elif _sweeps_wide(l,room,delta) or (room>0. and landing>=0. and landing<=room):
		_scroll_to(current,landing,false)
	elif absf(delta)>45.:
		step(-1 if delta>0. else 1)
	else:_scroll_to(current,initial_scroll-l,false)
func _input(e: InputEvent) -> void:
	if not is_visible_in_tree():return
	if e is InputEventScreenTouch:
		if e.pressed and not dragging and get_global_rect().has_point(e.position):
			_begin_pointer(e.position,e.index)
		elif not e.pressed and dragging and e.index==pointer_index:
			_end_pointer(e.position,e.canceled)
	elif e is InputEventScreenDrag and dragging and e.index==pointer_index:
		_move_pointer(e.position)
	elif mouse_pan_enabled and e is InputEventMouseButton and e.device!=InputEvent.DEVICE_ID_EMULATION and e.button_index==MOUSE_BUTTON_LEFT:
		if e.pressed and not dragging and get_global_rect().has_point(e.position):
			_begin_pointer(e.position,-1)
		elif not e.pressed and dragging and pointer_index==-1:
			_end_pointer(e.position,e.canceled)
	elif mouse_pan_enabled and e is InputEventMouseMotion and dragging and pointer_index==-1:
		_move_pointer(e.position)
