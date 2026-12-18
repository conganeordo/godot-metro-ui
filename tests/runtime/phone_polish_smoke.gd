extends RefCounted
var app:Control
var good:Array[String]=[]
var bad:Array[String]=[]
var metrics:Dictionary={}
var capture_label:=""

func run(host:Control)->void:
	app=host
	capture_label=OS.get_environment("METRO_PHONE_RECORD")
	await wait(.60)
	if "--phone-start" in OS.get_cmdline_user_args():
		await _check_direct_launcher()
		return
	if not capture_label.is_empty():
		await _record_window()
		return
	click(find("BarOverflow"))
	await wait(.26)
	click(find("Overflow_phone"))
	await settle("phone")
	for px in [320,360,420]:
		resize_to(px,690)
		await wait(.26)
		await view_top()
		verify_phone_layout(px,false)
		snap("phone-dark-"+str(px))
		bring("launch_demo")
		await wait(.16)
		if px==360:snap("phone-launch-tile")
	app._command("theme")
	await wait(.24)
	for px in [320,360,420]:
		resize_to(px,690)
		await wait(.24)
		await view_top()
		verify_phone_layout(px,true)
		snap("phone-light-"+str(px))
	resize_to(680,380)
	await wait(.28)
	verify_phone_layout(680,true)
	snap("phone-landscape")
	resize_to(360,690)
	await wait(.28)
	app._command("theme")
	await wait(.24)
	await view_top()
	var mail:=phone_tile("inbox")
	await touch_tap(center(mail))
	await phone_pose("inbox",false,"phone-forward")
	await settle("inbox")
	click(find("Bar_back"))
	await phone_pose("phone",true,"phone-back")
	await settle("phone")
	await view_top()
	var cal:=phone_tile("calendar")
	await touch_tap(center(cal))
	for i in 68:
		if app.routes.running and app.routes.progress>.22 and app.routes.progress<.7:break
		await app.get_tree().process_frame
	var p:float=app.routes.progress
	var angles:Vector4=app.routes.classic_pose.get("angles",Vector4.ZERO)
	key(KEY_ESCAPE)
	check(app.page=="phone" and app.routes.target==0. and is_equal_approx(app.routes.progress,p) and app.routes.classic_pose.get("angles")==angles,"interrupt keeps sampled projected phone geometry")
	await settle("phone")
	await view_top()
	mail=phone_tile("inbox")
	await hold_at(center(mail))
	await wait(.17)
	check(app.page=="phone" and app.phone_board.selected_ids.has("inbox") and not mode_open(),"stationary long hold on ordinary tile selects, never launches")
	app.phone_board.clear_selection()
	bring("launch_demo")
	await wait(.22)
	var tile:=phone_tile("launch_demo")
	await hold_at(center(tile))
	await wait(.24)
	check(app.page=="phone" and mode_open() and find("Command_mixed")!=null,"motionless hold on app tile opens the three-version chooser")
	snap("phone-touch-menu")
	key(KEY_ESCAPE)
	await wait(.26)
	check(not mode_open() and app.page=="phone","Esc dismisses the chooser, not the phone screen")
	var pt:=center(phone_tile("launch_demo"))
	touch(3,pt,true)
	await wait(.56)
	finger_drag(3,pt,pt+Vector2(22,-30))
	await wait(.06)
	touch(3,pt+Vector2(22,-30),false)
	await wait(.18)
	check(app.page=="phone" and not mode_open(),"hold then drag does not fire launch or the chooser")
	bring("launch_demo")
	await wait(.24)
	await touch_tap(center(phone_tile("launch_demo")))
	await launch_pose("launch_demo","v9","phone-launch-v9")
	await settle("launch_demo")
	key(KEY_ESCAPE)
	await launch_pose("phone","v9","")
	await settle("phone")
	for mode in ["old","mixed"]:
		await touch_tap(center(find("PhoneLaunchModes")))
		await wait(.24)
		check(mode_open(),"touch launches native overflow menu: "+mode)
		await touch_tap(center(find("Command_"+mode)))
		var page:="launch_demo_legacy" if mode=="old" else "launch_demo_hybrid"
		await launch_pose(page,"v8" if mode=="old" else "v9","")
		await settle(page)
		key(KEY_ESCAPE)
		await launch_pose("phone","v8","")
		await settle("phone")
	await touch_tap(center(find("PhoneLaunchModes")))
	await wait(.24)
	await touch_tap(center(find("Command_mixed")))
	for i in 120:
		if app.routes.running and app.routes.progress>.23 and app.routes.progress<.73:break
		await app.get_tree().process_frame
	var q:float=app.routes.progress
	key(KEY_ESCAPE)
	check(app.page=="phone" and app.routes.launch_motion_profile()=="v9" and is_equal_approx(app.routes.progress,q),"phone mixed midflight remains v9 when reversed")
	await settle("phone")
	app._command("motion")
	await wait(.22)
	await touch_tap(center(find("PhoneLaunchModes")))
	await wait(.10)
	await touch_tap(center(find("Command_mixed")))
	check(app.page=="launch_demo_hybrid" and not app.frame.busy,"reduced-motion touch variant opens immediately")
	key(KEY_ESCAPE)
	await settle("phone")
	app._command("motion")
	await wait(.24)
	await panorama_phone()
	await panorama_desktop()
	await desktop_rule()
	finish()

