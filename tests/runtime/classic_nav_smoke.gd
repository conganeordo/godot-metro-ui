extends RefCounted
const Policy=preload("res://demo/navigation/motion_policy.gd")
static var png_jobs:Array[int]=[]
# Real route commands are triggered through the active window's normal Godot
# input pipeline. The separately performed operator test does not enable this.
static func _node(app:Control,name_:String) -> Control:
	return app.bg.find_child(name_,true,false) as Control
static func _tap(app:Control,control:Control) -> void:
	if not is_instance_valid(control):return
	var p:=control.get_global_rect().get_center()
	var e:=InputEventMouseMotion.new()
	e.position=p
	e.global_position=p
	app.get_viewport().push_input(e,true)
	var b:=InputEventMouseButton.new()
	b.position=p
	b.global_position=p
	b.button_index=MOUSE_BUTTON_LEFT
	b.pressed=true
	app.get_viewport().push_input(b,true)
	var up:=b.duplicate() as InputEventMouseButton
	up.pressed=false
	app.get_viewport().push_input(up,true)
static func _esc(app:Control) -> void:
	var e:=InputEventKey.new()
	e.keycode=KEY_ESCAPE
	e.pressed=true
	app.get_viewport().push_input(e)
	var up:=e.duplicate() as InputEventKey
	up.pressed=false
	app.get_viewport().push_input(up)
static func _wait(app:Control,secs:float) -> void:
	await app.get_tree().create_timer(secs).timeout
static func _frame(app:Control,name_:String) -> void:
	var img:Image=app.get_viewport().get_texture().get_image()
	var path:="res://validation/classic-nav-"+name_+".png"
	png_jobs.append(WorkerThreadPool.add_task(func():img.save_png(path),false,"Classic evidence PNG"))
	print("METRO_CLASSIC_NAV_PNG ",name_," frame=",Engine.get_process_frames())
static func _marker(name_:String) -> void:
	print("METRO_CLASSIC_NAV_MARK ",name_," frame=",Engine.get_process_frames())
static func _assume(pass_:Array[String],fail:Array[String],cond:bool,label:String) -> void:
	(pass_ if cond else fail).append(label)
static func _expect_page(app:Control,id:String,ok:Array[String],fail:Array[String],tag:String) -> void:
	for i in 180:
		if not app.frame.busy: break
		await app.get_tree().process_frame
	_assume(ok,fail,app.page==id and not app.frame.busy and app.routes.classic_pose.is_empty(),tag)
static func _phase(app:Control,phase:bool,back:bool,kind:String,page:String,key:String,ok:Array[String],fail:Array[String]) -> Dictionary:
	var seen:Dictionary={}
	for i in 155:
		await RenderingServer.frame_post_draw
		var pose:Dictionary=app.routes.classic_pose
		if pose.is_empty() or pose.incoming!=phase or pose.back!=back:continue
		var angles:Vector4=pose.angles
		var a:float=angles.x
		if absf(a)<18. or absf(a)>73.:continue
		var sign_ok:=signf(a)==(1. if back==phase else -1.)
		var layered:=absf(angles.x-angles.z)>5. if kind=="feather" else true
		var actual:bool=app.frame.material==app.frame.projected_navigation and app.frame.material.get_shader_parameter("enabled")
		if not layered:continue
		seen={"phase":"incoming" if phase else "outgoing","kind":pose.kind,"frame":pose.frame,"angle":a,"angles":str(angles),"back":back,"page":pose.page,"hinge":pose.hinge,"shader":actual}
		_assume(ok,fail,actual and layered and sign_ok and pose.kind==kind and pose.page==page,key)
		print("METRO_CLASSIC_NAV_GEOMETRY ",key," ",JSON.stringify(seen))
		_frame(app,key)
		return seen
	fail.append(key+": no visible signed projected sample")
	return seen
static func _basic_forward(app:Control,ok:Array[String],fail:Array[String],key:String) -> void:
	_marker(key)
	_tap(app,app.board.tiles.inbox)
	await _phase(app,false,false,"basic","start",key+"-out",ok,fail)
	await _phase(app,true,false,"basic","inbox",key+"-in",ok,fail)
	await _expect_page(app,"inbox",ok,fail,key+"-settled")
static func _basic_back(app:Control,via_pointer:bool,ok:Array[String],fail:Array[String],key:String) -> void:
	await _wait(app,.95)
	_marker(key)
	if via_pointer:_tap(app,_node(app,"Bar_back"))
	else:_esc(app)
	await _phase(app,false,true,"basic","inbox",key+"-out",ok,fail)
	await _phase(app,true,true,"basic","start",key+"-in",ok,fail)
	await _expect_page(app,"start",ok,fail,key+"-settled")
static func _feather(app:Control,ordinal:int,via_pointer:bool,ok:Array[String],fail:Array[String],key:String) -> void:
	var target:="letter_%d"%ordinal
	_marker(key+"-forward")
	_tap(app,_node(app,"Letter_%d"%ordinal))
	await _phase(app,false,false,"feather","inbox",key+"-forward-out",ok,fail)
	await _phase(app,true,false,"feather",target,key+"-forward-in",ok,fail)
	await _expect_page(app,target,ok,fail,key+"-letter-settled")
	await _wait(app,.95)
	_marker(key+"-back")
	if via_pointer:_tap(app,_node(app,"Bar_back"))
	else:_esc(app)
	await _phase(app,false,true,"feather",target,key+"-back-out",ok,fail)
	await _phase(app,true,true,"feather","inbox",key+"-back-in",ok,fail)
	await _expect_page(app,"inbox",ok,fail,key+"-inbox-settled")
