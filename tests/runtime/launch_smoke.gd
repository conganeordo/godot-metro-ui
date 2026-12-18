extends RefCounted
var app:Control
var passed:Array[String]=[]
var failed:Array[String]=[]
var frame_marks:Dictionary={}
var record:=false

func run(host:Control) -> void:
	app=host
	record=OS.get_environment("METRO_LAUNCH_RECORD")=="1"
	await wait(.65)
	var preview=find_tile("launch_demo")
	check(is_instance_valid(preview) and preview.accessibility_name=="启动应用","Chinese Start preview has a native actionable tile")
	if not is_instance_valid(preview):
		finish()
		return
	await _classic("inbox",true)
	await wait(.38)
	preview=find_tile("launch_demo")
	await show_tile(preview)
	snap("start")
	var expected:=preview.get_global_rect()
	mouse(expected.get_center(),true)
	await wait(.075)
	check(preview.scale.x<.992 and preview.scale.y<.992,"visible press response before launching")
	mouse(expected.get_center(),false)
	var front:=await phase(.24)
	check(app.page=="launch_demo" and app.routes.is_launch() and front.get("face",true)==false,"preview route shows front face of selected tile")
	check(front.has("rect") and front.rect.size.x>expected.size.x*1.20 and front.rect.size.x<app.frame.size.x*.92 and front.rect.get_center().distance_to(expected.get_center())>22.,"selected tile translates and grows before halfway")
	check(front.has("rect") and front.first_at_origin and front.purple>12,"actual window pixels contain projected original purple face; pose starts on its chosen bounds")
	snap("front")
	var back:=await phase(.67)
	check(back.get("face",false) and absf(float(back.get("yaw",0.)))>PI*.5 and back.rect.size.x>front.rect.size.x,"same card hands off to app texture past 90 degrees")
	check(back.get("back_texture",false),"back texture sampled from the live destination")
	snap("back")
	await settled("launch_demo")
	check(app.headline.text=="应用预览" and not app.routes.launch_surface.visible and app.get_tree().get_first_node_in_group("fake_loader")==null,"landing presents usable live app without a loader")
	snap("landed")
	await wait(.60)
	var button:=app.appbar.find_child("Cmd_back",true,false) as Control
	if not is_instance_valid(button):button=app.bg.find_child("LaunchReturn",true,false)
	await click(button)
	var returning:=await phase(.70,true)
	check(returning.get("face",false) and app.routes.target==0.,"settled visible Back starts from the destination face")
	await phase(.37,true)
	snap("returning")
	await settled("start")
	check(is_instance_valid(find_tile("launch_demo")) and app.history.is_empty(),"Back lands on the Start tile without stale history")
	await wait(.40)
	preview=find_tile("launch_demo")
	await show_tile(preview)
	await click(preview)
	var turn:=await phase(.48)
	var p:float=app.routes.progress
	key(KEY_ESCAPE)
	check(app.routes.running and app.routes.target==0. and is_equal_approx(app.routes.progress,p) and not turn.is_empty(),"Esc reverses the exact sampled mid-flight track")
	await settled("start")
	check(app.history.is_empty(),"interrupted launch does not retain history")
	if not record:
		app._command("theme")
		await wait(.30)
		preview=find_tile("launch_demo")
		await show_tile(preview)
		preview.grab_focus()
		key(KEY_ENTER)
		await phase(.66)
		await settled("launch_demo")
		check(app.day and app.fg==Color("#132f38") and app.bg.color==Color("#f1f3ee") and app.headline.text=="应用预览","light theme and keyboard launch")
		key(KEY_ESCAPE)
		await settled("start")
		app._command("motion")
		await wait(.31)
		preview=find_tile("launch_demo")
		await show_tile(preview)
		await click(preview)
		check(app.reduced and app.page=="launch_demo" and not app.frame.busy and not app.routes.launch_surface.visible,"reduced motion skips projecting and arrives synchronously")
		key(KEY_ESCAPE)
		check(app.page=="start" and not app.frame.busy,"reduced-motion Escape uses the same history")
		app._command("motion")
		await wait(.30)
		for id in preload("res://demo/navigation/motion_policy.gd").DESK:await _classic(id)
	else:await wait(.60)
	finish()

