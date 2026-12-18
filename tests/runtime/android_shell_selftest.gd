extends RefCounted
## Real Godot rendering with injected touch and a simulated OS Back notification.
var app:Control
var ui:Control
var checks:=0
var failures:=0
var folder:=""
func run(host:Control)->void:
	app=host
	ui=host.android_ui
	folder=ProjectSettings.globalize_path("res://validation/android-ui")
	DirAccess.make_dir_recursive_absolute(folder)
	await _wait(.55)
	_check(ui.is_open() and not app.frame.visible and not is_instance_valid(app.bg),"dedicated home renders before any Metro mode")
	_check(ui.mode==0 and app.size.x>app.size.y,"recommended mode is Full landscape, no auto-launch")
	await _shot("home-dark-736x380")
	_android_back()
	_check(ui.is_open() and not app.frame.visible,"Back on chooser stays on chooser")
	for i in [0,1,2,3]:
		_check(ui.is_open(),"chooser available before #%d"%i)
		var b:Button=ui.picker.find_child(ui.MODE_IDS[i],true,false)
		_check(ui._safe.encloses(b.get_global_rect()),"choice fully within safe area #%d"%i)
		await _tap(b)
		await _settled()
		_check(ui.mode==i and not ui.is_open() and app.frame.visible,"touch opens mode with no overlay #%d"%i)
		_check((app.size.y>app.size.x)==(i%2==1),"portrait/landscape #%d"%i)
		_check(app.page==("phone" if i>=2 else "start") and app.history.is_empty(),"mode root and fresh navigation #%d"%i)
		_check(ui._safe.encloses(app.frame.get_global_rect()),"safe application viewport #%d"%i)
		await _shot(["full-landscape","full-portrait","phone-landscape","phone-portrait"][i])
		await _mail()
		_check(app.page=="inbox" and app.history.size()==1,"mail responds to touch #%d"%i)
		_android_back()
		await _settled()
		_check(app.page==("phone" if i>=2 else "start") and app.history.is_empty(),"system Back restores correct root #%d"%i)
		_check(not ui.is_open(),"single Back from child does not also open launcher #%d"%i)
		if i==0:await _strip_scroll()
		if i==1:_check(app.scroll.horizontal_scroll_mode==ScrollContainer.SCROLL_MODE_DISABLED,"portrait unaffected by landscape preference")
		_android_back()
		await _wait(.10)
		_check(ui.is_open() and not app.frame.visible,"Back from root returns to home #%d"%i)
	await _tap(ui.strip_choice)
	_check(not app.android_full_strip,"chooser touch switches to automatic wrapping")
	await _tap(ui.cards.get_child(0))
	await _settled()
	var wrap:Control=app.board.get_child(0)
	_check(app.scroll.horizontal_scroll_mode==ScrollContainer.SCROLL_MODE_DISABLED and wrap.get_child(-1).position.y>wrap.get_child(0).position.y,"auto layout really wraps groups")
	await _shot("full-736x380-wrap")
	_android_back()
	await _wait(.14)
	_check(not ui.strip_choice.button_pressed,"layout choice restored on return to chooser")
	await _tap(ui.strip_choice)
	_check(app.android_full_strip,"chooser touch switches back to single row")
	# Exercise actual UI at known short/wide and narrow sizes, in both themes.
	var sizes:=[Vector2i(640,360),Vector2i(736,380),Vector2i(800,390),Vector2i(320,600),Vector2i(360,690),Vector2i(420,780)]
	for i in sizes.size():
		var day:=i%2==1
		app.day=day
		var index:=int(i>=3)
		await _tap(ui.cards.get_child(index))
		app.get_window().size=sizes[i]
		await _settled()
		_check(not ui.is_open() and app.frame.visible,"mode active after touch %d"%i)
		var scr:ScrollContainer=app.scroll
		var tile:Control=app.board.tiles["inbox"]
		var suffix:="%dx%d"%[sizes[i].x,sizes[i].y]
		_check(scr.size.y>=90. and scr.get_global_rect().end.y<=app.appbar.position.y+1.,"footer reserves real space "+suffix)
		_check(tile.size.x>=68. and tile.size.x<330.,"responsive tile size "+suffix)
		if i<3:
			_check(tile.model.get("small_label",false),"compact landscape keeps captions "+suffix)
			var photo:Control=app.board.tiles["photos"]
			_check(scr.get_global_rect().encloses(photo.get_global_rect()),"first landscape photo tile wholly above footer "+suffix)
		await _shot("full-"+suffix+("-light" if day else "-dark"))
		await _mail()
		_check(app.page=="inbox","mail reachable at "+suffix)
		_android_back()
		await _settled()
		_android_back()
		await _wait(.10)
		_check(ui.is_open(),"returns to chooser at "+suffix)
		for card in ui.cards.get_children():
			_check(ui._safe.encloses(card.get_global_rect()) and card.size.y>=48.,"launcher hit targets "+suffix)
		if i in [1,3]:await _shot("home-light-"+suffix)
	await _tap(ui.cards.get_child(0))
	await _settled()
	app.navigate("controls")
	await _settled()
	app._confirm("保留设置？","测试系统返回先取消弹窗，再返回开始屏。",func():_check(false,"Back unexpectedly confirmed dialog"))
	await _wait(.30)
	_check(is_instance_valid(app.dialog) and app.dialog.visible,"dialog visible")
	_android_back()
	await _wait(.40)
	_check(app.page=="controls" and (not is_instance_valid(app.dialog) or not app.dialog.visible),"system Back dismisses dialog first")
	_android_back()
	_android_back()
	await _settled()
	_check(app.page=="start" and not ui.is_open(),"same-frame native Back not dispatched twice")
	var tile:Control=app.board.tiles["inbox"]
	await _tap(tile,app.frame.position)
	_android_back()
	await _settled()
	_check(app.page=="start" and app.history.is_empty(),"system Back can interrupt running launch")
	_android_back()
	_check(ui.is_open(),"Back at root stays in app and shows home")
	var e:=InputEventKey.new()
	e.pressed=true
	e.keycode=KEY_ESCAPE
	Input.parse_input_event(e)
	await _wait(.08)
	_check(ui.is_open(),"Esc on launcher has same stay policy")
	print("METRO_ANDROID_WINDOW_RESULT ",checks," checks; ",failures," failures")
	app.get_tree().quit(0 if failures==0 else 1)
