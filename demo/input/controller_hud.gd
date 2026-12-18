extends Control

const T=preload("res://addons/metro/metro_tokens.gd")
var focus_rect:=Rect2()
var guide:=PanelContainer.new()
var label:Label

func _ready()->void:
	mouse_filter=MOUSE_FILTER_IGNORE
	z_index=245
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	guide.mouse_filter=MOUSE_FILTER_IGNORE
	var block:=StyleBoxFlat.new()
	block.bg_color=Color(0.,0.,0.,.89)
	block.border_color=Color("#5b747c")
	block.set_border_width_all(1)
	block.set_content_margin(SIDE_LEFT,11)
	block.set_content_margin(SIDE_RIGHT,11)
	block.set_content_margin(SIDE_TOP,5)
	block.set_content_margin(SIDE_BOTTOM,5)
	guide.add_theme_stylebox_override("panel",block)
	add_child(guide)
	label=T.label("",13,Color.WHITE)
	label.mouse_filter=MOUSE_FILTER_IGNORE
	guide.add_child(label)

func update_tip(bounds:Rect2,text:String,rail:=Rect2())->void:
	var redraw:=bounds!=focus_rect
	focus_rect=bounds
	var face:=T.for_text(text)
	var display:=text
	if rail.has_area() and face.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1.,13).x>rail.size.x-26.:
		var chunks:=text.replace("  ·  ","  ").split("  ",false)
		if chunks.size()>=3:
			var middle:=ceili(chunks.size()*.5)
			display="  ".join(chunks.slice(0,middle))+"\n"+"  ".join(chunks.slice(middle))
	if label.text!=display:
		label.text=display
		label.add_theme_font_override("font",face)
		label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	guide.size=guide.get_combined_minimum_size()
	var at:=Vector2(maxf(6.,(size.x-guide.size.x)*.5),maxf(2.,size.y-91.))
	if rail.has_area() and rail.size.x>=guide.size.x+4. and rail.size.y>=guide.size.y:
		at=rail.get_center()-guide.size*.5
	if bounds.intersects(Rect2(at,guide.size).grow(8.)):at.y=9.
	guide.position=at.round()
	if redraw:queue_redraw()

func _draw()->void:
	# Two-tone outline stays visible against both the current tile and bright art.
	if not focus_rect.has_area():return
	var r:=focus_rect.grow(1.).intersection(Rect2(Vector2(3.,3.),size-Vector2(6.,6.)))
	if not r.has_area():return
	draw_rect(r,Color.BLACK,false,6.)
	draw_rect(r,Color.WHITE,false,2.)
