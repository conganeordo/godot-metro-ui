extends RefCounted
## Builds the showcase from display values and explicit actions, without a shell back-reference.
const T=preload("res://addons/metro/metro_tokens.gd")
const UI=preload("res://demo/shell/demo_ui.gd")
const Pivot=preload("res://addons/metro/metro_pivot.gd")
const Press=preload("res://addons/metro/metro_press.gd")
const Switch=preload("res://addons/metro/metro_toggle.gd")
const Choice=preload("res://addons/metro/metro_choice.gd")
const ProgressDots=preload("res://addons/metro/metro_progress.gd")

class StationFilterState extends RefCounted:
	var direction:=2
	var search:=""
	var accessible:=false
	var express:=false

static func build(stack:VBoxContainer,palette:Dictionary,filter_state:StationFilterState,commands:Dictionary)->Control:
	var reduced:bool=palette.reduced
	var pivot:=Pivot.new()
	pivot.reduced_motion=reduced
	pivot.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	stack.add_child(pivot)
	pivot.add_page("外观",_appearance(reduced,palette.day,palette.live,palette.accent,palette.muted,commands))
	pivot.add_page("输入与列表",_stations(reduced,filter_state))
	pivot.add_page("进度",_meter(reduced,palette.fg))
	pivot.add_page("更多控件",_other(reduced,palette.fg,commands["panorama"]))
	return pivot

static func _appearance(reduced:bool,day:bool,live:bool,accent:Color,muted:Color,commands:Dictionary)->Control:
	var p:=VBoxContainer.new()
	p.add_theme_constant_override("separation",11)
	p.add_child(T.label("强调色",20,muted,true))
	var accents:=HFlowContainer.new()
	p.add_child(accents)
	for name_ in T.PHONE_ACCENTS:
		var swatch:String=T.PHONE_ACCENTS[name_]
		var button:=Button.new()
		button.custom_minimum_size=Vector2(43,29)
		button.text="✓" if Color(swatch).is_equal_approx(accent) else ""
		button.tooltip_text=name_+" "+swatch
		button.accessibility_name=button.tooltip_text
		var color:=Color(swatch)
		var ink:=T.readable_ink(color)
		button.add_theme_stylebox_override("normal",T.box(color))
		button.add_theme_stylebox_override("hover",T.box(color,ink,2))
		button.add_theme_stylebox_override("pressed",T.box(color,ink,3))
		button.add_theme_color_override("font_color",ink)
		button.add_theme_color_override("font_hover_color",ink)
		button.add_theme_color_override("font_pressed_color",ink)
		Press.bind(button,func():return reduced)
		button.pressed.connect(func():commands["accent"].call(Color(swatch)))
		accents.add_child(button)
	var boxes: Array=[["浅色主题",day,"theme"],["动态磁贴",live,"live"],["减少动态效果",reduced,"motion"]]
	for item in boxes:
		var b:=Switch.new()
		b.reduced_motion=reduced
		b.name="Setting_"+str(item[2])
		b.text=item[0]
		b.button_pressed=item[1]
		b.toggled.connect(func(_on:bool):commands["toggle"].call(item[2]))
		p.add_child(b)
	var acts:=HFlowContainer.new()
	p.add_child(acts)
	UI.button(acts,"打开对话框",commands["confirm_reset"],reduced).name="ShowDialog"
	UI.button(acts,"显示提示",commands["toast"],reduced).name="ShowToast"
	return p

