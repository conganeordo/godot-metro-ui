extends Button
var reduced_motion:=false
var feedback:=0.
var motion:Tween
var down:=false
func _ready() -> void:
	custom_minimum_size=Vector2(38,38)
	icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
	expand_icon=true
	add_theme_constant_override("icon_max_width",20)
	for key in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
		add_theme_stylebox_override(key,StyleBoxEmpty.new())
	mouse_entered.connect(_retarget)
	mouse_exited.connect(_retarget)
	focus_entered.connect(_retarget)
	focus_exited.connect(_retarget)
	button_down.connect(func():down=true;_retarget())
	button_up.connect(func():down=false;_retarget())
	theme_changed.connect(queue_redraw)
func _retarget() -> void:
	if motion:motion.kill()
	var to:=1. if down else (.55 if is_hovered() or has_focus() else 0.)
	if reduced_motion:_sample(to)
	else:
		motion=create_tween()
		motion.tween_method(_sample,feedback,to,.13).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
func _sample(v:float) -> void:
	feedback=v
	queue_redraw()
func _draw() -> void:
	var ink:=get_theme_color("font_color","Button")
	var center:=size*.5
	var radius:=minf(size.x,size.y)*.5-2.-maxf(0.,feedback-.55)*5.
	draw_circle(center,radius,Color(ink,feedback*.25),true,-1.,true)
	draw_circle(center,radius,ink,false,1.75,true)
	if has_focus():draw_circle(center,radius+2.2,ink,false,.75,true)
