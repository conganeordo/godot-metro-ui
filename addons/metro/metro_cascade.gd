extends RefCounted
const EFFECT=preload("res://addons/metro/metro_plane.gdshader")
const Timing=preload("res://addons/metro/metro_timing.gd")
## All crops come from the app's own viewport; layers share one world axis.
static func play(frame: SubViewportContainer, choose: Callable, opening: bool, backwards: bool, shell: bool) -> void:
	var root:Control=frame.surface
	var viewport:SubViewport=frame.canvas
	var alpha:=frame.modulate.a
	# An outgoing stage must start from the live page, while the new page
	# remains hidden until its incoming stage has been assembled.
	root.show()
	await RenderingServer.frame_post_draw
	var shot:=viewport.get_texture().get_image()
	var stage:=Control.new()
	stage.mouse_filter=Control.MOUSE_FILTER_IGNORE
	viewport.add_child(stage)
	var dims:=shot.get_size()
	stage.size=Vector2(dims)
	var chosen=choose.call()
	var selected_control:Control
	var others:Array=[]
	var chrome:Array=[]
	if shell and chosen is Dictionary:
		selected_control=chosen.get("selected")
		others=chosen.get("others",[])
		chrome=chosen.get("chrome",[])
	elif chosen is Array:
		others=chosen
	if others.is_empty() and selected_control==null:others=[root]
	if shell:
		others.sort_custom(func(a: Control,b: Control)->bool:
			var pa:=a.get_global_rect().position
			var pb:=b.get_global_rect().position
			return pa.x<pb.x if absf(pa.y-pb.y)<.5 else pa.y<pb.y)
	var clips:=Rect2i(Vector2i.ZERO,dims)
	var jobs:Array[Dictionary]=[]
	var track:=Timing.phase(opening,backwards)
	var left:float=frame.content_left
	for node in others:
		if node is Control and is_instance_valid(node):left=minf(left,node.get_global_rect().position.x) if left != 0. else node.get_global_rect().position.x
	var axis_y:=left+Timing.AXIS_INSET
	var count:=0
	var row_y:=-INF
	for node in others:
		var rect:=_region(node,clips)
		if not rect.has_area():continue
		if shell and absf(float(rect.position.y)-row_y)>3.:
			count+=1
			row_y=rect.position.y
		var idx:=count-1 if shell else jobs.size()
		jobs.append({"mat":_layer(stage,shot,rect,axis_y),"index":idx,"type":"other"})
	for node in chrome:
		var rect:=_region(node,clips)
		if rect.has_area():jobs.append({"mat":_layer(stage,shot,rect,axis_y),"index":0,"type":"chrome"})
	var keep:=_region(selected_control,clips)
	if keep.has_area():
		jobs.append({"mat":_layer(stage,shot,keep,keep.get_center().y,true),"index":0,"type":"tile"})
	if not shell:count=jobs.size()
	var plan:=Timing.shell_plan(count,backwards)
	var total:float=plan.end if shell else track.z+Timing.FEATHER_STEP*maxi(0,count-1)
	var angle:=func(n:float):
		for job in jobs:
			var m:ShaderMaterial=job.mat
			var k:float=job.index
			var local:=n-k*Timing.FEATHER_STEP
			var shot_track:=track
			if shell:
				match job.type:
					"tile":
						local=n-plan.tile
						shot_track=Vector3(-87.5,0.,Timing.SHELL_IN) if opening else Vector3(0.,-87.5,Timing.SHELL_TILE_LEAD+Timing.SHELL_IN)
					"chrome":
						# Keep the static app backdrop; header commands leave with the first row.
						local=n-plan.others
					_:
						local=n-plan.others-(maxi(count-1,0)-k if opening else k)*Timing.SHELL_ROW_STEP
						shot_track.z=Timing.SHELL_IN if opening else Timing.SHELL_OUT
			var vis:=local>=0. if opening else local<shot_track.z
			m.set_shader_parameter("show_plane",vis)
			var a:=Timing.at(shot_track,local,opening)
			if shell and job.type=="tile" and not opening:
				a=lerpf(0.,-87.5,1.-pow(1.-clampf(local/shot_track.z,0.,1.),2.1))
			m.set_shader_parameter("angle_degrees",a)
	angle.call(0.)
	root.hide()
	if opening:frame.modulate.a=1. if alpha==0. else alpha
	var tween:=frame.create_tween()
	tween.tween_method(angle,0.,total,total*frame.seconds_per_frame())
	await tween.finished
	if not opening:frame.modulate.a=0.
	viewport.remove_child(stage)
	stage.queue_free()
	root.show()
static func _region(node: Variant, clips: Rect2i) -> Rect2i:
	if not is_instance_valid(node) or not node is Control or not node.is_visible_in_tree():return Rect2i()
	var crop:=Rect2i(node.get_global_rect()).intersection(clips)
	# Read only what was visible in the scrolling crop, avoiding chrome overlap.
	var p:Node=node.get_parent()
	while p is Control:
		if p.clip_contents:crop=crop.intersection(Rect2i(p.get_global_rect()))
		p=p.get_parent()
	return crop
static func _layer(stage: Control, shot: Image, rect: Rect2i, axis: float, around_x:=false) -> ShaderMaterial:
	var r:=ColorRect.new()
	r.mouse_filter=Control.MOUSE_FILTER_IGNORE
	r.size=stage.size
	stage.add_child(r)
	var mat:=ShaderMaterial.new()
	mat.shader=EFFECT
	mat.set_shader_parameter("bitmap",ImageTexture.create_from_image(shot.get_region(rect)))
	mat.set_shader_parameter("plane_size",stage.size)
	mat.set_shader_parameter("rect_xywh",Vector4(rect.position.x,rect.position.y,rect.size.x,rect.size.y))
	mat.set_shader_parameter("axis",axis)
	mat.set_shader_parameter("around_x",around_x)
	mat.set_shader_parameter("full_camera",not around_x)
	r.material=mat
	return mat
