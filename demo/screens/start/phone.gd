extends Control
const Metro=preload("res://addons/metro/metro.gd")
const Round=preload("res://addons/metro/metro_round_button.gd")
const Context=preload("res://addons/metro/metro_context.gd")
signal launch(id:String)
signal variant(id:String,entry:String)
signal exit_phone
signal order_changed(order:Array)
var board:Control
var accent:=Color("#0078d7")
var dark:=true
var reduced:=false
var live_tiles:=true
var handset:=VBoxContainer.new()
var scroll:=ScrollContainer.new()
var stack:=VBoxContainer.new()
var heading:=HBoxContainer.new()
var bottom:=HBoxContainer.new()
var name_line:Label
var selecting:=false
var menu:Control
var select_button:Button
var launch_button:Button
var land:=false
var pointer_blocker:Callable

func _fit() -> void:
	if not is_instance_valid(board):return
	land=size.x>size.y and size.y<510. and size.x>=510.
	var pad:=12 if size.x<=360. else 17
	var width:=minf(size.x-2.*pad,maxf(180.,size.y-115.) if land else 396.)
	width=maxf(136.,width)
	handset.offset_left=-width*.5
	handset.offset_right=width*.5
	handset.offset_top=8. if land else 14.
	handset.offset_bottom=-6.
	var cell:=maxi(26,floori((width-24.-6.)/4.))
	stack.custom_minimum_size.x=float(cell*4+24)
	board.relayout(cell,8)
	heading.custom_minimum_size.y=46. if land else (56. if size.x<=360. else 62.)
	name_line.add_theme_font_size_override("font_size",34 if land else (42 if size.x<=360. else 50))

func build(data:Dictionary,reduce:bool,live:bool,color:Color,saved_order:Array=[],day:=false) -> void:
	accent=color
	dark=not day
	reduced=reduce
	live_tiles=live
	theme=Metro.Tokens.theme_for(day,color)
	var ink:=Color("#18282f") if day else Color.WHITE
	mouse_filter=MOUSE_FILTER_PASS
	add_child(handset)
	handset.set_anchor(SIDE_LEFT,.5)
	handset.set_anchor(SIDE_RIGHT,.5)
	handset.set_anchor(SIDE_TOP,0.)
	handset.set_anchor(SIDE_BOTTOM,1.)
	handset.add_theme_constant_override("separation",8)
	handset.add_child(heading)
	heading.mouse_filter=MOUSE_FILTER_IGNORE
	name_line=Metro.Tokens.label("开始",50,ink,true)
	name_line.name="PhoneHeading"
	name_line.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	name_line.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	heading.add_child(name_line)
	_round(heading,"PhoneAll","全部页面","forward",func():launch.emit("all"))
	handset.add_child(scroll)
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus=true
	scroll.scroll_deadzone=12
	Metro.ScrollFeedback.bind(scroll,func():return reduced)
	scroll.add_child(stack)
	stack.add_theme_constant_override("separation",0)
	var defaults:=["inbox","calendar","launch_demo","departures","map","settings","music","camera","photos","route"]
	var ids:Array=[]
	for id in saved_order:
		if defaults.has(id) and not ids.has(id):ids.append(id)
	if not ids.is_empty() and not ids.has("launch_demo"):ids.insert(mini(2,ids.size()),"launch_demo")
	for id in defaults:
		if not ids.has(id):ids.append(id)
	var tiles:Array=[]
	for id in ids:
		var t:Dictionary=data[id].duplicate(true)
		if id!="launch_demo":
			t["color"]=accent.to_html(false).insert(0,"#")
			t["foreground"]=Metro.Tokens.readable_ink(accent).to_html(false).insert(0,"#")
		if id=="photos":t["size"]="wide"
		if id=="music":t["size"]="small"
		if t.has("frames") and t.get("animation","")=="peek":t["animation"]="flip"
		tiles.append(t)
	board=Metro.make_board(stack,[{"title":"","columns":4,"tiles":tiles}],{"cell":40,"gap":8,"reduced_motion":reduce,"live":live,"light":day})
	var column=board.get_child(0).get_child(0)
	column.get_child(0).hide()
	column.add_theme_constant_override("separation",0)
	board.activated.connect(func(id):launch.emit(id))
	board.configure_reorder(true,"滑动滚屏。按住后拖动换位置。键盘用 Alt 加左或右方向键。",func():return (pointer_blocker.is_valid() and pointer_blocker.call()) or (is_instance_valid(menu) and menu.visible))
	board.order_changed.connect(func(_id:String,order:Array):order_changed.emit(order))
	board.selection_changed.connect(func(ids):name_line.text="开始" if ids.is_empty() else "已选 %d 项"%ids.size())
	# Only this tile treats a motionless long hold as a mode menu; a moved
	# hold still belongs to the board's existing reorder gesture.
	var launch_tile:Control=board.tiles.launch_demo
	launch_tile.context_on_hold=true
	launch_tile.accessibility_description="点按用新版启动。按住不动再松开可选择版本。"
	board.context_requested.connect(func(id:String):
		if id=="launch_demo":_show_modes(launch_tile))
	handset.add_child(bottom)
	bottom.name="PhoneChrome"
	bottom.custom_minimum_size.y=48.
	bottom.add_theme_constant_override("separation",10)
	_round(bottom,"PhoneReturn","返回上一页","back",func():exit_phone.emit())
	select_button=_round(bottom,"PhoneSelect","选择磁贴","check",_select)
	var gap:=Control.new()
	gap.name="PhoneHintsSlot"
	gap.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	bottom.add_child(gap)
	launch_button=Button.new()
	launch_button.name="PhoneLaunchModes"
	launch_button.text="•••"
	launch_button.flat=true
	launch_button.tooltip_text="启动应用动效"
	launch_button.accessibility_name="启动应用动效：新版、旧版或折中版"
	launch_button.custom_minimum_size=Vector2(48,46)
	launch_button.add_theme_font_size_override("font_size",22)
	bottom.add_child(launch_button)
	Metro.Press.bind(launch_button,func():return reduced)
	launch_button.pressed.connect(func():_show_modes(launch_button))
	resized.connect(_fit)
	_fit()

