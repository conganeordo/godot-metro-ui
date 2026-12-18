extends Node
## Adapts the reusable action reader to the demo's actual scene controls.
const Spatial=preload("res://addons/metro/internal/spatial_focus.gd")
const Gamepad=preload("res://addons/metro/metro_gamepad.gd")
const Hud=preload("res://demo/input/controller_hud.gd")
const TextPad=preload("res://demo/input/controller_text_pad.gd")
const Choice=preload("res://addons/metro/metro_choice.gd")
const Tile=preload("res://addons/metro/metro_tile.gd")
var host:Control
var pad:Node
var hud:Control
var text_pad:Control
var held_reveal:Button
var remembered:Dictionary={}
var event_count:=0

func connect_host(app:Control)->void:
	host=app
	pad=Gamepad.new()
	pad.name="MetroGamepad"
	if OS.get_environment("METRO_GAMEPAD_SELFTEST")=="1":pad.fixture_device=6
	elif host.cap_mode:pad.enabled=false
	add_child(pad)
	pad.moved.connect(_move)
	pad.command.connect(_command)
	pad.command_released.connect(func(action:StringName):if action==&"accept":_release_reveal())
	pad.mode_changed.connect(func(active:bool):
		hud.visible=active
		if not active:_release_reveal())
	hud=Hud.new()
	hud.name="ControllerHUD"
	host.frame.surface.add_child(hud)
	hud.hide()
	host.frame.transitioned.connect(func():_settled.call_deferred())
	Input.joy_connection_changed.connect(func(_index:int,connected:bool):
		if not connected and is_instance_valid(text_pad):text_pad.close(false))

func _process(_delta:float)->void:
	if not is_instance_valid(host) or not is_instance_valid(pad):return
	if is_instance_valid(held_reveal) and (not pad.held_buttons.has("metro_pad_accept") or _owner()!=held_reveal):_release_reveal()
	if not pad.active:return
	var owner:=_owner()
	if host.frame.busy or not Spatial.usable(owner):
		hud.update_tip(Rect2(),_hint(null),_hud_rail())
		return
	if _scope()==host.bg:_remember(owner)
	hud.update_tip(Spatial.clipped_rect(owner),_hint(owner),_hud_rail())

func _hud_rail()->Rect2:
	if not is_instance_valid(host.bg) or host.frame.busy:return Rect2()
	if host.page=="phone":
		var gap:=host.bg.find_child("PhoneHintsSlot",true,false) as Control
		if is_instance_valid(gap):return gap.get_global_rect()
	elif is_instance_valid(host.appbar) and host.appbar.actions.get_child_count()>=2:
		var spacer:Control=host.appbar.actions.get_child(host.appbar.actions.get_child_count()-2)
		return spacer.get_global_rect()
	return Rect2()

func _owner()->Control:
	return host.frame.canvas.gui_get_focus_owner()

func _hint(owner:Control)->String:
	var a:=Gamepad.caption("accept")
	var b:=Gamepad.caption("back")
	var x:=Gamepad.caption("context")
	var y:=Gamepad.caption("menu")
	var bumpers:=Gamepad.caption("previous")+"/"+Gamepad.caption("next")
	if is_instance_valid(text_pad) and text_pad.visible:return "%s 选键  %s 取消  %s 删字  %s 完成"%[a,b,x,y]
	if _scope()!=host.bg:return "%s 确认  ·  %s 返回"%[a,b]
	if owner is LineEdit or owner is TextEdit:return "%s 输入  ·  %s 返回  ·  %s 更多"%[a,b,y]
	if is_instance_valid(host.previous_photo):return "%s 翻图  ·  %s 缩放  ·  %s 返回"%[bumpers,x,b]
	if is_instance_valid(owner) and owner.name=="PasswordReveal":return "%s 按住查看  ·  %s 返回"%[a,b]
	if owner is HSlider:return "← → 调整  ·  %s 返回  ·  %s 切页"%[b,bumpers]
	var more:="全部页面" if host.page=="phone" else "更多"
	if owner is Tile and host.page in ["start","phone"]:
		var context:="版本" if str(owner.model.get("id",""))=="launch_demo" else "选项"
		return "%s 确认  %s 返回  %s %s  %s %s"%[a,b,x,context,y,more]
	return "%s 确认  %s 返回  %s %s"%[a,b,y,more]