func _strip_scroll()->void:
	var strip:Control=app.board.get_child(0)
	var same_line:=true
	for group in strip.get_children():
		if absf(group.position.y-strip.get_child(0).position.y)>1.:same_line=false
	_check(same_line and app.scroll.get_h_scroll_bar().max_value>app.scroll.size.x,"wide groups form one real scrollable row")
	var tallest:=0.
	for group in strip.get_children():tallest=maxf(tallest,group.get_global_rect().end.y)
	_check(tallest<=app.scroll.get_global_rect().end.y+1.,"default groups fit vertically in landscape strip")
	await _shot("full-736x380-strip")
	var local_point:Vector2=app.board.tiles["photos"].get_global_rect().get_center()
	local_point.x=minf(local_point.x,app.scroll.get_global_rect().end.x-20.)
	await _drag(local_point+app.frame.position,Vector2(-148.,0.))
	_check(app.scroll.scroll_horizontal>30 and app.page=="start" and app.selection.is_empty(),"finger swipe scrolls horizontally without selecting or activating tiles")
	await _shot("full-736x380-strip-scrolled")
	await _wait(.65)
	var offset:int=app.scroll.scroll_horizontal
	await _tap(app.board.tiles["photos"],app.frame.position)
	await _settled()
	_check(app.page=="photos","photo tile can be opened after horizontal panning")
	var saved:int=int(app.navigation._entries.back().spec.get("scroll_x",-1)) if not app.history.is_empty() else -1
	_check(saved>30,"route remembers the horizontal position at the moment of launch")
	_android_back()
	await _settled()
	_check(app.page=="start" and abs(app.scroll.scroll_horizontal-saved)<=2,
		"Back restores horizontal pan offset (%d pre-touch, %d at launch, %d restored)"%[offset,saved,app.scroll.scroll_horizontal])
	app.scroll.scroll_horizontal=0

func _mail()->void:
	var board:Control=app.phone_board if app.page=="phone" else app.board
	var tile:Control=board.tiles["inbox"]
	var scroll:ScrollContainer=app.scroll
	if app.page=="phone":scroll=app.bg.get_node("PhoneStart").scroll
	if not scroll.get_global_rect().has_point(tile.get_global_rect().get_center()):
		await _swipe(scroll.get_global_rect().get_center()+app.frame.position)
	await _tap(tile,app.frame.position)
	await _settled()
func _android_back()->void:
	app.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
func _wait(seconds:float)->void:
	await app.get_tree().create_timer(seconds).timeout
func _settled()->void:
	for f in 180:
		await app.get_tree().process_frame
		if f>3 and not app.frame.busy:break
	await _wait(.10)
func _touch(pos:Vector2,down:bool)->void:
	var pulse:=InputEventScreenTouch.new()
	pulse.index=19
	pulse.position=pos
	pulse.pressed=down
	Input.parse_input_event(pulse)
func _swipe(center:Vector2)->void:
	await _drag(center+Vector2(0,30),Vector2(0,-84.))
	await _wait(.65)
func _drag(from:Vector2,distance:Vector2)->void:
	_touch(from,true)
	await _wait(.04)
	var at:=from
	for i in 7:
		var drag:=InputEventScreenDrag.new()
		drag.index=19
		drag.position=at+distance/7.
		drag.relative=drag.position-at
		Input.parse_input_event(drag)
		at=drag.position
		await _wait(.016)
	_touch(at,false)
	await _wait(.14)
func _tap(button:Control,inset:=Vector2.ZERO)->void:
	if not is_instance_valid(button):return
	var pos:=button.get_global_rect().get_center()+inset
	_touch(pos,true)
	await _wait(.03)
	_touch(pos,false)
	await _wait(.08)
func _shot(name:String)->void:
	await RenderingServer.frame_post_draw
	var capture:=app.get_viewport().get_texture().get_image()
	if capture!=null:capture.save_png(folder+"/"+name+".png")
func _check(ok:bool,name:String)->void:
	checks+=1
	if not ok:failures+=1
	print("METRO_ANDROID_TEST ", "OK " if ok else "FAIL ",name)
