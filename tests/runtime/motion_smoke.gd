extends RefCounted
const T=preload("res://addons/metro/metro_tokens.gd")
static func _shown(app:Control,key:String) -> Control:
	return app.bg.find_child(key,true,false) as Control
static func _pointer(app:Control,p:Vector2) -> void:
	var m:=InputEventMouseMotion.new()
	m.position=p
	m.global_position=p
	app.get_viewport().push_input(m,true)
static func _mouse(app:Control,p:Vector2,down:bool) -> void:
	var evt:=InputEventMouseButton.new()
	evt.button_index=MOUSE_BUTTON_LEFT
	evt.position=p
	evt.global_position=p
	evt.pressed=down
	app.get_viewport().push_input(evt,true)
static func _click(app:Control,c:Control) -> void:
	if not is_instance_valid(c):return
	var pos:=c.get_global_rect().get_center()
	_pointer(app,pos)
	_mouse(app,pos,true)
	_mouse(app,pos,false)
static func _key(app:Control,k:Key) -> void:
	var evt:=InputEventKey.new()
	evt.keycode=k
	evt.pressed=true
	app.get_viewport().push_input(evt)
	evt=evt.duplicate()
	evt.pressed=false
	app.get_viewport().push_input(evt)
static func _wait(app:Control,t:float) -> void:
	await app.get_tree().create_timer(t).timeout
static func _shot(app:Control,name_:String) -> void:
	await RenderingServer.frame_post_draw
	_save(app,name_)
static func _save(app:Control,name_:String) -> void:
	var image:Image=app.get_viewport().get_texture().get_image()
	var e:=image.save_png("res://validation/rewrite-"+name_+".png")
	print("METRO_MOTION_SCREEN ",name_," ",image.get_size()," ",e," frame=",Engine.get_process_frames())
static func _during(probe:Callable,min_:float,max_:float) -> float:
	var v:=float(probe.call())
	for n in 36:
		await RenderingServer.frame_post_draw
		v=float(probe.call())
		if v>=min_ and v<=max_:break
	return v
static func _assert(b:bool,label:String,success:Array[String],errors:Array[String]) -> void:
	(success if b else errors).append(label)
static func _contrast(a:Color,b:Color) -> float:
	var x:=a.srgb_to_linear().get_luminance()+.05
	var y:=b.srgb_to_linear().get_luminance()+.05
	return maxf(x,y)/minf(x,y)
static func _extra_routes(app:Control,ok:Array[String],errors:Array[String],movie:bool) -> void:
	var click:=func(name_:String):_click(app,_shown(app,name_))
	# Start's actual right-click context and focus-preserving Back.
	var tile:Control=app.board.tiles.inbox
	var pt:=tile.get_global_rect().get_center()
	_pointer(app,pt)
	var right:=InputEventMouseButton.new()
	right.button_index=MOUSE_BUTTON_RIGHT
	right.position=pt
	right.global_position=pt
	right.pressed=true
	app.get_viewport().push_input(right,true)
	right=right.duplicate()
	right.pressed=false
	app.get_viewport().push_input(right,true)
	await _wait(app,.27)
	_assert(is_instance_valid(app.context_menu) and app.context_menu.level>.98,"right click opens native rendered tile menu",ok,errors)
	if is_instance_valid(app.context_menu):await _shot(app,"tile-context")
	_key(app,KEY_ESCAPE)
	await _wait(app,.24)
	_assert(app.page=="start" and not is_instance_valid(app.context_menu),"Escape closes tile context without launching",ok,errors)
	click.call("OpenAll")
	await _wait(app,.32)
	click.call("Open_classic")
	await _wait(app,.31)
	var workshop:=_shown(app,"ClassicWorkshop")
	if not is_instance_valid(workshop):
		errors.append("classic workshop unavailable from directory")
	else:
		click.call("ClassicRun")
		var sample:float=await _during(func():return workshop.sample_frame,8.3,9.85)
		var angle:float=workshop.sets[0][0].material.get_shader_parameter("angle_degrees")
		_assert(workshop.running and sample>2. and absf(angle)>1.,"expected visible Classic Basic hinge",ok,errors)
		_save(app,"classic-basic")
		click.call("ClassicRun")
		var now:float=workshop.sample_frame
		var earlier:float=await _during(func():return workshop.sample_frame,0.,maxf(.01,now-1.5))
		print("METRO_CLASSIC_REVERSE from=",now," to=",earlier," intended=",workshop.intended)
		_assert(earlier<now and workshop.intended==0,"Classic reverses from sampled frame",ok,errors)
		await _wait(app,.45)
		click.call("ClassicFeather")
		click.call("ClassicRun")
		await _wait(app,.29)
		var lead:float=workshop.sets[0][0].material.get_shader_parameter("angle_degrees")
		var tail:float=workshop.sets[0][2].material.get_shader_parameter("angle_degrees")
		_assert(workshop.family and absf(lead-tail)>4.,"Classic Feather displays staggered projected rows",ok,errors)
		_save(app,"classic-feather")
		await _wait(app,.83)
		click.call("ClassicRun")
		await _during(func():return workshop.sample_frame,6.5,8.8)
		_save(app,"classic-back")
		await _wait(app,.70)
	_key(app,KEY_ESCAPE)
	await _wait(app,.35)
	click.call("Open_phone")
	await _wait(app,.42)
	if not is_instance_valid(app.phone_board):
		errors.append("phone start unavailable")
	else:
		_click(app,app.phone_board.tiles.inbox)
		await _wait(app,.165)
		var pose:Dictionary=app.routes.classic_pose
		_assert(app.routes.spec.kind=="phone_tile" and pose.get("kind","")=="phone_tile" and absf(pose.get("angles",Vector4.ZERO).x)>3. and app.frame.material==app.frame.projected_navigation,"phone route projects a real Start/app turnstile rather than a faded proxy",ok,errors)
		await _shot(app,"phone-tilt")
		_key(app,KEY_ESCAPE)
		await _wait(app,.34)
		_assert(app.page=="phone","phone tile interrupted launch returns to Phone Start",ok,errors)
		_key(app,KEY_ESCAPE)
		await _wait(app,.34)
	if not movie and app.page=="all":
		for key in ["calendar","weather","departures","map","music"]:
			click.call("Open_"+key)
			await _wait(app,.33)
			_assert(app.page==key,"distinct page route: "+key,ok,errors)
			if app.page==key:await _shot(app,"app-"+key)
			_key(app,KEY_ESCAPE)
			await _wait(app,.30)
	if app.page=="all":
		click.call("Bar_home")
		await _wait(app,.33)
