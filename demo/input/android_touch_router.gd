extends Node
## Android only: reserve one touch gesture before issuing any button press.
## Native gesture widgets (tile board, Panorama, gallery) keep raw touch indices.
const Motion=preload("res://addons/metro/internal/touch_scroll.gd")
const Tokens=preload("res://addons/metro/metro_tokens.gd")
const Choice=preload("res://addons/metro/metro_choice.gd")
const Pan=preload("res://addons/metro/metro_panorama.gd")
const Pivot=preload("res://addons/metro/metro_pivot.gd")
const Ink=preload("res://addons/metro/metro_ink.gd")
const COMPAT_POINTER:=81
var host:Control
var target_view:Viewport
var scope:Control
var hit:Control
var sideways:Control
var gallery_candidate:Control
var down_time:=0
var mode:="idle"
var pointer:=-1
var start:=Vector2.ZERO
var previous:=Vector2.ZERO
var so_far:=Vector2.ZERO
var axis:=-1
var points:Dictionary={}
var bars:Array[Range]=[]
var motion:=Motion.new()
var gliding:=false
var stop_tap:=false
var old_mouse_emulation:=true
var pressing:=false
var held_reveal:Button
var feedback:Control
var _dispatch:=false

func attach(shell:Control)->void:
	host=shell
	old_mouse_emulation=Input.emulate_mouse_from_touch
	Input.emulate_mouse_from_touch=false
	get_window().focus_exited.connect(cancel)
	get_window().size_changed.connect(cancel)

func _notification(what:int)->void:
	if what==NOTIFICATION_APPLICATION_PAUSED and is_instance_valid(host):cancel()

func _exit_tree()->void:
	if is_instance_valid(host):Input.emulate_mouse_from_touch=old_mouse_emulation

func tune(root:Node)->void:
	if root is Control:
		if (root is Button and not str(root.name).begins_with("Bar_")) or root is LineEdit or root is Slider:
			root.custom_minimum_size.y=maxf(44.,root.custom_minimum_size.y)
		if root.get_script()==Choice:root.row_height=44.
		if root is ItemList:root.add_theme_constant_override("v_separation",22)
		if root.has_meta("metro_grid"):
			return
	for child in root.get_children():tune(child)

func _input(e:InputEvent)->void:
	if _dispatch or not is_instance_valid(host) or not is_instance_valid(host.frame):return
	if e is InputEventMouseButton and e.device!=InputEvent.DEVICE_ID_EMULATION:
		if e.pressed:cancel()
		return
	if not (e is InputEventScreenTouch or e is InputEventScreenDrag):return
	if e.device==InputEvent.DEVICE_ID_EMULATION:return

	if e is InputEventScreenTouch:
		if e.pressed:_down(e)
		else:_up(e)
	else:_drag(e)
	get_viewport().set_input_as_handled()

func _point(window_pos:Vector2)->Vector2:
	return host.frame.get_global_transform_with_canvas().affine_inverse()*window_pos if target_view==host.frame.canvas else window_pos

func _down(e:InputEventScreenTouch)->void:
	if pointer>=0:
		if points.has(e.index):return
		if mode=="wait" and is_instance_valid(gallery_candidate):
			mode="gallery"
			_deliver_start()
		if mode=="gallery" and points.size()<2:
			points[e.index]=_point(e.position)
			_raw(e)
		return
	var was_gliding:=gliding
	cancel()
	stop_tap=was_gliding
	target_view=get_viewport() if host.android_ui.is_open() else host.frame.canvas
	if target_view==host.frame.canvas and (not host.frame.visible or host.frame.busy):return
	start=_point(e.position)
	previous=start
	scope=_scope()
	if not is_instance_valid(scope):return
	pointer=e.index
	points[pointer]=start
	down_time=Time.get_ticks_msec()
	hit=_pick(scope,start)

	if is_instance_valid(host.previous_photo) and scope==host.bg and _contains(host.previous_photo.stage,start):
		gallery_candidate=host.previous_photo
		if gallery_candidate.zoom>1.02 or e.double_tap:
			mode="gallery"
			_raw(e)
			return
	var board:Control=host.phone_board if host.page=="phone" else host.board
	if target_view==host.frame.canvas and scope==host.bg and _contains(board,start):
		mode="board"
		# Resolve the real, displaced tile before snapping home. The board stores
		# its original hit rectangle, so this touch can complete without retapping.
		_raw(e)
		host.finish_android_full_entry()
		return
	host.finish_android_full_entry()
	sideways=_ancestor(hit,Pan)
	if not is_instance_valid(sideways):sideways=_ancestor(hit,Pivot)
	mode="wait"
	if is_instance_valid(hit) and hit.get_script()==Ink:
		mode="capture"
		_mouse_button(start,true)
		pressing=true
	elif hit is BaseButton and not hit.disabled:
		_feedback_show(hit)

