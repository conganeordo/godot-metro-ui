extends RefCounted
const Spatial=preload("res://addons/metro/internal/spatial_focus.gd")
const KEYS={Vector2i.LEFT:JOY_BUTTON_DPAD_LEFT,Vector2i.RIGHT:JOY_BUTTON_DPAD_RIGHT,Vector2i.UP:JOY_BUTTON_DPAD_UP,Vector2i.DOWN:JOY_BUTTON_DPAD_DOWN}
var app:Control
var shell:Node
var mobile:=false
var passed:Array[String]=[]
var failures:Array[String]=[]
var evidence:Dictionary={}

func run(host:Control)->void:
	app=host
	shell=app.controller
	mobile="--phone-start" in OS.get_cmdline_user_args()
	app.get_tree().create_timer(50.).timeout.connect(func():app.get_tree().quit(4))
	await wait(.65)
	evidence["physical_detected"]=Array(Input.get_connected_joypads())
	print("METRO_GAMEPAD_HARDWARE_COUNT ",evidence.physical_detected.size())
	var home:="phone" if mobile else "start"
	check(app.page==home,"actual launcher enters expected start surface")
	var count:int=shell.event_count
	axis(JOY_AXIS_LEFT_X,.29)
	axis(JOY_AXIS_LEFT_Y,-.30)
	await wait(.14)
	check(not shell.pad.active and shell.event_count==count,"left-stick drift never activates focus or navigates")
	axis(JOY_AXIS_LEFT_X,0.)
	axis(JOY_AXIS_LEFT_Y,0.)
	await go(JOY_BUTTON_DPAD_DOWN)
	await wait(.09)
	check(shell.pad.active and is_instance_valid(owner()) and shell.hud.visible,"first directional event seeds a visible focus, without a pointer")
	await shot("start")
	if mobile:
		var bar:=find("PhoneChrome")
		check(bar.get_global_rect().encloses(shell.hud.guide.get_global_rect()),"controller hints fit in the phone bar without covering tiles")
	count=shell.event_count
	button(JOY_BUTTON_DPAD_DOWN,true)
	await wait(.20)
	check(shell.event_count==count+1,"held D-pad moves immediately once and waits before repeating")
	await wait(.37)
	check(shell.event_count>=count+3,"held D-pad starts configured repeat")
	button(JOY_BUTTON_DPAD_DOWN,false)
	count=shell.event_count
	await wait(.23)
	check(shell.event_count==count,"repeat stops on release")
	var host_scroll:ScrollContainer=app.phone_board.scroll_host() if mobile else app.scroll
	if mobile:check(host_scroll.scroll_vertical>20,"focus reveals tiles below first fold")
	count=shell.event_count
	axis(JOY_AXIS_LEFT_Y,-.84)
	await wait(.20)
	axis(JOY_AXIS_LEFT_Y,-.47)
	await wait(.24)
	check(shell.event_count>=count+2,"analog stick repeat survives between engage and release thresholds")
	axis(JOY_AXIS_LEFT_Y,-.31)
	count=shell.event_count
	await wait(.22)
	check(shell.event_count==count,"analog hysteresis actually releases inside the deadzone")
	axis(JOY_AXIS_LEFT_Y,0.)
	check(await seek(find("Tile_inbox")),"D-pad reaches the Mail tile without click or direct focus")
	var n:=int(app.history.size())
	button(JOY_BUTTON_A,true)
	button(JOY_BUTTON_A,true)
	await wait(.10)
	check(app.page=="inbox" and int(app.history.size())==n+1,"one held A press pushes exactly one route")
	await go(JOY_BUTTON_B)
	await wait(.64)
	button(JOY_BUTTON_A,false)
	check(app.page==home and int(app.history.size())==n,"B reverses current launch without also leaving Start")
	check(is_instance_valid(owner()) and is_instance_valid(owner()) and owner().name=="Tile_inbox","focus returns to exact tile after interruption")
	await go(JOY_BUTTON_A)
	await wait(.66)
	check(app.page=="inbox","A opens the original Mail surface")
	await go(JOY_BUTTON_B)
	await wait(.65)
	check(app.page==home and int(app.history.size())==n and is_instance_valid(owner()) and owner().name=="Tile_inbox","settled B restores same source tile and history")
	await go(JOY_BUTTON_X)
	await wait(.24)
	check(shell._scope()!=app.bg and is_instance_valid(owner()) and owner().name=="Command_open","X grants access to native tile context including reorder")
	await go(JOY_BUTTON_B)
	await wait(.27)
	check(app.page==home and is_instance_valid(owner()) and owner().name=="Tile_inbox","B from context restores anchor without a route")
	check(await seek(find("Tile_launch_demo")),"purple application tile reachable via spatial navigation")
	await go(JOY_BUTTON_X)
	await wait(.25)
	var mixed:=shell._scope().find_child("Command_mixed" if mobile else "Command_launch_hybrid",true,false) as Control
	check(is_instance_valid(mixed) and await seek(mixed),"controller reaches mixed launch style from X menu")
	await shot("context")
	await go(JOY_BUTTON_A)
	await wait(.86)
	check(app.page=="launch_demo_hybrid","controller activates mixed application opening")
	await go(JOY_BUTTON_B)
	await wait(.77)
	check(app.page==home and is_instance_valid(owner()) and owner().name=="Tile_launch_demo","hybrid exit restores controller focus")
	await all_pages()
	check(app.page=="all","Y gives access to the full directory without mouse")
	await shot("directory")
	check(await seek(find("Open_controls")),"settings reachable by controller from directory")
	await go(JOY_BUTTON_A)
	await wait(.53)
	check(app.page=="controls","A opens settings from directory")
	check(await seek(find("ShowDialog")),"modal trigger reachable")
	await go(JOY_BUTTON_A)
	await wait(.30)
	check(is_instance_valid(app.dialog) and is_instance_valid(owner()) and owner().name=="NoticeAction_cancel","modal starts on safe default and owns focus")
	await shot("dialog")
	await go(JOY_BUTTON_B)
	for frame_index in 75:
		if not is_instance_valid(app.dialog):break
		await app.get_tree().process_frame
	var modal_still_open:=is_instance_valid(app.dialog)
	check(app.page=="controls" and not modal_still_open and is_instance_valid(owner()) and is_instance_valid(owner()) and owner().name=="ShowDialog","one B dismisses only modal and restores trigger")
	if modal_still_open or app.page!="controls":finish();return
	check(await seek(find("Setting_theme")),"display theme control is reachable")
	await go(JOY_BUTTON_A)
	await wait(.32)
	check(app.day and is_instance_valid(owner()) and is_instance_valid(owner()) and owner().name=="Setting_theme","theme change keeps visible gamepad focus")
	await shot("light")
	await go(JOY_BUTTON_A)
	await wait(.32)
	await go(JOY_BUTTON_RIGHT_SHOULDER)
	await wait(.29)
	check(app.pivot.current==1,"shoulder navigates to the input tab")
	check(await seek(find("StationChoice")),"dropdown reachable via D-pad")
	await go(JOY_BUTTON_A)
	await wait(.28)
	var option:Control=find("StationChoice")
	if not is_instance_valid(option):check(false,"dropdown remains in Settings");finish();return
	check(option.expanded and is_instance_valid(owner()) and owner().name=="Choice_2","opening dropdown focuses current row")
	await go(JOY_BUTTON_DPAD_UP)
	await go(JOY_BUTTON_A)
	await wait(.26)
	check(not option.expanded and option.selected==1 and owner()==option,"D-pad selects adjacent dropdown row with same focus on return")
	await go(JOY_BUTTON_A)
	await wait(.18)
	await go(JOY_BUTTON_B)
	await wait(.24)
	check(not option.expanded and option.selected==1 and app.page=="controls","B cancels dropdown without navigation or value change")
	check(await seek(find("StationSearch")),"text field reachable")
	await go(JOY_BUTTON_A)
	await wait(.23)
	var text_root:Control=shell.text_pad
	check(is_instance_valid(text_root) and text_root.visible,"A opens in-app text input for a text field")
	if is_instance_valid(text_root):
		await shot("text-pad")
		var preset:Control
		for btn in Spatial.points(text_root):
			if btn is Button and btn.text=="港口":preset=btn
		check(await seek(preset),"Chinese station preset reachable with D-pad")
		await go(JOY_BUTTON_A)
		await go(JOY_BUTTON_Y)
		await wait(.27)
	check(find("StationSearch").text=="港口" and app.station_filter.search=="港口" and find("StationList").item_count==1,"controller text commit updates actual settings filter")
	await go(JOY_BUTTON_RIGHT_SHOULDER)
	await wait(.29)
	check(await seek(find("ProgressSlider")),"progress slider reachable via controller")
	var slider:=find("ProgressSlider") as HSlider
	var amount:=slider.value
	await go(JOY_BUTTON_DPAD_RIGHT)
	check(slider.value>amount and owner()==slider,"horizontal input adjusts the actual slider without losing focus")
	await go(JOY_BUTTON_RIGHT_SHOULDER)
	await wait(.24)
	check(await seek(find("PasswordReveal")),"hold-to-view example reachable")
	var password:=find("PasswordSample") as LineEdit
	if not is_instance_valid(password):finish();return
	button(JOY_BUTTON_A,true)
	await wait(.13)
	check(not password.secret,"holding A keeps password preview visible")
	button(JOY_BUTTON_A,false)
	await wait(.09)
	check(password.secret,"releasing A remasks the preview")
	await go(JOY_BUTTON_B)
	await wait(.55)
	check(app.page=="all","B from settings pops exactly one entry")
	check(await seek(find("Open_photos")),"photos reachable in the directory")
	await go(JOY_BUTTON_A)
	await wait(.57)
	check(await seek(find("Photo_0")),"first picture reachable")
	await go(JOY_BUTTON_A)
	await wait(.58)
	var gallery:Control=app.previous_photo
	check(is_instance_valid(gallery) and gallery.current==0,"controller opens real photo detail")
	if not is_instance_valid(gallery):finish();return
	await go(JOY_BUTTON_RIGHT_SHOULDER)
	await go(JOY_BUTTON_LEFT_SHOULDER)
	await wait(.22)
	check(gallery.current==0 and app.page=="picture_0","LB/RB reverses the gallery without leaving it")
	await go(JOY_BUTTON_X)
	await wait(.28)
	check(gallery.zoom>1.8 and owner()==gallery.stage,"X zooms photo and puts focus in pan area")
	await go(JOY_BUTTON_DPAD_RIGHT)
	check(gallery.view_offset.x< -8.,"D-pad pans zoomed image")
	await shot("gallery")
	await go(JOY_BUTTON_B)
	await wait(.36)
	await go(JOY_BUTTON_B)
	await wait(.45)
	check(app.page=="all" and await seek(find("Open_panorama")),"from gallery, controller returns to directory and reaches Panorama")
	await go(JOY_BUTTON_A)
	await wait(.49)
	var pano:Control=find("PanoramaView")
	check(is_instance_valid(pano) and pano.current==0,"Panorama is opened from real directory")
	if not is_instance_valid(pano):finish();return
	await go(JOY_BUTTON_RIGHT_SHOULDER)
	await wait(.31)
	check(pano.current==1,"RB advances one Panorama section")
	await go(JOY_BUTTON_LEFT_SHOULDER)
	await wait(.31)
	check(pano.current==0,"LB returns to previous panorama section")
	var saved:=InputMap.action_get_events("metro_pad_menu")
	InputMap.action_erase_events("metro_pad_menu")
	var swapped:=InputEventJoypadButton.new()
	swapped.device=-1
	swapped.button_index=JOY_BUTTON_START
	InputMap.action_add_event("metro_pad_menu",swapped)
	await go(JOY_BUTTON_Y)
	check(not app.appbar.expanded,"old gamepad menu button no longer runs when remapped")
	check(shell.pad.caption("menu")=="Menu","bottom hint follows the remapped standard button")
	await go(JOY_BUTTON_START)
	await wait(.24)
	check(app.appbar.expanded and app.page=="panorama","remapped physical button opens the menu exactly once")
	InputMap.action_erase_events("metro_pad_menu")
	for event in saved:InputMap.action_add_event("metro_pad_menu",event)
	await go(JOY_BUTTON_B)
	await wait(.29)
	var move:=InputEventMouseMotion.new()
	move.device=6
	move.position=Vector2(10,20)
	move.global_position=move.position
	move.relative=Vector2(10,0)
	app.get_viewport().push_input(move,true)
	await wait(.10)
	check(not shell.pad.active and not shell.hud.visible,"real pointer input drops gamepad decoration without eating mouse motion")
	finish()

