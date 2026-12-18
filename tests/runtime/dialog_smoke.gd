extends RefCounted

var app:Control
var mobile:=false
var before:=false
var passed:Array[String]=[]
var failed:Array[String]=[]
var facts:Dictionary={}
const LONG_TITLE:="恢复开始屏上的所有默认磁贴和排列？"
var long_body:="此操作只改当前演示中的磁贴顺序，不会更改你的文件或其他应用。稍后仍可从全部页面重新固定磁贴。\n\n如果你只想重新添加某一个磁贴，请选择取消，再回到磁贴目录。\n\n".repeat(5)+"这行是长正文的结尾。"

func run(host:Control)->void:
	app=host
	mobile="--phone-start" in OS.get_cmdline_user_args()
	before=OS.get_environment("METRO_DIALOG_BASELINE")=="1"
	app.get_tree().create_timer(25.).timeout.connect(func():app.get_tree().quit(4))
	await wait(.61)
	check(app.page==("phone" if mobile else "start"),"actual launcher starts in expected shell")
	if mobile:
		var board:Control=app.phone_board
		var tile:Control=board.tiles.settings
		var host_scroll:ScrollContainer=board.scroll_host()
		host_scroll.ensure_control_visible(tile)
		await wait(.20)
		await tap(tile.get_global_rect().intersection(host_scroll.get_global_rect()).get_center())
	else:await click(find("Bar_controls"))
	await wait(.62)
	check(app.page==("settings" if mobile else "controls"),"real Settings route reached from shell")
	if app.page not in ["settings","controls"]:finish();return
	for theme in ["dark","light"]:
		if theme=="light":
			await click(find("Setting_theme"))
			await wait(.25)
		var origin:=find("ShowDialog")
		await click(origin)
		var box:Control=app.dialog
		var onset:=0.
		var early_y:=0.
		if is_instance_valid(box) and not before:
			await RenderingServer.frame_post_draw
			onset=box.amount
			early_y=box.panel.position.y
		await wait(.34)
		check(is_instance_valid(box),"settings opens actual overlay: "+theme)
		if not is_instance_valid(box):finish();return
		await snap(theme)
		if before:
			key(KEY_ESCAPE)
			await wait(.26)
			continue
		var box_rect:Rect2=box.panel.get_global_rect()
		var view_rect:Rect2=app.frame.get_global_rect()
		var tag:String=("phone" if mobile else "desktop")+" "+theme
		facts[tag]={"viewport":str(view_rect.size),"panel":str(box_rect),"ink":box.title_label.get_theme_color("font_color").to_html(),"first_visible":onset,"travel_remaining_px":box_rect.position.y-early_y}
		check(onset>0. and onset<.95 and box_rect.position.y-early_y>(12. if mobile else 2.),"first rendered frame starts on the appropriate eased position: "+tag)
		check(is_equal_approx(box_rect.size.x,view_rect.size.x) and (absf(box_rect.position.y)<1. if mobile else absf(box_rect.get_center().y-view_rect.get_center().y)<1.),"top sheet or full-width centered band: "+tag)
		check(box.chosen.get_connections().size()>0 and box.buttons.size()==2 and box.buttons[0].size.y>=44. and box.buttons[1].size.y>=44.,"two full-size actions: "+tag)
		for i in 2:
			var b:Button=box.buttons[i]
			var ink:=b.get_theme_color("font_color")
			var bg:StyleBoxFlat=b.get_theme_stylebox("normal") as StyleBoxFlat
			var paper:Color=bg.bg_color if bg.bg_color.a>.01 else box.paper
			check(contrast(ink,paper)>4.5,"rest CTA contrast: "+tag+"/"+str(i))
		check(box.buttons[1].has_focus(),"safe default is cancel: "+tag)
		check(app.routes.process_mode==Node.PROCESS_MODE_DISABLED,"underlying routes quarantined: "+tag)
		await tap(Vector2(app.frame.size.x-12,app.frame.size.y-70))
		check(app.dialog==box and not box.closing,"clicking dim backdrop does not dismiss or click through: "+tag)
		key(KEY_TAB)
		check(box.buttons[0].has_focus(),"Tab wraps inside overlay: "+tag)
		key(KEY_TAB,true)
		check(box.buttons[1].has_focus(),"Shift+Tab stays in overlay: "+tag)
		key(KEY_ESCAPE)
		await wait(.25)
		check(not is_instance_valid(app.dialog) and origin.has_focus() and app.page in ["settings","controls"],"Esc closes only modal and restores original focus: "+tag)
	if before:finish();return
	if mobile:
		var origin:=find("ShowDialog")
		await click(origin)
		await wait(.28)
		var back:=find("Bar_back")
		await tap(back.get_global_rect().get_center())
		await wait(.23)
		check(app.page=="settings" and not is_instance_valid(app.dialog) and origin.has_focus(),"phone bottom Back only cancels current modal")
	var camera:="camera"
	app.pinned.erase(camera)
	var origin:=find("ShowDialog")
	await click(origin)
	await wait(.20)
	key(KEY_ENTER)
	await wait(.24)
	check(not is_instance_valid(app.dialog) and not app.pinned.has(camera) and origin.has_focus(),"Enter on safe default cancels without changing pins")
	await click(find("ShowDialog"))
	key(KEY_ESCAPE)
	await wait(.28)
	check(not is_instance_valid(app.dialog) and app.routes.process_mode!=Node.PROCESS_MODE_DISABLED,"interrupt on entrance restores underlying route state")
	app.get_window().size=Vector2i(320,472 if mobile else 500)
	await wait(.31)
	var sample:Control=preload("res://addons/metro/metro_notice.gd").new()
	sample.presentation="phone" if mobile else "desktop"
	sample.light_theme=1
	sample.input_scope=app.routes
	app.frame.surface.add_child(sample)
	sample.present(LONG_TITLE,long_body,[{"id":"ok","label":"恢复"},{"id":"cancel","label":"取消"}])
	await wait(.36)
	var message:ScrollContainer=sample.message_scroll
	var body:Label=sample.body_label
	check(sample.title_label.get_line_count()>1 and body.text.ends_with("这行是长正文的结尾。"),"CJK long title and original body fully retained")
	check(message.size.y<sample.content_height and sample.buttons.back().get_global_rect().end.y<app.frame.size.y,"long-text area scrolls; buttons remain on screen")
	await snap("long")
	key(KEY_PAGEDOWN)
	await wait(.18)
	check(message.scroll_vertical>40,"keyboard can scroll the longer message")
	message.scroll_vertical=100000
	await wait(.15)
	check(message.get_v_scroll_bar().value>=message.get_v_scroll_bar().max_value-message.get_v_scroll_bar().page-1.,"final line is reachable")
	await snap("long-end")
	key(KEY_ESCAPE)
	await wait(.24)
	check(not is_instance_valid(sample),"standalone style dismisses through own keyboard trap")
	app._command("motion")
	await wait(.19)
	var trigger:=find("ShowDialog")
	if is_instance_valid(trigger):app.scroll.ensure_control_visible(trigger)
	await wait(.20)
	await click(trigger)
	var reduce_box:Control=app.dialog
	check(app.reduced and is_instance_valid(reduce_box) and reduce_box.amount==1. and not is_instance_valid(reduce_box.tween),"reduced motion opens at final pose synchronously")
	if not is_instance_valid(reduce_box):finish();return
	var result:Array[String]=[]
	reduce_box.chosen.connect(func(id:String):result.append(id))
	if mobile:await touch(reduce_box.buttons[0].get_global_rect().get_center())
	else:await click(reduce_box.buttons[0])
	await wait(.18)
	check(result==["confirm"] and not is_instance_valid(app.dialog) and app.pinned.has(camera) and app.routes.process_mode!=Node.PROCESS_MODE_DISABLED,"pointer confirms once and releases modal in reduced motion")
	finish()

