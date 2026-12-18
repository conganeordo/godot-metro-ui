extends ColorRect
## Classic modal message surface. Existing present(), close() and chosen stay stable.
const T=preload("res://addons/metro/metro_tokens.gd")
const Palette=preload("res://addons/metro/internal/notice_style.gd")

signal chosen(id:String)

## "desktop": Windows 8-style center band. "phone": WP-style top sheet.
## "auto" adapts to the viewport width if the host doesn't declare its shell.
var presentation:="auto"
## -1 follows the current UI theme; 0 dark; 1 light.
var light_theme:=-1
var accent:=T.ACCENT
var default_id:=""
var cancel_id:="cancel"
var dismiss_on_outside:=false
## Optional route subtree whose background input/process should pause while modal.
var input_scope:Node
## Optional local imitation of the phone's system Back. Never forwards a click.
var back_target:Control

var panel:=Panel.new()
var message_scroll:=ScrollContainer.new()
var action_scroll:=ScrollContainer.new()
var title_label:Label
var body_label:Label
var buttons:Array[Button]=[]
var return_to:Control
var amount:=0.
var tween:Tween
var less:=false
var closing:=false
var paper:=Color.BLACK
var content_height:=0.

var _message:=Control.new()
var _actions:=Control.new()
var _phone:=false
var _day:=false
var _baseline_y:=0.
var _default:Button
var _scope_previous:int
var _scope_captured:=false
var _pointer_cancel:=false
var _presented:=false

func present(heading:String,body:String,choices:Array,reduced:=false)->void:
	if _presented:return
	_presented=true
	less=reduced
	var viewport:=get_viewport()
	return_to=viewport.gui_get_focus_owner()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=MOUSE_FILTER_STOP
	mouse_force_pass_scroll_events=false
	z_index=120
	accessibility_name=heading if not heading.is_empty() else body
	accessibility_description=body if not heading.is_empty() else ""
	_day=light_theme==1 if light_theme>=0 else get_theme_color("font_color","Button").get_luminance()<.55
	var viewport_width:=viewport.get_visible_rect().size.x
	_phone=presentation=="phone" or (presentation=="auto" and viewport_width<=500.)
	add_child(panel)
	panel.name="NoticeSurface"
	panel.mouse_filter=MOUSE_FILTER_STOP
	panel.mouse_force_pass_scroll_events=false
	paper=Palette.paper(_day,_phone)
	panel.add_theme_stylebox_override("panel",Palette.block(paper))
	_setup_scroll(message_scroll,"NoticeMessageScroll",_message)
	_setup_scroll(action_scroll,"NoticeActions",_actions)
	var ink:=Palette.ink(_day)
	title_label=T.label(heading,25 if _phone else 33,ink,not _phone)
	title_label.name="NoticeTitle"
	body_label=T.label(body,17 if _phone else 18,Palette.body_ink(_day))
	body_label.name="NoticeBody"
	for label in [title_label,body_label]:
		label.mouse_filter=MOUSE_FILTER_IGNORE
		label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_constant_override("line_spacing",3)
		_message.add_child(label)
		label.visible=not label.text.is_empty()
	_build_actions(choices)
	if is_instance_valid(input_scope) and not input_scope.is_ancestor_of(self) and input_scope!=self:
		_scope_previous=input_scope.process_mode
		input_scope.process_mode=Node.PROCESS_MODE_DISABLED
		_scope_captured=true
	resized.connect(_layout)
	_layout()
	_seek(1. if less else .12)
	if is_instance_valid(_default):_default.grab_focus()
	if not less:
		await RenderingServer.frame_post_draw
		if closing or not is_inside_tree():return
		tween=create_tween()
		tween.tween_method(_seek,amount,1.,.175 if _phone else .155).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _setup_scroll(scroll:ScrollContainer,node_name:String,content:Control)->void:
	scroll.name=node_name
	scroll.mouse_filter=MOUSE_FILTER_STOP
	scroll.mouse_force_pass_scroll_events=false
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus=true
	panel.add_child(scroll)
	content.mouse_filter=MOUSE_FILTER_IGNORE
	scroll.add_child(content)

