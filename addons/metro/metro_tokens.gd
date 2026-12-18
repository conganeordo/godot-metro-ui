extends RefCounted
const LIGHT = preload("res://addons/metro/fonts/MetroLight.tres")
const REGULAR = preload("res://addons/metro/fonts/MetroRegular.tres")
const CJK_LIGHT = preload("res://addons/metro/fonts/MetroCJKLight.tres")
const CJK = preload("res://addons/metro/fonts/MetroCJK.tres")
static func for_text(value:String, light:=false) -> Font:
	for i in value.length():
		var cp:=value.unicode_at(i)
		if cp>=0x2e80 and cp<=0x9fff:return CJK_LIGHT if light else CJK
	return LIGHT if light else REGULAR
const PHONE_ACCENTS = {"洋红":"#ff0097","紫色":"#a200ff","青绿":"#00aba9","青柠":"#8cbf26","棕色":"#996600","粉色":"#e671b8","橙色":"#f09609","蓝色":"#1ba1e2","红色":"#e51400","绿色":"#339933"}
static func fit_text(text:String,font:Font,points:int,width:float) -> String:
	if width<=0.:return ""
	if font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x<=width:return text
	var result:=text
	while not result.is_empty():
		result=result.left(result.length()-1)
		if font.get_string_size(result+"…",HORIZONTAL_ALIGNMENT_LEFT,-1,points).x<=width:return result+"…"
	return ""
static func readable_ink(background:Color)->Color:
	return Color.WHITE if background.srgb_to_linear().get_luminance()<=.179 else Color("#08161c")
