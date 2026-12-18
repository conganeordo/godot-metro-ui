extends VBoxContainer
## Visual carousel, not page navigation. Stable chrome stays clickable while
## the pictures travel. Retargets sampled offsets rather than restarting them.
const T=preload("res://addons/metro/metro_tokens.gd")
const Press=preload("res://addons/metro/metro_press.gd")
signal changed(index:int)
var images:Array[Texture2D]=[]
var titles:Array[String]=[]
var frames:Array[TextureRect]=[]
var anchors:Array[float]=[]
var visibility:Array[float]=[]
var reduced_motion:=false
var current:=0
var tween:Tween
var stage:=Control.new()
var counter:=Label.new()
var dragging:=false
var from:=Vector2.ZERO
var gesture_side:=0
var touches:Dictionary={}
var pinch_start:=0.
var zoom_start:=1.
var zoom:=1.
var view_offset:=Vector2.ZERO
var pinch_focus:=Vector2.ZERO
var pan_from:=Vector2.ZERO
var zoom_tween:Tween
func build(initial:int, pictures:Array[Texture2D], names:Array[String]) -> void:
	images=pictures
	titles=names
	current=initial
	add_theme_constant_override("separation",16)
	stage.custom_minimum_size.y=clampf(get_viewport_rect().size.y*.50,190.,400.)
	stage.clip_contents=true
	add_child(stage)
	for i in images.size():
		var tex:=TextureRect.new()
		tex.texture=images[i]
		tex.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex.mouse_filter=MOUSE_FILTER_IGNORE
		stage.add_child(tex)
		frames.append(tex)
		anchors.append(0.)
		visibility.append(1. if i==current else 0.)
	stage.resized.connect(func():
		if not images.is_empty():view_offset=_clamp_offset(view_offset,zoom)
		_paint())
	visibility_changed.connect(func():
		if not is_visible_in_tree():
			touches.clear()
			pinch_start=0.
			_release(from,true))
	var actions:=HBoxContainer.new()
	add_child(actions)
	for d in [-1,1]:
		var b:=Button.new()
		b.name="PreviousPhoto" if d<0 else "NextPhoto"
		b.text="上一张" if d<0 else "下一张"
		b.accessibility_name=b.text
		b.pressed.connect(func():step(d))
		Press.bind(b,func():return reduced_motion)
		if d>0:
			counter.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			counter.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			actions.add_child(counter)
		actions.add_child(b)
	_update_caption()
	_paint()
func step(dir:int) -> void:
	if images.size()<2:return
	if zoom_tween:zoom_tween.kill()
	_apply_zoom(1.,Vector2.ZERO)
	var old:=current
	current=posmod(current+(1 if dir>0 else -1),images.size())
	if tween:tween.kill()
	var distance_sign:=1. if dir>0 else -1.
	if visibility[current]<.008:anchors[current]=distance_sign
	var before:=anchors.duplicate()
	var opa:=visibility.duplicate()
	var after:=anchors.duplicate()
	for i in images.size():
		if i==current:after[i]=0.
		elif i==old:after[i]=-distance_sign
		elif absf(float(after[i]))<.2:after[i]=-distance_sign
	var draw:=func(t:float):
		for i in images.size():
			anchors[i]=lerpf(before[i],after[i],t)
			visibility[i]=lerpf(opa[i],1. if i==current else 0.,t)
			if i==current:visibility[i]=maxf(visibility[i],smoothstep(0.,.63,t))
			elif i==old:visibility[i]=maxf(visibility[i],opa[i]*(1.-smoothstep(.25,1.,t)))
		_paint()
	if reduced_motion:draw.call(1.)
	else:
		tween=create_tween()
		tween.tween_method(draw,0.,1.,.26).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	_update_caption()
	changed.emit(current)
func _fitted(i:int) -> Vector2:
	var ar:=images[i].get_size().aspect()
	var width:=minf(stage.size.x,maxf(1.,stage.size.y*ar))
	return Vector2(width,width/maxf(.01,ar))
func _paint() -> void:
	for i in frames.size():
		var tex:=frames[i]
		var box:=_fitted(i)
		tex.size=box
		tex.position=(stage.size-box)*.5+Vector2(anchors[i]*(box.x+12.),0.)+(view_offset if i==current else Vector2.ZERO)
		tex.pivot_offset=box*.5
		tex.scale=Vector2.ONE*(zoom if i==current else 1.)
		tex.modulate.a=visibility[i]
		tex.visible=visibility[i]>.002
func _clamp_offset(value:Vector2,factor:float) -> Vector2:
	var limit:=((_fitted(current)*factor-stage.size)*.5).max(Vector2.ZERO)
	return value.clamp(-limit,limit)
func _apply_zoom(value:float,offset:Vector2) -> void:
	zoom=clampf(value,1.,3.)
	view_offset=_clamp_offset(offset,zoom)
	_paint()
func _set_zoom(to:float,center:Vector2,animate:=true) -> void:
	if zoom_tween:zoom_tween.kill()
	var start:=zoom
	var focus:=(center-stage.size*.5-view_offset)/zoom
	var value:=clampf(to,1.,3.)
	var seek:=func(factor:float):_apply_zoom(factor,center-stage.size*.5-focus*factor)
	if reduced_motion or not animate:seek.call(value)
	else:
		zoom_tween=create_tween()
		zoom_tween.tween_method(seek,start,value,.21).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