func _record_window() -> void:
	click(find("BarOverflow"))
	await wait(.25)
	click(find("Overflow_phone"))
	await settle("phone")
	await view_top()
	await wait(.54)
	print("METRO_PHONE_CLIP_MARK phone ",Engine.get_process_frames())
	await touch_tap(center(phone_tile("inbox")))
	await settle("inbox")
	await wait(.46)
	key(KEY_ESCAPE)
	await settle("phone")
	await wait(.35)
	print("METRO_PHONE_CLIP_MARK launch ",Engine.get_process_frames())
	await touch_tap(center(find("PhoneLaunchModes")))
	await wait(.58)
	await touch_tap(center(find("Command_mixed")))
	await settle("launch_demo_hybrid")
	await wait(.48)
	key(KEY_ESCAPE)
	await settle("phone")
	await wait(.36)
	await touch_tap(center(find("PhoneAll")))
	await settle("all")
	var link:=find("Open_panorama")
	reveal(link)
	await wait(.18)
	await touch_tap(center(link))
	await settle("panorama")
	var pano:=find("PanoramaView")
	if not is_instance_valid(pano):
		check(false,"Panorama opens in film")
		finish()
		return
	print("METRO_PHONE_CLIP_MARK panorama ",Engine.get_process_frames())
	await wait(.42)
	var mid:=center(pano)
	touch(1,mid,true)
	for i in range(1,14):
		finger_drag(1,mid-Vector2(7.*(i-1),0.),mid-Vector2(7.*i,0.))
		await wait(.0168)
	touch(1,mid-Vector2(91.,0.),false)
	await wait(.54)
	touch(2,mid,true)
	for i in range(1,19):
		finger_drag(2,mid-Vector2(6.*(i-1),0.),mid-Vector2(6.*i,0.))
		await wait(.0168)
	touch(2,mid-Vector2(108.,0.),false)
	await wait(.57)
	check(pano.current==1 and gutters(pano),"recorded touch tour holds wide section and gutters")
	finish()

func panorama_phone()->void:
	await touch_tap(center(find("PhoneAll")))
	await settle("all")
	var link:=find("Open_panorama")
	reveal(link)
	await wait(.16)
	await touch_tap(center(link))
	await settle("panorama")
	var pano:=find("PanoramaView")
	if pano==null:
		check(false,"phone Panorama entry was reachable")
		return
	check(gutters(pano),"narrow Panorama has real inner gutters and next-section peek")
	snap("panorama-phone-idle")
	var mid:=center(pano)
	touch(1,mid,true)
	await wait(.05)
	finger_drag(1,mid,mid+Vector2(-70.,1.))
	await wait(.08)
	check(gutters(pano) and pano.dragging and pano.scroller.scroll_horizontal>35,"touch dragging retains both real gutters")
	snap("panorama-phone-drag")
	touch(1,mid+Vector2(-70.,1.),false)
	await wait(.43)
	check(pano.current==1 and gutters(pano),"touch snap reaches the wide column without losing either gutter")
	var base:int=pano.scroller.scroll_horizontal
	touch(2,mid,true)
	await wait(.03)
	finger_drag(2,mid,mid+Vector2(-94.,0.))
	await wait(.12)
	var head:Label=pano.logical[1].get_meta("heading")
	check(pano.scroller.scroll_horizontal>base+50 and head.position.x>pano._lead_in(pano.logical[1])+32.,"narrow wide section sweeps and header tracks more slowly")
	snap("panorama-phone-wide")
	touch(2,mid+Vector2(-94.,0.),false)
	await wait(.38)
	check(pano.current==1 and gutters(pano),"touch wide sweep stays in the same section")
	key(KEY_ESCAPE)
	await settle("all")
	key(KEY_ESCAPE)
	await settle("phone")
	key(KEY_ESCAPE)
	await settle("start")

