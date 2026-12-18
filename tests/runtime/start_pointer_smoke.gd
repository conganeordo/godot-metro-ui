extends RefCounted

var app:Control
var good:Array[String]=[]
var bad:Array[String]=[]
var facts:Dictionary={}
var mobile:=false

func run(host:Control)->void:
	app=host
	app.get_tree().create_timer(27.).timeout.connect(func():push_error("Pointer test timed out");app.get_tree().quit(4))
	mobile="--phone-start" in OS.get_cmdline_user_args()
	await pause(.70)
	var initial:=app.get_window().size
	check(app.page==("phone" if mobile else "start"),"real launcher enters expected Start")
	if not mobile:app.get_window().size=Vector2i(850,575)
	await pause(.24)
	var b:Control=active_board()
	var s:ScrollContainer=b.scroll_host()
	var mail:Control=b.tiles.inbox
	var id:="inbox"
	var order:Array=b.group_order(id)
	var position:Vector2=mail.position
	var count:=[0]
	b.activated.connect(func(_id:String):count[0]+=1)
	facts["initial_window"]=[initial.x,initial.y]
	facts["tested_window"]=[app.get_window().size.x,app.get_window().size.y]
	s.scroll_vertical=0
	await pause(.08)
	for touch in [false,true]:
		var label:="finger" if touch else "mouse"
		var p:=visible_center(mail,s)
		var delta:=Vector2(5.,-84.)
		down(p,touch)
		await pause(.075)
		move(p+delta,touch,delta)
		await pause(.14)
		var dy:=s.scroll_vertical
		check(b.arrange.panning and not b.arrange.armed and not mail.reordering and dy>=81 and dy<=87,label+" quick vertical swipe pans parent by actual distance")
		await pause(.46)
		up(p+delta,touch)
		check(b.group_order(id)==order and mail.position.is_equal_approx(position) and count[0]==0 and not b.arrange.tracking,label+" swipe remains a swipe even when held; no order or activation")
		facts[label+"_vertical_delta"]=dy
		await shot(label+"-scroll")
		s.scroll_vertical=0
		await pause(.13)
		p=visible_center(mail,s)
		delta=Vector2(82.,-18.)
		down(p,touch)
		await pause(.08)
		move(p+delta,touch,delta)
		up(p+delta,touch)
		await pause(.13)
		check(s.scroll_vertical==0 and s.scroll_horizontal==0 and count[0]==0 and b.group_order(id)==order,label+" perpendicular-first drag suppresses cross-axis drift, launch and reorder")
		facts[label+"_off_axis_delta"]=s.scroll_vertical
	# Very small tremor must not prevent a deliberate long press.
	var p:=visible_center(mail,s)
	down(p,false)
	await pause(.28)
	move(p+Vector2(3.,2.),false,Vector2(3.,2.))
	check(not b.arrange.armed and not mail.pointer_armed and not b.arrange.active,"mouse is not armed before hold threshold")
	await pause(.28)
	check(b.arrange.armed and mail.pointer_armed and not b.arrange.active and mail.position.is_equal_approx(position),"long press visibly arms without lifting or changing position")
	await shot("armed")
	var peer:Control=b.tiles.calendar if mobile else b.tiles.departures
	var q:=visible_center(peer,s)+ (Vector2(-19.,-12.) if mobile else Vector2.ZERO)
	move(q,false,q-p)
	await pause(.09)
	check(b.arrange.active and b.arrange.valid_drop and b.arrange.proposed!=order and b.group_order(id)==order,"post-arm mouse movement previews a different legal grid order")
	await shot("reorder")
	up(q,false)
	await pause(.22)
	var changed:Array=b.group_order(id)
	check(changed!=order and changed== (app.phone_order if mobile else app._pinned_group(id)) and count[0]==0,"post-arm mouse release commits once into right layout")
	mail.grab_focus()
	key(KEY_LEFT if changed.find(id)>order.find(id) else KEY_RIGHT,true)
	await pause(.23)
	check(b.group_order(id)!=changed,"Alt+arrow can still reorder from keyboard")
	order=b.group_order(id)
	p=visible_center(mail,s)
	down(p,true)
	await pause(.54)
	move(p+Vector2(40.,28.),true,Vector2(40.,28.))
	await pause(.06)
	check(b.arrange.active and b.arrange.finger==0,"native screen drag starts reorder only after held")
	up(p+Vector2(40.,28.),true,true)
	await pause(.20)
	check(not b.arrange.tracking and not mail.held and not mail.pointer_armed and b.group_order(id)==order,"native touch cancel rolls preview back")
	s.ensure_control_visible(mail)
	await pause(.19)
	p=visible_center(mail,s)
	down(p,false)
	await pause(.53)
	check(b.arrange.armed,"Escape fixture actually has an armed mouse: %s / %s / %s / %s"%[p,s.get_global_rect(),mail.get_global_rect(),s.scroll_vertical])
	key(KEY_ESCAPE)
	up(p,false)
	await pause(.12)
	check(app.page==("phone" if mobile else "start") and not b.arrange.tracking and not mail.pointer_armed and count[0]==0,"Esc cancels armed mouse without navigation or click")
	if not is_instance_valid(b) or app.page!=("phone" if mobile else "start"):finish();return
	down(p,false)
	await pause(.54)
	app.get_window().mouse_exited.emit()
	up(p,false)
	await pause(.10)
	check(not b.arrange.tracking and not mail.held and not mail.pointer_armed and count[0]==0,"window pointer-loss signal clears mouse tracking")
	down(p,false)
	await pause(.54)
	app.get_window().focus_exited.emit()
	up(p,false)
	await pause(.12)
	check(not b.arrange.tracking and count[0]==0,"window focus-loss signal cancels without click")
	var purple:Control=b.tiles.launch_demo
	s.ensure_control_visible(purple)
	await pause(.19)
	p=visible_center(purple,s)
	down(p,true)
	await pause(.56)
	check(not b.arrange.active,"stationary purple tile does not lift itself")
	up(p,true)
	await pause(.27)
	var menu:=app.bg.find_child("PhoneModeMenu",true,false) as Control if mobile else app.context_menu as Control
	check(is_instance_valid(menu) and menu.visible and count[0]==0,"stationary long release opens existing launch menu exactly once, not app")
	key(KEY_ESCAPE)
	await pause(.30)
	if mobile:
		var select:=app.bg.find_child("PhoneSelect",true,false) as Control
		await click(select.get_global_rect().get_center())
	else:app._command("select")
	await pause(.2)
	s.ensure_control_visible(mail)
	await pause(.14)
	p=visible_center(mail,s)
	# Send emulated counterpart too, on BOTH sides of the real press pair.
	ghost(p,true,false)
	down(p,true)
	await pause(.07)
	up(p,true)
	ghost(p,false,false)
	await pause(.21)
	check(b.selection_mode and mail.selected and b.selected_ids.count(id)==1 and count[0]==0,"touch plus emulated mouse selects exactly once, without launch")
	ghost(p,true,true)
	await click(p)
	ghost(p,false,true)
	await pause(.17)
	check(not mail.selected and b.selected_ids.is_empty() and count[0]==0,"mouse plus emulated touch deselects exactly once")
	if mobile:
		var select:=app.bg.find_child("PhoneSelect",true,false) as Control
		await click(select.get_global_rect().get_center())
	else:app._command("select")
	await pause(.15)
	await click(visible_center(mail,s))
	await pause(.72)
	check(app.page=="inbox" and count[0]==1,"short mouse tap launches once")
	key(KEY_ESCAPE)
	await pause(.71)
	check(app.page==("phone" if mobile else "start"),"settled Back retains normal Start navigation")
	app._command("motion")
	await pause(.20)
	b=active_board()
	s=b.scroll_host()
	mail=b.tiles.inbox
	s.scroll_vertical=0
	await pause(.13)
	p=visible_center(mail,s)
	down(p,true)
	await pause(.08)
	move(p+Vector2(0.,-66.),true,Vector2(0.,-66.))
	up(p+Vector2(0.,-66.),true)
	await pause(.10)
	check(app.reduced and s.scroll_vertical==66 and not b.arrange.tracking and b.reorder_motion.is_empty(),"reduced motion keeps direct pan and no reorder tween")
	var bag:=s.scroll_vertical
	var vbar:=s.get_v_scroll_bar()
	s.scroll_vertical=roundi(vbar.max_value-vbar.page)
	await pause(.08)
	var bottom:=s.scroll_vertical
	var last:=b.tiles.values().back() as Control
	p=visible_center(last,s)
	if not s.get_global_rect().has_point(p):
		for t in b.tiles.values():
			if s.get_global_rect().intersects(t.get_global_rect()):p=visible_center(t,s)
	down(p,false)
	await pause(.08)
	move(p+Vector2(0.,-75.),false,Vector2(0.,-75.))
	up(p+Vector2(0.,-75.),false)
	await pause(.1)
	check(bottom>=bag and s.scroll_vertical==bottom,"pan clamps at the actual parent bottom")
	if not mobile:await consumer_axes()
	finish()

