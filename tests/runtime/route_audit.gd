extends RefCounted
const Policy=preload("res://demo/navigation/motion_policy.gd")
var app:Control
var pass_:Array[String]=[]
var fail:Array[String]=[]
var evidence:Array[Dictionary]=[]
func run(host:Control)->void:
	app=host
	await _tick(.4)
	if OS.get_environment("METRO_EDGE_WIDGETS_ONLY")=="1":
		await _edge_widgets()
		_write_result("metro-widget-edges.json","METRO_EDGE_WIDGETS_RESULT")
		return
	if OS.get_environment("METRO_WIDGETS_ONLY")=="1":
		await _components()
		_write_result("metro-widget-audit.json","METRO_WIDGET_AUDIT_RESULT")
		return
	for tile in Policy.DESK:
		await _start()
		var n:Control=app.board.tiles.get(tile)
		await _click(n)
		await _judge("desktop.grid."+tile,tile,"basic","desktop-launch",false)
		await _back(tile in ["map","calendar"])
		await _judge("desktop.grid."+tile+".back","start","basic","desktop-launch",true)
	for tile in Policy.PHONE:
		await _reach("phone")
		if app.page!="phone":continue
		await _click(app.phone_board.tiles.get(tile))
		await _judge("phone.grid."+tile,tile,"phone_tile","phone-launch",false)
		await _back(tile in ["calendar","music"])
		await _judge("phone.grid."+tile+".back","phone","phone_tile","phone-launch",true)
	for item in Policy.DIRECTORY:
		await _reach("all")
		var rule:=Policy.route("all",item,"command")
		await _click(_find("Open_"+item))
		await _judge("directory.open."+item,item,rule.kind,rule.rule,false)
		await _back(item in ["panorama","classic"])
		await _judge("directory.open."+item+".back","all",rule.kind,rule.rule,true)
	for i in 3:
		await _reach("inbox")
		await _click(_find("Letter_%d"%i))
		await _judge("inbox.letter.%d"%i,"letter_%d"%i,"feather","mail-detail",false)
		await _back(i==1)
		await _judge("inbox.letter.%d.back"%i,"inbox","feather","mail-detail",true)
	for origin in ["photos","camera"]:
		for i in 3:
			await _reach(origin)
			await _click(_find("Photo_%d"%i))
			await _judge(origin+".image.%d"%i,"picture_%d"%i,"gallery","album-picture",false)
			await _back(i==1)
			await _judge(origin+".image.%d.back"%i,origin,"gallery","album-picture",true)
	for kind in ["basic","feather"]:
		await _reach("classic")
		await _click(_find("ClassicBasic" if kind=="basic" else "ClassicFeather"))
		await _click(_find("OpenClassicPage"))
		await _judge("classic.open."+kind,"classic_"+kind,kind,"classic-workshop-live",false)
		await _back(kind=="feather")
		await _judge("classic.open."+kind+".back","classic",kind,"classic-workshop-live",true)
	for id in ["start","phone"]+Policy.DIRECTORY.filter(func(x):return x!="phone")+["settings","letter_0","letter_1","letter_2","picture_0","picture_1","picture_2","classic_basic","classic_feather"]:
		for command in ["all","controls","phone","home"]:
			if id==command or (command=="home" and id in ["start","phone"]) or (id=="phone" and command!="all"):continue
			await _reach(id)
			var from:String=app.page
			if not await _command(command):continue
			var dest:String="start" if command=="home" else str(command)
			var rule:Dictionary=Policy.route(from,dest,"home" if command=="home" else "command")
			await _judge("global."+id+"."+command,dest,rule.kind,rule.rule,command=="home")
			if command!="home":
				await _back()
				await _judge("global."+id+"."+command+".back",from,rule.kind,rule.rule,true)
	await _components()
	_write_result("metro-transition-audit.json","METRO_AUDIT_RESULT")
func _write_result(path:String,marker:String)->void:
	var file:=FileAccess.open("res://validation/"+path,FileAccess.WRITE)
	file.store_string(JSON.stringify({"passed":pass_,"failed":fail,"edges":evidence},"  ",false))
	print(marker+" ",JSON.stringify({"pass":pass_.size(),"fail":fail,"edges":evidence.size()}))
	if OS.get_environment("METRO_SELFTEST_AUTOEXIT")=="1":app.get_tree().quit(0 if fail.is_empty() else 3)
