extends Control
## A small in-app keyboard for the demo. It does not pretend to be a system IME.
const T=preload("res://addons/metro/metro_tokens.gd")
var target:Control
var draft:=""
var panel:=PanelContainer.new()
var preview:Label
var initial:Button
var shift:=false
var alphabet:Array[Button]=[]
var masked:=false
var input_scope:Node
var former_mode:int
var suspended:=false

func open_for(field:Control,examples:Array[String],scope:Node)->void:
	input_scope=scope
	if is_instance_valid(scope):
		former_mode=scope.process_mode
		scope.process_mode=Node.PROCESS_MODE_DISABLED
		suspended=true
	target=field
	draft=field.text
	masked=field is LineEdit and field.secret
	name="ControllerTextPad"
	z_index=185
	mouse_filter=MOUSE_FILTER_STOP
	mouse_force_pass_scroll_events=false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim:=ColorRect.new()
	dim.color=Color(0.,0.,0.,.73)
	dim.mouse_filter=MOUSE_FILTER_IGNORE
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center:=CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.add_child(panel)
	var bg:=StyleBoxFlat.new()
	bg.bg_color=Color("#152831")
	for s in [SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM,SIDE_LEFT]:bg.set_content_margin(s,13.)
	panel.add_theme_stylebox_override("panel",bg)
	panel.theme=T.theme_for(false,Color("#007a83"))
	var stack:=VBoxContainer.new()
	stack.add_theme_constant_override("separation",8)
	panel.add_child(stack)
	stack.add_child(T.label("手柄输入",23,Color.WHITE,true))
	preview=T.label("",18,Color.WHITE)
	preview.custom_minimum_size.x=minf(get_viewport_rect().size.x-64.,380.)
	preview.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	preview.clip_text=true
	stack.add_child(preview)
	if not examples.is_empty():
		var presets:=HFlowContainer.new()
		stack.add_child(presets)
		for phrase in examples:_button(presets,phrase,func():draft=phrase;_update_preview())
	var keys:=GridContainer.new()
	keys.columns=8 if get_viewport_rect().size.x<430. else 10
	keys.add_theme_constant_override("h_separation",3)
	keys.add_theme_constant_override("v_separation",3)
	stack.add_child(keys)
	for glyph in "abcdefghijklmnopqrstuvwxyz0123456789":
		var b:=_button(keys,glyph,func():_append(glyph.to_upper() if shift else glyph))
		b.custom_minimum_size=Vector2(29.,29.)
		alphabet.append(b)
		if not initial:initial=b
	var footer:=HFlowContainer.new()
	stack.add_child(footer)
	_button(footer,"大小写",_toggle_shift)
	_button(footer,"空格",func():_append(" "))
	if field is TextEdit:_button(footer,"换行",func():_append("\n"))
	_button(footer,"删字",erase)
	_button(footer,"取消",func():close(false))
	_button(footer,"完成",func():close(true))
	_update_preview()
	if is_instance_valid(initial):initial.grab_focus()

func _button(parent:Control,label:String,operation:Callable)->Button:
	var b:=Button.new()
	b.text=label
	b.add_theme_font_override("font",T.for_text(label))
	b.add_theme_font_size_override("font_size",15)
	b.pressed.connect(operation)
	parent.add_child(b)
	return b

func _toggle_shift()->void:
	shift=not shift
	for b in alphabet:b.text=b.text.to_upper() if shift else b.text.to_lower()

func _append(added:String)->void:
	if draft.length()<512:draft+=added
	_update_preview()

func erase()->void:
	if not draft.is_empty():draft=draft.left(draft.length()-1)
	_update_preview()

func _update_preview()->void:
	var text:="•".repeat(draft.length()) if masked else draft.replace("\n","↵")
	preview.text=text.right(42) if not text.is_empty() else "（无内容）"

func close(apply:=false)->void:
	hide()
	_restore()
	if is_instance_valid(target) and target.is_inside_tree():
		if apply and target.text!=draft:
			target.text=draft
			if target is LineEdit:target.text_changed.emit(draft)
			elif target is TextEdit:target.text_changed.emit()
		target.grab_focus()
	queue_free()

func _restore()->void:
	if suspended and is_instance_valid(input_scope):input_scope.process_mode=former_mode
	suspended=false

func _exit_tree()->void:
	_restore()