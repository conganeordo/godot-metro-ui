extends Control
var ink:=Color.WHITE
var strokes:Array[PackedVector2Array]=[]
var active:=false
func _ready() -> void:
	custom_minimum_size.y=120
	focus_mode=FOCUS_ALL
	resized.connect(queue_redraw)
func _gui_input(e:InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
		active=e.pressed
		grab_focus()
		if active:strokes.append(PackedVector2Array([e.position/size]))
		accept_event()
		queue_redraw()
	elif e is InputEventMouseMotion and active and not strokes.is_empty():
		var line:=strokes.pop_back() as PackedVector2Array
		line.append((e.position/size).clamp(Vector2.ZERO,Vector2.ONE))
		strokes.append(line)
		accept_event()
		queue_redraw()
func clear() -> void:
	strokes.clear()
	queue_redraw()
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color(ink,.24),false,1.0,true)
	for line in strokes:
		if line.size()==1:draw_circle(line[0]*size,2.,ink,true,-1.,true)
		elif line.size()>1:
			var pixels:=PackedVector2Array()
			for point in line:pixels.append(point*size)
			draw_polyline(pixels,ink,2.,true)
