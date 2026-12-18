extends Control
## Composition root: owns active UI, routing and preferences wiring.
const Controller=preload("res://demo/input/controller_shell.gd")
var controller:Node
var android_ui:Control
var android_touch:Node
var android_root:="start"
var android_full_strip:=true
var android_test:=false
const Settings=preload("res://demo/screens/settings/settings_screen.gd")
const Pages=preload("res://demo/screens/workshops/route_pages.gd")
const Preferences=preload("res://demo/data/demo_preferences.gd")
const Start=preload("res://demo/screens/start/desktop_start.gd")
const Chrome=preload("res://demo/shell/desktop_chrome.gd")
const UI=preload("res://demo/shell/demo_ui.gd")
const RouteHistory=preload("res://demo/navigation/route_history.gd")
const Diagnostics=preload("res://demo/shell/demo_diagnostics.gd")
var diagnostics:=Diagnostics.new()
var navigation:=RouteHistory.new()
var station_filter:=Settings.StationFilterState.new()
const T=preload("res://addons/metro/metro_tokens.gd")
const Frame=preload("res://addons/metro/metro_frame.gd")
var frame: SubViewportContainer
var backplate:=ColorRect.new()
var bg: ColorRect
var board: Control
var pivot: Control
var dialog: Control
var context_menu:Control
var appbar: Control
var page:="start"
var history:Array[String]:
	get:return navigation.names()
var phone_board: Control
var phone_head: Control
var feed: Dictionary={}
var day:=false
var live:=true
var reduced:=false
var choosing:=false
var staggered:=false
var accent:=Color("#007a83")
var details: Dictionary={}
var pinned: Array=[]
var phone_order:Array=[]
var default_buckets:Dictionary={}
var tile_buckets:Dictionary={}
var all_ids: Array=[]
var selection: Array=[]
var hint: Label
var title_box: VBoxContainer
var heading_inset:MarginContainer
var scroll: ScrollContainer
var margin: MarginContainer
var cap_mode:=false
var catalog_page: Control
const Routes=preload("res://addons/metro/metro_routes.gd")
const Choice=preload("res://addons/metro/metro_choice.gd")
var routes:Control
const Policy=preload("res://demo/navigation/motion_policy.gd")
var previous_photo:Control
const MAIL_SUBJECTS=Pages.MAIL_SUBJECTS
const PHOTO_TITLES=Pages.PHOTO_TITLES
var headline: Label
var fg:=Color.WHITE
var muted:=Color("#a9c0c6")
func _ready() -> void:
	android_test=OS.is_debug_build() and not OS.has_feature("android") and OS.get_environment("METRO_ANDROID_SELFTEST")=="1"
	cap_mode=diagnostics.isolation or android_test
	feed=JSON.parse_string(FileAccess.get_file_as_string("res://demo/data/start.json"))
	for i in feed.groups.size():
		for tile in feed.groups[i].tiles:
			default_buckets[tile.id]=str(i)
			details[tile.id]=tile
			all_ids.append(tile.id)
	pinned=all_ids.duplicate()
	if not cap_mode: _load_preferences()
	if not OS.has_feature("android") and not android_test and "--phone-start" in OS.get_cmdline_user_args():
		# Start directly in the normal interactive page, preserving its usual
		# way back to the desktop Start (no capture or test mode).
		page="phone"
		navigation.push("start",Policy.route("start","phone","command"))
	add_child(backplate)
	backplate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame=Frame.new()
	frame.external_joypad=true
	add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.reduced_motion=reduced
	routes=Routes.new()
	frame.surface.add_child(routes)
	routes.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	routes.reduced_motion=reduced
	routes.classic_frame.connect(frame.render_classic)
	routes.settled.connect(func(_layer:Control):
		frame.busy=false
		_resize()
		frame.transitioned.emit())
	frame.surface.resized.connect(_resize)
	if OS.has_feature("android") or android_test:
		android_ui=preload("res://demo/platform/android_shell.gd").new()
		android_ui.name="AndroidShell"
		add_child(android_ui)
		android_ui.bind(self,android_test)
		android_touch=preload("res://demo/input/android_touch_router.gd").new()
		android_touch.name="AndroidTouchInput"
		add_child(android_touch)
		android_touch.attach(self)
	else:_render()
	if not reduced and is_instance_valid(board):routes.prewarm_launch(board.tiles.get("launch_demo"))
	if diagnostics.capture_method.is_empty() and board and not reduced:board.welcome()
	print("METRO_FULL_READY ",page)
	controller=Controller.new()
	add_child(controller)
	controller.connect_host(self)
	diagnostics.schedule(self)
	if android_test:_run_android_fixture.call_deferred()