func _find(key:String)->Control:
	return app.bg.find_child(key,true,false) as Control
func _tick(seconds:float)->void:
	await app.get_tree().create_timer(seconds).timeout
func _key(code:Key)->void:
	var k:=InputEventKey.new()
	k.keycode=code
	k.pressed=true
	app.get_viewport().push_input(k,true)
	var up:=k.duplicate() as InputEventKey
	up.pressed=false
	app.get_viewport().push_input(up,true)
func _move_mouse(p:Vector2)->void:
	var m:=InputEventMouseMotion.new()
	m.position=p
	m.global_position=p
	app.get_viewport().push_input(m,true)
func _button(pos:Vector2,down:bool,index:=MOUSE_BUTTON_LEFT)->void:
	var b:=InputEventMouseButton.new()
	b.position=pos
	b.global_position=pos
	b.button_index=index
	b.pressed=down
	app.get_viewport().push_input(b,true)
func _click(node:Control)->void:
	if not is_instance_valid(node):
		fail.append("unreachable control on "+app.page)
		return
	var cursor:=node.get_parent()
	while is_instance_valid(cursor):
		if cursor is ScrollContainer:cursor.ensure_control_visible(node)
		cursor=cursor.get_parent()
	await app.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var p:=node.get_global_rect().get_center()
	_move_mouse(p)
	_button(p,true)
	_button(p,false)
func _settle()->void:
	var due:=Time.get_ticks_msec()+2800
	while app.frame.busy and Time.get_ticks_msec()<due:await RenderingServer.frame_post_draw
	await app.get_tree().process_frame
func _back(key:=false)->void:
	if key:_key(KEY_ESCAPE);return
	var n:=_find("PhoneReturn" if app.page=="phone" else "Bar_back")
	if is_instance_valid(n):await _click(n)
	else:_key(KEY_ESCAPE)
func _start()->void:
	if app.page=="phone":
		_key(KEY_ESCAPE)
		await _settle()
	if app.page!="start":
		await _click(_find("Bar_home"))
		await _settle()
	if app.page!="start":fail.append("could not reset normal home from "+app.page)
func _reach(id:String)->void:
	if app.page==id:return
	await _start()
	if id=="start":return
	if id in ["letter_0","letter_1","letter_2"]:
		await _click(app.board.tiles.inbox)
		await _settle()
		await _click(_find("Letter_"+id.get_slice("_",1)))
	elif id in ["picture_0","picture_1","picture_2"]:
		await _click(app.board.tiles.photos)
		await _settle()
		await _click(_find("Photo_"+id.get_slice("_",1)))
	elif id=="settings":await _click(app.board.tiles.settings)
	elif id in ["classic_basic","classic_feather"]:
		await _click(_find("OpenAll"))
		await _settle()
		await _click(_find("Open_classic"))
		await _settle()
		await _click(_find("ClassicFeather" if id=="classic_feather" else "ClassicBasic"))
		await _click(_find("OpenClassicPage"))
	else:
		await _click(_find("OpenAll"))
		await _settle()
		if id!="all":await _click(_find("Open_"+id))
	await _settle()
	if app.page!=id:fail.append("could not reach "+id+" from actual controls; got "+app.page)
func _command(id:String)->bool:
	if id=="all" and app.page=="phone":await _click(_find("PhoneAll"));return true
	if id in ["controls","home"]:
		await _click(_find("Bar_"+id))
		return true
	var button:=_find("BarOverflow")
	if not is_instance_valid(button):
		fail.append("missing overflow on "+app.page)
		return false
	await _click(button)
	await _tick(.24)
	await _click(_find("Overflow_"+id))
	return true
func _check(cond:bool,key:String)->void:
	(pass_ if cond else fail).append(key)