static func _selection(app:Control,ok:Array[String],fail:Array[String]) -> void:
	var choose:=_node(app,"Bar_select")
	var tile:Control=app.board.tiles.inbox
	var received:Array[String]=[]
	tile.button_down.connect(func():received.append("down"))
	tile.pressed.connect(func():received.append("pressed"))
	app.board.selection_changed.connect(func(ids):received.append("state:"+str(ids)))
	_tap(app,choose)
	await _wait(app,.15)
	app.scroll.ensure_control_visible(tile)
	await app.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var active:String=str(app.choosing)+"/"+str(tile.selection_mode)
	_tap(app,tile)
	await _wait(app,.16)
	print("METRO_SELECTION_DEBUG ",JSON.stringify({"active":active,"events":received,"route":app.page,"selected":app.board.selected_ids,"tile_rect":str(tile.get_global_rect()),"choose_rect":str(choose.get_global_rect()),"scroll":app.scroll.scroll_vertical,"pose":app.routes.classic_pose}))
	_assume(ok,fail,app.page=="start" and app.board.selected_ids.has("inbox") and app.routes.classic_pose.is_empty(),"selection-only tap does not rotate")
	_tap(app,_node(app,"Bar_select"))
	await _wait(app,.13)
static func run(app:Control) -> void:
	var ok:Array[String]=[]
	var fail:Array[String]=[]
	await _wait(app,.72)
	if OS.get_environment("METRO_SELECTION_ONLY")=="1":
		await _selection(app,ok,fail)
		print("METRO_CLASSIC_NAV_RESULT ",JSON.stringify({"pass":ok,"fail":fail}))
		app.get_tree().quit()
		return
	await RenderingServer.frame_post_draw
	_frame(app,"start-rest")
	await _basic_forward(app,ok,fail,"basic-first")
	await _basic_back(app,true,ok,fail,"basic-pointer")
	await _wait(app,.38)
	await _basic_forward(app,ok,fail,"basic-key-launch")
	await _basic_back(app,false,ok,fail,"basic-escape")
	await _wait(app,.38)
	_marker("basic-interrupt")
	_tap(app,app.board.tiles.inbox)
	var halfway:=await _phase(app,false,false,"basic","start","basic-interrupt-before",ok,fail)
	var progress:float=app.routes.progress
	_esc(app)
	var sample:float=progress
	for i in 8:
		await RenderingServer.frame_post_draw
		sample=app.routes.progress
		if sample<progress-.01:break
	_assume(ok,fail,not halfway.is_empty() and sample<progress and app.page=="start","classic interrupted track reverses from current frame")
	_frame(app,"basic-interrupt-return")
	await _expect_page(app,"start",ok,fail,"classic interrupted route settles once")
	await _wait(app,.35)
	await _basic_forward(app,ok,fail,"basic-mail-for-feather")
	await _wait(app,.42)
	await _feather(app,0,true,ok,fail,"feather-pointer")
	await _wait(app,.50)
	await _feather(app,1,false,ok,fail,"feather-escape")
	await _wait(app,.50)
	_tap(app,_node(app,"Bar_home"))
	await _expect_page(app,"start",ok,fail,"Home goes to Start")
	await _wait(app,.22)
	var movie:=OS.get_environment("METRO_CLASSIC_RECORD")=="1"
	var ids:Array[String]=["weather","calendar","photos"]
	if not movie:
		ids.clear()
		# The dedicated app-preview card has its own launch-variants suite.
		for key in Policy.DESK:
			if key!="inbox":ids.append(str(key))
	for id in ids:
		await _wait(app,.13)
		var tile:Control=app.board.tiles.get(id)
		_assume(ok,fail,is_instance_valid(tile),"Start tile exists "+id)
		if not is_instance_valid(tile):continue
		app.scroll.ensure_control_visible(tile)
		await app.get_tree().process_frame
		await RenderingServer.frame_post_draw
		_marker("tile-"+id+"-forward")
		_tap(app,tile)
		await _phase(app,false,false,"basic","start","tile-"+id+"-out",ok,fail)
		await _phase(app,true,false,"basic",id,"tile-"+id+"-in",ok,fail)
		await _expect_page(app,id,ok,fail,"Start tile settles "+id)
		await _wait(app,.75 if movie else .31)
		_marker("tile-"+id+"-back")
		if id in ["calendar","library","map"]:_esc(app)
		else:_tap(app,_node(app,"Bar_back"))
		await _phase(app,false,true,"basic",id,"tile-"+id+"-back-out",ok,fail)
		await _phase(app,true,true,"basic","start","tile-"+id+"-back-in",ok,fail)
		await _expect_page(app,"start",ok,fail,"Start tile return settles "+id)
	if app.page=="start":
		await _selection(app,ok,fail)
		_tap(app,app.board.tiles.photos)
		await _expect_page(app,"photos",ok,fail,"photo application starts via Basic")
		await _wait(app,.32)
		_tap(app,_node(app,"Photo_0"))
		await _expect_page(app,"picture_0",ok,fail,"photo detail is not projected as turnstile")
		_marker("photo-next-unchanged")
		_tap(app,_node(app,"NextPhoto"))
		await _wait(app,.22)
		_assume(ok,fail,app.page=="picture_1" and app.routes.classic_pose.is_empty(),"photo Next stays visual horizontal")
	for job in png_jobs:WorkerThreadPool.wait_for_task_completion(job)
	png_jobs.clear()
	print("METRO_CLASSIC_NAV_RESULT ",JSON.stringify({"pass":ok,"fail":fail}))
	if OS.get_environment("METRO_CLASSIC_RECORD")=="1" or OS.get_environment("METRO_SELFTEST_AUTOEXIT")=="1":
		app.get_tree().quit(0 if fail.is_empty() else 3)


