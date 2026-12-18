extends RefCounted
## Raw touch only. Runs the Android policy and shipped scenes in a visible Windows window.
var app:Control
var checks:=0
var failed:=0
var tree:SceneTree
var output:String
func run(host:Control)->void:
	app=host
	tree=app.get_tree()
	output=ProjectSettings.globalize_path("res://validation/android-ui/touch-special")
	DirAccess.make_dir_recursive_absolute(output)
	await _settled()
	await _tap(app.android_ui.cards.get_child(1),false)
	await _settled()
	_check(app.page=="start" and not app.android_ui.is_open(),"native touch opens Full portrait once")
	await _test_overflow()
	await _tap(app.bg.find_child("OpenAll",true,false))
	await _settled()
	_check(app.page=="all","directory opens through a real touch tap")
	if app.page!="all":
		_finish()
		return
	var button:Control=app.bg.find_child("Open_inbox",true,false)
	var initial:=int(app.scroll.scroll_vertical)
	await _drag(_at(button),Vector2(4,-107))
	var released:=int(app.scroll.scroll_vertical)
	_check(released>initial+55 and app.page=="all","drag beginning on Directory button scrolls without activating it")
	await _wait(.15)
	_check(app.scroll.scroll_vertical>released,"touch scrolling glides after a flick")
	var hit:=_scroll_center(app.scroll)
	_touch(hit,true)
	await _wait(.03)
	_touch(hit,false)
	await _wait(.08)
	_check(app.page=="all" and not app.android_touch.gliding,"touch down during a glide arrests it without another click")
	app.scroll.scroll_vertical=0
	await _settled()
	await _tap(button)
	await _settled()
	_check(app.page=="inbox","stationary directory button tap still opens mail")
	var mail:Control=app.bg.find_child("OpenLetter0",true,false)
	if not is_instance_valid(mail):
		for possible in app.bg.find_children("*","Button",true,false):
			if possible.text=="工作室来信":mail=possible;break
	app.get_window().size=Vector2i(360,395)
	await _settled()
	if is_instance_valid(mail):
		await _drag(_at(mail),Vector2(2,-74))
		_check(app.page=="inbox","mail row swipe does not open a letter")
		await _wait(.65)
		app.scroll.ensure_control_visible(mail)
		await _settled()
		await _tap(mail)
		await _settled()
		_check(app.page.begins_with("letter"),"stationary mail row touch opens that letter")
	else:_check(false,"mail row found")
	_back()
	await _settled()
	_check(app.page=="inbox","Back returns from letter exactly one page")

	await _go("controls")
	var settings:Control=app.pivot
	_check(is_instance_valid(settings),"settings pivot is present")
	var sign:Control=app.bg.find_child("ShowToast",true,false)
	if is_instance_valid(sign):
		app.scroll.ensure_control_visible(sign)
		await _settled()
		var before:int=app.scroll.scroll_vertical
		await _drag(_at(sign),Vector2(-2,86))
		_check(app.scroll.scroll_vertical<before and settings.current==0,"vertical swipe over settings control scrolls without changing pivot")
		await _wait(.60)
	app.scroll.scroll_vertical=0
	await _settled()
	var start:=_at(settings.buttons[0])+Vector2(35,65)
	await _drag(start,Vector2(-111,-6))
	await _settled()
	_check(settings.current==1,"horizontal swipe changes one settings pivot")
	if settings.current!=1:settings.select(1,false)
	var station:ItemList=app.bg.find_child("StationList",true,false)
	app.scroll.ensure_control_visible(station)
	await _settled()
	var list_bar:=station.get_v_scroll_bar()
	_check(list_bar.max_value>list_bar.page,"station list has a real nested vertical range")
	var outer_before:int=app.scroll.scroll_vertical
	await _drag(_at(station),Vector2(1,-110))
	_check(list_bar.value>0. and station.get_selected_items().is_empty(),"station list scrolls without selecting a row")
	_check(app.scroll.scroll_vertical>=outer_before,"nested station scroll can hand remaining movement to page")
	await _wait(.70)
	settings.select(2,false)
	await _settled()
	var slider:HSlider=app.bg.find_child("ProgressSlider",true,false)
	app.scroll.ensure_control_visible(slider)
	await _settled()
	_check(slider.size.y>=44.,"slider has a 44 logical-pixel touch target")
	var v0:=slider.value
	await _drag(_at(slider),Vector2(91,4))
	_check(slider.value>v0+6.,"horizontal thumb drag adjusts slider")
	var v1:=slider.value
	await _drag(_at(slider),Vector2(2,-77))
	_check(is_equal_approx(slider.value,v1),"vertical gesture over slider does not change value")
	await _shot("01-settings-slider")
	settings.select(3,false)
	await _settled()
	var reveal:Button=app.bg.find_child("PasswordReveal",true,false)
	var password:LineEdit=app.bg.find_child("PasswordSample",true,false)
	var ink:Control=app.bg.find_child("InkSample",true,false)
	if is_instance_valid(reveal):
		app.scroll.ensure_control_visible(reveal)
		await _settled()
		var hold:=_at(reveal)
		_touch(hold,true)
		await _wait(.12)
		_check(app.android_touch.hit==reveal,"actual finger hit the password hold control")
		await _wait(.33)
		_check(not password.secret,"stationary finger hold reveals the sample password")
		app.get_window().focus_exited.emit()
		await _wait(.10)
		_check(password.secret,"focus-loss cancellation releases the held password control")
		_touch(hold,false)
	if is_instance_valid(ink):
		app.scroll.ensure_control_visible(ink)
		await _settled()
		var o:int=app.scroll.scroll_vertical
		await _drag(_at(ink),Vector2(47,-42))
		_check(not ink.strokes.is_empty() and ink.strokes[0].size()>3 and app.scroll.scroll_vertical==o,"ink pad owns finger stroke without scrolling parent")

	await _go("library")
	var picker:Control=app.catalog_page.picker
	await _tap(picker)
	await _wait(.40)
	_check(picker.expanded and picker.rows.get_child(0).size.y>=44.,"template dropdown opens with touch-sized rows")
	var selected:=int(picker.selected)
	var popup_scroll:ScrollContainer=picker.scroll
	var below:int=app.scroll.scroll_vertical
	await _drag(_scroll_center(popup_scroll),Vector2(3,-132))
	_check(popup_scroll.scroll_vertical>=55 and int(picker.selected)==selected,"template dropdown scrolls instead of selecting a row")
	_check(app.scroll.scroll_vertical==below,"dropdown keeps underlying page stationary")
	await _shot("02-template-dropdown")
	_back()
	await _settled()
	_check(app.page=="library" and not picker.expanded,"Back first closes dropdown without leaving catalog")

	await _go("controls")
	app._confirm("触控滚动测试","这是较长的提示内容。上下滑动，只滚动正文，不会误触底部按钮。\n".repeat(16),func():_check(false,"modal unexpectedly confirmed"))
	await _wait(.33)
	if is_instance_valid(app.dialog):
		var dialog:Control=app.dialog
		var content:ScrollContainer=dialog.message_scroll
		await _drag(_scroll_center(content),Vector2(0,-113))
		_check(content.scroll_vertical>50 and dialog.visible,"long modal body scrolls, without dismissing")
		_check(dialog.buttons[0].size.y>=44. and dialog.buttons[0].get_global_rect().end.y<=dialog.size.y,"modal actions stay within the usable window")
		await _shot("03-long-dialog")
		_back()
		await _settled()
		_check(app.page=="controls" and (not is_instance_valid(dialog) or not dialog.visible),"Back closes dialog, not its page")
	else:_check(false,"actual notice mounted")

	await _go("panorama")
	var pan:Control=app.bg.find_child("PanoramaView",true,false)
	var pan_start:=_at(pan)
	await _drag(pan_start,Vector2(0,-98))
	_check(app.scroll.scroll_vertical>34 and pan.current==0,"Panorama vertical drag hands off to the outer page")
	await _wait(.65)
	app.scroll.scroll_vertical=0
	await _settled()
	await _drag(_at(pan),Vector2(-113,4))
	await _settled()
	_check(pan.current!=0,"Panorama horizontal swipe advances a section")
	await _shot("04-panorama")

	await _go("photos")
	var picture:Control=app.bg.find_child("OpenPicture0",true,false)
	if is_instance_valid(picture):await _tap(picture)
	else:await _photo_fixture()
	await _settled()
	var gallery:Control=app.previous_photo
	if is_instance_valid(gallery):
		var area:=_at(gallery.stage)
		var initial_picture:int=gallery.current
		await _drag(area,Vector2(-101,2))
		await _settled()
		_check(gallery.current!=initial_picture,"photo horizontal touch swipe advances one picture")
		area=_at(gallery.stage)
		var initial_y:int=app.scroll.scroll_vertical
		var photo_index:int=gallery.current
		await _drag(area,Vector2(0,-92))
		_check(app.scroll.scroll_vertical>initial_y and gallery.current==photo_index,"unzoomed photo vertical drag scrolls page, not image")
		await _wait(.62)
		app.scroll.scroll_vertical=0
		await _settled()
		area=_at(gallery.stage)
		var a:=area-Vector2(27,0)
		var b:=area+Vector2(27,0)
		_touch(a,true,19)
		_touch(b,true,20)
		await _wait(.05)
		_move(a,a-Vector2(49,0),19)
		_move(b,b+Vector2(49,0),20)
		await _wait(.15)
		_check(gallery.zoom>1.2,"real two-finger pinch zooms photo")
		_touch(b+Vector2(49,0),false,20)
		await _wait(.03)
		var old:Vector2=gallery.view_offset
		_move(a-Vector2(49,0),a-Vector2(13,22),19)
		await _wait(.10)
		_check(gallery.view_offset.distance_to(old)>9.,"one remaining finger pans zoomed photo")
		_touch(a-Vector2(13,22),false,19,true)
		await _wait(.18)
		_check(gallery.touches.is_empty() and not gallery.dragging,"canceled photo touch leaves no stuck finger/drag")
		await _shot("05-photo-pinch")
	else:_check(false,"actual photo detail/gallery mounted")

	await _go("live_lab")
	var lab:Control=app.bg.find_child("EmbeddedLiveLab",true,false)
	if is_instance_valid(lab):
		var tile:Control=lab.find_child("Tile_mail",true,false)
		var nested:ScrollContainer=lab.find_children("*","ScrollContainer",true,false)[0]
		var s:Control=tile if is_instance_valid(tile) else lab
		nested.ensure_control_visible(s)
		app.scroll.ensure_control_visible(s)
		await _settled()
		var inner_before:=nested.scroll_vertical
		var outer_y:int=app.scroll.scroll_vertical
		var ib:=nested.get_v_scroll_bar()
		var ob:ScrollBar=app.scroll.get_v_scroll_bar()
		var forward:=ib.max_value-ib.page>inner_before+35. or ob.max_value-ob.page>outer_y+35.
		var frame_before:int=tile.current if is_instance_valid(tile) else -1
		await _drag(_at(s),Vector2(0,-100 if forward else 100))
		_check(absi(nested.scroll_vertical-inner_before)+absi(app.scroll.scroll_vertical-outer_y)>24 and app.page=="live_lab","live lab scrolls from over a tile, using available inner or outer range")
		if is_instance_valid(tile):
			_check(tile.current==frame_before,"live tile does not swap faces during a swipe")
			await _wait(.70)
			nested.ensure_control_visible(tile)
			app.scroll.ensure_control_visible(tile)
			await _settled()
			frame_before=tile.current
			await _tap(tile)
			await _settled()
			_check(tile.current!=frame_before,"stationary live-tile tap still switches its face")
	else:_check(false,"embedded live gallery mounted")
	await _test_phone_board()
	_finish()

