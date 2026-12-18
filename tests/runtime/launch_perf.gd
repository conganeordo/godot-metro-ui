extends RefCounted
var target:Control
var samples:Array=[]
func run(host:Control) -> void:
	target=host
	await target.get_tree().create_timer(.55).timeout
	for iteration in 4:
		var tile:Control=target.board.tiles.get("launch_demo")
		target.scroll.ensure_control_visible(tile)
		await target.get_tree().create_timer(.17).timeout
		var point:=tile.get_global_rect().get_center()
		var hover:=InputEventMouseMotion.new()
		hover.position=point
		hover.global_position=point
		target.get_viewport().push_input(hover,true)
		press(point,true)
		await target.get_tree().create_timer(.073).timeout
		var began:=Time.get_ticks_usec()
		press(point,false)
		var finished:=await collect(began,1.,iteration==0)
		samples.append(finished)
		await target.get_tree().create_timer(.17).timeout
		var k:=InputEventKey.new()
		k.keycode=KEY_ESCAPE
		k.pressed=true
		began=Time.get_ticks_usec()
		target.get_viewport().push_input(k,true)
		k=k.duplicate()
		k.pressed=false
		target.get_viewport().push_input(k,true)
		samples.append(await collect(began,0.,iteration==0))
		await target.get_tree().create_timer(.18).timeout
	var label:=OS.get_environment("METRO_LAUNCH_PERF")
	var player:=FileAccess.open("res://validation/metro-launch-perf-"+label+".json",FileAccess.WRITE)
	player.store_string(JSON.stringify(samples,"  "))
	print("METRO_LAUNCH_PERF_RESULT ",label," ",JSON.stringify(samples))
	target.get_tree().quit()
func collect(began:int,destination:float,cold:bool)->Dictionary:
	var previous:=began
	var all:Array[float]=[]
	var first:=0.
	var edge:=0.
	var tail:=0.
	var setup_max:=0.
	var visual_max:=0.
	var no_pose_frames:=0
	var end_time:=began
	for i in 125:
		await target.get_tree().process_frame
		end_time=Time.get_ticks_usec()
		var step:float=(end_time-previous)/1000.
		previous=end_time
		all.append(step)
		var overlay:Control=target.routes.launch_surface
		if is_instance_valid(overlay) and not overlay.pose.is_empty() and absf(target.routes.progress-(1.-destination))>.012:
			if first==0.:first=(end_time-began)/1000.
			visual_max=maxf(visual_max,step)
			var yaw:=absf(rad_to_deg(overlay.pose.yaw))
			if yaw>76. and yaw<104.:edge+=step
			if absf(target.routes.progress-destination)<.18:tail+=step
		else:
			if first==0.:
				setup_max=maxf(setup_max,step)
				no_pose_frames+=1
		if not target.frame.busy:break
	all.sort()
	return {"cold":cold,"direction":"open" if destination>0. else "return","first_motion_ms":snappedf(first,.1),"total_ms":snappedf((end_time-began)/1000.,.1),"peak_frame_ms":snappedf(all[-1],.1),"setup_peak_ms":snappedf(setup_max,.1),"motion_peak_ms":snappedf(visual_max,.1),"edge_window_ms":snappedf(edge,.1),"slow_tail_window_ms":snappedf(tail,.1),"before_motion_frames":no_pose_frames,"settled":not target.frame.busy}
func press(at:Vector2,down:bool)->void:
	var b:=InputEventMouseButton.new()
	b.position=at
	b.global_position=at
	b.button_index=MOUSE_BUTTON_LEFT
	b.pressed=down
	target.get_viewport().push_input(b,true)