func _judge(label:String,dest:String,kind:String,rule:String,back:bool)->void:
	var motion:=false
	var signs:Array[int]=[]
	var along:=0.
	var stages:Array[String]=[]
	var start:=Time.get_ticks_msec()
	for i in 230:
		var busy:bool=app.frame.busy
		if not busy:break
		var t:float=app.routes.progress
		along=maxf(along,1.-absf(.5-t)*2.)
		if kind in ["basic","feather"]:
			var pose:Dictionary=app.routes.classic_pose
			if not pose.is_empty():
				var no:=1 if pose.incoming else 0
				var ph:="in" if no==1 else "out"
				if not stages.has(ph):stages.append(ph)
				var yaw:float=pose.angles.x
				if absf(yaw)>6.:
					var sg:=signi(roundi(yaw))
					if not signs.has(sg):signs.append(sg)
					motion=app.frame.material==app.frame.projected_navigation
		elif kind=="phone_tile":
			var phone_pose:Dictionary=app.routes.classic_pose
			if phone_pose.get("kind","")=="phone_tile" and absf(phone_pose.get("angles",Vector4.ZERO).x)>8. and app.frame.material==app.frame.projected_navigation:motion=true
		else:
			if is_instance_valid(app.routes.b) and (app.routes.b.position.length()>2. or app.routes.b.modulate.a<.92):motion=true
		await RenderingServer.frame_post_draw
		if Time.get_ticks_msec()-start>2700:break
	await app.get_tree().process_frame
	var actual:Dictionary=app.routes.spec
	var enough:=motion and (signs.size()==2 and stages.size()==2 if kind in ["basic","feather"] else true)
	var matches:bool=app.page==dest and not app.frame.busy and actual.get("kind")==kind and actual.get("rule")==rule and (enough or app.reduced)
	_check(matches,label)
	evidence.append({"id":label,"dest":app.page,"kind":actual.get("kind"),"rule":actual.get("rule"),"back":back,"motion_pixels_or_projector":motion,"projected_signs":signs,"stages":stages,"reduced":app.reduced,"settled_ms":Time.get_ticks_msec()-start,"pass":matches})
