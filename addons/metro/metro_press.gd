extends RefCounted
## Retargets feedback from the currently drawn state, including rapid release.
static func bind(button:BaseButton, reduced:Callable=Callable()) -> void:
	var update:=func():
		var down:=bool(button.get_meta("_metro_phys",false))
		var hover:=button.is_hovered() or button.has_focus()
		var previous:Tween=button.get_meta("_metro_press") if button.has_meta("_metro_press") else null
		if previous:previous.kill()
		var hard:=reduced.is_valid() and bool(reduced.call())
		var factor:=.94 if down else 1.
		var glow:=.85 if down else (1. if hover else .96)
		button.pivot_offset=button.size*.5
		if hard:
			button.scale=Vector2.ONE
			button.modulate=Color.WHITE
			return
		var tween:=button.create_tween().set_parallel()
		tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.tween_property(button,"scale",Vector2.ONE*factor,.09 if down else .14)
		tween.tween_property(button,"modulate",Color(glow,glow,glow),.12)
		button.set_meta("_metro_press",tween)
	button.mouse_entered.connect(update)
	button.mouse_exited.connect(update)
	button.focus_entered.connect(update)
	button.focus_exited.connect(update)
	button.button_down.connect(func(): button.set_meta("_metro_phys",true);update.call())
	button.button_up.connect(func(): button.set_meta("_metro_phys",false);update.call())
