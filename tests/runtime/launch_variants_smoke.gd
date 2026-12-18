extends RefCounted
var app:Control
var ok:Array[String]=[]
var bad:Array[String]=[]
var measurements:Dictionary={}
func run(host:Control) -> void:
	app=host
	await tick(.60)
	var tile:=source()
	await show_tile(tile)
	await tap(tile)
	var opened:=await observe("launch_demo","launch_card",true,"new-open")
	check(opened>320. and opened<660.,"new uses its faster authored interval")
	var back:=find("LaunchReturn")
	await tap(back)
	await observe("start","launch_card",false,"new-return")
	check(app.history.is_empty(),"default new return leaves clean history")
	tile=source()
	await show_tile(tile)
	await tap(tile,MOUSE_BUTTON_RIGHT)
	await tick(.23)
	var old:=find("Command_launch_legacy")
	check(is_instance_valid(old) and find("Command_open").text=="用新版动效打开" and old.text=="用旧版动效打开" and is_instance_valid(find("Command_launch_hybrid")) and find("Command_launch_hybrid").text=="用折中版打开","right-click menu exposes all three clearly named modes")
	snap("menu")
	if not is_instance_valid(old):
		finish()
		return
	await tap(old)
	var legacy:=await observe("launch_demo_legacy","launch_card_legacy",true,"old-open")
	check(legacy>610. and legacy<960. and legacy-opened>140.,"legacy is the actual longer v8 track, not a changed default")
	check(app.routes.launch_surface.get_script().resource_path.ends_with("metro_launch_surface_v8.gd"),"isolated legacy keeps v8 renderer and timings")
	await tap(find("LaunchReturn"))
	await observe("start","launch_card_legacy",false,"old-return")
	check(app.history.is_empty(),"settled old return leaves clean history")
	tile=source()
	await show_tile(tile)
	tile.grab_focus()
	key(KEY_F10,true)
	await tick(.23)
	old=find("Command_launch_legacy")
	check(is_instance_valid(old),"Shift+F10 opens the variant menu from tile focus")
	if is_instance_valid(old):
		old.grab_focus()
		key(KEY_ENTER)
		for i in 100:
			if app.routes.running and app.routes.progress>.28 and app.routes.progress<.72:break
			await app.get_tree().process_frame
		var p:float=app.routes.progress
		key(KEY_ESCAPE)
		check(app.page=="start" and app.routes.is_launch() and app.routes.spec.kind=="launch_card_legacy" and is_equal_approx(p,app.routes.progress) and app.routes.target==0.,"keyboard-selected legacy reverses current frame on Escape")
		await settled("start")
	await tap(find("BarOverflow"))
	await tick(.23)
	var overflow:=find("Overflow_launch_legacy")
	check(is_instance_valid(overflow) and overflow.text=="播放旧版启动动效","Start overflow gives a discoverable independent legacy entry")
	if is_instance_valid(overflow):
		await tap(overflow)
		await observe("launch_demo_legacy","launch_card_legacy",true,"old-from-overflow")
		key(KEY_ESCAPE)
		await observe("start","launch_card_legacy",false,"old-return-escape")
	await tap(find("BarOverflow"))
	await tick(.23)
	var hybrid_cmd:=find("Overflow_launch_hybrid")
	check(is_instance_valid(hybrid_cmd) and hybrid_cmd.text=="播放折中版启动动效","Start overflow includes the third choice")
	if is_instance_valid(hybrid_cmd):
		await tap(hybrid_cmd)
		var hybrid_open:=await observe("launch_demo_hybrid","launch_card_hybrid",true,"hybrid-open")
		check(hybrid_open<570. and absf(hybrid_open-opened)<145.,"hybrid reaches the page on v9 timings")
		key(KEY_ESCAPE)
		var hybrid_back:=await observe("start","launch_card_hybrid",false,"hybrid-return")
		check(hybrid_back>470. and absf(hybrid_back-float(measurements["old-return"]))<160.,"settled hybrid return uses the old v8 timing rather than merely relabeling v9")
		check(app.history.is_empty(),"hybrid round trip leaves clean history")
	tile=source()
	await show_tile(tile)
	await tap(tile,MOUSE_BUTTON_RIGHT)
	await tick(.22)
	var hybrid:=find("Command_launch_hybrid")
	await tap(hybrid)
	for i in 120:
		if app.routes.running and app.routes.progress>.28 and app.routes.progress<.72:break
		await app.get_tree().process_frame
	var hp:float=app.routes.progress
	var before_surface:Control=app.routes.launch_surface
	var before_card:Rect2=before_surface.pose.get("box",Rect2()) if is_instance_valid(before_surface) else Rect2()
	key(KEY_ESCAPE)
	var current_surface:Control=app.routes.launch_surface
	check(app.page=="start" and app.routes.spec.kind=="launch_card_hybrid" and app.routes.launch_motion_profile()=="v9" and before_surface==current_surface and is_equal_approx(hp,app.routes.progress) and before_card.is_equal_approx(current_surface.pose.get("box",Rect2())),"hybrid early Escape keeps the v9 surface, exact angle progress and projected bounds")
	await settled("start")
	app._command("motion")
	await tick(.25)
	tile=source()
	await show_tile(tile)
	await tap(tile,MOUSE_BUTTON_RIGHT)
	await tick(.065)
	await tap(find("Command_launch_legacy"))
	check(app.reduced and app.page=="launch_demo_legacy" and not app.frame.busy,"legacy selection honors reduced motion")
	key(KEY_ESCAPE)
	check(app.page=="start" and not app.frame.busy,"reduced-motion legacy back is instant")
	tile=source()
	await show_tile(tile)
	await tap(tile,MOUSE_BUTTON_RIGHT)
	await tick(.06)
	await tap(find("Command_launch_hybrid"))
	check(app.reduced and app.page=="launch_demo_hybrid" and not app.frame.busy,"hybrid skips both projectors when reduced motion is enabled")
	key(KEY_ESCAPE)
	check(app.page=="start" and not app.frame.busy,"reduced-motion hybrid back is instant")
	app._command("motion")
	await tick(.22)
	tile=source()
	await show_tile(tile)
	await tap(tile)
	for i in 100:
		if app.routes.running and app.routes.progress>.24 and app.routes.progress<.76:break
		await app.get_tree().process_frame
	var prior:float=app.routes.progress
	key(KEY_ESCAPE)
	check(app.page=="start" and app.routes.spec.kind=="launch_card" and app.routes.target==0. and is_equal_approx(app.routes.progress,prior),"ordinary click still picks new v9 and Escape still samples it")
	await settled("start")
	var normal:Control=app.board.tiles.get("inbox")
	await show_tile(normal)
	await tap(normal)
	await tick(.1)
	check(app.routes.spec.kind=="basic" and app.page=="inbox","ordinary Start tile keeps Basic")
	await settled("inbox")
	key(KEY_ESCAPE)
	await settled("start")
	finish()
