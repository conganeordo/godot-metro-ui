extends RefCounted
var host:Control
var ui:Control
var failed:=0
var checks:=0
var out:=""
var scenario:=""
func run(app:Control)->void:
	host=app
	ui=host.android_ui
	scenario=OS.get_environment("METRO_ANDROID_ENTRY_QA")
	out=ProjectSettings.globalize_path("res://validation/android-ui/full-entry")
	DirAccess.make_dir_recursive_absolute(out)
	await _wait(.3)
	var choice:=1 if scenario in ["portrait","interrupt"] else 0
	var recording:=OS.get_environment("METRO_ANDROID_ENTRY_RECORD")
	if not recording.is_empty():
		await _capture(choice,recording)
		_finish()
		return
	if scenario=="reduced":host.reduced=true
	if scenario=="phone":
		await _pick(3)
		_check(host.page=="phone" and ui.full_entry.play_count==0,"Phone has no Full entry")
		_back()
		await _wait(.12)
	_check(ui.is_open() and ui.full_entry.play_count==0,"cold launcher has no background Full entrance")
	await _pick(choice)
	_check(host.page=="start" and not ui.is_open(),"chooser tap opens Full immediately")
	if scenario=="reduced":
		_check(ui.full_entry_seen and ui.full_entry.play_count==0 and ui.full_entry.flow==null,"reduce motion skips and consumes first entry")
		_back()
		await _wait(.12)
		host.reduced=false
		await _pick(0)
		_check(ui.full_entry.play_count==0,"turning motion back on does not replay this session")
		_finish()
		return
	_check(ui.full_entry.play_count==1 and is_instance_valid(ui.full_entry.flow),"first Full choice triggers one live group entrance")
	_check((host.size.y>host.size.x)==(choice==1),"expected Full orientation")
	await host.get_tree().process_frame
	if not is_instance_valid(ui.full_entry.flow) or ui.full_entry.homes.size()<2:
		_check(false,"live group transforms are available")
		_finish()
		return
	var col:Control=ui.full_entry.flow.get_child(0)
	var other:Control=ui.full_entry.flow.get_child(1)
	var x0:float=ui.full_entry.homes[col].x
	var x1:float=ui.full_entry.homes[other].x
	var area:Rect2=host.scroll.get_global_rect()
	var home:Vector2=ui.full_entry.flow.get_global_transform()*Vector2(ui.full_entry.homes[col])
	_check(ui.full_entry.travel>=area.size.x*.80 and ui.full_entry.travel<=area.size.x*1.12,"throw spans roughly the full viewport")
	_check(home.x+ui.full_entry.travel>=area.end.x+8. and col.position.x>x0+area.size.x*.60,"leading group starts beyond the actual right edge")
	_check(not host.frame.busy and not host.frame.canvas.gui_disable_input,"motion does not suspend interaction")
	_check(col.modulate.a<.08 and is_equal_approx(host.headline.modulate.a,1.) and is_equal_approx(host.appbar.modulate.a,1.),"groups begin transparent while title and bar stay opaque")
	if scenario=="interrupt":
		await _wait(.145)
		var mail:Control=host.board.tiles["inbox"]
		var p:Vector2=mail.get_global_rect().get_center()+host.frame.position
		_touch(p,true)
		await host.get_tree().process_frame
		_check(ui.full_entry.flow==null and is_equal_approx(col.modulate.a,1.),"touch interrupts immediately and restores full opacity")
		_touch(p,false)
		await _wait(.48)
		_check(host.page=="inbox","single tap on the moving mail tile opens it")
		_back()
		await _wait(.55)
		_check(host.page=="start" and not ui.is_open() and ui.full_entry.play_count==1,"settled app Back does not replay entrance")
		_finish()
		return
	if scenario=="drag":
		await _wait(.13)
		var tile:Control=host.board.tiles["inbox"]
		var origin:Vector2=tile.get_global_rect().get_center()+host.frame.position
		_touch(origin,true)
		await _wait(.022)
		_check(ui.full_entry.flow==null,"a finger can take over the entrance without a wait")
		var at:=origin
		for i in 7:
			var e:=InputEventScreenDrag.new()
			e.index=19
			e.relative=Vector2(-21.,0.)
			at+=e.relative
			e.position=at
			Input.parse_input_event(e)
			await _wait(.021)
		_touch(at,false)
		await _wait(.08)
		_check(host.scroll.scroll_horizontal>48 and host.page=="start","horizontal finger swipe scrolls and never launches a tile")
		_finish()
		return
	if scenario=="back":
		_back()
		await _wait(.14)
		_check(ui.is_open() and ui.full_entry.flow==null and is_equal_approx(col.modulate.a,1.),"Back cancels live entrance and restores full opacity")
		await _pick(0)
		_check(ui.full_entry.play_count==1 and ui.full_entry.flow==null,"re-entering from chooser is instant")
		_finish()
		return
	await _shot("01-in")
	await _wait(.075)
	_check(other.position.x-x1>col.position.x-x0+2.,"second group follows after first; transforms are staggered")
	await _shot("02-travel")
	_check(col.position.x>x0+28. and other.scale.x<col.scale.x,"screen-sized sweep is still visible with a slower following group")
	_check(col.modulate.a>other.modulate.a+.12 and col.modulate.a<.98,"opacity follows each group's own stagger")
	await _wait(.12)
	var visible:Rect2=area.intersection(col.get_global_rect())
	_check(visible.size.x>=col.get_global_rect().size.x*.90,"first group sweeps far enough into view to be readable")
	await _wait(.105)
	_check(is_equal_approx(col.modulate.a,1.) and col.position.x>x0+.5,"group is fully opaque while finishing its travel")
	await _wait(.67)
	_check(ui.full_entry.flow==null and col.position.x==x0 and col.scale.is_equal_approx(Vector2.ONE) and is_equal_approx(col.modulate.a,1.),"groups settle exactly on original layout and opacity")
	await _shot("03-rest")
	var photo:Control=host.board.tiles["inbox"]
	var p:Vector2=photo.get_global_rect().get_center()+host.frame.position
	_touch(p,true)
	await _wait(.03)
	_touch(p,false)
	await _wait(.52)
	_check(host.page=="inbox","ordinary tap after entrance opens mail")
	_back()
	await _wait(.55)
	_check(host.page=="start" and ui.full_entry.play_count==1,"ordinary app Back does not replay")
	host.get_window().size=Vector2i(690,380) if choice==1 else Vector2i(390,690)
	await _wait(.18)
	_check(ui.full_entry.play_count==1 and ui.full_entry.flow==null,"window rotation cannot restart it")
	_finish()

