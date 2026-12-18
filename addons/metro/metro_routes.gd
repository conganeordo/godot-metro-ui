extends Control
const Choreography=preload("res://addons/metro/internal/turnstile_choreography.gd")
## Reusable XAML-style route compositor. Keeps both endpoints alive while the
## track runs; selecting the other endpoint reverses its current progress.
signal settled(active: Control)
signal classic_frame(state: Dictionary)
const Timing=preload("res://addons/metro/metro_timing.gd")
var classic_pose:Dictionary={}
var a: Control
var b: Control
var active: Control
var spec: Dictionary
var progress:=0.
var target:=0.
var running:=false
var reduced_motion:=false
var tween: Tween
var proxy:=ColorRect.new()
var mark:=TextureRect.new()
var projection:=ShaderMaterial.new()
var phone_tiles:Array[BaseButton]=[]
var interrupted_from:=Vector3.ZERO
var interrupted_alpha:=1.
var canonical_start:=0.
var uses_tail:=false
var run_generation:=0
const LaunchSurface=preload("res://addons/metro/metro_launch_surface.gd")
const LaunchSurfaceV8=preload("res://addons/metro/metro_launch_surface_v8.gd")
var launch_surface:Control
var launch_surface_v9:Control
var launch_surface_v8:Control
var parked_launch_start:Control
func _ready() -> void:
	mouse_filter=MOUSE_FILTER_IGNORE
	clip_contents=true
	add_child(proxy)
	projection.shader=preload("res://addons/metro/metro_shell_card.gdshader")
	proxy.mouse_filter=MOUSE_FILTER_IGNORE
	proxy.z_index=10
	proxy.hide()
	proxy.add_child(mark)
	mark.mouse_filter=MOUSE_FILTER_IGNORE
	mark.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	resized.connect(_layout)
func page_node() -> ColorRect:
	var layer:=ColorRect.new()
	add_child(layer)
	layer.size=size
	layer.position=Vector2.ZERO
	return layer
func replace(layer: Control) -> void:
	stop()
	_drop_parked()
	_clear_launch()
	_reset_phone_tiles()
	for old in [a,b,active]:
		if is_instance_valid(old) and old!=layer and old.get_parent()==self:_discard(old)
	a=null
	b=null
	active=layer
	proxy.hide()
	_reset(layer)
	_clear_classic()
func _discard(layer:Control) -> void:
	remove_child(layer)
	layer.queue_free()
func stop() -> void:
	run_generation+=1
	if tween:tween.kill()
	running=false
func _reset(layer:Control) -> void:
	layer.show()
	layer.position=Vector2.ZERO
	layer.size=size
	layer.modulate.a=1.
	layer.z_index=0
	layer.mouse_behavior_recursive=Control.MOUSE_BEHAVIOR_ENABLED
	layer.focus_behavior_recursive=Control.FOCUS_BEHAVIOR_ENABLED
func other() -> Control:
	if not running:return null
	return a if active==b else b
func begin(layer:Control, motion:Dictionary, backwards:bool) -> void:
	stop()
	if layer==parked_launch_start:parked_launch_start=null
	else:_drop_parked()
	_clear_launch()
	_reset_phone_tiles()
	var outgoing:=active
	for old in [a,b]:
		if is_instance_valid(old) and old!=outgoing and old!=layer and old.get_parent()==self:_discard(old)
	if not is_instance_valid(outgoing):
		replace(layer)
		settled.emit(active)
		return
	interrupted_from=Vector3(outgoing.position.x,outgoing.position.y,0.)
	interrupted_alpha=outgoing.modulate.a
	uses_tail=interrupted_from.length_squared()>1. or interrupted_alpha<.995
	spec=motion.duplicate()
	a=layer if backwards else outgoing
	b=outgoing if backwards else layer
	progress=1. if backwards else 0.
	canonical_start=progress
	if not reduced_motion and not is_classic() and not is_launch() and spec.kind!="phone_tile":progress=.957 if backwards else .043
	if not is_classic():
		a.show()
		b.show()
		_clear_classic()
	if spec.get("kind")=="phone_tile":
		for item in a.find_children("Tile_*","BaseButton",true,false):
			phone_tiles.append(item)
			if item.touch_motion:item.touch_motion.kill()
	retarget(layer)
