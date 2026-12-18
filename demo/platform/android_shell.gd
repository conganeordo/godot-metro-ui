extends Control
## Android launch home, orientation and system insets. Windows never mounts this scene.
const T=preload("res://addons/metro/metro_tokens.gd")
const UI=preload("res://demo/shell/demo_ui.gd")
const Spatial=preload("res://addons/metro/internal/spatial_focus.gd")
const MODE_NAMES=["Full 横屏","Full 竖屏","Phone 横屏","Phone 竖屏"]
const MODE_IDS=["FullLandscape","FullPortrait","PhoneLandscape","PhonePortrait"]
const MODE_LABELS=["Full 横屏  ·  推荐","Full 竖屏","Phone 横屏","Phone 竖屏"]
var mode:=0
var full_entry_seen:=false
var full_entry:Node
var host:Control
var picker:ColorRect
var chooser_scroll:ScrollContainer
var options:BoxContainer
var title:Label
var cards:GridContainer
var strip_choice:CheckButton
var test_mode:=false
var _safe:=Rect2()
var _last_extent:=Vector2i.ZERO
var _last_native_back:=-1

func bind(shell:Control,fixture:bool)->void:
	host=shell
	test_mode=fixture
	full_entry=preload("res://demo/platform/android_full_entry.gd").new()
	full_entry.name="FullEntryMotion"
	add_child(full_entry)
	mouse_filter=MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	resized.connect(_fit)
	get_window().size_changed.connect(_fit)
	_request_rotation()
	open()
	_fit.call_deferred()

func _request_rotation()->void:
	if test_mode:
		get_window().size=Vector2i(360,690) if mode%2 else Vector2i(736,380)
		return
	DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_PORTRAIT if mode%2 else DisplayServer.SCREEN_SENSOR_LANDSCAPE)

func _process(_delta:float)->void:
	if not test_mode and DisplayServer.has_feature(DisplayServer.FEATURE_ORIENTATION):
		var rect:=_platform_rect()
		if rect!=_safe:_fit()

func _platform_rect()->Rect2:
	if test_mode:return Rect2(Vector2(4,6),size-Vector2(8,16))
	var win:=get_window()
	var pixels:=Rect2(Vector2(win.position),Vector2(win.size))
	if not pixels.has_area():return Rect2(Vector2.ZERO,size)
	var safe_px:=Rect2(DisplayServer.get_display_safe_area()).intersection(pixels)
	# The OS can briefly report coordinates for the old orientation.
	if not safe_px.has_area() or safe_px.size.x<pixels.size.x*.56 or safe_px.size.y<pixels.size.y*.56:
		return Rect2(Vector2.ZERO,size)
	var ratio:=size/pixels.size
	return Rect2((safe_px.position-pixels.position)*ratio,safe_px.size*ratio)

func _fit()->void:
	if not is_instance_valid(host) or not is_instance_valid(host.frame):return
	var win:=get_window()
	if not test_mode and win.size!=_last_extent and win.size.x>0 and win.size.y>0:
		_last_extent=win.size
		# Work in roughly Android dp, without shrinking the short axis below 320.
		var max_scale:=maxf(1.,float(mini(win.size.x,win.size.y))/320.)
		var density:=clampf(float(DisplayServer.screen_get_dpi())/160.,1.,max_scale)
		win.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		win.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_EXPAND
		win.content_scale_size=Vector2i((Vector2(win.size)/density).round())
	if size.x<1. or size.y<1.:return
	_safe=_platform_rect()
	host.frame.offset_left=_safe.position.x
	host.frame.offset_right=_safe.end.x-size.x
	host.frame.offset_top=_safe.position.y
	host.frame.offset_bottom=_safe.end.y-size.y
	if is_open():_fit_picker()

func is_open()->bool:
	return is_instance_valid(picker)