func all_pages()->void:
	await go(JOY_BUTTON_Y)
	await wait(.29)
	if not mobile:
		check(is_instance_valid(app.appbar) and app.appbar.expanded,"Y opens desktop app-bar overflow")
		check(await seek(find("Overflow_all")),"desktop overflow focus reaches full directory")
		await go(JOY_BUTTON_A)
	await wait(.51)

func seek(goal:Control)->bool:
	if not is_instance_valid(goal):return false
	if not is_instance_valid(owner()):
		await go(JOY_BUTTON_DPAD_DOWN)
	for i in 21:
		if owner()==goal:return true
		var path:=plan(owner(),goal,Spatial.points(shell._scope()))
		if path.is_empty():return false
		await go(KEYS[path[0]])
	return owner()==goal

func plan(start:Control,goal:Control,nodes:Array[Control])->Array:
	if not is_instance_valid(start) or not nodes.has(goal):return []
	var queue:Array=[[start,[]]]
	var seen:Dictionary={start:true}
	while not queue.is_empty():
		var row:Array=queue.pop_front()
		for d in [Vector2i.DOWN,Vector2i.RIGHT,Vector2i.UP,Vector2i.LEFT]:
			var next:=Spatial.adjacent(row[0],nodes,d)
			if not is_instance_valid(next) or seen.has(next):continue
			var path:Array=row[1].duplicate()
			path.append(d)
			if next==goal:return path
			seen[next]=true
			queue.append([next,path])
	return []