func _drag(e:InputEventScreenDrag)->void:
	if not points.has(e.index):return
	var p:=_point(e.position)
	points[e.index]=p
	if mode in ["board","gallery","panorama"]:
		_raw(e)
		return
	if e.index!=pointer:return
	if not is_instance_valid(scope) or not scope.is_visible_in_tree():
		cancel()
		return
	var delta:=p-previous
	previous=p
	so_far=p-start
	if mode=="capture":
		_mouse_motion(p,delta)
		return
	if mode=="reveal":
		if so_far.length()<Motion.SLOP:return
		_release_reveal()
		mode="wait"
	if mode=="wait":
		axis=Motion.axis_for(so_far)
		if axis<0:return
		_feedback_clear()
		if hit is Slider and axis==(1 if hit is VSlider else 0):
			mode="capture"
			_mouse_button(start,true)
			pressing=true
			_mouse_motion(p,so_far)
			return
		if axis==0 and is_instance_valid(gallery_candidate):
			mode="gallery"
			_deliver_start()
			_raw(e)
			return
		if axis==0 and is_instance_valid(sideways):
			if sideways.get_script()==Pan:
				mode="panorama"
				_deliver_start()
				_raw(e)
			else:mode="pivot"
			return
		mode="scroll"
		bars=Motion.chain(hit if is_instance_valid(hit) else scope,scope,axis)
		# Consume the slop and file the first definite drag sample, not a jump.
		delta=Vector2.ZERO
	if mode=="scroll":
		var value:float=-delta[axis]
		Motion.move(bars,value)
		motion.measure(value)

func _up(e:InputEventScreenTouch)->void:
	if not points.has(e.index):return
	var p:=_point(e.position)
	points.erase(e.index)
	if mode in ["board","gallery","panorama"]:
		_raw(e)
		if e.canceled:
			cancel()
			return
		if not points.is_empty():
			pointer=int(points.keys()[0])
			return
	else:
		if e.index!=pointer:return
		_feedback_clear()
		if mode=="capture":
			_mouse_button(p,false,e.canceled)
			pressing=false
		elif mode=="reveal":_release_reveal()
		elif not e.canceled:
			if mode=="wait" and not stop_tap and p.distance_to(start)<Motion.SLOP*1.5 and is_instance_valid(scope) and scope.is_visible_in_tree():
				# Standard Godot buttons natively accept touch. Only legacy
				# mouse-only controls receive the local compatibility pointer.
				if scope==host.appbar and host.appbar.expanded and not _contains(scope,start):
					host.appbar.set_expanded(false)
				elif hit is BaseButton and not hit.disabled:
					_deliver_start()
					var release:=InputEventScreenTouch.new()
					release.index=pointer
					release.position=start
					_push(release)
				else:
					_mouse_button(start,true)
					_mouse_button(start,false)
			elif mode=="pivot" and is_instance_valid(sideways) and absf(p.x-start.x)>42.:
				sideways.select(posmod(sideways.current+(1 if p.x<start.x else -1),sideways.pages.size()))
			elif mode=="scroll":
				if bars.is_empty() and axis==1 and p.y-start.y<-32. and _contains(host.appbar,start) and not host.appbar.expanded:
					host.appbar.set_expanded(true)
				elif not bars.is_empty() and not host.reduced:gliding=motion.can_glide()
	pointer=-1
	mode="idle"
	if not gliding:
		motion.reset()
		bars.clear()

func _process(dt:float)->void:
	if mode=="wait" and is_instance_valid(hit) and str(hit.name)=="PasswordReveal" and Time.get_ticks_msec()-down_time>220:
		_feedback_clear()
		mode="reveal"
		held_reveal=hit
		held_reveal.button_down.emit()
	if gliding:
		if not is_instance_valid(scope) or not scope.is_visible_in_tree() or host.frame.busy or not motion.glide(bars,dt):
			motion.reset()
			bars.clear()
			gliding=false