func consumer_axes()->void:
	app.navigate("all")
	await pause(.36)
	var Metro=load("res://addons/metro/metro.gd")
	var panel:=ScrollContainer.new()
	app.frame.surface.add_child(panel)
	panel.position=Vector2(36.,135.)
	panel.size=Vector2(270.,190.)
	panel.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	var b:Control=Metro.make_board(panel,[{"title":"Horizontal gesture fixture","columns":8,"tiles":[{"id":"a","label":"A"},{"id":"b","label":"B"},{"id":"c","label":"C"},{"id":"d","label":"D"}]}],{"reorder":true,"cell":70})
	var openings:=[0]
	b.activated.connect(func(_id:String):openings[0]+=1)
	await pause(.2)
	var p:=visible_center(b.tiles.a,panel)
	down(p,false)
	await pause(.08)
	move(p+Vector2(-85.,-6.),false,Vector2(-85.,-6.))
	up(p+Vector2(-85.,-6.),false)
	check(panel.scroll_horizontal==85 and panel.scroll_vertical==0 and openings[0]==0,"consumer horizontal-only parent takes horizontal mouse pan")
	facts["consumer_horizontal_delta"]=panel.scroll_horizontal
	panel.queue_free()
	await pause(.12)
	var base:=Control.new()
	app.frame.surface.add_child(base)
	base.position=Vector2(35.,115.)
	base.size=Vector2(530.,290.)
	b=Metro.make_board(base,[{"title":"No scroll parent","columns":6,"tiles":[{"id":"a","label":"A"},{"id":"b","label":"B"},{"id":"c","label":"C"}]}],{"reorder":true,"cell":64})
	b.activated.connect(func(_id:String):openings[0]+=1)
	await pause(.17)
	p=b.tiles.a.get_global_rect().get_center()
	var q:Vector2=b.tiles.b.get_global_rect().get_center()
	var order:Array=b.group_order("a")
	down(p,false)
	await pause(.06)
	move(q,false,q-p)
	await pause(.53)
	up(q,false)
	check(b.scroll_host()==null and b.group_order("a")==order and openings[0]==0,"no-parent board never promotes quick movement into a reorder or tap")
	down(p,false)
	await pause(.55)
	move(q,false,q-p)
	await pause(.1)
	up(q,false)
	check(b.group_order("a")!=order and openings[0]==0,"no-parent board supports deliberate hold-then-drag")
	base.queue_free()