func retarget(layer:Control) -> void:
	if is_launch():
		_retarget_launch(layer)
		return
	stop()
	active=layer
	for n in [a,b]:
		n.mouse_behavior_recursive=Control.MOUSE_BEHAVIOR_ENABLED if n==active else Control.MOUSE_BEHAVIOR_DISABLED
		n.focus_behavior_recursive=Control.FOCUS_BEHAVIOR_ENABLED if n==active else Control.FOCUS_BEHAVIOR_DISABLED
	a.z_index=0
	b.z_index=1
	target=1. if active==b else 0.
	var span:=absf(target-progress)
	if reduced_motion or span<.002:
		_finish()
		return
	running=true
	_draw_track(progress)
	var base:=float(spec.get("seconds",_classic_frames()/Timing.FPS)) if is_classic() else float(spec.get("seconds",.235))
	var generation:=run_generation
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		if generation!=run_generation or not is_inside_tree():return
	tween=create_tween()
	if is_classic() or spec.kind=="phone_tile":
		tween.tween_method(_draw_track,progress,target,base*span).set_trans(Tween.TRANS_LINEAR)
	else:
		tween.tween_method(_draw_track,progress,target,base*pow(span,.68)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.finished.connect(_finish)
func is_launch() -> bool:
		return spec.get("kind","") in ["launch_card","launch_card_legacy","launch_card_hybrid"]
func launch_motion_profile() -> String:
	var key:=str(spec.get("kind",""))
	if key=="launch_card_legacy" or (key=="launch_card_hybrid" and canonical_start>.5):return "v8"
	return "v9" if is_launch() else ""
func _clear_launch() -> void:
	if is_instance_valid(launch_surface):launch_surface.clear()
func _drop_parked() -> void:
	if is_instance_valid(parked_launch_start) and parked_launch_start.get_parent()==self:_discard(parked_launch_start)
	parked_launch_start=null
func prewarm_launch(tile:Control) -> void:
	if DisplayServer.get_name()=="headless" or not is_instance_valid(tile):return
	await RenderingServer.frame_post_draw
	if not is_inside_tree() or not is_instance_valid(tile) or running:return
	launch_surface_v9=_surface(false)
	if is_instance_valid(launch_surface_v9):launch_surface_v9.warm(get_viewport(),tile)
func _surface(old_effect:bool) -> Control:
	var surface:=launch_surface_v8 if old_effect else launch_surface_v9
	if is_instance_valid(surface):return surface
	var host:=get_viewport().get_parent() as SubViewportContainer
	if not is_instance_valid(host):return null
	surface=LaunchSurfaceV8.new() if old_effect else LaunchSurface.new()
	host.add_child(surface)
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if old_effect:launch_surface_v8=surface
	else:launch_surface_v9=surface
	return surface
func _retarget_launch(layer:Control) -> void:
	stop()
	active=layer
	target=1. if layer==b else 0.
	if reduced_motion or absf(target-progress)<.002:
		_finish()
		return
	a.z_index=0
	b.z_index=1
	for n in [a,b]:
		n.mouse_behavior_recursive=Control.MOUSE_BEHAVIOR_DISABLED
		n.focus_behavior_recursive=Control.FOCUS_BEHAVIOR_DISABLED
	running=true
	launch_surface=_surface(launch_motion_profile()=="v8")
	if not is_instance_valid(launch_surface):
		_finish()
		return
	if launch_surface.prepared:
		_tween_launch()
	elif not launch_surface.preparing:
		var endpoint:=b
		var options:=spec.duplicate()
		options["fresh_reverse"]=canonical_start>.5
		var ready:bool=await launch_surface.prepare(get_viewport(),a,b,options)
		if not is_inside_tree() or not running or not is_launch() or b!=endpoint:return
		if ready:_tween_launch()
		else:_finish()
func _tween_launch() -> void:
	_draw_track(progress)
	var back_seconds:=float(spec.get("back_seconds",.36))
	# Hybrid changes style only after a page fully settles. Interruptions
	# stay on the existing face/projector and use that profile's timing.
	if spec.kind=="launch_card_hybrid" and launch_motion_profile()=="v9":back_seconds=.36
	var seconds:=float(spec.get("seconds",.43)) if target>0. else back_seconds
	var span:=absf(target-progress)
	tween=create_tween()
	tween.tween_method(_draw_track,progress,target,seconds*pow(span,.86)).set_trans(Tween.TRANS_LINEAR)
	tween.finished.connect(_finish)
func _finish() -> void:
	stop()
	_clear_launch()
	progress=target
	_reset_phone_tiles()
	for n in [a,b]:
		if is_instance_valid(n) and n!=active and n.get_parent()==self:
			if spec.get("kind","")=="launch_card" and n==a and active==b:
				parked_launch_start=n
				n.hide()
			else:_discard(n)
	a=null
	b=null
	proxy.hide()
	_reset(active)
	_clear_classic()
	settled.emit(active)
func _layout() -> void:
	for n in [a,b,active]:
		if is_instance_valid(n):n.size=size
	if running:_draw_track(progress)
func _draw_track(p:float) -> void:
	progress=p
	if spec.get("kind","")=="phone_tile":
		_draw_phone_turn(p)
		return
	if is_launch():
		if is_instance_valid(launch_surface):launch_surface.paint(p,size,spec.get("press_tilt",Vector2.ZERO))
		return
	if is_classic():
		_draw_classic(p)
		return
	var kind:=str(spec.get("kind","content"))
	var aq:=Vector2.ZERO
	var bq:=Vector2.ZERO
	var ba:=smoothstep(0.,1.,p)
	var aa:=1.
	match kind:
		"tile":
			aq=Vector2(0.,-10.*p)
			bq=Vector2(0.,10.*(1.-p))
			aa=1.-smoothstep(.035,.44,p)
			ba=smoothstep(.47,.93,p)
			_draw_tile(p)
		"phone_tile":
			aq=Vector2(0.,-14.*smoothstep(.1,1.,p))
			bq=Vector2(0.,16.*(1.-p))
			aa=1.-smoothstep(.24,.56,p)
			ba=smoothstep(.53,.96,p)
			for item in phone_tiles:
				if not is_instance_valid(item):continue
				var by:=clampf((item.position.y/420.)*.09,0.,.12)
				item.modulate.a=1.-smoothstep(.19,.35,p) if str(item.name)==spec.tile_name else 1.-smoothstep(by,.43+by,p)
			_draw_tile(p,true)
		"detail":
			aq=Vector2(-30.*p,0.)
			bq=Vector2(58.*(1.-p),0.)
		"gallery":
			aq=Vector2(0.,-13.*p)
			bq=Vector2(0.,19.*(1.-p))
		"pane":
			aq=Vector2(0.,-8.*p)
			bq=Vector2(0.,minf(84.,size.y*.16)*(1.-p))
		_:
			aq=Vector2(-10.*p,0.)
			bq=Vector2(24.*(1.-p),0.)
	if kind not in ["tile","phone_tile"]:proxy.hide()
	if uses_tail:
		var weight:=1.-smoothstep(0.,.45,absf(p-canonical_start))
		if canonical_start<.5:
			aq=aq.lerp(Vector2(interrupted_from.x,interrupted_from.y),weight)
			aa=lerpf(aa,interrupted_alpha,weight)
		else:
			bq=bq.lerp(Vector2(interrupted_from.x,interrupted_from.y),weight)
			ba=lerpf(ba,interrupted_alpha,weight)
	a.position=aq
	b.position=bq
	a.modulate.a=aa
	b.modulate.a=ba
func _reset_phone_tiles() -> void:
	for item in phone_tiles:
		if is_instance_valid(item):
			item.modulate.a=1.
			item.scale=Vector2.ONE
			item.rotation=0.
	phone_tiles.clear()
func _draw_phone_turn(p:float) -> void:
	proxy.hide()
	var back:=canonical_start>.5
	var clock:=Choreography.phone_clock(p,back)
	var use_phone:bool=clock.show_phone
	a.visible=use_phone
	b.visible=not use_phone
	for layer in [a,b]:
		layer.position=Vector2.ZERO
		layer.modulate.a=1.
	var source_scale:Vector2=spec.get("tile_press",Vector2.ONE)
	if use_phone:
		var order:=0
		for tile in phone_tiles:
			if not is_instance_valid(tile):continue
			var focused:=str(tile.name)==str(spec.get("tile_name",""))
			var q:=Choreography.phone_tile(clock,back,focused,order)
			var press:=source_scale.lerp(Vector2.ONE,smoothstep(0.,.125,p)) if focused and not back else Vector2.ONE
			tile.scale=press*Vector2(1.-q*.92,1.-q*.18)
			tile.modulate.a=1.-smoothstep(.74,1.05,q)
			order+=1
	var chosen:=a if use_phone else b
	var chrome_node:=chosen.find_child("PhoneChrome" if use_phone else "AppBar",true,false) as Control
	var chrome:=48.
	if is_instance_valid(chrome_node):chrome=maxf(42.,size.y-chrome_node.global_position.y)
	classic_pose={"kind":"phone_tile","back":back,"incoming":clock.incoming,"frame":clock.frame,"angles":Vector4(clock.angle,0.,0.,0.),"tops":Vector4.ZERO,"ends":Vector4(maxf(1.,size.y-chrome),0.,0.,0.),"shown":Vector4(1.,0.,0.,0.),"hinge":float(spec.get("phone_hinge",16.)),"chrome":chrome,"paper":chosen.color,"page":str(chosen.get_meta("route_key",""))}
	classic_frame.emit(classic_pose)
func _draw_tile(p:float,phone:=false) -> void:
	var stored:Rect2=spec.get("origin",Rect2(Vector2(35,100),Vector2(72,72)))
	var basis:Vector2=spec.get("basis",size)
	var ratio:=size/Vector2(maxf(1.,basis.x),maxf(1.,basis.y))
	var origin:=Rect2(stored.position*ratio,stored.size*ratio)
	var end:=Rect2(Vector2.ZERO,size)
	var q:=smoothstep(.13,.94,p) if phone else p
	var rect:=Rect2(origin.position.lerp(end.position,q),origin.size.lerp(end.size,q))
	proxy.material=projection if phone else null
	if phone:projection.set_shader_parameter("angle_radians",-1.04*sin(PI*smoothstep(.15,.86,p)))
	proxy.position=rect.position
	proxy.size=rect.size
	proxy.color=spec.get("color",Color("#007a83"))
	proxy.modulate.a=smoothstep(0.,.10,p)*(1.-smoothstep(.57,.97,p))
	proxy.visible=proxy.modulate.a>.002
	mark.texture=spec.get("icon")
	var icon_px:=minf(64.,minf(origin.size.x,origin.size.y)*.49)
	mark.size=Vector2.ONE*icon_px
	mark.position=(rect.size-mark.size)*.5
	mark.modulate.a=1.-smoothstep(.18,.56,p) if phone else 1.-smoothstep(.13,.48,p)


func is_classic() -> bool:
	return spec.get("kind","") in ["basic","feather"]
func _classic_frames() -> float:
	return Choreography.frame_count(spec.kind=="feather")
func _clear_classic() -> void:
	if classic_pose.is_empty():return
	classic_pose={}
	classic_frame.emit(classic_pose)
func _draw_classic(p:float) -> void:
	proxy.hide()
	var feather:bool=spec.kind=="feather"
	var backwards:=canonical_start>.5
	var clock:=Choreography.classic_clock(p,backwards,feather)
	var entering:bool=clock.incoming
	var old:=b if backwards else a
	var fresh:=a if backwards else b
	var chosen:=fresh if entering else old
	old.visible=not entering
	fresh.visible=entering
	for layer in [old,fresh]:
		layer.position=Vector2.ZERO
		layer.modulate.a=1.
	var bar:=chosen.find_child("AppBar",true,false) as Control
	var chrome:=maxf(50.,bar.size.y) if is_instance_valid(bar) else 50.
	var cutoff:=maxf(1.,size.y-chrome)
	var candidates:Array[float]=[]
	if feather:
		for ctrl in chosen.find_children("FoldBand_*","Control",true,false):
			candidates.append(ctrl.get_global_rect().position.y-2.)
	var split:=Choreography.classic_bands(cutoff,candidates,feather)
	classic_pose=Choreography.classic_sample(clock,split,backwards,feather)
	classic_pose.merge({"kind":spec.kind,"back":backwards,"incoming":entering,
		"frame":clock.frame,"hinge":float(spec.get("hinge",39.)),
		"chrome":chrome,"paper":chosen.color,"page":str(chosen.get_meta("route_key",""))})
	classic_frame.emit(classic_pose)