func _test_phone_board()->void:
	app.android_ui.open()
	await _settled()
	await _tap(app.android_ui.cards.get_child(3),false)
	await _settled()
	_check(app.page=="phone" and app.size.y>app.size.x,"phone starts via the Android skin, in portrait")
	if app.page!="phone":return
	var phone:Control=app.bg.get_node("PhoneStart")
	var tiles:Control=phone.board
	var purple:Control=tiles.tiles["launch_demo"]
	var place:=_at(purple)
	_touch(place,true)
	await _wait(.56)
	_touch(place,false)
	await _wait(.35)
	_check(is_instance_valid(phone.menu) and phone.menu.visible and app.page=="phone","stationary hold opens launch-style menu without launching")
	_back()
	await _settled()
	var mail:Control=tiles.tiles["inbox"]
	var order:Array=tiles.group_order("inbox").duplicate()
	var origin:=_at(mail)
	await _drag(origin,Vector2(2,-125))
	_check(phone.scroll.scroll_vertical>40 and not tiles.arrange.active and tiles.group_order("inbox")==order,"quick finger swipe scrolls Phone Start, does not reorder")
	await _wait(.70)
	phone.scroll.scroll_vertical=0
	await _settled()
	origin=_at(mail)
	_touch(origin,true)
	await _wait(.58)
	_move(origin,origin+Vector2(92,48))
	await _wait(.10)
	_check(tiles.arrange.active,"moving after deliberate hold lifts a Phone tile")
	await _shot("06-phone-hold")
	_back()
	await _settled()
	_check(app.page=="phone" and not tiles.arrange.tracking and tiles.group_order("inbox")==order,"system Back rolls back held tile reorder without leaving Phone Start")
	_touch(origin+Vector2(92,48),false,19,true)
	await _wait(.12)
	_check(app.page=="phone","release after cancellation does not activate the tile")