func panorama_desktop()->void:
	resize_to(1140,760)
	await wait(.24)
	click(find("OpenAll"))
	await settle("all")
	var link:=find("Open_panorama")
	reveal(link)
	await wait(.12)
	click(link)
	await settle("panorama")
	var pano:=find("PanoramaView")
	if not is_instance_valid(pano):
		check(false,"desktop Panorama entry reachable")
		return
	check(gutters(pano),"desktop idle shows gutters and partial next section")
	snap("panorama-desktop-idle")
	var mid:=center(pano)
	mouse(mid,true)
	await wait(.05)
	mouse_move(mid+Vector2(-145.,0.))
	await wait(.09)
	check(pano.dragging and gutters(pano),"desktop pointer drag maintains both visible safe gutters")
	snap("panorama-desktop-drag")
	mouse(mid+Vector2(-145.,0.),false)
	await wait(.43)
	check(pano.current==1 and gutters(pano),"desktop snap to wide stays inside same clipping frame")
	var base:int=pano.scroller.scroll_horizontal
	mouse(mid,true)
	await wait(.05)
	mouse_move(mid+Vector2(-158.,0.))
	await wait(.10)
	check(pano.scroller.scroll_horizontal>base+100 and gutters(pano),"wide desktop section sweeps internally with margins")
	snap("panorama-desktop-wide")
	mouse(mid+Vector2(-158.,0.),false)
	await wait(.42)
	click(find("PanoramaPrevious"))
	await wait(.38)
	click(find("PanoramaPrevious"))
	await wait(.36)
	check(pano.current==2 and gutters(pano),"desktop backwards wrap uses an adjacent section and intact gutters")
	snap("panorama-desktop-wrap")
	click(find("PanoramaNext"))
	await wait(.40)
	check(pano.current==0 and gutters(pano),"desktop forward wrap preserves margins and layout")
	key(KEY_ESCAPE)
	await settle("all")
	key(KEY_ESCAPE)
	await settle("start")

func desktop_rule()->void:
	var desktop:Control=app.board.tiles.get("inbox") if is_instance_valid(app.board) else null
	if not is_instance_valid(desktop):
		check(false,"desktop Start remains reachable")
		return
	reveal(desktop)
	await wait(.10)
	click(desktop)
	await wait(.14)
	check(app.page=="inbox" and app.routes.spec.kind=="basic" and app.routes.spec.rule=="desktop-launch","ordinary desktop Basic remains untouched")
	await settle("inbox")
	key(KEY_ESCAPE)
	await settle("start")
	check(not app.board.tiles.get("launch_demo").context_on_hold or app.board.tiles.has("launch_demo"),"desktop still has its independent launch tile")