func _run_android_fixture()->void:
	var suite:="android_touch_selftest" if OS.get_environment("METRO_ANDROID_TOUCH_QA")=="1" else "android_shell_selftest"
	if not OS.get_environment("METRO_ANDROID_ENTRY_QA").is_empty():suite="android_full_entry_selftest"
	var runner:RefCounted=load("res://tests/runtime/"+suite+".gd").new()
	await runner.run(self)
func _load_preferences(path:String=Preferences.PATH)->void:
	var pref:=Preferences.read(path,all_ids,feed.groups.size())
	if pref.is_empty():return
	day=pref.day
	android_full_strip=pref.get("android_full_strip",true)
	live=pref.live
	accent=pref.accent
	reduced=pref.reduced
	pinned=pref.get("pinned",pinned)
	phone_order=pref.get("phone_order",phone_order)
	tile_buckets=pref.tile_buckets

func _save(path:String="")->void:
	if cap_mode and path.is_empty():return
	Preferences.write(Preferences.PATH if path.is_empty() else path,
		{"day":day,"accent":accent,"reduced":reduced,"live":live,
		 "pinned":pinned,"phone_order":phone_order,"tile_buckets":tile_buckets,
		 "android_full_strip":android_full_strip})

func _render(keep_old:=false) -> void:
	finish_android_full_entry()
	_cancel_tile_reorder()
	if is_instance_valid(dialog):
		dialog.hide()
		dialog.queue_free()
	selection.clear()
	appbar=null
	previous_photo=null
	margin=null
	scroll=null
	headline=null
	title_box=null
	heading_inset=null
	hint=null
	board=null
	phone_board=null
	phone_head=null
	catalog_page=null
	dialog=null
	pivot=null
	bg=routes.page_node()
	bg.set_meta("route_key",page)
	bg.color=Color("#f1f3ee") if day else Color("#102b38")
	if page=="phone":bg.color=Color("#f4f4f2") if day else Color.BLACK
	if not keep_old:
		routes.replace(bg)
		frame.busy=false
	backplate.color=Color("#f1f3ee") if day else Color("#102b38")
	fg=Color("#132f38") if day else Color.WHITE
	muted=Color("#49646a") if day else Color("#b0c9cc")
	# The Android chooser themes itself separately when it is shown.
	if not keep_old or not frame.surface.theme:frame.surface.theme=T.theme_for(day,accent)
	if page=="phone":
		var phone:=preload("res://demo/screens/start/phone.gd").new()
		bg.add_child(phone)
		phone.name="PhoneStart"
		phone.pointer_blocker=func():return frame.busy
		phone.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		phone.build(details,reduced,live,accent,phone_order,day)
		phone.order_changed.connect(func(order:Array):phone_order=order;_save())
		phone_board=phone.board
		phone_head=phone.name_line
		phone.launch.connect(func(id:String):navigate(id,"command" if id=="all" else "tile"))
		phone.variant.connect(navigate)
		phone.exit_phone.connect(go_back)
		if not reduced:routes.prewarm_launch(phone_board.tiles.get("launch_demo"))
		appbar=null
		if is_instance_valid(android_touch):
			phone_board.set_meta("android_touch",true)
			android_touch.tune(phone)
		return
	var chrome:=Chrome.body(bg,page,_page_title(page),fg,reduced,func():navigate("all"))
	heading_inset=chrome.heading_inset
	scroll=chrome.scroll
	margin=chrome.margin
	title_box=chrome.title_box
	headline=chrome.headline
	var stack:VBoxContainer=chrome.stack
	match page:
		"start": _start(stack)
		"launch_demo","launch_demo_legacy","launch_demo_hybrid": Pages.launch_preview(stack,day,fg,reduced,go_back)
		"all": Pages.directory(stack,details,muted,reduced,navigate)
		"live_lab": Pages.live_lab(stack)
		"controls","settings": _controls(stack)
		"panorama": Pages.panorama(stack,reduced)
		"classic":
			var example:=preload("res://demo/screens/workshops/classic_motion.gd").new()
			example.name="ClassicWorkshop"
			stack.add_child(example)
			example.build(day,reduced)
			_button(stack,"打开真实页面",func():navigate("classic_feather" if example.family else "classic_basic")).name="OpenClassicPage"
			if reduced:_button(stack,"恢复动态效果",func():_command("motion"))
		"classic_basic","classic_feather": Pages.classic_destination(stack,page,day,fg)
		"pins": _choose_pins(stack)
		"library":
			var catalog:=preload("res://demo/screens/catalog/catalog.gd").new()
			stack.add_child(catalog)
			catalog.name="Catalog"
			catalog_page=catalog
			catalog.build(day,reduced)
		_: _detail(stack)
	var layout_command:=""
	if is_instance_valid(android_ui) and android_ui.mode==0 and page=="start":
		layout_command="切为自动换行" if android_full_strip else "切为单行横滑"
	appbar=Chrome.commands(chrome.shell,page,day,reduced,pinned.has("launch_demo"),_command,is_instance_valid(android_ui),layout_command)
	if is_instance_valid(android_touch):
		if is_instance_valid(board):board.set_meta("android_touch",true)
		android_touch.tune(chrome.stack)
	_resize()
