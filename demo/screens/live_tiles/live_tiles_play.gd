extends Control
const Metro=preload("res://addons/metro/metro.gd")
const WHITE=Color("#f1f8fa")
const CALM=Color("#b7d5db")
const INK=Color("#102b38")
var board: Control
var stack: VBoxContainer
var status: Label
var automatic: Button
var manual: Button
var badge_button: Button
var reduced: Button
var badge_count:=3
var auto_on:=true
var slow_off:=false
var columns:=0
var test_window:=false
var embedded:=false
func _ready() -> void:
	if not embedded:get_window().title="动态磁贴 · 试玩"
	test_window=not embedded and OS.get_environment("METRO_LIVE_SELFTEST")=="1"
	theme=Metro.Tokens.theme_for(false)
	var back:=ColorRect.new()
	back.color=INK
	add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var scroll:=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus=true
	add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var edge:=MarginContainer.new()
	edge.size_flags_horizontal=SIZE_EXPAND_FILL
	for side in ["left","right"]:edge.add_theme_constant_override("margin_"+side,40)
	edge.add_theme_constant_override("margin_top",32)
	edge.add_theme_constant_override("margin_bottom",26)
	scroll.add_child(edge)
	stack=VBoxContainer.new()
	stack.add_theme_constant_override("separation",17)
	edge.add_child(stack)
	if not embedded:stack.add_child(Metro.Tokens.label("动态磁贴",51,WHITE,true))
	var help:=Metro.Tokens.label("点击磁贴换内容，或等它自动更新。Tab 选中，回车换面。",18,CALM)
	help.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(help)
	var commands:=HFlowContainer.new()
	commands.add_theme_constant_override("h_separation",9)
	commands.add_theme_constant_override("v_separation",8)
	stack.add_child(commands)
	automatic=_button(commands,"暂停自动更新",_toggle_auto)
	manual=_button(commands,"全部换面",_advance_all)
	badge_button=_button(commands,"角标 +1",_increment_badge)
	reduced=_button(commands,"减少动效",_toggle_motion)
	status=Metro.Tokens.label("",17,CALM)
	status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(status)
	resized.connect(_responsive)
	_responsive()
	print("METRO_LIVE_INTERACTIVE_READY auto=",auto_on)
	if test_window:call_deferred("_self_test")
func _button(parent: Control,title: String,callback: Callable)->Button:
	var b:=Button.new()
	b.text=title
	b.custom_minimum_size.y=40
	parent.add_child(b)
	b.pressed.connect(callback)
	return b
func _responsive() -> void:
	var next_columns:=8 if size.x>=850. else 4
	if columns==next_columns and is_instance_valid(board):return
	columns=next_columns
	var configured:Dictionary={}
	if is_instance_valid(board):
		for id in board.tiles:
			var b=board.tiles[id]
			configured[id]=b.current
		stack.remove_child(board)
		board.queue_free()
	var cards:Array=[
		{"id":"mail","label":"邮件","size":"medium","kind":"badge","icon":"mail","badge":"3","animation":"flip","color":"#325da2","interval":5.0,
			"frames":[{"kind":"list","rows":["工作室来信","时刻表有更新"],"label":"3 封未读","color":"#237b62"}]},
		{"id":"weather","label":"白天","size":"medium","kind":"text","value":"18°","color":"#147698","interval":7.0,"animation":"peek",
			"frames":[{"value":"16°","label":"夜间天气"}]},
		{"id":"departures","label":"下一班车","size":"wide","kind":"list","rows":["中央站   3 分钟","港东站   8 分钟"],"color":"#007984","animation":"peek","interval":6.0,
			"frames":[{"rows":["河岸站   4 分钟","老城站   12 分钟"],"label":"更新后的时刻","color":"#375da0"}]},
		{"id":"photos","label":"落日","size":"wide","kind":"photo","image":"res://addons/metro/art/land0.svg","animation":"cycle","interval":8.0,"color":"#254f63",
			"frames":[{"image":"res://addons/metro/art/land1.svg","label":"海湾"},{"image":"res://addons/metro/art/land2.svg","label":"暮色"}]},
		{"id":"badge","label":"通知角标","template":"TileSquare150x150IconWithBadge","images":["res://addons/metro/art/mail.svg"],"color":"#436b58","badge":str(badge_count)}
	]
	# Resume the visible face after a layout breakpoint without playing a fake transition.
	for d in cards:
		var i:=int(configured.get(d.id,0))
		if i>0 and d.has("frames"):
			var variants:Array=[d.duplicate(true)]
			variants[0].erase("frames")
			for e in d.frames:
				var v:Dictionary=variants[0].duplicate()
				v.merge(e,true)
				variants.append(v)
			var ordered:Array=[]
			for n in variants.size():ordered.append(variants[(i+n)%variants.size()])
			var current:Dictionary=ordered.pop_front()
			current["frames"]=ordered
			cards[cards.find(d)]=current
	var gutter:=9
	var cell:=clampi(floori((size.x-100.)/columns)-gutter,39,89)
	board=Metro.make_board(stack,[{"title":"","columns":columns,"tiles":cards}],{"cell":cell,"gap":gutter,"live":auto_on,"reduced_motion":slow_off})
	stack.move_child(board,status.get_index())
	var only_group:Control=board.get_child(0).get_child(0)
	only_group.get_child(0).hide()
	only_group.add_theme_constant_override("separation",0)
	board.activated.connect(_activate)
