extends RefCounted
## Flat, theme-aware visual states reserved for the classic modal control.
const T=preload("res://addons/metro/metro_tokens.gd")

static func paper(day:bool,phone:bool)->Color:
	if phone:return Color("#ebebeb") if day else Color("#242424")
	return Color("#f9f9f9") if day else Color("#252525")

static func ink(day:bool)->Color:
	return Color("#161616") if day else Color("#ffffff")

static func body_ink(day:bool)->Color:
	return Color("#373737") if day else Color("#e1e1e1")

static func block(fill:Color,edge:=Color.TRANSPARENT,border:=0)->StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=fill
	s.border_color=edge
	s.set_border_width_all(border)
	for side in [SIDE_LEFT,SIDE_RIGHT]:s.set_content_margin(side,9.)
	for side in [SIDE_TOP,SIDE_BOTTOM]:s.set_content_margin(side,5.)
	return s

static func command(b:Button,day:bool,phone:bool,primary:bool,accent:Color)->void:
	var text:=ink(day)
	var surface:=paper(day,phone)
	var disabled:=text.lerp(surface,.53)
	if phone:
		b.add_theme_stylebox_override("normal",block(Color.TRANSPARENT,text,2))
		b.add_theme_stylebox_override("hover",block(text.lerp(surface,.86),text,2))
		b.add_theme_stylebox_override("pressed",block(text,text,2))
		b.add_theme_color_override("font_pressed_color",surface)
	else:
		var base:=Color("#e4e4e4") if day else Color("#424242")
		var hover:=Color("#d7d7d7") if day else Color("#535353")
		var down:=Color("#c6c6c6") if day else Color("#696969")
		if primary:
			base=accent
			text=T.readable_ink(base)
			hover=base.lerp(text,.08)
			down=base.lerp(text,.19)
		b.add_theme_stylebox_override("normal",block(base))
		b.add_theme_stylebox_override("hover",block(hover))
		b.add_theme_stylebox_override("pressed",block(down))
		b.add_theme_color_override("font_pressed_color",T.readable_ink(down))
	var focus:=block(Color.TRANSPARENT,text,2)
	focus.draw_center=false
	for side in [SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM,SIDE_LEFT]:focus.set_expand_margin(side,-4.)
	b.add_theme_stylebox_override("focus",focus)
	b.add_theme_stylebox_override("disabled",block(Color.TRANSPARENT,disabled,2))
	for key in ["font_color","font_hover_color","font_focus_color"]:b.add_theme_color_override(key,text)
	b.add_theme_color_override("font_disabled_color",disabled)