func observe(id:String,kind:String,forward:bool,what:String) -> float:
	for i in 135:
		if app.routes.running and app.routes.spec.kind==kind:break
		await app.get_tree().process_frame
	var start:=Time.get_ticks_usec()
	var style: String=app.routes.launch_motion_profile()
	var expected:="v8" if kind=="launch_card_legacy" or (kind=="launch_card_hybrid" and not forward) else "v9"
	check(style==expected,what+" uses the expected resolved renderer profile")
	measurements[what+"-profile"]=style
	var front:=false
	var back:=false
	var captured:=false
	for i in 125:
		await RenderingServer.frame_post_draw
		if not app.frame.busy:break
		var surf:Control=app.routes.launch_surface
		if is_instance_valid(surf) and surf.prepared and not surf.pose.is_empty():
			front=front or not surf.pose.back_face
			back=back or surf.pose.back_face
			if not captured and app.routes.progress>.22 and app.routes.progress<.34 and forward and what!="old-from-overflow":
				snap(what)
				captured=true
	var duration:float=float(Time.get_ticks_usec()-start)/1000.
	measurements[what]=snappedf(duration,.1)
	var surface:Control=app.routes.launch_surface
	check(is_instance_valid(surface) and surface.get_script().resource_path.ends_with("metro_launch_surface_v8.gd" if expected=="v8" else "metro_launch_surface.gd"),what+" renders with the real matching v8/v9 surface")
	check(app.page==id and not app.frame.busy and front and back,what+" draws both real faces and settles on expected independent route")
	await tick(.16)
	return duration
func find(id:String) -> Control:
	return app.bg.find_child(id,true,false) as Control
func source() -> Control:
	return app.board.tiles.get("launch_demo") if is_instance_valid(app.board) else null
func show_tile(t:Control) -> void:
	if is_instance_valid(t) and is_instance_valid(app.scroll):app.scroll.ensure_control_visible(t)
	await tick(.13)
func tick(s:float) -> void:
	await app.get_tree().create_timer(s).timeout
func settled(id:String) -> void:
	for j in 130:
		if not app.frame.busy:break
		await app.get_tree().process_frame
	check(app.page==id and not app.frame.busy,"settles "+id)
func tap(button:Control,index:=MOUSE_BUTTON_LEFT) -> void:
	if not is_instance_valid(button):return
	var point:=button.get_global_rect().get_center()
	var move:=InputEventMouseMotion.new()
	move.position=point
	move.global_position=point
	app.get_viewport().push_input(move,true)
	var event:=InputEventMouseButton.new()
	event.position=point
	event.global_position=point
	event.button_index=index
	event.pressed=true
	app.get_viewport().push_input(event,true)
	await tick(.035)
	var release:=event.duplicate() as InputEventMouseButton
	release.pressed=false
	app.get_viewport().push_input(release,true)
func key(code:Key,shift:=false) -> void:
	var e:=InputEventKey.new()
	e.keycode=code
	e.shift_pressed=shift
	e.pressed=true
	app.get_viewport().push_input(e,true)
	var up:=e.duplicate() as InputEventKey
	up.pressed=false
	app.get_viewport().push_input(up,true)
func check(yes:bool,label:String) -> void:
	(ok if yes else bad).append(label)
	if not yes:push_error(label)
func snap(label:String) -> void:
	app.get_viewport().get_texture().get_image().save_png("res://validation/metro-variants-"+label+".png")
func finish() -> void:
	var f:=FileAccess.open("res://validation/metro-launch-variants-audit.json",FileAccess.WRITE)
	f.store_string(JSON.stringify({"passed":ok,"failed":bad,"timing_ms":measurements},"  ",false))
	print("METRO_VARIANTS_RESULT ",JSON.stringify({"pass":ok.size(),"fail":bad,"timing_ms":measurements}))
	app.get_tree().quit(0 if bad.is_empty() else 3)
