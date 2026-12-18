extends CheckButton
const Press=preload("res://addons/metro/metro_press.gd")
var reduced_motion:=false
var travel:=0.
var tween:Tween
func _ready() -> void:
	# Keep native CheckButton semantics; reserve native icon width and paint an
	# animated track in its right-aligned slot.
	var img:=Image.create_empty(46,20,false,Image.FORMAT_RGBA8)
	var texture:=ImageTexture.create_from_image(img)
	for kind in ["checked","unchecked","checked_disabled","unchecked_disabled"]:add_theme_icon_override(kind,texture)
	travel=1. if button_pressed else 0.
	toggled.connect(_toggle_switch)
	resized.connect(queue_redraw)
	theme_changed.connect(queue_redraw)
	Press.bind(self,func():return reduced_motion)
func _toggle_switch(on:bool) -> void:
	if tween:tween.kill()
	var to:=1. if on else 0.
	if reduced_motion:_seek(to)
	else:
		tween=create_tween()
		tween.tween_method(_seek,travel,to,.18*maxf(.25,absf(to-travel))).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
func _seek(t:float) -> void:
	travel=t
	queue_redraw()
func _draw() -> void:
	var fg:=get_theme_color("font_color","Button")
	var on:=Color("#006f76") if fg.get_luminance()<.4 else Color("#53c0c8")
	var control:=Rect2(size.x-56.,(size.y-17.)*.5,42.,17.)
	draw_rect(control,Color(fg,.07).lerp(Color(on,.9),travel))
	draw_rect(control,fg.lerp(on,travel),false,1.5,true)
	var knob:=Rect2(control.position+Vector2(3.+travel*24.,3.),Vector2(11.,11.))
	draw_rect(knob,fg.lerp(Color.WHITE if fg.get_luminance()<.4 else Color("#122a33"),travel))