func find(id:String)->Control:
	return app.bg.find_child(id,true,false) as Control
func wait(sec:float)->void:
	await app.get_tree().create_timer(sec).timeout
func click(node:Control)->void:
	if is_instance_valid(node):await tap(node.get_global_rect().get_center())
func tap(p:Vector2)->void:
	var move:=InputEventMouseMotion.new()
	move.position=p
	move.global_position=p
	app.get_viewport().push_input(move,true)
	var e:=InputEventMouseButton.new()
	e.position=p
	e.global_position=p
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=true
	app.get_viewport().push_input(e,true)
	await wait(.045)
	e=e.duplicate() as InputEventMouseButton
	e.pressed=false
	app.get_viewport().push_input(e,true)
func touch(p:Vector2)->void:
	var e:=InputEventScreenTouch.new()
	e.position=p
	e.pressed=true
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await wait(.065)
	e=e.duplicate() as InputEventScreenTouch
	e.pressed=false
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func key(code:Key,shift:=false)->void:
	var e:=InputEventKey.new()
	e.keycode=code
	e.shift_pressed=shift
	e.pressed=true
	app.get_viewport().push_input(e,true)
	var up:=e.duplicate() as InputEventKey
	up.pressed=false
	app.get_viewport().push_input(up,true)
func contrast(a:Color,b:Color)->float:
	var x:=a.srgb_to_linear().get_luminance()
	var y:=b.srgb_to_linear().get_luminance()
	return (maxf(x,y)+.05)/(minf(x,y)+.05)
func snap(label:String)->void:
	await RenderingServer.frame_post_draw
	var image:=app.get_viewport().get_texture().get_image()
	image.save_png("res://validation/dialog-"+("before-" if before else "after-")+("phone-" if mobile else "desktop-")+label+".png")
func check(yes:bool,detail:String)->void:
	(passed if yes else failed).append(detail)
	if not yes:push_error(detail)
func finish()->void:
	var result:={"profile":"phone" if mobile else "desktop","baseline":before,"pass":passed.size(),"fail":failed,"metrics":facts}
	var log:=FileAccess.open("res://validation/dialog-audit-"+result.profile+("-before" if before else "")+".json",FileAccess.WRITE)
	log.store_string(JSON.stringify(result,"  "))
	print("METRO_DIALOG_RESULT ",JSON.stringify(result))
	app.get_tree().quit(0 if failed.is_empty() else 3)
