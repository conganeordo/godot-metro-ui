extends Control
var ink:=Color.WHITE
var mid:=Color.LIGHT_GRAY
var theme_color:=Color.SKY_BLUE
var reduced_motion:=false
var journey:=false
var cursor:=0.
var motion:Tween
func _ready() -> void:
	custom_minimum_size.y=146.
	mouse_filter=MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)
func select(i:int) -> void:
	if motion:motion.kill()
	if reduced_motion:_seek(float(i))
	else:
		motion=create_tween()
		motion.tween_method(_seek,cursor,float(i),.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
func _seek(value:float) -> void:
	cursor=value
	queue_redraw()
func _draw() -> void:
	var left:=25.
	var right:=maxf(left+50.,size.x-34.)
	var y:=size.y*.50
	var points:=PackedVector2Array([Vector2(left,y+28.),Vector2((right+left)*.5,y+28.),Vector2(right,y-28.)])
	if journey:
		points[0].y=y
		points[1].y=y
		points[2].y=y
	else:
		draw_polyline(PackedVector2Array([points[0]-Vector2(0,29),points[1]-Vector2(0,29),points[2]-Vector2(0,29)]),Color(mid,.45),3.,true)
	draw_polyline(points,theme_color,5.,true)
	for p in points:
		draw_circle(p,8.,theme_color,true,-1.,true)
		draw_circle(p,4.,ink,true,-1.,true)
	var k:=mini(1,floori(cursor))
	var pos:=points[k].lerp(points[k+1],cursor-k)
	draw_circle(pos,13.,ink,false,2.,true)