func _classic(id:String,show_proof:=false) -> void:
	var tile:=find_tile(id)
	await show_tile(tile)
	await click(tile)
	await wait(.085)
	check(app.page==id and app.routes.is_classic() and app.routes.spec.kind=="basic" and app.routes.spec.rule=="desktop-launch","ordinary tile retains Basic: "+id)
	if show_proof:snap("basic")
	await settled(id)
	if show_proof:await wait(.30)
	key(KEY_ESCAPE)
	await wait(.05)
	check(app.routes.is_classic() and app.routes.spec.rule=="desktop-launch","ordinary Back retains Basic: "+id)
	await settled("start")

func phase(at:float,reverse:=false) -> Dictionary:
	var first:=false
	for i in 100:
		await RenderingServer.frame_post_draw
		if not app.frame.busy:break
		var surface:Control=app.routes.launch_surface
		if is_instance_valid(surface) and surface.prepared and not surface.pose.is_empty():
			var pose:Dictionary=surface.pose
			if not reverse and app.routes.progress<.09 and surface.origin.has_area() and surface.origin.size.distance_to(pose.box.size)<36.:first=true
			if (reverse and app.routes.progress<=at) or (not reverse and app.routes.progress>=at):
				var img:Image=app.get_viewport().get_texture().get_image()
				var purples:=0
				if not reverse and at<.5:
					var center:Vector2=pose.box.get_center()
					for x in range(-45,46,6):
						for y in range(-36,37,6):
							var q:=Vector2i(center+Vector2(x,y))
							if q.x<0 or q.y<0 or q.x>=img.get_width() or q.y>=img.get_height():continue
							var pixel:=img.get_pixelv(q)
							if pixel.b>.45 and pixel.r>.25 and pixel.g<.39 and pixel.b>pixel.r*1.21:purples+=1
				return {"rect":pose.box,"face":pose.back_face,"yaw":pose.yaw,"first_at_origin":first,"purple":purples,"back_texture":surface.shader.get_shader_parameter("back_face") is ViewportTexture}
	return {}

func find_tile(id:String) -> Control:
	return app.board.tiles.get(id) if is_instance_valid(app.board) else null
func show_tile(tile:Control) -> void:
	if is_instance_valid(tile) and is_instance_valid(app.scroll):app.scroll.ensure_control_visible(tile)
	await wait(.13)
func settled(id:String) -> void:
	for i in 120:
		if not app.frame.busy:break
		await app.get_tree().process_frame
	check(app.page==id and not app.frame.busy,"settled "+id)
func wait(t:float) -> void:
	await app.get_tree().create_timer(t).timeout
func click(node:Control) -> void:
	if not is_instance_valid(node):return
	var pos:=node.get_global_rect().get_center()
	mouse(pos,true)
	await wait(.035)
	mouse(pos,false)
func mouse(pos:Vector2,down:bool) -> void:
	var move:=InputEventMouseMotion.new()
	move.position=pos
	move.global_position=pos
	app.get_viewport().push_input(move,true)
	var b:=InputEventMouseButton.new()
	b.position=pos
	b.global_position=pos
	b.button_index=MOUSE_BUTTON_LEFT
	b.pressed=down
	app.get_viewport().push_input(b,true)
func key(code:Key) -> void:
	var e:=InputEventKey.new()
	e.keycode=code
	e.pressed=true
	app.get_viewport().push_input(e,true)
	e=e.duplicate()
	e.pressed=false
	app.get_viewport().push_input(e,true)
func check(ok:bool,label:String) -> void:
	if ok:passed.append(label)
	else:failed.append(label);push_error(label)
func snap(name:String) -> void:
	frame_marks[name]=Engine.get_process_frames()
	app.get_viewport().get_texture().get_image().save_png("res://validation/metro-launch-"+name+".png")
func finish() -> void:
	var f:=FileAccess.open("res://validation/metro-launch-audit.json",FileAccess.WRITE)
	f.store_string(JSON.stringify({"passed":passed,"failed":failed,"marks":frame_marks},"  "))
	print("METRO_LAUNCH_RESULT ",JSON.stringify({"pass":passed.size(),"fail":failed,"marks":frame_marks}))
	app.get_tree().quit(0 if failed.is_empty() else 3)