func active_board()->Control:
	return app.phone_board if mobile else app.board
func visible_center(tile:Control,scroll:ScrollContainer)->Vector2:
	return tile.get_global_rect().intersection(scroll.get_global_rect()).get_center()
func pause(seconds:float)->void:
	await app.get_tree().create_timer(seconds).timeout
func click(p:Vector2)->void:
	down(p,false)
	await pause(.064)
	up(p,false)
func down(p:Vector2,touch:bool)->void:
	if touch:screen(p,true)
	else:button(p,true)
func up(p:Vector2,touch:bool,cancelled:=false)->void:
	if touch:screen(p,false,cancelled)
	else:button(p,false,cancelled)
func move(p:Vector2,touch:bool,d:Vector2)->void:
	if touch:
		var e:=InputEventScreenDrag.new()
		e.position=p
		e.relative=d
		Input.parse_input_event(e)
		Input.flush_buffered_events()
	else:
		var e:=InputEventMouseMotion.new()
		e.position=p
		e.global_position=p
		e.relative=d
		e.button_mask=MOUSE_BUTTON_MASK_LEFT
		app.get_viewport().push_input(e,true)
func button(p:Vector2,on:bool,cancelled:=false,device_id:=0)->void:
	var e:=InputEventMouseButton.new()
	e.device=device_id
	e.position=p
	e.global_position=p
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=on
	e.canceled=cancelled
	app.get_viewport().push_input(e,true)
func screen(p:Vector2,on:bool,cancelled:=false)->void:
	var e:=InputEventScreenTouch.new()
	e.position=p
	e.pressed=on
	e.canceled=cancelled
	Input.parse_input_event(e)
	Input.flush_buffered_events()
func ghost(p:Vector2,on:bool,touch:bool)->void:
	if not touch:button(p,on,false,InputEvent.DEVICE_ID_EMULATION)
	else:
		var e:=InputEventScreenTouch.new()
		e.device=InputEvent.DEVICE_ID_EMULATION
		e.position=p
		e.pressed=on
		app.get_viewport().push_input(e,true)
func key(code:Key,alt:=false)->void:
	var e:=InputEventKey.new()
	e.keycode=code
	e.alt_pressed=alt
	e.pressed=true
	app.get_viewport().push_input(e,true)
	var other:=e.duplicate() as InputEventKey
	other.pressed=false
	app.get_viewport().push_input(other,true)
func check(ok:bool,label:String)->void:
	(good if ok else bad).append(label)
	if not ok:push_error(label)
func shot(tag:String)->void:
	await RenderingServer.frame_post_draw
	app.get_viewport().get_texture().get_image().save_png("res://validation/metro-pointer-"+("phone-" if mobile else "desktop-")+tag+".png")
func finish()->void:
	var report:={"surface":"phone" if mobile else "desktop","passed":good,"failed":bad,"metrics":facts}
	var f:=FileAccess.open("res://validation/metro-pointer-"+str(report.surface)+"-audit.json",FileAccess.WRITE)
	f.store_string(JSON.stringify(report,"  "))
	print("METRO_POINTER_RESULT ",JSON.stringify({"pass":good.size(),"fail":bad,"surface":report.surface,"metrics":facts}))
	app.get_tree().quit(0 if bad.is_empty() else 3)
