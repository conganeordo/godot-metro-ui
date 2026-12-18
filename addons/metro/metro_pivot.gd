extends VBoxContainer
const T=preload("res://addons/metro/metro_tokens.gd")
const Press=preload("res://addons/metro/metro_press.gd")
signal changed(index:int)
var titles:Array=[]
var pages:Array[Control]=[]
var buttons:Array[Button]=[]
var bar:=HFlowContainer.new()
var body:=Control.new()
var current:=0
var reduced_motion:=false
var swipe_origin:=Vector2.ZERO
var tracking:=false
var animation:Tween
func _ready() -> void:
	add_theme_constant_override("separation",18)
	bar.add_theme_constant_override("h_separation",7)
	bar.add_theme_constant_override("v_separation",6)
	add_child(bar)
	add_child(body)
	body.clip_contents=true
	body.resized.connect(_fit)
	resized.connect(_size_tabs)
	theme_changed.connect(_restyle)
func add_page(title:String,page:Control) -> void:
	titles.append(title)
	var index:=pages.size()
	var b:=Button.new()
	b.text=title
	b.accessibility_name=title
	b.clip_text=false
	b.add_theme_font_override("font",T.for_text(title,true))
	b.add_theme_font_size_override("font_size",26)
	b.pressed.connect(func():select(index))
	Press.bind(b,func():return reduced_motion)
	bar.add_child(b)
	buttons.append(b)
	body.add_child(page)
	pages.append(page)
	page.minimum_size_changed.connect(_fit)
	select(current,false)
	_size_tabs()
func _size_tabs() -> void:
	var points:=23 if size.x<360. else 27
	for b in buttons:
		b.add_theme_font_size_override("font_size",points)
		var glyph:=b.get_theme_font("font").get_string_size(b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,points)
		# Fitting uses the full shaped string, not a clipped proportional tab.
		b.custom_minimum_size=Vector2(ceilf(glyph.x)+22.,ceilf(glyph.y)+13.)
func _restyle() -> void:
	for i in buttons.size():
		var btn:=buttons[i]
		var fg:=get_theme_color("font_color","Button")
		var dim:=get_theme_color("font_disabled_color","Button")
		var base:=T.box(Color.TRANSPARENT)
		var over:=T.box(fg.lerp(Color.TRANSPARENT,.91))
		var down:=T.box(fg.lerp(Color.TRANSPARENT,.83))
		var line:=T.box(Color.TRANSPARENT,fg,2)
		line.draw_center=false
		if i==current:
			base.border_color=fg
			base.border_width_bottom=2
			over.border_color=fg
			over.border_width_bottom=2
			down.border_color=fg
			down.border_width_bottom=2
		btn.add_theme_stylebox_override("normal",base)
		btn.add_theme_stylebox_override("hover",over)
		btn.add_theme_stylebox_override("pressed",down)
		btn.add_theme_stylebox_override("focus",line)
		for key in ["font_color","font_hover_color","font_focus_color","font_pressed_color"]:
			btn.add_theme_color_override(key,dim if i!=current and key=="font_color" else fg)
func _fit() -> void:
	if pages.is_empty():return
	for p in pages:
		var target:=Vector2(body.size.x,maxf(1.,p.get_combined_minimum_size().y))
		if p.size!=target:p.size=target
	var minimum:=pages[current].get_combined_minimum_size().y
	if animation and animation.is_running():
		for p in pages:
			if p.visible:minimum=maxf(minimum,p.get_combined_minimum_size().y)
	if not is_equal_approx(body.custom_minimum_size.y,minimum):body.custom_minimum_size.y=minimum
func select(index:int,animate:=true) -> void:
	if index<0 or index>=pages.size():return
	var old:=current
	current=index
	if animation:animation.kill()
	_restyle()
	var p:=pages[index]
	for i in pages.size():
		var view:=pages[i]
		view.mouse_behavior_recursive=Control.MOUSE_BEHAVIOR_ENABLED if i==index else Control.MOUSE_BEHAVIOR_DISABLED
		view.focus_behavior_recursive=Control.FOCUS_BEHAVIOR_ENABLED if i==index else Control.FOCUS_BEHAVIOR_DISABLED
	if animate and not reduced_motion and old!=index:
		var dir:=1. if index>old else -1.
		var entering:=not p.visible
		if entering:
			p.position.x=42.*dir
			p.modulate.a=0.
		p.show()
		animation=create_tween().set_parallel()
		animation.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		animation.tween_property(p,"position:x",0.,.21)
		animation.tween_property(p,"modulate:a",1.,.145).set_delay(.046 if entering else 0.)
		for i in pages.size():
			if i==index or not pages[i].visible:continue
			animation.tween_property(pages[i],"position:x",-22.*dir,.19)
			animation.tween_property(pages[i],"modulate:a",0.,.08)
		animation.finished.connect(_finish)
	else:_finish()
	_fit()
	if old!=index:changed.emit(index)
func _finish() -> void:
	for i in pages.size():
		pages[i].visible=i==current
		pages[i].position=Vector2.ZERO
		pages[i].modulate.a=1.
	_fit()
func _input(event:InputEvent) -> void:
	if not is_visible_in_tree() or pages.size()<2:return
	if event is InputEventScreenTouch:
		if event.pressed:
			tracking=get_global_rect().has_point(event.position)
			swipe_origin=event.position
		elif tracking:
			tracking=false
			var delta:Vector2=event.position-swipe_origin
			if absf(delta.x)>52. and absf(delta.x)>absf(delta.y)*1.4:select(posmod(current+(1 if delta.x<0. else -1),pages.size()))
	if event is InputEventKey and event.pressed and not event.echo and event.ctrl_pressed and event.keycode in [KEY_LEFT,KEY_RIGHT]:
		select(posmod(current+(1 if event.keycode==KEY_RIGHT else -1),pages.size()))