func _round(row:Control,id:String,hint:String,icon_id:String,action:Callable) -> Button:
	var b:=Round.new()
	b.name=id
	b.reduced_motion=reduced
	b.tooltip_text=hint
	b.accessibility_name=hint
	b.icon=Metro.Tokens.icon(icon_id)
	var ink:=Color.WHITE if dark else Color("#18282f")
	for state in ["icon_normal_color","icon_hover_color","icon_pressed_color","icon_hover_pressed_color","icon_focus_color","icon_disabled_color"]:
		b.add_theme_color_override(state,ink)
	row.add_child(b)
	b.custom_minimum_size=Vector2(44,44)
	b.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	b.pressed.connect(action)
	return b

func _select() -> void:
	selecting=not selecting
	board.configure(selecting,live_tiles,reduced)
	select_button.accessibility_name="结束选择" if selecting else "选择磁贴"
	select_button.icon=Metro.Tokens.icon("back" if selecting else "check")
	if not selecting:board.clear_selection()

func _show_modes(anchor:Control) -> void:
	if is_instance_valid(menu) and menu.visible:return
	menu=Context.new()
	add_child(menu)
	menu.name="PhoneModeMenu"
	menu.show_for(anchor,[{"id":"new","label":"新版｜新版进、新版出"},{"id":"old","label":"旧版｜旧版进、旧版出"},{"id":"mixed","label":"折中版｜新版进、旧版出"}],reduced)
	menu.invoked.connect(_choose_mode)
func open_gamepad_context(tile:Control)->void:
	if not is_instance_valid(tile) or (is_instance_valid(menu) and menu.visible):return
	var id:=str(tile.model.get("id",""))
	if id=="launch_demo":
		_show_modes(tile)
		return
	var peers:Array=board.group_order(id)
	var index:=peers.find(id)
	var choices:Array=[{"id":"open","label":"打开"}]
	if index>0:choices.append({"id":"earlier","label":"提前一格"})
	if index>=0 and index<peers.size()-1:choices.append({"id":"later","label":"移后一格"})
	menu=Context.new()
	add_child(menu)
	menu.name="PhoneTileMenu"
	menu.show_for(tile,choices,reduced)
	menu.invoked.connect(func(action:String):
		match action:
			"open":launch.emit(id)
			"earlier":board.nudge_tile(id,-1)
			"later":board.nudge_tile(id,1)
	)

func finish_selection()->bool:
	if not selecting:return false
	_select()
	return true

func close_modes() -> bool:
	if not is_instance_valid(menu) or not menu.visible:return false
	menu.close()
	return true
func _choose_mode(mode:String) -> void:
	if not is_visible_in_tree():return
	var tile:Control=board.tiles.get("launch_demo")
	if not is_instance_valid(tile):return
	var y:=scroll.scroll_vertical
	if not reduced:
		scroll.ensure_control_visible(tile)
		if y!=scroll.scroll_vertical:await get_tree().process_frame
	if not is_visible_in_tree():return
	match mode:
		"old":variant.emit("launch_demo_legacy","legacy_launch")
		"mixed":variant.emit("launch_demo_hybrid","hybrid_launch")
		_:launch.emit("launch_demo")

func _input(e:InputEvent) -> void:
	if not is_visible_in_tree():return
	if e is InputEventKey and e.pressed and not e.echo and (e.keycode==KEY_MENU or (e.keycode==KEY_F10 and e.shift_pressed)):
		var tile:Control=board.tiles.get("launch_demo") if is_instance_valid(board) else null
		if is_instance_valid(tile) and (tile.has_focus() or launch_button.has_focus()):
			_show_modes(tile if tile.has_focus() else launch_button)
			get_viewport().set_input_as_handled()