func verify_phone_layout(px:int,light:bool)->void:
	var root:=phone()
	if not is_instance_valid(root):
		check(false,"mobile start reachable")
		return
	var bar:Control=find("PhoneChrome")
	var body:Control=root.scroll
	var bounds:Rect2=root.handset.get_global_rect()
	var h:Rect2=find("PhoneHeading").get_global_rect()
	var t:Control=phone_tile("inbox")
	var fg:Color=find("PhoneHeading").get_theme_color("font_color","Label")
	var bg:Color=app.bg.color
	var clickers:=[find("PhoneAll"),find("PhoneReturn"),find("PhoneSelect"),find("PhoneLaunchModes")]
	var min_target:=999.
	for b in clickers:min_target=minf(min_target,minf(b.size.x,b.size.y))
	var tag:=str(px)+(" light" if light else " dark")
	check(absf(app.frame.size.x-px)<4. and bounds.position.x>=10. and bounds.end.x<=app.frame.size.x-10. and h.end.x<find("PhoneAll").get_global_rect().position.x and min_target>=44.,"portrait/landscape heading fits, edge padding and 44px hit targets: "+tag)
	check(body.get_global_rect().end.y<=bar.get_global_rect().position.y and body.clip_contents and t.get_global_rect().position.x>=bounds.position.x,"fixed touch chrome does not overlap tiles; board is clipped by real scroller: "+tag)
	var icon:=find("PhoneAll").get_theme_color("icon_normal_color")
	var app_tile:Control=phone_tile("launch_demo")
	var label_visible:=app_tile.get_global_rect().end.y<=body.get_global_rect().end.y+2.
	check(contrast(fg,bg)>7. and contrast(icon,bg)>7. and app_tile.accessibility_name=="启动应用","Chinese headline and round navigation glyphs have high contrast: "+tag)
	if px<500:check(label_visible,"launch tile label is above the initial portrait fold: "+tag)
	metrics[tag]={"frame":[app.frame.size.x,app.frame.size.y],"grid":[bounds.size.x,body.size.y],"button_target":min_target,"headline_contrast":contrast(fg,bg)}

func phone_pose(id:String,back:bool,name:String)->void:
	for j in 115:
		await RenderingServer.frame_post_draw
		var pose:Dictionary=app.routes.classic_pose
		if not pose.is_empty() and pose.get("kind")=="phone_tile" and pose.get("back")==back and absf(pose.angles.x)>19.:
			check(app.page==id and app.routes.spec.rule=="phone-launch","real non-zero perspective during phone "+name)
			metrics[name]={"angle":pose.angles.x,"hinge":pose.hinge,"back":back}
			snap(name)
			return
	check(false,"sample phone geometry "+name)

func launch_pose(id:String,style:String,name:String)->void:
	for j in 155:
		await RenderingServer.frame_post_draw
		var surf:Control=app.routes.launch_surface
		if is_instance_valid(surf) and surf.prepared and surf.pose.get("back_face",false) and app.frame.busy:
			var res:String=surf.get_script().resource_path
			check(app.page==id and app.routes.launch_motion_profile()==style and res.ends_with("metro_launch_surface_v8.gd" if style=="v8" else "metro_launch_surface.gd"),"phone "+id+" uses native "+style+" two-face renderer")
			if not name.is_empty():snap(name)
			return
	check(false,"reach launch pose: "+id+" / "+style)

func gutters(pano:Control)->bool:
	var outer:=pano.get_global_rect()
	var inner:Rect2=pano.scroller.get_global_rect()
	return inner.position.x-outer.position.x>=11. and outer.end.x-inner.end.x>=11. and inner.position.y-outer.position.y>=11. and outer.end.y-inner.end.y>=11. and pano.scroller.clip_contents

func contrast(f:Color,b:Color)->float:
	var a:=f.srgb_to_linear().get_luminance()
	var d:=b.srgb_to_linear().get_luminance()
	return (maxf(a,d)+.05)/(minf(a,d)+.05)

func view_top()->void:
	var root:=phone()
	if is_instance_valid(root):root.scroll.scroll_vertical=0
	await wait(.21)
func resize_to(w:int,h:int)->void:
	app.get_window().size=Vector2i(w,h)
func reveal(n:Control)->void:
	if is_instance_valid(n) and is_instance_valid(app.scroll):app.scroll.ensure_control_visible(n)
func bring(id:String)->void:
	var root:=phone()
	var t:=phone_tile(id)
	if is_instance_valid(root) and is_instance_valid(t):root.scroll.ensure_control_visible(t)
func mode_open()->bool:
	var p:=find("PhoneModeMenu")
	return is_instance_valid(p) and p.visible
func phone()->Control:
	return find("PhoneStart")
func phone_tile(id:String)->Control:
	return app.phone_board.tiles.get(id) if is_instance_valid(app.phone_board) else null
func find(id:String)->Control:
	return app.bg.find_child(id,true,false) as Control