func _test_overflow()->void:
	app.get_window().size=Vector2i(360,400)
	await _settled()
	var bar:Control=app.appbar
	await _drag(_at(bar.toggle),Vector2(0,-67))
	await _settled()
	_check(bar.expanded and bar.menu_scroll.size.y<bar.menu.get_combined_minimum_size().y,"swipe up opens a bounded touch overflow")
	if bar.expanded:
		var from:int=bar.menu_scroll.scroll_vertical
		await _drag(_at(bar.menu_scroll),Vector2(0,-120))
		_check(bar.menu_scroll.scroll_vertical>from and app.page=="start","overflow scrolls without activating a command")
		await _shot("00-overflow")
		_back()
		await _settled()
		_check(not bar.expanded and app.page=="start","Back closes app bar without changing page")
	app.get_window().size=Vector2i(360,690)
	await _settled()

func _photo_fixture()->void:
	app.navigate("picture_0")
	await _settled()
func _go(page:String)->void:
	app._platform_choose_root("start")
	await _settled()
	if page=="controls":
		await _tap(app.appbar.actions.find_child("Bar_controls",true,false))
	else:
		await _tap(app.bg.find_child("OpenAll",true,false))
		await _settled()
		var button:Control=app.bg.find_child("Open_"+page,true,false)
		if is_instance_valid(button):
			app.scroll.ensure_control_visible(button)
			await _settled()
			await _tap(button)
	await _settled()
