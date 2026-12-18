extends BaseButton
const FLIP_PLANE=preload("res://addons/metro/metro_plane.gdshader")
const Face = preload("res://addons/metro/metro_face.gd")
signal activated(id: String)
signal selection_changed(id: String, selected: bool)
signal reorder_mouse(tile:Control,position_in_viewport:Vector2)
signal reorder_key(id:String,step:int)
signal reorder_group_key(id:String,step:int)
var reorder_enabled:=false
var reorder_cross:=false
var reordering:=false
var pointer_armed:=false
var model: Dictionary = {}
var selected := false
var selection_mode := false
var reduced_motion := false
var live := true
var current := 0
var clock := 0.
var hold := 0.
var context_on_hold:=false
signal context_requested(id:String)
var held := false
var consumed := false
var faces: Array[Control] = []
var motion: Tween
var touch_motion: Tween
var frames: Array = []
var _configured := false
var _flip_stage: ColorRect
var _flipping:=false
var _flip_unclipped:=false
var _flip_restore_clip:=true
var _flip_restore_tooltip:=""
var press_tilt:=Vector2.ZERO
func setup(data: Dictionary) -> void:
	if data.has("template") and not data.has("_ops"):
		data=preload("res://addons/metro/metro_templates.gd").build(str(data.template),data,bool(data.get("phone_peek",false)))
	model=data.duplicate(true)
	frames=[model]
	for entry in data.get("frames",[]):
		if entry is Dictionary:
			var next := model.duplicate()
			next.merge(entry,true)
			frames.append(next)
	current=0
	clock=0
	_configured=true
	if is_node_ready(): _build()
func _ready() -> void:
	focus_mode=FOCUS_ALL
	mouse_default_cursor_shape=CURSOR_POINTING_HAND
	clip_contents=true
	resized.connect(_layout)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	button_down.connect(_down)
	button_up.connect(_up)
	# BaseButton calls the _pressed virtual itself; connecting it again
	# makes selection and reduced-motion tile actions fire twice.
	if _configured: _build()
func _build() -> void:
	if motion: motion.kill()
	_clear_flip()
	for face in faces:
		remove_child(face)
		face.queue_free()
	faces.clear()
	for i in 2:
		var f := Face.new()
		add_child(f)
		faces.append(f)
		f.configure(frames[0])
		f.visible=i==0
	tooltip_text=str(model.get("label",model.get("id","Tile")))
	accessibility_name=tooltip_text
	_layout()
	queue_redraw()
func _layout() -> void:
	if _flipping:
		if motion:motion.kill()
		_clear_flip()
		if faces.size()==2:
			faces[1].hide()
			faces[0].configure(frames[current])
			faces[0].show()
	pivot_offset=size*.5
	for f in faces:
		f.size=size
		f.pivot_offset=size*.5
func _process(dt: float) -> void:
	if held:
		hold+=dt
		if hold>=.60 and not consumed and not reorder_enabled:
			consumed=true
			_request_context()
	if held or reordering or not live or frames.size()<2 or not is_visible_in_tree(): return
	clock+=dt
	if clock>=maxf(1.,float(model.get("interval",5.))):
		advance()