func center(n:Control)->Vector2:
	return n.get_global_rect().get_center() if is_instance_valid(n) else Vector2(-50,-50)
func click(n:Control)->void:
	if not is_instance_valid(n):return
	var p:=center(n)
	mouse_move(p)
	mouse(p,true)
	mouse(p,false)
func mouse_move(at:Vector2)->void:
	var e:=InputEventMouseMotion.new()
	e.position=at
	e.global_position=at
	app.get_viewport().push_input(e,true)
func mouse(at:Vector2,on:bool)->void:
	var e:=InputEventMouseButton.new()
	e.position=at
	e.global_position=at
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=on
	app.get_viewport().push_input(e,true)
func touch_tap(at:Vector2)->void:
	touch(0,at,true)
	await wait(.063)
	touch(0,at,false)
func hold_at(at:Vector2)->void:
	touch(4,at,true)
	await wait(.55)
	touch(4,at,false)
func touch(i:int,at:Vector2,down:bool)->void:
	var e:=InputEventScreenTouch.new()
	e.index=i
	e.position=at
	e.pressed=down
	Input.parse_input_event(e)
	Input.flush_buffered_events()
func finger_drag(i:int,begin:Vector2,end:Vector2)->void:
	var e:=InputEventScreenDrag.new()
	e.index=i
	e.position=end
	e.relative=end-begin
	Input.parse_input_event(e)
	Input.flush_buffered_events()
func key(code:Key)->void:
	var e:=InputEventKey.new()
	e.keycode=code
	e.pressed=true
	app.get_viewport().push_input(e,true)
	var up:=e.duplicate() as InputEventKey
	up.pressed=false
	app.get_viewport().push_input(up,true)
func wait(t:float)->void:
	await app.get_tree().create_timer(t).timeout
func settle(where:String)->void:
	await wait(.08)
	for j in 130:
		if app.page==where and not app.frame.busy:break
		await app.get_tree().process_frame
	check(app.page==where and not app.frame.busy,"settled "+where)
func snap(title:String)->void:
	var image:=app.get_viewport().get_texture().get_image()
	image.save_png("res://validation/metro-polish-"+title+".png")
func check(ok:bool,tag:String)->void:
	(good if ok else bad).append(tag)
	if not ok:push_error(tag)
func finish()->void:
	var f:=FileAccess.open("res://validation/metro-phone-panorama-audit.json" if capture_label.is_empty() else "res://validation/metro-phone-film-audit.json",FileAccess.WRITE)
	f.store_string(JSON.stringify({"passed":good,"failed":bad,"metrics":metrics},"  ",false))
	print("METRO_PHONE_POLISH_RESULT ",JSON.stringify({"pass":good.size(),"fail":bad,"metrics":metrics}))
	app.get_tree().quit(0 if bad.is_empty() else 3)

func _check_direct_launcher()->void:
	check(app.page=="phone" and is_instance_valid(phone()),"launcher starts on Phone Start, not desktop")
	check(app.get_window().size==Vector2i(360,690) and app.frame.size.is_equal_approx(Vector2(360.,690.)),"native window and interactive viewport are 360 by 690")
	check(app.get_window().mode==Window.MODE_WINDOWED,"normal window")
	snap("direct-launcher")
	await touch_tap(center(phone_tile("inbox")))
	await settle("inbox")
	click(find("Bar_back"))
	await settle("phone")
	await touch_tap(center(find("PhoneLaunchModes")))
	await wait(.25)
	check(mode_open() and find("Command_mixed")!=null,"three-version launcher menu opens on touch")
	key(KEY_ESCAPE)
	await wait(.30)
	check(not mode_open() and app.page=="phone","Esc closes mode menu without leaving Start")
	await touch_tap(center(find("PhoneAll")))
	await settle("all")
	check(is_instance_valid(app.scroll),"normal All Pages directory available")
	key(KEY_ESCAPE)
	await settle("phone")
	click(find("PhoneReturn"))
	await settle("start")
	print("METRO_PHONE_LAUNCHER_RESULT ",JSON.stringify({"pass":good.size(),"fail":bad,"native_size":str(app.get_window().size)}))
	app.get_tree().quit(0 if bad.is_empty() else 3)