func _components()->void:
	await _reach("controls")
	await _click(_find("Setting_live"))
	await _tick(.2)
	_check(not app.live,"live toggle changes state without route")
	await _click(_find("ShowToast"))
	await _tick(.1)
	_check(app.frame.surface.find_child("MetroToast",true,false)!=null,"toast is an edge overlay not a route")
	await _click(_find("ShowDialog"))
	await _tick(.08)
	_check(is_instance_valid(app.dialog),"dialog enter opens overlay")
	_key(KEY_ESCAPE)
	await _tick(.25)
	_check(not is_instance_valid(app.dialog) and app.page=="controls","dialog Esc closes first")
	await _click(app.pivot.buttons[1])
	await _tick(.28)
	var option:=_find("StationChoice")
	var prior_option:int=option.selected
	await _click(option)
	await _tick(.055)
	await _click(option)
	await _tick(.055)
	await _click(option)
	await _tick(.24)
	_key(KEY_DOWN)
	_key(KEY_DOWN)
	_key(KEY_ENTER)
	await _tick(.20)
	_check(option.selected==posmod(prior_option+1,option.item_count) and not option.expanded,"small dropdown toggles, reverses, and accepts keyboard")
	var list:=_find("StationList")
	var before_filter:int=list.item_count
	await _click(_find("AccessibilityOnly"))
	await _tick(.18)
	_check(list.item_count<before_filter and list.item_count>0,"accessibility filter changes actual local list")
	await _click(_find("RadioExpress"))
	await _tick(.18)
	_check(app.station_filter.express and list.item_count<=before_filter,"radio applies express filter")
	await _click(app.pivot.buttons[2])
	await _tick(.27)
	var slider:=_find("ProgressSlider")
	var meter:=_find("ProgressMeter")
	var v:float=slider.value
	_move_mouse(slider.get_global_rect().position+Vector2(20.,slider.size.y*.5))
	_button(slider.get_global_rect().position+Vector2(20.,slider.size.y*.5),true)
	_button(slider.get_global_rect().position+Vector2(20.,slider.size.y*.5),false)
	await _tick(.26)
	_check(slider.value!=v and absf(meter.value-slider.value)<.1,"slider follows nonlinear fill")
	await _click(app.pivot.buttons[3])
	await _tick(.27)
	var reveal:=_find("PasswordReveal")
	var password:=_find("PasswordSample")
	var pos:=reveal.get_global_rect().get_center()
	_move_mouse(pos)
	_button(pos,true)
	await app.get_tree().process_frame
	_check(not password.secret,"password hold reveals in place")
	_button(pos,false)
	_check(password.secret,"password release re-hides")
	var canvas:=_find("InkSample")
	var start:=canvas.get_global_rect().position+Vector2(12.,12.)
	_move_mouse(start);_button(start,true)
	_move_mouse(start+Vector2(30.,25.));_button(start+Vector2(30.,25.),false)
	_check(canvas.strokes.size()>0,"ink stroke in place")
	await _click(_find("ClearInk"))
	_check(canvas.strokes.is_empty(),"ink clears without route")
	var textfield:=_find("MultilineSample")
	await _click(textfield)
	_key(KEY_ENTER)
	await _tick(.08)
	_check(textfield.text.contains("\n") and app.page=="controls","multiline input edits without page transition")
	await _click(_find("PanoramaLink"))
	await _judge("controls.hyperlink.panorama","panorama","content","help-panorama",false)
	var pano:=_find("PanoramaView")
	await _click(_find("PanoramaNext"));await _tick(.37)
	_check(pano.current==1 and pano.scroller.scroll_horizontal>0,"Panorama next uses horizontal scroll and parallax")
	await _click(_find("PanoramaPrevious"));await _tick(.37)
	_check(pano.current==0 and pano.scroller.scroll_horizontal==0,"Panorama previous from current scroll")
	await _click(_find("PanoramaPrevious"));await _tick(.37)
	_check(pano.current==2 and pano.logical[2].get_index()==0,"Panorama wraps backward using adjacent section")
	await _click(_find("PanoramaNext"));await _tick(.37)
	_check(pano.current==0 and pano.scroller.scroll_horizontal>0,"Panorama wraps forward without a fade")
	await _reach("library")
	var cat:Control=app.catalog_page
	_check(cat.picker.item_count==80,"catalog 80 layouts")
	await _click(_find("TemplateChoice"));await _tick(.24)
	_check(cat.picker.expanded,"catalog long list opens as choice")
	_key(KEY_ESCAPE);await _tick(.20)
	_check(app.page=="library" and not cat.picker.expanded,"catalog Escape dismisses picker before route")
	var index:int=cat.picker.selected
	await _click(_find("NextTemplate"))
	_check(cat.picker.selected==index+1,"catalog next selects without navigation")
	await _click(_find("CatalogPhoneMotion"))
	_check(cat.phone,"catalog mode selects phone variant")
	await _reach("live_lab")
	var lab:=_find("EmbeddedLiveLab")
	await _click(lab.automatic)
	_check(not lab.auto_on,"interactive live Pause")
	for id in ["mail","weather","departures","photos"]:
		var tile:Control=lab.board.tiles[id]
		var before:int=tile.current
		await _click(tile)
		await _tick(.54)
		_check(tile.current!=before,"live "+id+" changes in-place")
	var badge:int=lab.badge_count
	await _click(lab.badge_button)
	_check(lab.badge_count==badge+1,"badge updates without routing")
	await _click(lab.reduced)
	_check(lab.slow_off,"embedded tile reduced state")

	await _reach("calendar")
	var date_text:=_find("CalendarDate") as Label
	var was:=date_text.text
	await _click(_find("CalendarNext"));await _tick(.2)
	_check(date_text.text!=was and app.page=="calendar","calendar switches day in place")
	await _click(_find("CalendarPrevious"));await _tick(.2)
	_check(date_text.text==was,"calendar reverses day change")
	await _reach("map")
	var diagram:=_find("RouteDiagram")
	await _click(_find("MapStation_2"));await _tick(.30)
	_check(is_equal_approx(diagram.cursor,2.) and app.page=="map","map selection moves diagram marker")
	await _reach("music")
	var audio:=app.bg.find_child("DemoAudio",true,false) as AudioStreamPlayer
	audio.volume_db=-80.
	await _click(_find("Track_0"))
	_check(audio.playing and app.page=="music","music playback stays in its page")
	await _click(_find("PauseAudio"))
	_check(audio.stream_paused,"music pause")
	await _click(_find("PauseAudio"))
	_check(not audio.stream_paused,"music resume")
	await _click(_find("StopAudio"))
	_check(not audio.playing,"music stops")
	await _start()
	await _click(_find("Bar_select"))
	var start_tile:Control=app.board.tiles.inbox
	await _click(start_tile)
	_check(app.board.selected_ids==["inbox"] and app.page=="start","one pointer tap selects once, no navigation")
	await _click(_find("Bar_select"))
	var tile0:Control=app.board.tiles.inbox
	var old_position:=tile0.position
	var pos0:=tile0.get_global_rect().get_center()
	_move_mouse(pos0);_button(pos0,true,MOUSE_BUTTON_RIGHT);_button(pos0,false,MOUSE_BUTTON_RIGHT)
	await _tick(.23)
	_check(is_instance_valid(app.context_menu) and _find("Command_later")!=null,"right click opens reorder commands")
	await _click(_find("Command_later"))
	await _tick(.44)
	_check(app.page=="start" and tile0.position!=old_position and app._pinned_group("inbox")[-1]=="inbox","Start reposition reuses live tile and moves to new grid slot")
	var pos1:=tile0.get_global_rect().get_center()
	_move_mouse(pos1);_button(pos1,true,MOUSE_BUTTON_RIGHT);_button(pos1,false,MOUSE_BUTTON_RIGHT)
	await _tick(.23)
	await _click(_find("Command_earlier"))
	var deadline:=Time.get_ticks_msec()+1400
	while (is_instance_valid(app.context_menu) or not app.board.reorder_motion.is_empty()) and Time.get_ticks_msec()<deadline:
		await RenderingServer.frame_post_draw
	_check(tile0.position.is_equal_approx(old_position) and not is_instance_valid(app.context_menu),"Start reposition restores exact grid slot")
	await _reach("controls")
	await _click(_find("Setting_motion"))
	await _tick(.22)
	await _start()
	var tile:Control=app.board.tiles.weather
	await _click(tile)
	_check(app.page=="weather" and not app.routes.running,"reduced-motion Start tile snaps")
	await RenderingServer.frame_post_draw
	await _back()
	_check(app.page=="start" and not app.routes.running,"reduced-motion Back snaps")