static func run(app:Control) -> void:
	var ok:Array[String]=[]
	var errors:Array[String]=[]
	var metrics:Dictionary={}
	var movie:=OS.get_environment("METRO_MOTION_RECORD")=="1"
	await _wait(app,.50)
	await _shot(app,"start")
	var start_tick:=Time.get_ticks_usec()
	_click(app,app.board.tiles.weather)
	var p:float=await _during(func():return app.routes.progress,.035,.88)
	metrics.early_start={"progress":p,"measurement_us":Time.get_ticks_usec()-start_tick,"kind":app.routes.spec.kind}
	_assert(app.page=="weather" and app.frame.busy and p>.01 and p<.99 and app.routes.spec.kind=="basic","Start app launches in classic Basic",ok,errors)
	_save(app,"mail-forward")
	_key(app,KEY_ESCAPE)
	var reverse_at:float=app.routes.progress
	var p_return:float=await _during(func():return app.routes.progress,.0,maxf(.003,reverse_at-.028))
	metrics.reversal={"from":reverse_at,"to":p_return,"target":app.routes.target,"page":app.page}
	_assert(app.page=="start" and app.routes.target==0. and p_return<reverse_at,"Escape reverses current geometry during launch",ok,errors)
	_save(app,"mail-reversing")
	await _wait(app,.38)
	_assert(app.page=="start" and not app.frame.busy and app.history.is_empty(),"interrupt leaves one settled Start",ok,errors)
	var dt:=Time.get_ticks_usec()
	_click(app,app.board.tiles.inbox)
	await _wait(app,1.03)
	metrics.mail_round_open_us=Time.get_ticks_usec()-dt
	await _shot(app,"mail")
	_click(app,_shown(app,"Letter_0"))
	await _wait(app,.06)
	_assert(app.page=="letter_0" and app.routes.spec.kind=="feather","message uses classic Feather route",ok,errors)
	_key(app,KEY_ESCAPE)
	await _wait(app,.34)
	_assert(app.page=="inbox","rapid message back returns to inbox",ok,errors)
	var back:=_shown(app,"Bar_back")
	var point:=back.get_global_rect().get_center()
	_pointer(app,point)
	await _wait(app,.15)
	_assert(near(back.get("feedback"),.55) and near(back.size.x,back.size.y) and back.get_theme_stylebox("hover") is StyleBoxEmpty,"Back hover has feedback and no square stylebox",ok,errors)
	await _shot(app,"back-hover")
	_click(app,back)
	await _wait(app,1.02)
	_assert(app.page=="start" and app.routes.spec.kind=="basic","settled Mail uses the matching classic Back",ok,errors)
	_click(app,app.board.tiles.photos)
	await _wait(app,.34)
	_click(app,_shown(app,"Photo_0"))
	await _wait(app,.28)
	var gallery:Control=app.previous_photo
	if is_instance_valid(gallery):
		var n_hist:int=app.history.size()
		_click(app,_shown(app,"NextPhoto"))
		await _wait(app,.047)
		_assert(gallery.current==1 and gallery.anchors[1]>0. and gallery.anchors[0]<0.,"Next enters from right without rotating page",ok,errors)
		await _shot(app,"photo-next")
		_click(app,_shown(app,"PreviousPhoto"))
		await _wait(app,.039)
		_assert(gallery.current==0 and gallery.anchors[0]<0. and gallery.tween.is_running() and app.history.size()==n_hist,"Previous interrupts slide, preserving photo route",ok,errors)
		await _shot(app,"photo-reverse")
		_click(app,_shown(app,"NextPhoto"))
		_click(app,_shown(app,"NextPhoto"))
		await _wait(app,.35)
		_assert(gallery.current==2 and is_zero_approx(gallery.anchors[2]) and gallery.frames[2].modulate.a>.99,"rapid next/previous converges on requested photo",ok,errors)
		_key(app,KEY_ESCAPE)
		await _wait(app,.35)
		_assert(app.page=="photos","one Back returns to album rather than walking images",ok,errors)
	else:errors.append("photo gallery missing")
	_click(app,_shown(app,"Bar_home"))
	await _wait(app,.37)
	if app.page=="start":await _extra_routes(app,ok,errors,movie)
	if app.page=="start":
		_click(app,_shown(app,"Bar_controls"))
	else:
		_click(app,_shown(app,"Bar_controls"))
	await _wait(app,.29)
	if not is_instance_valid(app.pivot):
		errors.append("component Pivot missing")
		print("METRO_MOTION_SMOKE ",JSON.stringify({"pass":ok,"fail":errors,"metrics":metrics}))
		return
	_click(app,app.pivot.buttons[1])
	await _wait(app,.07)
	_click(app,app.pivot.buttons[2])
	await _wait(app,.045)
	_click(app,app.pivot.buttons[1])
	await _wait(app,.27)
	_assert(app.pivot.current==1 and app.pivot.pages[1].visible and not app.pivot.pages[0].visible,"Pivot rapid tab reversal fits current section",ok,errors)
	await _shot(app,"inputs-dark-wide")
	var choice:=_shown(app,"StationChoice")
	var first_option:int=choice.selected
	_click(app,choice)
	var initial:float=await _during(func():return choice.track,.08,.92)
	metrics.popup_first=initial
	_assert(choice.expanded and initial>.05 and initial<.99,"choice visibly animates open",ok,errors)
	_save(app,"dropdown-opening")
	_click(app,choice)
	var before:float=choice.track
	var closing:float=await _during(func():return choice.track,0.,maxf(.002,before-.08))
	metrics.popup_close={"from":before,"to":closing}
	_assert(not choice.expanded and closing<before,"choice reverses on same trigger",ok,errors)
	_click(app,choice)
	await _wait(app,.24)
	_assert(choice.expanded and choice.track>.99,"choice reopens after rapid close",ok,errors)
	await _shot(app,"dropdown-open")
	_key(app,KEY_DOWN)
	_key(app,KEY_DOWN)
	_key(app,KEY_ENTER)
	await _wait(app,.23)
	_assert(choice.selected==posmod(first_option+1,choice.item_count) and not choice.expanded,"choice keyboard selection and dismiss",ok,errors)
	_click(app,choice)
	await _wait(app,.20)
	_key(app,KEY_ESCAPE)
	await _wait(app,.18)
	_assert(app.page=="controls" and not choice.expanded,"Escape dismisses choice before navigating",ok,errors)
	_click(app,app.pivot.buttons[0])
	await _wait(app,.27)
	var live:=_shown(app,"Setting_live")
	_click(app,live)
	await _wait(app,.028)
	_assert(live.travel>.03 and live.travel<.98,"toggle knob visibly interpolates",ok,errors)
	await _shot(app,"toggle")
	_click(app,_shown(app,"ShowDialog"))
	var alpha:float=await _during(func():return app.dialog.amount if is_instance_valid(app.dialog) else 0.,.12,.94)
	metrics.dialog_fade=alpha
	_assert(is_instance_valid(app.dialog) and alpha>.0 and alpha<1.,"dialog uses fade, not turnstile",ok,errors)
	_save(app,"dialog")
	_key(app,KEY_ESCAPE)
	await _wait(app,.22)
	_assert(not is_instance_valid(app.dialog),"dialog dismiss returns keyboard focus",ok,errors)
	var dim:=app.muted as Color
	metrics.dark_tab_contrast=_contrast(dim,app.bg.color)
	_click(app,_shown(app,"Setting_theme"))
	await _wait(app,.15)
	_click(app,app.pivot.buttons[1])
	await _wait(app,.27)
	await _shot(app,"inputs-light-wide")
	_assert(app.day and app.pivot.current==1 and app.pivot.buttons[1].text=="输入与列表","light theme has complete Chinese label",ok,errors)
	metrics.light_tab_contrast=_contrast(app.pivot.buttons[0].get_theme_color("font_color"),app.bg.color)
	_assert(metrics.light_tab_contrast>=4.5 and metrics.dark_tab_contrast>=4.5,"active/inactive CJK WCAG normal text floor",ok,errors)
	if not movie:
		get_window_for(app).size=Vector2i(320,660)
		await _wait(app,.33)
		_check_glyphs(app,ok,errors,"light")
		await _shot(app,"inputs-light-320")
		_click(app,_shown(app,"StationChoice"))
		await _wait(app,.22)
		await _shot(app,"dropdown-light-320")
		var narrow:=_shown(app,"StationChoice")
		_assert(narrow.panel.get_global_rect().end.x<=322. and narrow.panel.get_global_rect().end.y<=662.,"narrow drop-down stays inside viewport",ok,errors)
		_key(app,KEY_ESCAPE)
		await _wait(app,.17)
		_click(app,app.pivot.buttons[0])
		await _wait(app,.22)
		_click(app,_shown(app,"Setting_theme"))
		await _wait(app,.19)
		_click(app,app.pivot.buttons[1])
		await _wait(app,.24)
		_check_glyphs(app,ok,errors,"dark")
		await _shot(app,"inputs-dark-320")
	_click(app,app.pivot.buttons[0])
	await _wait(app,.27)
	var motion_switch:=_shown(app,"Setting_motion")
	if is_instance_valid(motion_switch) and is_instance_valid(app.scroll):
		app.scroll.ensure_control_visible(motion_switch)
		await _wait(app,.06)
	_click(app,motion_switch)
	await _wait(app,.17)
	_click(app,app.pivot.buttons[1])
	await _wait(app,.095)
	var reduce:=_shown(app,"StationChoice")
	_click(app,reduce)
	_assert(app.reduced and reduce.expanded and near(reduce.track,1.),"reduced-motion choice snaps but remains usable",ok,errors)
	_key(app,KEY_ESCAPE)
	await _wait(app,.05)
	_click(app,_shown(app,"Bar_home"))
	_assert(app.page=="start" and not app.routes.running,"reduced-motion route resolves immediately",ok,errors)
	await _wait(app,.19)
	if not movie and is_instance_valid(app.board):
		for tile in app.board.tiles.values():
			var box:Rect2=tile.get_global_rect()
			if box.end.x>324.:
				errors.append("narrow resized Start tile exceeds width: "+str(tile.name))
				break
		await _shot(app,"start-320")
	print("METRO_MOTION_SMOKE ",JSON.stringify({"pass":ok,"fail":errors,"metrics":metrics}))
	if movie or OS.get_environment("METRO_SELFTEST_AUTOEXIT")=="1":app.get_tree().quit(0 if errors.is_empty() else 3)
static func near(a:float,b:float)->bool:
	return absf(a-b)<.025
static func get_window_for(app:Control)->Window:
	return app.get_window()
static func _check_glyphs(app:Control,ok:Array[String],errors:Array[String],mode:String) -> void:
	var tab:Button=app.pivot.buttons[1]
	var font:=tab.get_theme_font("font")
	var pt:=tab.get_theme_font_size("font_size")
	var shaped:=font.get_string_size(tab.text,HORIZONTAL_ALIGNMENT_LEFT,-1,pt)
	var present:=true
	for cp in tab.text:
		if not font.has_char(cp.unicode_at(0)):present=false
	var b:=tab.get_global_rect()
	_assert(present and tab.text=="输入与列表" and not tab.clip_text and b.size.x>=shaped.x+18. and b.end.x<=322.,"320px %s Chinese glyphs and full shaped width"%mode,ok,errors)