func _capture(choice:int,version:String)->void:
	var key:=version+"-"+scenario
	var folder:=out+"/"+key
	DirAccess.make_dir_recursive_absolute(folder)
	await _pick(choice)
	var elapsed:=0.
	var first:=0
	var previous:=-1.
	var frames:Array[Image]=[]
	var metadata:Array[Dictionary]=[]
	while elapsed<1.54:
		await RenderingServer.frame_post_draw
		var now:=Time.get_ticks_usec()
		if first==0:first=now
		elapsed=float(now-first)/1000000.
		if elapsed-previous<.014:continue
		previous=elapsed
		var viewport:=host.get_viewport()
		frames.append(viewport.get_texture().get_image())
		var data:={"seconds":elapsed}
		var transforms:Array=[]
		for group in ui.full_entry.homes:
			transforms.append({"offset":group.position.x-ui.full_entry.homes[group].x,"scale":group.scale.x,"opacity":group.modulate.a})
		data.groups=transforms
		metadata.append(data)
	for i in frames.size():frames[i].save_png(folder+"/%03d.png"%i)
	var f:=FileAccess.open(folder+"/frames.json",FileAccess.WRITE)
	f.store_string(JSON.stringify(metadata))
	_check(frames.size()>=35 and not ui.is_open(),"captured real Full frames at wall-clock speed")

func _pick(choice:int)->void:
	var b:Control=ui.cards.get_child(choice)
	var p:=b.get_global_rect().get_center()
	_touch(p,true)
	await _wait(.025)
	_touch(p,false)
	await host.get_tree().process_frame

func _touch(p:Vector2,pressed:bool)->void:
	var e:=InputEventScreenTouch.new()
	e.index=19
	e.position=p
	e.pressed=pressed
	Input.parse_input_event(e)

func _back()->void:
	host.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
func _wait(seconds:float)->void:
	await host.get_tree().create_timer(seconds).timeout
func _shot(mark:String)->void:
	await RenderingServer.frame_post_draw
	host.get_viewport().get_texture().get_image().save_png(out+"/"+scenario+"-"+mark+".png")
func _check(valid:bool,label:String)->void:
	checks+=1
	if not valid:failed+=1
	print("METRO_ENTRY ", "OK " if valid else "FAIL ",label)
func _finish()->void:
	print("METRO_ENTRY_RESULT ",scenario," ",checks," checks; ",failed," failures")
	host.get_tree().quit(0 if failed==0 else 1)