func _edge_widgets()->void:
	# Reach the same side actions through real controls, not direct handlers.
	await _reach("controls")
	await _click(_find("ShowDialog"))
	await _tick(.24)
	var cancel:Button
	for item in app.dialog.find_children("*","Button",true,false):
		if item.get_meta("metro_action","")=="cancel":cancel=item
	await _click(cancel)
	await _tick(.23)
	_check(app.page=="controls" and not is_instance_valid(app.dialog),"dialog Cancel button dismisses only the dialog")
	await _click(_find("ShowDialog"))
	await _tick(.24)
	var confirm:Button
	for item in app.dialog.find_children("*","Button",true,false):
		if item.get_meta("metro_action","")=="confirm":confirm=item
	await _click(confirm)
	await _tick(.28)
	_check(app.page=="controls" and not is_instance_valid(app.dialog) and app.pinned.size()==app.all_ids.size() and app.pinned.has("launch_demo"),"dialog confirm restores only local fixture pins")
	await _click(app.pivot.buttons[1])
	await _tick(.26)
	var option:=_find("StationChoice")
	await _click(option)
	await _tick(.23)
	var point:=Vector2(app.get_viewport().size.x-30.,85.)
	_move_mouse(point);_button(point,true);_button(point,false)
	await _tick(.20)
	_check(not option.expanded and app.page=="controls","outside click light-dismisses choice without routing")
	await _click(_find("BarOverflow"))
	await _tick(.24)
	_check(app.appbar.expanded and app.appbar.reveal>.9,"AppBar ellipsis grows its tray")
	_move_mouse(point);_button(point,true);_button(point,false)
	await _tick(.24)
	_check(not app.appbar.expanded and app.appbar.reveal<.1,"AppBar light-dismiss shrinks its tray")
	await _start()
	var tile:Control=app.board.tiles.inbox
	var tilept:=tile.get_global_rect().get_center()
	_move_mouse(tilept);_button(tilept,true)
	await _tick(.72)
	_button(tilept,false)
	await _tick(.24)
	_check(app.page=="start" and is_instance_valid(app.context_menu),"holding a tile opens menu instead of launching")
	await _click(_find("Command_open"))
	await _tick(.19)
	await _judge("desktop.context.open.inbox","inbox","basic","desktop-launch",false)
	await _back()
	await _judge("desktop.context.open.inbox.back","start","basic","desktop-launch",true)
	await _reach("library")
	app.get_window().size=Vector2i(320,660)
	await _tick(.38)
	var picker:=_find("TemplateChoice")
	await _click(picker)
	await _tick(.23)
	_check(picker.expanded and picker.panel.size.x>=290. and picker.panel.position.x>=0.,"80 choices use screen-contained large mode at 320px")
	_key(KEY_ESCAPE)
	await _tick(.20)
	_check(app.page=="library" and not picker.expanded,"large popup Escape stays on catalog")