func _build_actions(choices:Array)->void:
	for entry in choices if not choices.is_empty() else [{"id":"ok","label":tr("OK")}]:
		var b:=Button.new()
		var id:=str(entry.get("id",""))
		b.text=str(entry.get("label",id))
		b.name=("NoticeAction_"+id).validate_node_name()
		b.set_meta("metro_action",id)
		b.tooltip_text=b.text
		b.accessibility_name=b.text
		b.disabled=bool(entry.get("disabled",false))
		b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		b.add_theme_font_override("font",T.for_text(b.text))
		b.add_theme_font_size_override("font_size",16 if _phone else 17)
		b.pressed.connect(func():close(id))
		_actions.add_child(b)
		buttons.append(b)
		if not b.disabled and (not is_instance_valid(_default) or id==default_id):_default=b
	for b in buttons:Palette.command(b,_day,_phone,b==_default,accent)

func _text_height(label:Label,measure_width:float)->float:
	if label.text.is_empty():return 0.
	var font:=label.get_theme_font("font")
	var points:=label.get_theme_font_size("font_size")
	var h:=font.get_multiline_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,maxf(8.,measure_width),points,-1,TextServer.BREAK_MANDATORY|TextServer.BREAK_WORD_BOUND|TextServer.BREAK_ADAPTIVE).y
	return ceilf(h+4.)+floorf(h/maxf(1.,font.get_height(points)))*3.

func _text_layout(width:float,layout:=false)->float:
	var head_h:=_text_height(title_label,width)
	var body_h:=_text_height(body_label,width)
	var gap:=9. if head_h>0. and body_h>0. else 0.
	if layout:
		title_label.position=Vector2.ZERO
		title_label.size=Vector2(width,head_h)
		body_label.position=Vector2(0.,head_h+gap)
		body_label.size=Vector2(width,body_h)
		_message.custom_minimum_size=Vector2(width,head_h+gap+body_h)
	return head_h+gap+body_h

func _action_layout(width:float,layout:=false)->float:
	var gap:=10. if _phone else 12.
	var height:=44.
	var preferred:=0.
	for b in buttons:
		preferred=maxf(preferred,minf(width,b.get_theme_font("font").get_string_size(b.text,HORIZONTAL_ALIGNMENT_LEFT,-1.,b.get_theme_font_size("font_size")).x+29.))
	var columns:=mini(buttons.size(),2 if _phone else 3)
	while columns>1 and (width-gap*(columns-1))/columns<maxf(83.,preferred):columns-=1
	columns=maxi(1,columns)
	var cell:=floorf((width-gap*(columns-1))/columns)
	if not _phone:cell=minf(cell,maxf(126.,preferred))
	var rows:=ceili(float(buttons.size())/columns)
	if layout:
		for i in buttons.size():
			var row:=floori(float(i)/columns)
			var row_len:=mini(columns,buttons.size()-row*columns)
			var start:=0. if _phone else width-row_len*cell-(row_len-1)*gap
			buttons[i].position=Vector2(start+(i%columns)*(cell+gap),row*(height+gap))
			buttons[i].size=Vector2(cell,height)
		_actions.custom_minimum_size=Vector2(width,rows*height+maxi(0,rows-1)*gap)
	return rows*height+maxi(0,rows-1)*gap

func _layout()->void:
	if not is_instance_valid(title_label) or size.x<1. or size.y<1.:return
	var gutter:=minf(20. if _phone else 34.,size.x*.08)
	var inner:=minf(size.x-2.*gutter,580. if _phone else 640.)
	var x:=floorf((size.x-inner)*.5)
	var top:=20. if _phone else 26.
	var bottom:=21. if _phone else 26.
	var gap:=19. if _phone else 22.
	var height_limit:=maxf(96.,size.y-(56. if _phone else 38.))
	var actions:=_action_layout(inner)
	var action_cap:=minf(actions,maxf(44.,height_limit*.44))
	var action_width:=inner-(16. if actions>action_cap else 0.)
	_action_layout(action_width,true)
	var message_cap:=maxf(36.,height_limit-top-bottom-gap-action_cap)
	var text_h:=_text_layout(inner)
	var message_width:=inner-(16. if text_h>message_cap else 0.)
	content_height=_text_layout(message_width,true)
	var message_h:=minf(content_height,message_cap)
	if message_h==0.:gap=0.
	var total:=top+message_h+gap+action_cap+bottom
	panel.size=Vector2(size.x,total)
	_baseline_y=0. if _phone else floorf((size.y-total)*.5)
	message_scroll.visible=message_h>0.
	message_scroll.position=Vector2(x,top)
	message_scroll.size=Vector2(inner,message_h)
	action_scroll.position=Vector2(x,top+message_h+gap)
	action_scroll.size=Vector2(inner,action_cap)
	_seek(amount)