func _release_reveal()->void:
	if is_instance_valid(held_reveal):held_reveal.button_up.emit()
	held_reveal=null

func cancel()->void:
	_feedback_clear()
	_release_reveal()
	if pressing and is_instance_valid(target_view):_mouse_button(previous,false,true)
	pressing=false
	if mode in ["board","gallery","panorama"] and is_instance_valid(target_view):
		for index in points:
			var e:=InputEventScreenTouch.new()
			e.index=index
			e.position=points[index]
			e.canceled=true
			_push(e)
	points.clear()
	gallery_candidate=null
	pointer=-1
	mode="idle"
	motion.reset()
	bars.clear()
	gliding=false

func _push(e:InputEvent)->void:
	if not is_instance_valid(target_view):return
	_dispatch=true
	target_view.push_input(e,true)
	_dispatch=false

func _deliver_start()->void:
	var begin:=InputEventScreenTouch.new()
	begin.index=pointer
	begin.position=start
	begin.pressed=true
	_push(begin)

func _raw(e:InputEvent)->void:
	var mapped:=e.duplicate() as InputEvent
	mapped.position=_point(e.position)
	_push(mapped)

func _mouse_button(position:Vector2,down:bool,canceled:=false)->void:
	if down and is_instance_valid(target_view):_mouse_motion(position,Vector2.ZERO,false)
	var e:=InputEventMouseButton.new()
	e.device=COMPAT_POINTER
	e.position=position
	e.global_position=position
	e.button_index=MOUSE_BUTTON_LEFT
	e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
	e.pressed=down
	e.canceled=canceled
	_push(e)

func _mouse_motion(position:Vector2,delta:Vector2,down:=true)->void:
	var e:=InputEventMouseMotion.new()
	e.device=COMPAT_POINTER
	e.position=position
	e.global_position=position
	e.relative=delta
	e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
	_push(e)

func _feedback_show(button:Control)->void:
	var paper:=Panel.new()
	paper.name="TouchFeedback"
	paper.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var ink:=Color.BLACK if host.day else Color.WHITE
	paper.add_theme_stylebox_override("panel",Tokens.box(Color(ink,.10),Color(ink,.32),1))
	button.add_child(paper)
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	feedback=paper

func _feedback_clear()->void:
	if is_instance_valid(feedback):
		feedback.hide()
		feedback.queue_free()
	feedback=null

func _scope()->Control:
	if target_view==get_viewport():return host.android_ui.picker
	if is_instance_valid(host.dialog) and host.dialog.visible:return host.dialog
	if is_instance_valid(host.controller) and is_instance_valid(host.controller.text_pad) and host.controller.text_pad.visible:return host.controller.text_pad
	var menu:Control=host.context_menu
	if host.page=="phone" and is_instance_valid(host.bg):
		var phone:Control=host.bg.get_node_or_null("PhoneStart")
		if is_instance_valid(phone) and is_instance_valid(phone.menu):menu=phone.menu
	if is_instance_valid(menu) and menu.visible:return menu
	if is_instance_valid(host.appbar) and host.appbar.expanded:return host.appbar
	if is_instance_valid(host.bg):
		for option in host.bg.find_children("*","Button",true,false):
			if option.get_script()==Choice and option.expanded:return option.panel
	return host.bg

func _contains(node:Control,p:Vector2)->bool:
	if not is_instance_valid(node) or not node.is_visible_in_tree() or not node.get_global_rect().has_point(p):return false
	if node.top_level:return true
	var parent:=node.get_parent()
	while parent is Control:
		if parent.clip_contents and not parent.get_global_rect().has_point(p):return false
		if parent.top_level:break
		parent=parent.get_parent()
	return true

func _pick(root:Control,p:Vector2)->Control:
	if not is_instance_valid(root) or not root.is_visible_in_tree() or root.mouse_behavior_recursive==Control.MOUSE_BEHAVIOR_DISABLED:return null
	if root.clip_contents and not root.get_global_rect().has_point(p):return null
	for i in range(root.get_child_count()-1,-1,-1):
		var child:=root.get_child(i) as Control
		if not child:continue
		var found:=_pick(child,p)
		if is_instance_valid(found):return found
	if root.mouse_filter!=Control.MOUSE_FILTER_IGNORE and root.get_global_rect().has_point(p):return root
	return null

func _ancestor(node:Node,script:GDScript)->Control:
	while node is Control:
		if node.get_script()==script:return node
		if node==scope:break
		node=node.get_parent()
	return null
