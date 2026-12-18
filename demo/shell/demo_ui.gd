extends RefCounted
## Shared shell widget factories. Callers own navigation and preferences.
const T=preload("res://addons/metro/metro_tokens.gd")
const Press=preload("res://addons/metro/metro_press.gd")

static func button(parent:Control,title:String,callback:Callable,reduced:bool)->Button:
	var b:=Button.new()
	b.text=title
	b.add_theme_font_override("font",T.for_text(title))
	b.pressed.connect(callback)
	parent.add_child(b)
	Press.bind(b,func():return reduced)
	return b

static func toast(surface:Control,message:String,reduced:bool)->void:
	var l:=T.label(message,17,Color.WHITE)
	var p:=PanelContainer.new()
	p.name="MetroToast"
	p.mouse_filter=Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel",T.box(Color("#176c71")))
	p.add_child(l)
	surface.add_child(p)
	p.size=p.get_combined_minimum_size()
	p.position=Vector2(maxf(6,surface.size.x-p.size.x-22),22)
	preload("res://addons/metro/metro_motion.gd").enter(p,"slide",reduced)
	surface.get_tree().create_timer(1.8).timeout.connect(func(): if is_instance_valid(p):p.queue_free())

static func confirm(surface:Control,heading:String,body:String,yes:Callable,reduced:bool,options:Dictionary={})->Control:
	var dialog:=preload("res://addons/metro/metro_notice.gd").new()
	dialog.presentation=options.get("profile","auto")
	dialog.light_theme=options.get("theme",-1)
	dialog.accent=options.get("accent",T.ACCENT)
	dialog.input_scope=options.get("scope")
	dialog.back_target=options.get("back")
	dialog.default_id="cancel"
	surface.add_child(dialog)
	dialog.present(heading,body,[{"id":"confirm","label":options.get("action","确认")},{"id":"cancel","label":"取消"}],reduced)
	dialog.chosen.connect(func(k): if k=="confirm":yes.call())
	return dialog