func _seek(v:float)->void:
	amount=v
	var shade:=.53 if _phone else .57
	if _day:shade=.47 if _phone else .50
	color=Color(0,0,0,shade*v)
	panel.modulate.a=v
	panel.position=Vector2(0.,_baseline_y- (28. if _phone else 7.)*(1.-v))

func close(id:String="")->void:
	if closing:return
	closing=true
	if id.is_empty():id=cancel_id
	if tween:tween.kill()
	if less:
		_finish(id)
	else:
		tween=create_tween()
		tween.tween_method(_seek,amount,0.,.13*maxf(.3,amount)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tween.finished.connect(func():_finish(id))

func _release_background()->void:
	if _scope_captured and is_instance_valid(input_scope):input_scope.process_mode=_scope_previous
	_scope_captured=false

func _finish(id:String)->void:
	set_process_input(false)
	hide()
	_release_background()
	if is_instance_valid(return_to) and return_to.is_inside_tree() and return_to.is_visible_in_tree():return_to.grab_focus()
	chosen.emit(id)
	queue_free()

func _exit_tree()->void:
	_release_background()

func _gui_input(e:InputEvent)->void:
	if (e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT) or e is InputEventScreenTouch:
		var point:Vector2=get_global_transform()*e.position
		var is_back:=_phone and is_instance_valid(back_target) and back_target.get_global_rect().has_point(point)
		var outside:=not panel.get_global_rect().has_point(point)
		if e.pressed:_pointer_cancel=is_back or (outside and dismiss_on_outside)
		else:
			if not e.canceled and _pointer_cancel and (is_back or (outside and dismiss_on_outside)):close()
			_pointer_cancel=false
		accept_event()

func allows_keyboard(e:InputEvent)->bool:
	return e.is_action("ui_cancel") or (e is InputEventKey and e.keycode in [KEY_TAB,KEY_LEFT,KEY_RIGHT,KEY_ENTER,KEY_KP_ENTER,KEY_PAGEUP,KEY_PAGEDOWN])

func _input(e:InputEvent)->void:
	take_modal_key(e)

## Shells with a SubViewport may dispatch a key here before their own Back.
func take_modal_key(e:InputEvent)->void:
	if not is_visible_in_tree() or not allows_keyboard(e):return
	# Consume before callbacks: a reduced-motion action can replace the page
	# immediately. Mark the outer window too so Escape cannot also navigate Back.
	get_viewport().set_input_as_handled()
	get_window().set_input_as_handled()
	if closing or not e.is_pressed() or e.is_echo():return
	if e.is_action_pressed("ui_cancel"):
		close()
		return
	if not e is InputEventKey:return
	var available:=buttons.filter(func(b:Button):return not b.disabled)
	var current:=get_viewport().gui_get_focus_owner()
	match e.keycode:
		KEY_TAB,KEY_LEFT,KEY_RIGHT:
			if available.is_empty():return
			var i:=available.find(current)
			var delta:=-1 if e.shift_pressed or e.keycode==KEY_LEFT else 1
			var next:Button=available[posmod(i+delta,available.size())]
			next.grab_focus()
		KEY_ENTER,KEY_KP_ENTER:
			var selected:Button=current if available.has(current) else _default
			if is_instance_valid(selected):close(str(selected.get_meta("metro_action")))
		KEY_PAGEUP,KEY_PAGEDOWN:
			var direction:=1 if e.keycode==KEY_PAGEDOWN else -1
			message_scroll.scroll_vertical+=direction*roundi(message_scroll.size.y*.78)

func _notification(what:int)->void:
	if what==NOTIFICATION_WM_GO_BACK_REQUEST and _presented and is_visible_in_tree():close()
