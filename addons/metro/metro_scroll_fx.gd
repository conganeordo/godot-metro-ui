extends RefCounted
## Adds a transient scroll position indicator without changing the native
## scroll range, wheel behavior, focus-follow or clipping.
static func bind(scroll:ScrollContainer, reduced:Callable=Callable()) -> void:
	for bar in [scroll.get_v_scroll_bar(),scroll.get_h_scroll_bar()]:
		bar.modulate.a=.0
		var timer:=Timer.new()
		timer.one_shot=true
		timer.wait_time=1.
		bar.add_child(timer)
		var handles:Array[Tween]=[]
		timer.timeout.connect(func():
			if not is_instance_valid(bar):return
			if not handles.is_empty():handles[0].kill();handles.clear()
			if reduced.is_valid() and reduced.call():bar.modulate.a=0.
			else:
				var fade:Tween=bar.create_tween()
				handles.append(fade)
				fade.tween_property(bar,"modulate:a",0.,.23).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN))
		var disclose:=func(_v:float):
			if not handles.is_empty():handles[0].kill();handles.clear()
			bar.modulate.a=1.
			if timer.is_inside_tree():timer.start()
		bar.value_changed.connect(disclose)
		bar.mouse_entered.connect(func():disclose.call(0.))
		bar.focus_entered.connect(func():disclose.call(0.))
