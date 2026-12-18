extends RefCounted
## Shared desktop frame layout. Scene router mounts content between title and bar.
const T=preload("res://addons/metro/metro_tokens.gd")
const UI=preload("res://demo/shell/demo_ui.gd")
const Bar=preload("res://addons/metro/metro_appbar.gd")

static func body(root:Control,page:String,heading:String,fg:Color,reduced:bool,open_directory:Callable)->Dictionary:
	var shell:=VBoxContainer.new()
	shell.add_theme_constant_override("separation",0)
	root.add_child(shell)
	shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var heading_inset:=MarginContainer.new()
	shell.add_child(heading_inset)
	var scroll:=ScrollContainer.new()
	preload("res://addons/metro/metro_scroll_fx.gd").bind(scroll,func():return reduced)
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	shell.add_child(scroll)
	var margin:=MarginContainer.new()
	margin.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(margin)
	var stack:=VBoxContainer.new()
	stack.add_theme_constant_override("separation",30)
	margin.add_child(stack)
	var title_box:=VBoxContainer.new()
	title_box.add_theme_constant_override("separation",0)
	heading_inset.add_child(title_box)
	var headline:=T.label(heading,62,fg,true)
	headline.name="RouteTitle"
	var title_row:=HFlowContainer.new()
	title_row.add_theme_constant_override("h_separation",20)
	title_box.add_child(title_row)
	title_row.add_child(headline)
	if page=="start":
		var spring:=Control.new()
		spring.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		title_row.add_child(spring)
		var overview:=UI.button(title_row,"全部页面  ›",open_directory,reduced)
		overview.name="OpenAll"
		overview.flat=true
		overview.custom_minimum_size.y=40
		overview.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	return {"shell":shell,"heading_inset":heading_inset,"scroll":scroll,"margin":margin,"stack":stack,"title_box":title_box,"headline":headline}

static func commands(shell:VBoxContainer,page:String,day:bool,reduced:bool,has_launch:bool,command:Callable,android:=false,layout_command:="")->Control:
	var appbar:=Bar.new()
	appbar.name="AppBar"
	appbar.more_title="更多命令"
	appbar.touch_menu=android
	appbar.reduced_motion=reduced
	shell.add_child(appbar)
	appbar.add_theme_stylebox_override("panel",T.box(Color("#dbe2de") if day else Color("#182e3b")))
	var primary: Array
	if page=="start":
		primary=[{"id":"select","label":"选择","icon":"check"},{"id":"controls","label":"设置","icon":"library"},{"id":"live","label":"动态磁贴","icon":"play"}]
	else:
		primary=[{"id":"back","label":"返回","icon":"back"},{"id":"home","label":"开始","icon":"map"},{"id":"controls","label":"设置","icon":"library"}]
	var overflow:Array=[{"id":"all","label":"全部页面"},{"id":"theme","label":"切换浅色／深色"},{"id":"motion","label":"减少动态效果"},{"id":"phone","label":"手机开始屏"},{"id":"reset","label":"恢复全部磁贴"}]
	if page=="start" and has_launch:
		overflow.insert(1,{"id":"launch_legacy","label":"播放旧版启动动效"})
		overflow.insert(2,{"id":"launch_hybrid","label":"播放折中版启动动效"})
	if not layout_command.is_empty():overflow.insert(0,{"id":"android_toggle_wrap","label":layout_command})
	if android:overflow.append({"id":"android_launcher","label":"打开方式"})
	appbar.setup(primary,overflow)
	appbar.command.connect(command)
	return appbar
