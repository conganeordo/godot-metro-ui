extends Control
const Metro=preload("res://addons/metro/metro.gd")
var failures: Array[String]=[]
var checks:=0
func expect(value: bool,label: String) -> void:
	checks+=1
	if not value:
		failures.append(label)
		push_error(label)
func _ready() -> void:
	call_deferred("_run")
func _run() -> void:
	var rows: Array=[{"id":"a","size":"small","icon":"train","label":"Transit"},
		{"id":"b","template":"TileWide310x150Text02","texts":["Route","A","B","C","D","1","2","3","4"]},
		{"id":"c","size":"medium","label":"Mail","icon":"mail","frames":[{"label":"New mail"}],"animation":"flip"}]
	var board=Metro.make_board(self,[{"title":"Consumer","columns":4,"tiles":rows}],{"cell":60,"gap":4,"reduced_motion":true})
	await get_tree().process_frame
	expect(board.tiles.size()==3,"external board loads all tiles")
	expect(board.tiles.b.size==Vector2(252,124),"size from official wide alias")
	expect(board.tiles.b.model._ops.size()==9,"header + eight two-column cells")
	var occupied: Array[Rect2]=[]
	for b in board.tiles.values():
		for r in occupied:expect(not r.intersects(b.get_rect()),"packed tiles do not overlap")
		occupied.append(b.get_rect())
	expect(board.update_tile("c",{"badge":"7"}),"data update accepted")
	expect(board.tiles.c.model.badge=="7","patch retained on target")
	expect(not board.update_tile("missing",{}),"missing id rejected")
	board.tiles.c.advance()
	await get_tree().process_frame
	expect(board.tiles.c.current==1,"live tile advances")
	var selected: Array=[]
	board.selection_changed.connect(func(ids):selected.assign(ids))
	var click:=InputEventMouseButton.new()
	click.button_index=MOUSE_BUTTON_RIGHT
	click.pressed=true
	board.tiles.a._gui_input(click)
	expect(selected==["a"],"right-click selection signal")
	board.clear_selection()
	expect(selected.is_empty(),"selection clears")
	var activated: Array=[]
	board.activated.connect(func(id):activated.append(id))
	board.tiles.a.grab_focus()
	var key:=InputEventKey.new()
	key.keycode=KEY_ENTER
	key.pressed=true
	get_viewport().push_input(key)
	key=key.duplicate()
	key.pressed=false
	get_viewport().push_input(key)
	await get_tree().process_frame
	expect(activated==["a"],"keyboard Enter activates focused tile")
	expect(board.arrange==null,"legacy consumer remains click-only without opt-in")
	var authored:=Metro.make_board(self,[
		{"id":"first","title":"First","columns":4,"tiles":[{"id":"one","label":"First tile"},{"id":"two","label":"Second tile"}]},
		{"id":"second","title":"Second","columns":4,"tiles":[{"id":"three","label":"Third tile"}]}
	],{"cell":60,"gap":4,"reduced_motion":true,"reorder":true,"cross_group":true})
	authored.tiles.one.grab_focus()
	var transfers:Array=[]
	authored.group_changed.connect(func(id:String,before:String,after:String,order:Array):transfers.append([id,before,after,order]))
	expect(authored.group_order("one")==["one","two"] and authored.tiles.one.accessibility_description.ends_with("1 / 2"),"opt-in board exposes ordering and tile position without changing English content")
	expect(authored.nudge_tile("one",1) and authored.group_order("one")==["two","one"],"consumer reorders known live tile using add-on only")
	expect(authored.nudge_group("one",1) and authored.group_order("one")==["three","one"],"opt-in consumer can move between named groups")
	expect(transfers==[["one","first","second",["three","one"]]] and authored.tiles.one.has_focus(),"non-demo cross-group notification carries authored keys and focus remains")
	expect(not authored.transfer("one",authored.visual_groups()[0],["one","three"]),"invalid consumer transfer is atomic")
	var pano:=Metro.Panorama.new()
	add_child(pano)
	pano.size=Vector2(360,270)
	pano.reduced_motion=true
	pano.add_section("Narrow",Control.new())
	pano.add_section("Wide",Control.new(),1.4)
	await get_tree().process_frame
	expect(pano._room(pano.logical[0])==0. and absf(pano._room(pano.logical[1])-pano._inner_width()*.4)<2.,"external Panorama can declare a genuine wide section")
	var names:=Metro.Templates.names()
	expect(names.size()==80,"documented unique enum values")
	for n in names:
		var model:=Metro.Templates.build(n,{"id":n})
		expect(not model.is_empty() and model._ops.size()>0,"nonempty recipe "+str(n))
		expect(model._base[0]>0 and model._base[1]>0,"valid extent "+str(n))
	expect(Metro.Templates.resolve("TileSquare150x150Text03")=="TileSquareText03","square alias")
	expect(Metro.Templates.resolve("TileWide310x150Image")=="TileWideImage","wide alias")
	expect(Metro.Templates.resolve("NotATile").is_empty(),"unknown template rejected")
	var p:=Metro.Pivot.new()
	add_child(p)
	p.reduced_motion=true
	p.add_page("one",Control.new())
	p.add_page("two",Control.new())
	p.select(1)
	expect(p.current==1 and p.pages[1].visible and not p.pages[0].visible,"pivot page visibility")
	var f:=Metro.Frame.new()
	add_child(f)
	f.reduced_motion=true
	var swap: Array=[]
	f.turn(func():swap.append("ok"),false)
	expect(swap==["ok"] and not f.busy,"reduced-motion navigation swaps exactly once")
	var Timing=preload("res://addons/metro/metro_timing.gd")
	expect(Timing.phase(false,false)==Vector3(0.,50.,10.),"forward out 0 to +50 in 10 frames")
	expect(Timing.phase(true,false)==Vector3(-80.,0.,15.),"forward in -80 to 0 in 15 frames")
	expect(Timing.phase(false,true)==Vector3(0.,-80.,10.),"backward out 0 to -80 in 10 frames")
	expect(Timing.phase(true,true)==Vector3(50.,0.,15.),"backward in +50 to 0 in 15 frames")
	expect(Timing.AXIS_INSET==-25. and Timing.FEATHER_STEP==2.,"native hinge and feather interval")
	expect(Timing.at(Timing.phase(false,false),6.,false)<25.,"outgoing ease accelerates")
	var sample: float=Timing.at(Timing.phase(true,false), 6.0, true)
	expect(sample > -40.0,"incoming ease decelerates")
	var sh:=Timing.shell_plan(4,false)
	expect(sh.tile==0. and sh.others==1. and sh.end<14.,"chosen tile leads outgoing motion without waiting")
	sh=Timing.shell_plan(4,true)
	expect(sh.tile==0. and sh.others==3.,"selected tile returns before other rows, then overlaps")
	var called:Array=[]
	f.launch(func():called.append("ok"),false,func():return {})
	expect(called==["ok"] and not f.busy,"reduced-motion shell launch synchronous")
	var fly=preload("res://addons/metro/metro_flight.gd")
	var start:=Rect2(60,110,136,136)
	var target:=Rect2(0,0,1140,710)
	var first:Dictionary=fly.pose(0.,start,target,Vector2(.04,-.08))
	var early:Dictionary=fly.pose(.10,start,target,Vector2(.04,-.08))
	var edge:Dictionary=fly.pose(.13,start,target,Vector2(.04,-.08))
	var done:Dictionary=fly.pose(1.,start,target,Vector2(.04,-.08))
	expect(first.box==start and first.tilt.is_equal_approx(Vector2(.04,-.08)),"desktop flight starts at tile's rect and press orientation")
	expect(absf(early.tilt.y)>.50 and early.expanded>.25,"nonlinear desktop launch reacts rapidly")
	expect(absf(edge.tilt.y)>PI/2 and edge.expanded<.60,"back face appears while card still expanding")
	expect(done.box==target and is_equal_approx(done.tilt.y,-PI),"actual destination rect at handoff")
	var direct:Array=[]
	f.fly(func():direct.append("ok"),null)
	expect(direct==["ok"] and not f.busy,"reduced-motion desktop transition needs no screenshot")
	var routes:=Metro.Routes.new()
	routes.size=Vector2(420,600)
	add_child(routes)
	var old_page:Control=routes.page_node()
	routes.replace(old_page)
	var new_page:Control=routes.page_node()
	routes.begin(new_page,{"kind":"detail","seconds":.3},false)
	await get_tree().create_timer(.045).timeout
	var mark:float=routes.progress
	var before:Vector2=new_page.position
	routes.retarget(old_page)
	expect(routes.active==old_page and routes.target==0. and routes.progress==mark and before.is_equal_approx(new_page.position),"Routes preserve exact sample on rapid inverse")
	await routes.settled
	expect(routes.active==old_page and not routes.running and routes.get_child_count()==2,"Routes remove abandoned endpoint")
	var choice:=Metro.Choice.new()
	add_child(choice)
	choice.reduced_motion=true
	choice.size=Vector2(160,44)
	choice.add_item("北行")
	choice.add_item("南行")
	choice.select(1)
	choice.set_expanded(true)
	expect(choice.expanded and choice.track==1. and choice.selected==1,"portable Choice with multilingual selection and reduced motion")
	choice.set_expanded(false)
	expect(not choice.panel.visible and choice.track==0.,"portable Choice closes synchronously")
	expect(Metro.Tokens.for_text("输入与列表",true).has_char(0x5165),"no external fonts required for Chinese")
	expect(Metro.Tokens.fit_text("输入与列表",Metro.Tokens.CJK,24,78.).ends_with("…"),"bounded CJK text truncates at a whole character")
	var original:=board.tiles.a.position as Vector2
	board.reorder_group(["b","a","c"])
	expect(board.tiles.a.position!=original and board.tiles.c.current==1,"portable grid reorder keeps the live face")
	board.reorder_group(["a","b","c"])
	expect(board.tiles.a.position==original,"portable group reorders back")
	var pan:=Metro.Panorama.new()
	pan.reduced_motion=true
	pan.wrap_enabled=true
	pan.size=Vector2(410,240)
	add_child(pan)
	for i in 3:pan.add_section(str(i),Label.new())
	pan.step(-1)
	expect(pan.current==2 and pan.logical[2].get_index()==0,"portable Panorama wraps backward")
	pan.step(1)
	expect(pan.current==0,"portable Panorama wraps forward")
	var scroll:=ScrollContainer.new()
	add_child(scroll)
	Metro.ScrollFeedback.bind(scroll,func():return true)
	expect(scroll.get_v_scroll_bar().modulate.a==0.,"portable transient ScrollBar begins idle")
	f.render_classic({"hinge":39.,"chrome":50.,"angles":Vector4(-30.,0.,0.,0.),"tops":Vector4.ZERO,"ends":Vector4.ONE,"shown":Vector4.ONE,"paper":Color.BLACK})
	expect(f.material==f.projected_navigation,"portable native projection shader binds")
	f.render_classic({})
	expect(f.material==f.fx,"classic projection returns to idle")
	var focus:=Button.new()
	focus.text="触发对话框"
	add_child(focus)
	focus.grab_focus()
	var scoped:=Control.new()
	add_child(scoped)
	var notice:=Metro.Notice.new()
	notice.presentation="phone"
	notice.light_theme=1
	notice.input_scope=scoped
	add_child(notice)
	notice.present("预览", "测试可移植组件。", [], true)
	expect(notice.amount==1. and notice.buttons.size()==1 and notice.buttons[0].has_focus(),"public notice with no actions supplies a focused OK on instant open")
	expect(scoped.process_mode==Node.PROCESS_MODE_DISABLED,"portable modal pauses only the host-selected scope")
	var decisions:Array[String]=[]
	notice.chosen.connect(func(id:String):decisions.append(id))
	notice.close()
	expect(decisions==["cancel"] and focus.has_focus() and scoped.process_mode==Node.PROCESS_MODE_INHERIT,"public notice restores focus/process before emitting one cancellation")
	var second:=Metro.Notice.new()
	second.input_scope=scoped
	add_child(second)
	second.present("预览","",[],true)
	second.queue_free()
	await get_tree().process_frame
	expect(scoped.process_mode==Node.PROCESS_MODE_INHERIT,"externally removing modal restores process mode")
	InputMap.add_action("metro_pad_accept")
	var user_binding:=InputEventJoypadButton.new()
	user_binding.device=-1
	user_binding.button_index=JOY_BUTTON_Y
	InputMap.action_add_event("metro_pad_accept",user_binding)
	var controller:=Metro.Gamepad.new()
	controller.enabled=false
	add_child(controller)
	expect(Metro.Gamepad.caption("accept")=="Y","portable gamepad keeps host remapping")
	expect(InputMap.has_action("metro_pad_left") and Metro.Gamepad.caption("back")=="B","portable gamepad supplies missing standard actions")
	expect(f._propagate_input_event(user_binding),"frame preserves native input by default")
	f.external_joypad=true
	expect(not f._propagate_input_event(user_binding) and f._propagate_input_event(InputEventKey.new()),"controller host can opt out of forwarding only raw joypad events")
	print("METRO_CONSUMER_CHECKS ",checks," FAILURES ",failures.size())
	get_tree().quit(0 if failures.is_empty() else 1)