func _scope()->Control:
	if not is_instance_valid(host.bg):return null
	if is_instance_valid(text_pad) and text_pad.visible:return text_pad
	if is_instance_valid(host.dialog) and host.dialog.visible:return host.dialog
	if host.page=="phone":
		var mobile:=host.bg.get_node_or_null("PhoneStart") as Control
		if is_instance_valid(mobile) and is_instance_valid(mobile.menu) and mobile.menu.visible:return mobile.menu
	if is_instance_valid(host.context_menu) and host.context_menu.visible:return host.context_menu
	var option:=_choice()
	if is_instance_valid(option):return option.panel
	if is_instance_valid(host.appbar) and host.appbar.expanded:return host.appbar.menu
	return host.bg

func _choice()->Control:
	if not is_instance_valid(host.bg):return null
	for node in host.bg.find_children("*","Button",true,false):
		if node.get_script()==Choice and node.expanded and node.is_visible_in_tree():return node
	return null

func _remember(owner:Control)->void:
	if not Spatial.usable(owner) or not host.bg.is_ancestor_of(owner):return
	remembered[_route_key()]={"name":str(owner.name),"path":host.bg.get_path_to(owner),"point":owner.get_global_rect().get_center()}

func _route_key()->String:
	return "picture" if host.page.begins_with("picture_") else str(host.page)

func _settled()->void:
	if pad.active and not host.frame.busy and _scope()==host.bg:_ensure_focus()

func _ensure_focus()->Control:
	var scope:=_scope()
	var owner:=_owner()
	if Spatial.usable(owner) and is_instance_valid(scope) and scope.is_ancestor_of(owner):return owner
	var options:=Spatial.points(scope)
	if options.is_empty():return null
	var pick:Control
	if scope==host.bg:
		var saved:Dictionary=remembered.get(_route_key(),{})
		if saved.has("path"):
			var match_path:=scope.get_node_or_null(saved.path) as Control
			if Spatial.usable(match_path):pick=match_path
			if not is_instance_valid(pick) and not str(saved.name).begins_with("@"):
				var match_name:=scope.find_child(saved.name,true,false) as Control
				if Spatial.usable(match_name):pick=match_name
		if not is_instance_valid(pick):
			var active_board:Control=host.phone_board if host.page=="phone" else host.board
			var content:Control=active_board if is_instance_valid(active_board) else host.scroll
			var inside:=Spatial.points(content)
			if not inside.is_empty():pick=inside[0]
	if not is_instance_valid(pick):pick=options[0]
	_focus(pick)
	return pick

func _focus(pick:Control)->void:
	pick.grab_focus()
	Spatial.reveal(pick)
	if _scope()==host.bg:_remember(pick)

func _move(direction:Vector2i)->void:
	if is_instance_valid(host.android_ui) and host.android_ui.is_open():
		host.android_ui.move_focus(direction)
		return
	event_count+=1
	if host.frame.busy:return
	var prior:=_owner()
	var scope:=_scope()
	var current:=_ensure_focus()
	if not is_instance_valid(current) or prior!=current:return
	var option:=_choice()
	if is_instance_valid(option) and scope==option.panel:
		if direction.y!=0:_key(KEY_DOWN if direction.y>0 else KEY_UP)
		return
	if scope==host.dialog:
		if direction.y!=0:
			var button:=Spatial.adjacent(current,Spatial.points(scope),direction)
			if is_instance_valid(button):_focus(button)
			else:_key(KEY_PAGEUP if direction.y<0 else KEY_PAGEDOWN)
		else:_key(KEY_LEFT if direction.x<0 else KEY_RIGHT)
		return
	if current is HSlider and direction.x!=0:
		current.value+=direction.x*(current.step if current.step>0. else (current.max_value-current.min_value)/20.)
		return
	if current is ItemList and direction.y!=0 and current.item_count>0:
		var selected:PackedInt32Array=current.get_selected_items()
		var row:int=int(selected[0]) if not selected.is_empty() else (-1 if direction.y>0 else current.item_count)
		var next:int=row+direction.y
		if next>=0 and next<current.item_count:
			current.select(next)
			current.ensure_current_is_visible()
			return
	if is_instance_valid(host.previous_photo) and current==host.previous_photo.stage and host.previous_photo.zoom>1.:
		host.previous_photo.view_offset=host.previous_photo._clamp_offset(host.previous_photo.view_offset-Vector2(direction)*24.,host.previous_photo.zoom)
		host.previous_photo._paint()
		return
	var target:=Spatial.adjacent(current,Spatial.points(scope),direction)
	if is_instance_valid(target):_focus(target)