const INK = Color("#101d28")
const PAPER = Color("#ffffff")
const ACCENT = Color("#007e83")
static func box(fill: Color, border := Color.TRANSPARENT, line := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(line)
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	return s
static func label(value: String, points: int, color: Color, light := false) -> Label:
	var l := Label.new()
	l.text = value
	l.add_theme_font_override("font", for_text(value,light))
	l.add_theme_font_size_override("font_size", points)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
static func icon(key: String) -> Texture2D:
	var path := "res://addons/metro/art/%s.svg" % key
	return load(path) as Texture2D if key.is_valid_identifier() and ResourceLoader.exists(path) else null
static func theme_for(day := false, accent := ACCENT) -> Theme:
	var t := Theme.new()
	var fg := Color("#162b35") if day else Color.WHITE
	var bg := Color("#f3f4ef") if day else Color("#182f3b")
	var dim := Color("#536974") if day else Color("#aec6cc")
	var selected_bg:=accent.darkened(.30) if day else accent.darkened(.17)
	while Color.WHITE.get_luminance()+.05 < 4.5*(selected_bg.srgb_to_linear().get_luminance()+.05):
		selected_bg=selected_bg.darkened(.10)
	t.default_font = REGULAR
	t.default_font_size = 17
	for kind in ["Button","OptionButton","LineEdit","TextEdit","CheckBox","CheckButton","MenuButton","SpinBox","ItemList","Tree","TabBar","PopupMenu","Label"]:
		t.set_color("font_color",kind,fg)
		t.set_color("font_hover_color",kind,fg)
		t.set_color("font_focus_color",kind,fg)
		t.set_color("font_pressed_color",kind,Color.WHITE)
		t.set_color("font_disabled_color",kind,dim)
	for kind in ["Button","OptionButton","MenuButton","LineEdit","TextEdit","ItemList","Tree","TabBar"]:
		t.set_stylebox("normal",kind,box(bg,dim,2))
		t.set_stylebox("hover",kind,box(bg,fg,2))
		t.set_stylebox("pressed",kind,box(selected_bg,selected_bg,2))
		t.set_stylebox("disabled",kind,box(bg,dim,1))
		var focus := box(Color.TRANSPARENT,fg,2)
		focus.draw_center = false
		t.set_stylebox("focus",kind,focus)
	for kind in ["CheckButton","CheckBox"]:
		t.set_color("font_pressed_color",kind,fg)
		t.set_color("font_hover_pressed_color",kind,fg)
	for kind in ["OptionButton","MenuButton","Button"]:
		t.set_stylebox("hover_pressed",kind,box(selected_bg,selected_bg,2))
		t.set_color("font_hover_pressed_color",kind,Color.WHITE)
	t.set_color("font_selected_color","ItemList",Color.WHITE)
	t.set_color("font_hovered_color","ItemList",fg)
	t.set_color("font_hovered_selected_color","ItemList",Color.WHITE)
	var list_box:=box(bg,dim,1)
	list_box.set_content_margin_all(5.)
	t.set_stylebox("panel","ItemList",list_box)
	t.set_color("guide_color","ItemList",Color(dim,.28))
	for key in ["selected","selected_focus"]:
		var selected_style:=box(selected_bg)
		selected_style.set_content_margin_all(2.)
		t.set_stylebox(key,"ItemList",selected_style)
	for k in ["HScrollBar","VScrollBar"]:
		var rail:=box(bg)
		var thumb:=box(dim)
		rail.set_content_margin_all(3.)
		thumb.set_content_margin_all(3.)
		t.set_stylebox("scroll",k,rail)
		t.set_stylebox("scroll_focus",k,rail)
		t.set_stylebox("grabber",k,thumb)
		t.set_stylebox("grabber_highlight",k,box(fg))
		t.set_stylebox("grabber_pressed",k,box(fg))
	t.set_stylebox("hovered","ItemList",box(bg.lerp(fg,.12)))
	t.set_color("font_placeholder_color","LineEdit",dim)
	t.set_color("font_selected_color","LineEdit",Color.WHITE)
	t.set_color("selection_color","LineEdit",selected_bg)
	t.set_color("caret_color","LineEdit",fg)
	t.set_color("font_uneditable_color","LineEdit",dim)
	t.set_stylebox("panel","Panel",box(bg,dim,1))
	t.set_stylebox("panel","PopupMenu",box(bg,dim,1))
	t.set_stylebox("hover","PopupMenu",box(selected_bg))
	t.set_color("font_hover_color","PopupMenu",Color.WHITE)
	t.set_color("font_color","ProgressBar",fg)
	t.set_color("font_outline_color","ProgressBar",Color.TRANSPARENT)
	t.set_stylebox("panel","PanelContainer",box(bg))
	t.set_stylebox("background","ProgressBar",box(dim.darkened(.4)))
	t.set_stylebox("fill","ProgressBar",box(accent))
	for k in ["HSlider","VSlider"]:
		t.set_stylebox("slider",k,box(dim))
		t.set_stylebox("grabber_area",k,box(accent))
	var variant: String="light" if day else "dark"
	for key in ["checked","unchecked","radio_checked","radio_unchecked"]:
		var asset:String={"checked":"checked","unchecked":"unchecked","radio_checked":"radio_on","radio_unchecked":"radio_off"}[key]
		t.set_icon(key,"CheckBox",icon("ui_"+asset+"_"+variant))
		t.set_icon(key+"_disabled","CheckBox",icon("ui_"+asset+"_"+variant))
	for key in ["checked","unchecked"]:
		var texture:=icon("ui_switch_"+("on" if key=="checked" else "off")+"_"+variant)
		t.set_icon(key,"CheckButton",texture)
		t.set_icon(key+"_disabled","CheckButton",texture)
	for kind in ["CheckBox","CheckButton"]:
		for state in ["normal","pressed","disabled","hover_pressed","hover"]:
			t.set_stylebox(state,kind,box(Color.TRANSPARENT))
	for k in ["HSlider","VSlider"]:
		t.set_icon("grabber",k,icon("ui_grab_"+variant))
		t.set_icon("grabber_highlight",k,icon("ui_grab_"+variant))
	return t