func advance() -> void:
	if faces.size()!=2 or frames.size()<2: return
	if _flipping or (motion and motion.is_running()): return
	clock=0.
	current=(current+1)%frames.size()
	var old := faces[0]
	var next := faces[1]
	next.configure(frames[current])
	for f in faces:
		f.scale=Vector2.ONE
		f.position=Vector2.ZERO
		f.modulate=Color.WHITE
	next.show()
	move_child(next,-1)
	var method: String=str(model.get("animation","peek"))
	motion=create_tween()
	if not reduced_motion:
		match method:
			"flip":
				motion.kill()
				next.hide()
				_flip(old,next)
				faces=[next,old]
				return
			"cycle","fade":
				next.modulate.a=0.
				next.scale=Vector2.ONE*1.035
				motion.tween_property(next,"modulate:a",1.,.45)
				motion.parallel().tween_property(next,"scale",Vector2.ONE,.55)
			_:
				next.position.y=size.y
				motion.tween_property(next,"position:y",0.,.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
				motion.parallel().tween_property(old,"position:y",-size.y,.36)
	motion.tween_callback(old.hide)
	faces=[next,old]
func _clear_flip() -> void:
	if is_instance_valid(_flip_stage):
		remove_child(_flip_stage)
		_flip_stage.queue_free()
	_flip_stage=null
	if _flip_unclipped:
		clip_contents=_flip_restore_clip
		_flip_unclipped=false
		tooltip_text=_flip_restore_tooltip
		queue_redraw()
	_flipping=false
func _flip(old: Control,next: Control) -> void:
	_flipping=true
	var flip_stage:=ColorRect.new()
	_flip_stage=flip_stage
	flip_stage.mouse_filter=MOUSE_FILTER_IGNORE
	var padding:Vector2=Vector2(ceilf(size.x*.70)+4.,ceilf(size.y*.45)+4.)
	flip_stage.position=-padding
	flip_stage.size=size+padding*2.
	flip_stage.z_index=8
	add_child(flip_stage)
	flip_stage.hide()
	var buffers:Array[SubViewport]=[]
	for side in [old,next]:
		var buffer:=SubViewport.new()
		var logical:=Vector2i(ceili(size.x),ceili(size.y)).max(Vector2i(2,2))
		# Only transient active faces carry the extra raster resolution.
		var raster:=clampf(1536./maxf(size.x,size.y),1.,2.)
		buffer.size=Vector2i(ceili(size.x*raster),ceili(size.y*raster)).max(Vector2i(2,2))
		buffer.size_2d_override=logical
		buffer.size_2d_override_stretch=true
		buffer.oversampling_override=raster
		buffer.transparent_bg=true
		buffer.disable_3d=true
		buffer.render_target_update_mode=SubViewport.UPDATE_ONCE
		flip_stage.add_child(buffer)
		var copy:=Face.new()
		copy.size=size
		copy.configure(side.spec)
		buffer.add_child(copy)
		buffers.append(buffer)
	var mat:=ShaderMaterial.new()
	mat.shader=FLIP_PLANE
	mat.set_shader_parameter("plane_size",flip_stage.size)
	mat.set_shader_parameter("rect_xywh",Vector4(padding.x,padding.y,size.x,size.y))
	mat.set_shader_parameter("focal_length",maxf(size.x,size.y)*1.15)
	mat.set_shader_parameter("soft_edges",true)
	mat.set_shader_parameter("exact_projection",true)
	mat.set_shader_parameter("around_x",true)
	mat.set_shader_parameter("axis",padding.y+size.y*.5)
	mat.set_shader_parameter("full_camera",false)
	mat.set_shader_parameter("bitmap",buffers[0].get_texture())
	flip_stage.material=mat
	await RenderingServer.frame_post_draw
	if not is_instance_valid(flip_stage) or flip_stage!=_flip_stage:return
	_flip_restore_clip=clip_contents
	_flip_restore_tooltip=tooltip_text
	tooltip_text=""
	_flip_unclipped=true
	queue_redraw()
	clip_contents=false
	old.hide()
	flip_stage.show()
	motion=create_tween()
	motion.tween_method(func(a:float):mat.set_shader_parameter("angle_degrees",a),0.,-89.95,6./30.).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	motion.tween_callback(func():
		mat.set_shader_parameter("bitmap",buffers[1].get_texture())
		mat.set_shader_parameter("angle_degrees",89.95))
	motion.tween_method(func(a:float):mat.set_shader_parameter("angle_degrees",a),89.95,0.,8./30.).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	motion.tween_callback(func():
		next.show()
		_clear_flip())
func _down() -> void:
	begin_pointer_action(get_local_mouse_position())
func begin_pointer_action(local_point:Vector2) -> void:
	held=true
	hold=0
	consumed=false
	var pt:=((local_point-size*.5)/Vector2(maxf(size.x,1.),maxf(size.y,1.))*2.).clamp(Vector2(-1.,-1.),Vector2.ONE)
	press_tilt=Vector2(pt.y*.13,-pt.x*.13)
	_press_scale(.96)
func _up() -> void:
	held=false
	_press_scale(1.)
func _press_scale(value: float) -> void:
	if touch_motion: touch_motion.kill()
	if reduced_motion: return
	touch_motion=create_tween()
	var elapsed:=.065 if value<1. else .15
	# Immediate 2D offset/foreshortening while the actual two-axis orientation
	# is carried into the projected launch card.
	var shrink:=Vector2(1.-absf(press_tilt.y)*.20,1.-absf(press_tilt.x)*.20) if value<1. else Vector2.ONE
	touch_motion.tween_property(self,"scale",shrink*value,elapsed).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	touch_motion.parallel().tween_property(self,"rotation",press_tilt.y*.11 if value<1. else 0.,elapsed).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
func cancel_pointer_action() -> void:
	consumed=true
	held=false
	_press_scale(1.)
func arm_pointer_reorder(is_armed:bool) -> void:
	pointer_armed=is_armed
	mouse_default_cursor_shape=CURSOR_DRAG if is_armed else CURSOR_POINTING_HAND
	queue_redraw()
	if has_node("Outline"):get_node("Outline").queue_redraw()
func commit_pointer_tap() -> void:
	consumed=false
	_pressed()
func begin_reorder() -> void:
	reordering=true
	cancel_pointer_action()
	mouse_default_cursor_shape=CURSOR_DRAG
	queue_redraw()
func end_reorder() -> void:
	reordering=false
	consumed=true
	mouse_default_cursor_shape=CURSOR_POINTING_HAND
	queue_redraw()
func _pressed() -> void:
	if consumed or reordering: return
	if selection_mode: toggle_selection()
	else: activated.emit(str(model.get("id","")))
func _request_context() -> void:
	if context_on_hold and not selection_mode:context_requested.emit(str(model.get("id","")))
	else:toggle_selection()
func toggle_selection() -> void:
	set_selected(not selected)
	selection_changed.emit(str(model.get("id","")),selected)
func set_selected(v: bool) -> void:
	selected=v
	queue_redraw()
func _gui_input(event: InputEvent) -> void:
	if reorder_enabled and event is InputEventMouseButton and event.device!=InputEvent.DEVICE_ID_EMULATION and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		reorder_mouse.emit(self,get_global_transform()*event.position)
	if reorder_enabled and event is InputEventKey and event.pressed and not event.echo and event.alt_pressed and event.keycode in [KEY_LEFT,KEY_RIGHT]:
		reorder_key.emit(str(model.get("id","")),-1 if event.keycode==KEY_LEFT else 1)
		accept_event()
		return
	if reorder_cross and event is InputEventKey and event.pressed and not event.echo and event.alt_pressed and event.keycode in [KEY_UP,KEY_DOWN]:
		reorder_group_key.emit(str(model.get("id","")),-1 if event.keycode==KEY_UP else 1)
		accept_event()
		return
	if event is InputEventKey and event.keycode in [KEY_ENTER,KEY_KP_ENTER]:
		if event.pressed and not event.echo and not reordering:
			if selection_mode:toggle_selection()
			else:activated.emit(str(model.get("id","")))
		accept_event()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT:
		_request_context()
		accept_event()
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_SPACE and event.ctrl_pressed:
		toggle_selection()
		accept_event()
func _draw() -> void:
	# Draw the outline above child faces using a top-level redraw callback.
	pass
func _notification(what: int) -> void:
	if what==NOTIFICATION_READY:
		draw.connect(_overlay_request)
func _overlay_request() -> void:
	if not has_node("Outline"):
		call_deferred("_add_outline")
	else: get_node("Outline").queue_redraw()
func _add_outline() -> void:
	if has_node("Outline"): return
	var o:=Control.new()
	o.name="Outline"
	o.z_index=2
	o.mouse_filter=MOUSE_FILTER_IGNORE
	add_child(o)
	o.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	o.draw.connect(func():
		if _flip_unclipped:return
		var border:=4. if selected or reordering or pointer_armed else 2.
		if selected or reordering or pointer_armed or has_focus() or is_hovered():
			o.draw_rect(Rect2(Vector2.ONE*border*.5,size-Vector2.ONE*border),Color.WHITE,false,border)
		if pointer_armed and not reordering:
			# Six dots read as a movable handle without replacing the content.
			o.draw_rect(Rect2(6.,6.,25.,20.),Color(0.,0.,0.,.66))
			for row in 2:
				for column in 3:o.draw_circle(Vector2(12.+6.*column,13.+6.*row),1.45,Color.WHITE)
		if selected:
			o.draw_colored_polygon(PackedVector2Array([Vector2(size.x-36,0),Vector2(size.x,0),Vector2(size.x,36)]),Color.WHITE)
			o.draw_polyline(PackedVector2Array([Vector2(size.x-20,10),Vector2(size.x-16,14),Vector2(size.x-8,5)]),Color("#173641"),2.5,true)
	)