func _command(action:StringName)->void:
	if action==&"back":
		_release_reveal()
		if is_instance_valid(text_pad) and text_pad.visible:
			text_pad.close(false)
			return
		host._back_command()
		if not host.frame.busy and (not is_instance_valid(host.android_ui) or not host.android_ui.is_open()):_ensure_focus()
		return
	if is_instance_valid(host.android_ui) and host.android_ui.is_open():
		if action==&"accept":host.android_ui.accept_focus()
		return
	if host.frame.busy:return
	var prior:=_owner()
	var owner:=_ensure_focus()
	if not is_instance_valid(owner):return
	var scope:=_scope()
	if scope==text_pad:
		if action==&"context":text_pad.erase()
		elif action==&"menu":text_pad.close(true)
		elif action==&"accept" and prior==owner:_key(KEY_ENTER)
		return
	if scope!=host.bg:
		if action==&"accept" and prior==owner:_key(KEY_ENTER)
		elif action==&"menu" and is_instance_valid(host.appbar) and scope==host.appbar.menu:host._back_command()
		return
	match action:
		&"accept":
			if prior!=owner:return
			if owner is LineEdit or owner is TextEdit:_edit(owner)
			elif owner is Button and owner.name=="PasswordReveal":
				# This demo control deliberately reveals only while A is held.
				held_reveal=owner
				held_reveal.button_down.emit()
			else:
				_key(KEY_ENTER)
				if is_instance_valid(owner) and owner.get_script()==Choice and owner.expanded:
					var entry:=owner.rows.get_child(owner.selected) as Control
					if is_instance_valid(entry):_focus(entry)
		&"context":
			if owner is Tile:
				if host.page=="start":host._tile_menu(str(owner.model.id))
				elif host.page=="phone":
					var mobile:=host.bg.get_node_or_null("PhoneStart") as Control
					if is_instance_valid(mobile):mobile.open_gamepad_context(owner)
			elif owner is LineEdit or owner is TextEdit:_edit(owner)
			elif is_instance_valid(host.previous_photo):
				var gallery:Control=host.previous_photo
				# A square photo centred in a wide desktop stage may still
				# have side gutters at 2x. Zoom far enough to pan horizontally
				# when possible, without exceeding the gallery's native limit.
				var fitted:Vector2=gallery._fitted(gallery.current)
				var wide_zoom:=clampf(gallery.stage.size.x/maxf(1.,fitted.x)*1.16,2.,3.)
				var to:=1. if gallery.zoom>1.1 else wide_zoom
				gallery._set_zoom(to,gallery.stage.size*.5)
				_focus(gallery.stage)
		&"menu":
			if host.page=="phone":host.navigate("all")
			elif is_instance_valid(host.appbar):
				host.appbar.set_expanded(true)
				var items:=Spatial.points(host.appbar.menu)
				if not items.is_empty():_focus(items[0])
		&"previous",&"next":
			_step(-1 if action==&"previous" else 1)

func _step(direction:int)->void:
	if is_instance_valid(host.previous_photo):
		host.previous_photo.step(direction)
	elif is_instance_valid(host.pivot) and host.pivot.pages.size()>1:
		host.pivot.select(posmod(host.pivot.current+direction,host.pivot.pages.size()))
		_focus(host.pivot.buttons[host.pivot.current])
	elif host.page=="panorama":
		var pan:Control=host.bg.find_child("PanoramaView",true,false)
		if is_instance_valid(pan):pan.step(direction)
	elif host.page=="calendar":
		var button:=host.bg.find_child("CalendarPrevious" if direction<0 else "CalendarNext",true,false) as Button
		if is_instance_valid(button):
			_focus(button)
			_key(KEY_ENTER)

func _release_reveal()->void:
	if is_instance_valid(held_reveal):held_reveal.button_up.emit()
	held_reveal=null

func _edit(owner:Control)->void:
	var samples:Array[String]=[]
	if str(owner.name)=="StationSearch":samples=["中央站","东岸","港口","博物馆","老城"]
	text_pad=TextPad.new()
	host.frame.surface.add_child(text_pad)
	text_pad.open_for(owner,samples,host.routes)

func close_text_pad_for_back()->bool:
	if not is_instance_valid(text_pad) or not text_pad.visible:return false
	text_pad.close(false)
	return true

func escape_text_pad(event:InputEvent)->bool:
	if not is_instance_valid(text_pad) or not text_pad.visible:return false
	if not event.is_action_pressed("ui_cancel") or event.is_echo():return false
	host.get_viewport().set_input_as_handled()
	text_pad.close(false)
	return true

func _key(code:Key)->void:
	var event:=InputEventKey.new()
	event.keycode=code
	event.pressed=true
	host.frame.canvas.push_input(event,true)
	var up:=event.duplicate() as InputEventKey
	up.pressed=false
	host.frame.canvas.push_input(up,true)