func _resize() -> void:
	if not is_instance_valid(margin):return
	var w: float=frame.surface.size.x
	var pad:=64 if w>970 else (36 if w>580 else 22)
	var h:float=frame.surface.size.y
	var short_landscape:=is_instance_valid(android_ui) and w>h and h<480.
	margin.add_theme_constant_override("margin_left",pad)
	margin.add_theme_constant_override("margin_right",pad)
	margin.add_theme_constant_override("margin_top",8 if short_landscape else (18 if w>580 else 12))
	if is_instance_valid(heading_inset):
		heading_inset.add_theme_constant_override("margin_top",8 if short_landscape else (38 if w>580 else 24))
		heading_inset.add_theme_constant_override("margin_left",pad)
		heading_inset.add_theme_constant_override("margin_right",pad)
	if is_instance_valid(pivot):pivot.custom_minimum_size.x=minf(710.,maxf(1.,w-2.*pad-10.))
	if is_instance_valid(board):
		var cell:=clampi(floori((w-2.*pad-30.)/4.),31,68)
		if short_landscape:cell=mini(cell,clampi(floori((h-182.)/4.),30,49))
		board.relayout(cell,8)
		if is_instance_valid(android_ui):
			Start.flow(board,scroll,android_ui.mode==0 and w>h and android_full_strip)
	margin.add_theme_constant_override("margin_bottom",24)
	if is_instance_valid(headline):
		var pt:=39 if short_landscape else (56 if w>580 else 44)
		var font:=T.for_text(headline.text,true)
		var width:=font.get_string_size(headline.text,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x
		if width>w-2.*pad:pt=maxi(22,floori(pt*(w-2.*pad-1.)/maxf(1.,width)))
		headline.add_theme_font_size_override("font_size",pt)
func _start(stack:VBoxContainer)->void:
	var view:={"choosing":choosing,"live":live,"reduced":reduced,"day":day,
		"muted":muted,"width":frame.surface.size.x,"keep_labels":is_instance_valid(android_ui)}
	var events:={"launch":func(id:String):navigate(id,"tile"),"selected":_selected,
		"context":_tile_menu,"blocked":_desktop_pointer_blocked,"order":_remember_pin_order,
		"group":_remember_pin_group,"unpin":_unpin_selected}
	var result:=Start.compose(stack,feed.groups,details,pinned,_bucket,view,events)
	board=result.board
	hint=result.hint

func _desktop_pointer_blocked()->bool:
	return is_instance_valid(context_menu) or is_instance_valid(dialog) or (is_instance_valid(appbar) and appbar.expanded) or frame.busy

func _unpin_selected()->void:
	var count:=selection.size()
	_confirm("取消固定 %d 个磁贴？"%count,"可以在菜单里重新固定。",func():
		for id in selection:pinned.erase(id)
		choosing=false
		_save()
		_render())

func _bucket(id:String) -> String:
	return str(tile_buckets.get(id,default_buckets.get(id,"0")))
func _pinned_group(id:String) -> Array:
	var group:=_bucket(id)
	return pinned.filter(func(member):return _bucket(member)==group)
func _remember_pin_group(id:String,_before:String,destination:String,order:Array) -> void:
	if destination==default_buckets.get(id):tile_buckets.erase(id)
	else:tile_buckets[id]=destination
	var pos:=order.find(id)
	pinned.erase(id)
	if pos+1<order.size():pinned.insert(pinned.find(order[pos+1]),id)
	else:pinned.append(id)
	_save()
func _reorder_pin(id:String,step:int) -> void:
	var members:=_pinned_group(id)
	var source:=members.find(id)
	var to:=source+step
	if source<0 or to<0 or to>=members.size():return
	members.remove_at(source)
	members.insert(to,id)
	board.commit_order(id,members)
func _remember_pin_order(id:String,members:Array) -> void:
	var group:=_pinned_group(id)
	if group.size()!=members.size():return
	var step:=0
	for i in pinned.size():
		if group.has(pinned[i]):
			pinned[i]=members[step]
			step+=1
	_save()
func _tile_menu(id:String) -> void:
	if is_instance_valid(context_menu) or not is_instance_valid(board):return
	var tile:Control=board.tiles.get(id)
	if not is_instance_valid(tile):return
	var members:=_pinned_group(id)
	var i:=members.find(id)
	var menu:Array=[{"id":"open","label":"打开"}]
	if id=="launch_demo":
		menu[0]["label"]="用新版动效打开"
		menu.append({"id":"launch_legacy","label":"用旧版动效打开"})
		menu.append({"id":"launch_hybrid","label":"用折中版打开"})
	if i>0:menu.append({"id":"earlier","label":"提前一格"})
	if i>=0 and i<members.size()-1:menu.append({"id":"later","label":"移后一格"})
	menu.append({"id":"unpin","label":"取消固定"})
	context_menu=preload("res://addons/metro/metro_context.gd").new()
	bg.add_child(context_menu)
	context_menu.show_for(tile,menu,reduced)
	context_menu.invoked.connect(func(action:String):
		match action:
			"open":navigate(id,"tile")
			"launch_legacy":_launch_variant("launch_demo_legacy","legacy_launch")
			"launch_hybrid":_launch_variant("launch_demo_hybrid","hybrid_launch")
			"earlier":_reorder_pin(id,-1)
			"later":_reorder_pin(id,1)
			"unpin":
				pinned.erase(id)
				_save()
				_refresh_route()
	)
func _selected(ids: Array) -> void:
	selection=ids
	if is_instance_valid(hint):
		hint.visible=choosing or not ids.is_empty() or pinned.is_empty()
		hint.text="已选 %d 项"%ids.size() if not ids.is_empty() else ("选择要管理的磁贴" if choosing else "")
		hint.get_parent().get_node("Unpin").visible=not ids.is_empty()
func _button(parent:Control,title:String,callback:Callable)->Button:
	return UI.button(parent,title,callback,reduced)

func _page_title(id:String)->String:
	return Pages.title(id,details)

func _detail(stack:VBoxContainer)->void:
	if page.begins_with("letter_"):
		Pages.letter(stack,clampi(page.get_slice("_",1).to_int(),0,2),fg,muted)
		return
	if page.begins_with("picture_"):
		previous_photo=Pages.picture(stack,clampi(page.get_slice("_",1).to_int(),0,2),reduced,func(index:int):
			page="picture_%d"%index
			headline.text=PHOTO_TITLES[index])
		previous_photo.stage.name="GalleryStage"
		previous_photo.stage.focus_mode=Control.FOCUS_ALL
		previous_photo.stage.accessibility_name="图片预览"
		return
	preload("res://demo/screens/apps/app_views.gd").build(stack,page,{"fg":fg,"muted":muted,"reduced":reduced,"day":day},_page_title(page),navigate)

func _controls(stack:VBoxContainer)->void:
	var colors:={"day":day,"live":live,"reduced":reduced,"accent":accent,"fg":fg,"muted":muted}
	var actions:={"accent":_change_accent,"toggle":_command,
		"confirm_reset":func():_confirm("恢复开始屏？","会重新固定示例磁贴，并恢复默认顺序。",_reset,"恢复"),
		"toast":func():_toast("已收到通知"),"panorama":func():navigate("panorama")}
	pivot=Settings.build(stack,colors,station_filter,actions)

func _change_accent(color:Color)->void:
	accent=color
	_save()
	_refresh_route()

func _command(id: String) -> void:
	match id:
		"select":
			if not is_instance_valid(board):return
			choosing=not choosing
			board.configure(choosing,live,reduced)
			if not choosing: board.clear_selection()
			_selected(board.selected_ids.duplicate())
		"launch_legacy":_launch_variant("launch_demo_legacy","legacy_launch")
		"launch_hybrid":_launch_variant("launch_demo_hybrid","hybrid_launch")
		"controls": navigate("controls")
		"catalog": navigate("library")
		"all": navigate("all")
		"phone": navigate("phone")
		"pins": navigate("pins")
		"panorama": navigate("panorama")
		"back": go_back()
		"android_launcher":_open_platform_picker()
		"android_toggle_wrap":
			android_full_strip=not android_full_strip
			_save()
			_render()
		"home":
			if is_instance_valid(android_ui) and android_root=="phone":
				if page!=android_root:_platform_choose_root(android_root)
				return
			if page!="start":
				navigation.clear()
				_move("start",true,Policy.route(page,"start","home"))
		"live":
			live=not live
			_save()
			if is_instance_valid(board):board.configure(choosing,live,reduced)
			_toast("动态磁贴已开启" if live else "动态磁贴已暂停")
		"theme":
			day=not day
			_save()
			_refresh_route()
		"motion":
			reduced=not reduced
			frame.reduced_motion=reduced
			routes.reduced_motion=reduced
			_save()
			_refresh_route()
			_toast("已减少动效" if reduced else "已恢复动效")
		"reset":_confirm("恢复开始屏？","会重新固定示例磁贴，并恢复默认顺序。",_reset,"恢复")
func _reset() -> void:
	pinned=all_ids.duplicate()
	phone_order.clear()
	tile_buckets.clear()
	choosing=false
	_save()
	_render()
func _toast(message:String)->void:
	UI.toast(frame.surface,message,reduced)

func _confirm(heading:String,body:String,yes:Callable,action:="确认")->void:
	if is_instance_valid(dialog):return
	var phone_context:=page=="phone" or navigation.names().has("phone")
	var back:=bg.find_child("PhoneReturn" if page=="phone" else "Bar_back",true,false) as Control
	dialog=UI.confirm(frame.surface,heading,body,yes,reduced,{
		"profile":"phone" if phone_context else "desktop","theme":int(day),
		"accent":accent,"scope":routes,"back":back,"action":action})

func _refresh_route() -> void:
	var tab:int=pivot.current if is_instance_valid(pivot) else 0
	var offset:int=scroll.scroll_vertical if is_instance_valid(scroll) else 0
	_render()
	if is_instance_valid(pivot):pivot.select(tab,false)
	if is_instance_valid(scroll):scroll.set_deferred("scroll_vertical",offset)
	if is_instance_valid(controller):controller._settled.call_deferred()
func _remember()->void:
	bg.set_meta("route_key",page if not page.begins_with("picture_") else "picture")
	bg.set_meta("route_state",{
		"board":board,
		"phone_board":phone_board,
		"phone_head":phone_head,
		"catalog_page":catalog_page,
		"appbar":appbar,
		"pivot":pivot,
		"margin":margin,
		"scroll":scroll,
		"headline":headline,
		"title_box":title_box,
		"hint":hint,
		"previous_photo":previous_photo,
		"heading_inset":heading_inset,
	})

func _restore(node:ColorRect)->void:
	bg=node
	var state:Dictionary=node.get_meta("route_state")
	board=state.board
	phone_board=state.phone_board
	phone_head=state.phone_head
	catalog_page=state.catalog_page
	appbar=state.appbar
	pivot=state.pivot
	margin=state.margin
	scroll=state.scroll
	headline=state.headline
	title_box=state.title_box
	hint=state.hint
	previous_photo=state.previous_photo
	heading_inset=state.heading_inset
	_resize()

func _launch_variant(next:String,entry:String) -> void:
	if page!="start" or frame.busy or not is_instance_valid(board):return
	var tile:Control=board.tiles.get("launch_demo")
	if not is_instance_valid(tile):return
	var current:=bg
	if is_instance_valid(appbar) and appbar.tray.visible:
		var deadline:=Time.get_ticks_msec()+340
		while is_instance_valid(appbar) and appbar.tray.visible and Time.get_ticks_msec()<deadline:
			await get_tree().process_frame
			if bg!=current or frame.busy:return
	if not is_instance_valid(tile) or bg!=current or frame.busy:return
	if is_instance_valid(scroll):
		var old_y:int=scroll.scroll_vertical
		scroll.ensure_control_visible(tile)
		if scroll.scroll_vertical!=old_y:
			await get_tree().process_frame
			if bg!=current or frame.busy:return
	navigate(next,entry)
func navigate(id:String,entry:="command") -> void:
	finish_android_full_entry()
	_cancel_tile_reorder()
	if id==page:return
	var spec:=Policy.route(page,id,entry)
	if spec.is_empty() and cap_mode and diagnostics.allow_fixture_routes:spec=Policy.route(page,id,"fixture")
	if spec.is_empty():
		push_error("METRO_UNREGISTERED_ROUTE %s -> %s (%s)"%[page,id,entry])
		return
	if is_instance_valid(scroll):
		spec["scroll"]=scroll.scroll_vertical
		if is_instance_valid(android_ui):spec["scroll_x"]=scroll.scroll_horizontal
	if page=="phone" and is_instance_valid(phone_board):
		var mobile:=bg.get_node_or_null("PhoneStart") as Control
		if is_instance_valid(mobile):
			spec["phone_scroll"]=mobile.scroll.scroll_vertical
			spec["phone_hinge"]=maxf(10.,mobile.handset.position.x-18.)
	if spec.kind in ["launch_card","launch_card_legacy","launch_card_hybrid"]:
		var source_board:=phone_board if page=="phone" else board
		var tile:Control=source_board.tiles.get(spec.get("launch_tile",id)) if is_instance_valid(source_board) else null
		if is_instance_valid(tile):
			spec.merge({"pressed_rect":tile.get_global_rect(),"press_tilt":tile.press_tilt,"tile_name":str(tile.name)})
	if spec.kind=="phone_tile" and is_instance_valid(phone_board):
		var node:Control=phone_board.tiles[id]
		var data:Dictionary=details.get(id,{})
		spec.merge({"tile_name":str(node.name),"origin":node.get_global_rect(),"basis":routes.size,"color":accent,"icon":T.icon(str(data.get("icon","list"))),"tile_press":node.scale})
	navigation.push(page,spec)
	_move(id,false,spec)
func _move(id:String,back:bool,spec:Dictionary={}) -> void:
	var from:=page
	_remember()
	if spec.is_empty():
		spec=Policy.route(from,id,"home")
		if spec.is_empty():
			push_error("METRO_MISSING_HISTORY_RULE %s -> %s"%[from,id])
			return
	var mx:=routes.other() as ColorRect
	var alternate:=id if not id.begins_with("picture_") else "picture"
	if is_instance_valid(mx) and mx.get_meta("route_key","")==alternate and spec.get("rule")!="root-home":
		page=id
		_restore(mx)
		frame.busy=true
		_trace_rule(from,id,back,routes.spec,true)
		frame.motion_phase.emit(str(routes.spec.kind),true,back)
		routes.retarget(mx)
		return
	if spec.kind in ["basic","feather"]:
		var left:=64. if routes.size.x>970. else (36. if routes.size.x>580. else 22.)
		spec["hinge"]=left-25.
	page=id
	var keep_start:Control=routes.parked_launch_start
	if back and id in ["start","phone"] and spec.kind=="launch_card" and is_instance_valid(keep_start) and keep_start.get_meta("route_key","")==id:
		spec["cached_start"]=keep_start.size==routes.size
		keep_start.size=routes.size
		_restore(keep_start)
	else:
		_render(true)
		if back and is_instance_valid(scroll):
			if spec.get("scroll",0)>0:scroll.set_deferred("scroll_vertical",spec.scroll)
			if spec.get("scroll_x",0)>0:_restore_horizontal.call_deferred(scroll,int(spec.scroll_x))
		if back and id=="phone":
			var mobile:=bg.get_node_or_null("PhoneStart") as Control
			if is_instance_valid(mobile):mobile.scroll.set_deferred("scroll_vertical",int(spec.get("phone_scroll",0)))
	frame.busy=true
	_trace_rule(from,id,back,spec,false)
	frame.motion_phase.emit(str(spec.kind),true,back)
	routes.begin(bg,spec,back)
func _restore_horizontal(target:ScrollContainer,offset:int)->void:
	# A fresh route begins at zero extent; wait for the HFlow's new range
	# before assigning an offset. Reapply at settle, after focus recalculates.
	var restored:=false
	for tick in 30:
		await get_tree().process_frame
		if not is_instance_valid(target) or target!=scroll:return
		var range_bar:=target.get_h_scroll_bar()
		if range_bar.max_value-range_bar.page>0.:
			if not restored or not frame.busy:target.scroll_horizontal=offset
			restored=true
			if not frame.busy:return

func _trace_rule(from:String,id:String,back:bool,spec:Dictionary,reversed:bool) -> void:
	if cap_mode or OS.get_environment("METRO_TRACE_CLASSIC")=="1":
		print("METRO_ROUTE_POLICY ",JSON.stringify({"from":from,"to":id,"back":back,"kind":spec.kind,"rule":spec.rule,"reduced":reduced,"sampled_reversal":reversed}))
func _cancel_tile_reorder() -> bool:
	var b:=phone_board if page=="phone" else board
	return is_instance_valid(b) and b.cancel_reorder()
func _open_platform_picker()->void:
	if is_instance_valid(dialog) and dialog.is_visible_in_tree():return
	if is_instance_valid(controller) and is_instance_valid(controller.text_pad) and controller.text_pad.visible:return
	android_ui.open()

func _platform_choose_root(id:String)->void:
	finish_android_full_entry()
	if is_instance_valid(context_menu):context_menu.close()
	navigation.clear()
	choosing=false
	page=id
	android_root=id
	_render()
	if not reduced and is_instance_valid(board):routes.prewarm_launch(board.tiles.get("launch_demo"))

func finish_android_full_entry()->void:
	if is_instance_valid(android_ui):android_ui.full_entry.finish()

func _notification(what:int)->void:
	if what==NOTIFICATION_WM_GO_BACK_REQUEST and is_instance_valid(android_ui):
		var tile_gesture:=_cancel_tile_reorder()
		if is_instance_valid(android_touch):android_touch.cancel()
		if not tile_gesture:android_ui.native_back()

func go_back()->void:
	if _cancel_tile_reorder():return
	var previous:=navigation.pop()
	if not previous.is_empty():_move(previous.page,true,previous.spec)
	elif is_instance_valid(android_ui):_open_platform_picker()

func _input(e:InputEvent) -> void:
	if e is InputEventJoypadButton or e is InputEventJoypadMotion:return
	if is_instance_valid(android_ui) and android_ui.is_open():
		if e.is_action_pressed("ui_cancel") and not e.is_echo():get_viewport().set_input_as_handled()
		return
	if is_instance_valid(controller) and controller.escape_text_pad(e):return
	# A parent and SubViewport can see Escape in either order. Give the
	# modal first refusal at the shell boundary, including a standalone panel.
	if is_instance_valid(frame):
		for overlay in frame.surface.get_children():
			if overlay.has_method("take_modal_key") and overlay.is_visible_in_tree():
				overlay.take_modal_key(e)
				return
	if e is InputEventKey and e.pressed and not e.echo and (e.keycode==KEY_MENU or (e.keycode==KEY_F10 and e.shift_pressed)):
		if page=="start" and frame and not frame.busy and is_instance_valid(board):
			var launch:Control=board.tiles.get("launch_demo")
			if is_instance_valid(launch) and launch.has_focus():
				_tile_menu("launch_demo")
				get_viewport().set_input_as_handled()
				return
	if e is InputEventMouseButton and not e.pressed and e.button_index==MOUSE_BUTTON_LEFT and frame and frame.busy and (routes.is_classic() or routes.spec.get("kind","")=="phone_tile" or (routes.is_launch() and page in ["launch_demo","launch_demo_legacy","launch_demo_hybrid"])) and e.position.x<54. and e.position.y>frame.size.y-52.:
		go_back()
		get_viewport().set_input_as_handled()
		return
	if not e.is_action_pressed("ui_cancel") or e.is_echo():return
	get_viewport().set_input_as_handled()
	_back_command()

func _back_command()->void:
	finish_android_full_entry()
	if is_instance_valid(android_ui) and android_ui.is_open():return
	if is_instance_valid(dialog) and dialog.is_visible_in_tree():
		dialog.close()
		return
	if page=="phone":
		var mobile:=bg.get_node_or_null("PhoneStart") as Control
		if is_instance_valid(mobile) and mobile.close_modes():return
	if _cancel_tile_reorder():return
	if is_instance_valid(context_menu) and context_menu.is_visible_in_tree():
		context_menu.close()
		return
	if is_instance_valid(bg):
		for option in bg.find_children("*","Button",true,false):
			if option.get_script()==Choice and option.expanded and option.is_visible_in_tree():
				option.grab_focus()
				option.set_expanded(false)
				return
	if is_instance_valid(appbar) and appbar.expanded:
		appbar.set_expanded(false)
		if is_instance_valid(appbar.toggle):appbar.toggle.grab_focus()
		return
	if page=="phone":
		var mobile:=bg.get_node_or_null("PhoneStart") as Control
		if is_instance_valid(mobile) and mobile.finish_selection():return
	if page=="start" and choosing:
		_command("select")
		return
	go_back()

func _choose_pins(stack:VBoxContainer)->void:
	Pages.pins(stack,all_ids,details,pinned,fg,reduced,func(id:String,on:bool):
		if on and not pinned.has(id):pinned.append(id)
		if not on:pinned.erase(id)
		_save(),func():_command("home"))