func owner()->Control:
	return app.frame.canvas.gui_get_focus_owner()
func find(id:String)->Control:
	return app.bg.find_child(id,true,false) as Control
func wait(t:float)->void:
	await app.get_tree().create_timer(t).timeout
func go(code:JoyButton)->void:
	button(code,true)
	await wait(.043)
	button(code,false)
	await wait(.035)
func button(code:JoyButton,down:bool)->void:
	var event:=InputEventJoypadButton.new()
	event.device=6
	event.button_index=code
	event.pressed=down
	event.pressure=1. if down else 0.
	Input.parse_input_event(event)
	Input.flush_buffered_events()
func axis(code:JoyAxis,amount:float)->void:
	var event:=InputEventJoypadMotion.new()
	event.device=6
	event.axis=code
	event.axis_value=amount
	Input.parse_input_event(event)
	Input.flush_buffered_events()
func check(ok:bool,label:String)->void:
	(passed if ok else failures).append(label)
	if not ok:push_error(label)
func shot(label:String)->void:
	await RenderingServer.frame_post_draw
	app.get_viewport().get_texture().get_image().save_png("res://validation/metro-pad-"+("phone" if mobile else "desktop")+"-"+label+".png")
func finish()->void:
	var profile:="phone" if mobile else "desktop"
	var data:={"surface":profile,"pass":passed.size(),"passed":passed,"fail":failures,"metrics":evidence}
	FileAccess.open("res://validation/metro-gamepad-"+profile+".json",FileAccess.WRITE).store_string(JSON.stringify(data,"  "))
	print("METRO_GAMEPAD_RESULT ",JSON.stringify(data))
	app.get_tree().quit(0 if failures.is_empty() else 3)
