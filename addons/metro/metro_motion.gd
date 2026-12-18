extends RefCounted
# Transient controls only; page changes use MetroFrame.
static func enter(c: Control,kind: String="slide",reduced:=false) -> Tween:
	var t:=c.create_tween().set_parallel(true)
	var original:=c.position
	c.pivot_offset=Vector2(c.size.x*.5,0)
	if reduced:
		t.tween_property(c,"modulate:a",1.,0.)
		return t
	c.modulate.a=0
	t.tween_property(c,"modulate:a",1.,.20)
	match kind:
		"swivel":
			c.scale.y=.12
			t.tween_property(c,"scale:y",1.,.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		"slide":
			c.position.y+=28.
			t.tween_property(c,"position",original,.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		"continuum":
			c.scale=Vector2.ONE*.92
			t.tween_property(c,"scale",Vector2.ONE,.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	return t