func _activate(id: String) -> void:
	if id=="badge":
		_increment_badge()
		return
	var b=board.tiles.get(id)
	if not is_instance_valid(b):return
	var previous:int=b.current
	b.advance()
	if b.current!=previous:
		var now:Dictionary=b.frames[b.current]
		var caption:=str(now.get("label","磁贴"))
		if now.has("value"):caption+=" "+str(now.value)
		status.text="当前："+caption
func _toggle_auto()->void:
	auto_on=not auto_on
	board.configure(false,auto_on,slow_off)
	automatic.text="暂停自动更新" if auto_on else "恢复自动更新"
	status.text="自动更新已开启" if auto_on else "已暂停；手动换面仍可用"
func _toggle_motion()->void:
	slow_off=not slow_off
	board.configure(false,auto_on,slow_off)
	reduced.text="恢复动效" if slow_off else "减少动效"
	status.text="减少动效已开启；内容直接换面" if slow_off else "动效已恢复"
func _advance_all()->void:
	var changed:=false
	for b in board.tiles.values():
		var old:int=b.current
		b.advance()
		changed=changed or b.current!=old
	if changed:status.text="已切换动态磁贴；静态角标不跟着翻面"
func _increment_badge()->void:
	badge_count=1 if badge_count>=99 else badge_count+1
	board.update_tile("badge",{"badge":str(badge_count)})
	status.text="通知角标："+str(badge_count)
func _tap(control: Control)->void:
	var pt:=control.get_global_rect().get_center()
	var e:=InputEventMouseButton.new()
	e.position=pt
	e.global_position=pt
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=true
	get_viewport().push_input(e)
	e=e.duplicate()
	e.pressed=false
	get_viewport().push_input(e)
	await get_tree().process_frame
func _self_test()->void:
	await get_tree().create_timer(.30).timeout
	var failed:Array[String]=[]
	await _tap(automatic)
	if auto_on:failed.append("pause click")
	var mail:Control=board.tiles.mail
	await _tap(mail)
	if mail.current!=1:failed.append("mail click")
	await get_tree().create_timer(.52).timeout
	mail.grab_focus()
	var key:=InputEventKey.new()
	key.keycode=KEY_ENTER
	key.pressed=true
	get_viewport().push_input(key)
	key=key.duplicate()
	key.pressed=false
	get_viewport().push_input(key)
	await get_tree().process_frame
	if mail.current!=0:failed.append("keyboard Enter")
	await _tap(badge_button)
	if str(board.tiles.badge.model.badge)!="4":failed.append("badge update")
	await _tap(manual)
	if board.tiles.departures.current!=1 or board.tiles.photos.current!=1:failed.append("advance all")
	await get_tree().create_timer(.62).timeout
	var weather:Control=board.tiles.weather
	var old:int=weather.current
	await _tap(automatic)
	if not auto_on:failed.append("resume click")
	weather.clock=6.8
	await get_tree().create_timer(.50).timeout
	if weather.current==old:failed.append("idle automatic update")
	await RenderingServer.frame_post_draw
	if get_viewport().get_texture().get_image().save_png("res://validation/live-tile-play-proof.png")!=OK:failed.append("capture")
	print("METRO_LIVE_INTERACTIVE_SMOKE ",JSON.stringify(failed))
	if OS.get_environment("METRO_SELFTEST_AUTOEXIT")=="1":
		get_tree().quit(0 if failed.is_empty() else 3)
		return
	status.text="可以点击任意磁贴继续试玩"