static func _stations(reduced:bool,filter_state:StationFilterState)->Control:
	var q:=VBoxContainer.new()
	q.add_theme_constant_override("separation",9)
	var search:=LineEdit.new()
	search.name="StationSearch"
	search.placeholder_text="搜索车站"
	q.add_child(search)
	var list:=ItemList.new()
	list.name="StationList"
	list.custom_minimum_size.y=104
	q.add_child(list)
	var places:Array=[
		{"label":"中央站","dir":0,"access":true,"express":true},
		{"label":"东岸","dir":1,"access":true,"express":false},
		{"label":"港口","dir":1,"access":false,"express":true},
		{"label":"博物馆","dir":0,"access":false,"express":false},
		{"label":"老城","dir":0,"access":true,"express":false}]
	var menu:=Choice.new()
	menu.name="StationChoice"
	menu.reduced_motion=reduced
	for value in ["北行","南行","全部方向"]:menu.add_item(value)
	menu.select(filter_state.direction)
	q.add_child(menu)
	var check:=CheckBox.new()
	check.name="AccessibilityOnly"
	check.text="只显示无障碍站点"
	check.button_pressed=filter_state.accessible
	q.add_child(check)
	Press.bind(check,func():return reduced)
	var radio:=HBoxContainer.new()
	q.add_child(radio)
	var group:=ButtonGroup.new()
	var row_tween:Array[Tween]=[]
	var filter:=func(animate:bool):
		list.clear()
		for value in places:
			if filter_state.direction!=2 and value.dir!=filter_state.direction:continue
			if filter_state.accessible and not value.access:continue
			if filter_state.express and not value.express:continue
			if filter_state.search.is_empty() or str(value.label).contains(filter_state.search):
				list.add_item(value.label)
		if not row_tween.is_empty():
			row_tween[0].kill()
			row_tween.clear()
		list.modulate.a=1.
		if animate and not reduced:
			list.modulate.a=.61
			var tween:=list.create_tween()
			row_tween.append(tween)
			tween.tween_property(list,"modulate:a",1.,.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	for name_ in ["普通","直达"]:
		var rb:=CheckBox.new()
		rb.button_group=group
		var express:bool=name_=="直达"
		rb.button_pressed=express==filter_state.express
		rb.text=name_
		rb.name="RadioExpress" if express else "RadioAll"
		radio.add_child(rb)
		Press.bind(rb,func():return reduced)
		rb.toggled.connect(func(on:bool):
			if on:filter_state.express=express;filter.call(true))
	search.text=filter_state.search
	filter.call(false)
	search.text_changed.connect(func(term:String):filter_state.search=term.strip_edges();filter.call(true))
	check.toggled.connect(func(on:bool):filter_state.accessible=on;filter.call(true))
	menu.item_selected.connect(func(index:int):filter_state.direction=index;filter.call(true))
	return q

static func _meter(reduced:bool,fg:Color)->Control:
	var r:=VBoxContainer.new()
	r.add_theme_constant_override("separation",16)
	r.add_child(T.label("进度",23,fg))
	var meter:=ProgressBar.new()
	meter.name="ProgressMeter"
	meter.value=60
	meter.custom_minimum_size.y=24
	r.add_child(meter)
	var slider:=HSlider.new()
	slider.name="ProgressSlider"
	slider.value=60
	var fill_motion:Array[Tween]=[]
	slider.value_changed.connect(func(v):
		if not fill_motion.is_empty():
			fill_motion[0].kill()
			fill_motion.clear()
		if reduced:meter.value=v
		else:
			var tween:=meter.create_tween()
			fill_motion.append(tween)
			tween.tween_property(meter,"value",v,.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT))
	r.add_child(slider)
	var dots:=ProgressDots.new()
	dots.reduced_motion=reduced
	r.add_child(dots)
	return r

static func _other(reduced:bool,fg:Color,open_panorama:Callable)->Control:
	var extra:=VBoxContainer.new()
	extra.add_theme_constant_override("separation",12)
	var password:=LineEdit.new()
	password.name="PasswordSample"
	password.placeholder_text="密码输入示例"
	password.secret=true
	password.secret_character="•"
	extra.add_child(password)
	var reveal:=UI.button(extra,"按住查看",func():pass,reduced)
	reveal.name="PasswordReveal"
	reveal.button_down.connect(func():password.secret=false)
	reveal.button_up.connect(func():password.secret=true)
	reveal.focus_exited.connect(func():password.secret=true)
	var ink:=preload("res://addons/metro/metro_ink.gd").new()
	ink.name="InkSample"
	ink.ink=fg
	ink.accessibility_name="手写画板"
	extra.add_child(ink)
	var area:=TextEdit.new()
	area.name="MultilineSample"
	area.placeholder_text="笔记（可换行）"
	area.wrap_mode=TextEdit.LINE_WRAPPING_BOUNDARY
	area.custom_minimum_size.y=95.
	extra.add_child(area)
	UI.button(extra,"清除笔迹",ink.clear,reduced).name="ClearInk"
	var link:=LinkButton.new()
	link.text="查看全景"
	link.name="PanoramaLink"
	link.pressed.connect(open_panorama)
	extra.add_child(link)
	return extra