func _at(control:Control,inside:=true)->Vector2:
	var rect:=control.get_global_rect()
	if inside and is_instance_valid(app.scroll) and app.scroll.is_ancestor_of(control):
		var both:=rect.intersection(app.scroll.get_global_rect())
		if both.has_area():rect=both
	return rect.get_center()+app.frame.position
func _scroll_center(control:Control)->Vector2:
	var r:=control.get_global_rect()
	if is_instance_valid(app.dialog) and app.dialog.is_ancestor_of(control):r=r.intersection(app.dialog.panel.get_global_rect())
	if is_instance_valid(app.catalog_page) and app.catalog_page.picker.panel.is_ancestor_of(control):r=r.intersection(app.catalog_page.picker.panel.get_global_rect())
	return r.get_center()+app.frame.position
func _tap(control:Control,local_view:=true)->void:
	var p:=_at(control) if local_view else control.get_global_rect().get_center()
	_touch(p,true)
	await _wait(.055)
	_touch(p,false)
	await _wait(.12)
func _drag(p:Vector2,motion:Vector2)->void:
	_touch(p,true)
	await _wait(.035)
	for i in 8:
		var next:=p+motion/8.
		_move(p,next)
		p=next
		await _wait(.021)
	_touch(p,false)
	await _wait(.045)
func _touch(p:Vector2,down:bool,index:=19,canceled:=false)->void:
	var e:=InputEventScreenTouch.new()
	e.index=index
	e.position=p
	e.pressed=down
	e.canceled=canceled
	Input.parse_input_event(e)
func _move(from:Vector2,to:Vector2,index:=19)->void:
	var e:=InputEventScreenDrag.new()
	e.index=index
	e.position=to
	e.relative=to-from
	Input.parse_input_event(e)
func _back()->void:
	app.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
func _wait(t:float)->void:
	await tree.create_timer(t).timeout
func _settled()->void:
	for i in 240:
		await tree.process_frame
		if i>3 and not app.frame.busy:break
	await _wait(.12)
func _shot(caption:String)->void:
	await RenderingServer.frame_post_draw
	app.get_viewport().get_texture().get_image().save_png(output+"/"+caption+".png")
func _check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failed+=1
	print("METRO_TOUCH_QA ", "OK " if ok else "FAIL ",label)
func _finish()->void:
	print("METRO_TOUCH_QA_RESULT ",checks," checks; ",failed," failures")
	tree.quit(0 if failed==0 else 1)
