extends RefCounted
# Only invoked from the real scene with a process-local test environment flag.
static func _tap(app: Control,mat: Control) -> void:
	if not is_instance_valid(mat):return
	if is_instance_valid(app.scroll) and app.scroll.is_ancestor_of(mat):
		app.scroll.ensure_control_visible(mat)
	await app.get_tree().process_frame
	var p:=mat.get_global_rect().get_center()
	var pointer:=InputEventMouseMotion.new()
	pointer.position=p
	pointer.global_position=p
	app.get_viewport().push_input(pointer,true)
	var ev:=InputEventMouseButton.new()
	ev.global_position=p
	ev.position=p
	ev.button_index=MOUSE_BUTTON_LEFT
	ev.pressed=true
	app.get_viewport().push_input(ev,true)
	ev=ev.duplicate()
	ev.pressed=false
	app.get_viewport().push_input(ev,true)
	await app.get_tree().process_frame
	if app.frame.busy:await app.frame.transitioned
	await app.get_tree().process_frame
static func _node(app: Control,key: String)->Control:
	return app.frame.surface.find_child(key,true,false) as Control
static func _tooltip(app: Control,key:String)->Button:
	for b in app.frame.surface.find_children("*","Button",true,false):
		if b.is_visible_in_tree() and b.tooltip_text==key:return b
	return null
static func _escape(app: Control)->void:
	var k:=InputEventKey.new()
	k.keycode=KEY_ESCAPE
	k.pressed=true
	app.get_viewport().push_input(k)
	k=k.duplicate()
	k.pressed=false
	app.get_viewport().push_input(k)
	await app.get_tree().process_frame
	if app.frame.busy:await app.frame.transitioned
	await app.get_tree().process_frame
static func _mark(app: Control,expected:String,trace:Array[String],bad:Array[String])->void:
	print("METRO_FULL_ROUTE ",expected," -> ",app.page)
	if app.page==expected and not app.frame.busy:
		trace.append(expected)
	else:bad.append("wanted %s, got %s"%[expected,app.page])
static func run(app: Control) -> void:
	await app.get_tree().create_timer(.5).timeout
	var trace:Array[String]=[]
	var bad:Array[String]=[]
	await _tap(app,app.board.tiles.inbox)
	_mark(app,"inbox",trace,bad)
	for i in 3:
		if app.page!="inbox":break
		await _tap(app,_node(app,"Letter_%d"%i))
		_mark(app,"letter_%d"%i,trace,bad)
		await _tap(app,_tooltip(app,"返回"))
		_mark(app,"inbox",trace,bad)
	await _escape(app)
	_mark(app,"start",trace,bad)
	if app.page=="start":
		await _tap(app,app.board.tiles.photos)
		_mark(app,"photos",trace,bad)
		await _tap(app,_node(app,"Photo_0"))
		_mark(app,"picture_0",trace,bad)
		await _tap(app,_node(app,"NextPhoto"))
		_mark(app,"picture_1",trace,bad)
		await _tap(app,_tooltip(app,"开始"))
		_mark(app,"start",trace,bad)
	await _tap(app,_node(app,"OpenAll"))
	_mark(app,"all",trace,bad)
	if app.page=="all":
		await RenderingServer.frame_post_draw
		var err:=app.get_viewport().get_texture().get_image().save_png("res://validation/metro-full-play-proof.png")
		if err!=OK:bad.append("native screenshot")
		for k in ["inbox","calendar","photos","weather","departures","map","route","music","camera","phone","library","live_lab","panorama","classic","controls","pins"]:
			await _tap(app,_node(app,"Open_"+k))
			_mark(app,k,trace,bad)
			if app.page=="phone":
				await _tap(app,app.phone_board.tiles.inbox)
				_mark(app,"inbox",trace,bad)
				await _tap(app,_tooltip(app,"返回"))
				_mark(app,"phone",trace,bad)
				await _tap(app,_node(app,"PhoneReturn"))
			else:
				if app.page=="library":
					var c:Control=app.catalog_page
					if not is_instance_valid(c) or c.picker.item_count!=80:bad.append("80 template choices")
					else:
						var index:int=c.picker.selected
						await _tap(app,_node(app,"NextTemplate"))
						if c.picker.selected!=index+1:bad.append("next template click")
						var face:int=c.tile.current
						await _tap(app,_node(app,"FlipTemplate"))
						if c.tile.current==face:bad.append("template flip click")
				if app.page=="controls":
					if not is_instance_valid(app.pivot) or app.pivot.buttons.size()!=4:bad.append("controls sections")
					else:
						await _tap(app,app.pivot.buttons[1])
						if app.pivot.current!=1:bad.append("input tab click")
						await _tap(app,app.pivot.buttons[2])
						if app.pivot.current!=2:bad.append("progress tab click")
						await _tap(app,app.pivot.buttons[3])
						if app.pivot.current!=3 or _node(app,"InkSample")==null:bad.append("extras tab click")
				if app.page=="live_lab" and _node(app,"EmbeddedLiveLab")==null:bad.append("embedded live lab")
				await _tap(app,_tooltip(app,"返回"))
			_mark(app,"all",trace,bad)
			if app.page!="all":break
	await _tap(app,_tooltip(app,"开始"))
	_mark(app,"start",trace,bad)
	print("METRO_FULL_SMOKE ",JSON.stringify({"visited":trace,"failures":bad}))
	if OS.get_environment("METRO_SELFTEST_AUTOEXIT")=="1":app.get_tree().quit(0 if bad.is_empty() else 3)