func open()->void:
	if is_open() or host.frame.busy:return
	full_entry.finish()
	host.frame.canvas.gui_disable_input=true
	host.frame.hide()
	theme=T.theme_for(host.day,host.accent)
	picker=ColorRect.new()
	picker.name="AndroidLauncher"
	picker.color=Color("#f1f3ee") if host.day else Color("#102b38")
	picker.mouse_filter=MOUSE_FILTER_STOP
	add_child(picker)
	picker.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	chooser_scroll=ScrollContainer.new()
	chooser_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	chooser_scroll.follow_focus=true
	picker.add_child(chooser_scroll)
	chooser_scroll.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	options=BoxContainer.new()
	options.size_flags_horizontal=SIZE_EXPAND_FILL
	options.size_flags_vertical=SIZE_EXPAND_FILL
	options.alignment=BoxContainer.ALIGNMENT_CENTER
	chooser_scroll.add_child(options)
	var intro:=VBoxContainer.new()
	intro.size_flags_vertical=SIZE_SHRINK_CENTER
	options.add_child(intro)
	var ink:=Color("#132f38") if host.day else Color.WHITE
	title=T.label("Metro UI",52,ink,true)
	title.name="LauncherTitle"
	intro.add_child(title)
	intro.add_child(T.label("选择打开方式",20,ink))
	var choices:=VBoxContainer.new()
	choices.size_flags_horizontal=SIZE_EXPAND_FILL
	choices.size_flags_vertical=SIZE_SHRINK_CENTER
	choices.add_theme_constant_override("separation",8)
	options.add_child(choices)
	cards=GridContainer.new()
	cards.columns=2
	cards.size_flags_horizontal=SIZE_EXPAND_FILL
	cards.size_flags_vertical=SIZE_SHRINK_CENTER
	cards.add_theme_constant_override("h_separation",8)
	cards.add_theme_constant_override("v_separation",8)
	choices.add_child(cards)
	for i in MODE_NAMES.size():
		var button:=UI.button(cards,MODE_LABELS[i],func():select(i),host.reduced)
		button.name=MODE_IDS[i]
		button.alignment=HORIZONTAL_ALIGNMENT_LEFT
		button.size_flags_horizontal=SIZE_EXPAND_FILL
		button.accessibility_name=MODE_NAMES[i]+("，推荐" if i==0 else "")
		_style_card(button,i)
	strip_choice=CheckButton.new()
	strip_choice.name="FullLandscapeSingleRow"
	strip_choice.text="Full 横屏 · 单行横滑"
	strip_choice.add_theme_font_override("font",T.for_text(strip_choice.text))
	strip_choice.add_theme_font_size_override("font_size",16)
	strip_choice.custom_minimum_size.y=48.
	strip_choice.accessibility_name="Full 横屏：单行横滑；关闭后自动换行"
	strip_choice.set_pressed_no_signal(host.android_full_strip)
	choices.add_child(strip_choice)
	strip_choice.toggled.connect(func(active:bool):
		host.android_full_strip=active
		host._save())
	_fit()
	# A visible outline belongs to keyboard/controller mode, not to splash boot.
	if is_instance_valid(host.controller) and host.controller.pad.active:cards.get_child(0).grab_focus()

func _style_card(button:Button,index:int)->void:
	var base:Color=host.accent if index==0 else (Color("#dbe5e2") if host.day else Color("#234552"))
	for state in ["normal","hover","pressed","hover_pressed"]:
		var shade:=base
		if state=="hover":shade=base.lerp(Color.WHITE if not host.day else Color.BLACK,.10)
		if state in ["pressed","hover_pressed"]:shade=base.lerp(Color.BLACK,.22)
		var style:=T.box(shade)
		style.set_content_margin(SIDE_LEFT,12.)
		style.set_content_margin(SIDE_RIGHT,8.)
		button.add_theme_stylebox_override(state,style)
		button.add_theme_color_override("font_color" if state=="normal" else "font_"+state+"_color",T.readable_ink(shade))

func _fit_picker()->void:
	var width:=_safe.size.x
	var height:=_safe.size.y
	var horizontal:=width>=575. and width>height
	var pad:=clampf(width*.045,14.,42.)
	# Constrain line length on tablets without hurting narrow instances.
	var side:=maxf(pad,(width-900.)*.5)
	var bounds:=Rect2(_safe.position+Vector2(side,pad),_safe.size-Vector2(2.*side,2.*pad))
	options.vertical=not horizontal
	chooser_scroll.offset_left=bounds.position.x
	chooser_scroll.offset_top=bounds.position.y
	chooser_scroll.offset_right=bounds.end.x-size.x
	chooser_scroll.offset_bottom=bounds.end.y-size.y
	options.add_theme_constant_override("separation",32 if horizontal else 22)
	title.add_theme_font_size_override("font_size",48 if horizontal else 42)
	for button in cards.get_children():
		button.custom_minimum_size.y=clampf(height*(.23 if horizontal else .14),58.,96.)
		button.add_theme_font_size_override("font_size",16 if width<365. else 18)

func move_focus(direction:Vector2i)->void:
	var current:=get_viewport().gui_get_focus_owner()
	var points:=Spatial.points(picker)
	if not is_instance_valid(current) or not picker.is_ancestor_of(current):
		if not points.is_empty():points[0].grab_focus()
		return
	var next:=Spatial.adjacent(current,points,direction)
	if is_instance_valid(next):next.grab_focus()

func accept_focus()->void:
	var target:=get_viewport().gui_get_focus_owner() as Button
	if target==strip_choice:strip_choice.button_pressed=not strip_choice.button_pressed
	elif is_instance_valid(target) and picker.is_ancestor_of(target):target.pressed.emit()
	elif cards.get_child_count()>0:cards.get_child(0).grab_focus()

func select(choice:int)->void:
	if choice<0 or choice>=MODE_NAMES.size() or not is_open():return
	picker.hide()
	picker.queue_free()
	picker=null
	mode=choice
	_request_rotation()
	host._platform_choose_root("phone" if mode>=2 else "start")
	host.frame.show()
	host.frame.canvas.gui_disable_input=false
	if choice<2 and not full_entry_seen:
		full_entry_seen=true
		if not host.reduced and is_instance_valid(host.board):full_entry.begin(host.board)
	if is_instance_valid(host.controller):host.controller._settled.call_deferred()

func native_back()->void:
	if _last_native_back==Engine.get_process_frames():return
	_last_native_back=Engine.get_process_frames()
	if is_open():return
	if is_instance_valid(host.controller) and host.controller.close_text_pad_for_back():return
	host._back_command()