func _begin_pointer(pos:Vector2) -> void:
	if zoom_tween:zoom_tween.kill()
	from=pos
	pan_from=view_offset
	dragging=true
	gesture_side=0
func _begin_pinch() -> void:
	if zoom_tween:zoom_tween.kill()
	_restore_slide(true)
	dragging=false
	var q:Array=touches.values()
	pinch_start=maxf(1.,q[0].distance_to(q[1]))
	var center:Vector2=(q[0]+q[1])*.5-stage.global_position
	pinch_focus=(center-stage.size*.5-view_offset)/zoom
	zoom_start=zoom
func _move_pinch() -> void:
	var q:Array=touches.values()
	var factor:=clampf(zoom_start*q[0].distance_to(q[1])/pinch_start,1.,3.)
	var center:Vector2=(q[0]+q[1])*.5-stage.global_position
	_apply_zoom(factor,center-stage.size*.5-pinch_focus*factor)
func _restore_slide(immediate:bool) -> void:
	if gesture_side==0:return
	var side:=gesture_side
	gesture_side=0
	var before:=anchors.duplicate()
	var before_alpha:=visibility.duplicate()
	if tween:tween.kill()
	var seek:=func(v:float):
		for i in images.size():
			anchors[i]=lerpf(before[i],0. if i==current else float(side),v)
			visibility[i]=lerpf(before_alpha[i],1. if i==current else 0.,v)
		_paint()
	if reduced_motion or immediate:seek.call(1.)
	else:
		tween=create_tween()
		tween.tween_method(seek,0.,1.,.18).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
func _drag(pos:Vector2) -> void:
	if not dragging:return
	if zoom>1.02:
		_apply_zoom(zoom,pan_from+pos-from)
		return
	if images.size()<2:return
	var delta:=pos.x-from.x
	if absf(delta)<9.:
		_restore_slide(true)
		return
	var side:=1 if delta<0. else -1
	gesture_side=side
	var n:=posmod(current+side,images.size())
	if tween:tween.kill()
	for i in images.size():
		visibility[i]=0.
		anchors[i]=0.
	var shift:=clampf(delta/maxf(1.,stage.size.x),-.85,.85)
	anchors[current]=shift
	visibility[current]=1.
	anchors[n]=float(side)+shift
	visibility[n]=clampf(absf(shift)*4.,0.,1.)
	_paint()
func _release(pos:Vector2,cancelled:=false) -> void:
	if not dragging:return
	dragging=false
	if not cancelled and absf(pos.x-from.x)>maxf(37.,stage.size.x*.12) and gesture_side!=0:
		var dir:=gesture_side
		gesture_side=0
		step(dir)
	else:_restore_slide(false)
func _input(e:InputEvent) -> void:
	if images.is_empty() or not is_visible_in_tree():return
	if e is InputEventMouseButton and e.device!=InputEvent.DEVICE_ID_EMULATION and e.button_index==MOUSE_BUTTON_LEFT:
		if e.pressed and stage.get_global_rect().has_point(e.position):
			if e.double_click:
				_release(e.position,true)
				_set_zoom(1. if zoom>1.1 else 2.,e.position-stage.global_position)
			else:_begin_pointer(e.position)
			get_viewport().set_input_as_handled()
		elif not e.pressed and dragging:
			_release(e.position,e.canceled)
			get_viewport().set_input_as_handled()
	elif e is InputEventMouseMotion and e.device!=InputEvent.DEVICE_ID_EMULATION and dragging and touches.is_empty():
		_drag(e.position)
		get_viewport().set_input_as_handled()
	elif e is InputEventScreenTouch:
		if e.pressed and touches.size()<2 and stage.get_global_rect().has_point(e.position):
			touches[e.index]=e.position
			if e.double_tap and touches.size()==1:
				_release(e.position,true)
				_set_zoom(1. if zoom>1.1 else 2.,e.position-stage.global_position)
			elif touches.size()==1:_begin_pointer(e.position)
			else:_begin_pinch()
			get_viewport().set_input_as_handled()
		elif not e.pressed and touches.has(e.index):
			var was_pinch:=touches.size()==2
			if e.canceled:
				touches.clear()
				pinch_start=0.
				_release(e.position,true)
				get_viewport().set_input_as_handled()
				return
			touches.erase(e.index)
			if was_pinch:
				pinch_start=0.
				if not e.canceled:_begin_pointer(touches.values()[0])
			else:_release(e.position,e.canceled)
			get_viewport().set_input_as_handled()
	elif e is InputEventScreenDrag and touches.has(e.index):
		touches[e.index]=e.position
		if touches.size()==2 and pinch_start>0.:_move_pinch()
		elif touches.size()==1:_drag(e.position)
		get_viewport().set_input_as_handled()
func _update_caption() -> void:
	counter.text="%d / %d"%[current+1,images.size()]
	counter.accessibility_name="%s，第 %d 张，共 %d 张"%[titles[current] if current<titles.size() else "照片",current+1,images.size()]

