extends Control
var clock:=0.
var reduced_motion:=false
var accent:=Color("#25babe")
func _ready() -> void:
	custom_minimum_size.y=12
	mouse_filter=MOUSE_FILTER_IGNORE
func _process(dt: float) -> void:
	if not reduced_motion:
		clock=fmod(clock+dt,2.2)
		queue_redraw()
func _draw() -> void:
	for i in 5:
		var t:=clampf((clock-i*.095)/1.65,0.,1.) if not reduced_motion else .34+i*.065
		if t<=0. or t>=1.: continue
		var x:=.5+4.*pow(t-.5,3.)
		draw_circle(Vector2(size.x*x,size.y*.5),2.5,accent,true,-1,true)
