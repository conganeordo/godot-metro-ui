extends Control
## Two one-shot GPU faces. The old Start remains a live backdrop under this
## overlay; capture never reads a full frame back to the CPU.
const CardShader=preload("res://addons/metro/metro_card.gdshader")
const Ease=preload("res://addons/metro/metro_flight.gd")
const Face=preload("res://addons/metro/metro_face.gd")
var front_buffer:=SubViewport.new()
var back_buffer:=SubViewport.new()
var face:=Face.new()
var front_layout:=Vector2i.ZERO
var front_key:=0
var dim:=ColorRect.new()
var card:=ColorRect.new()
var shader:=ShaderMaterial.new()
var capture_epoch:=0
var preparing:=false
var prepared:=false
var origin:=Rect2()
var basis:=Vector2.ONE
var pose:Dictionary={}
var bound_tile:Control
var tile_was_visible:=true
var mounted_page:Control
var page_parent:Control
var previous_theme:Theme

func _ready() -> void:
	mouse_filter=MOUSE_FILTER_STOP
	z_index=30
	for node in [dim,card]:
		add_child(node)
		node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		node.mouse_filter=MOUSE_FILTER_IGNORE
	for buffer in [front_buffer,back_buffer]:
		buffer.disable_3d=true
		buffer.render_target_update_mode=SubViewport.UPDATE_DISABLED
		add_child(buffer)
	front_buffer.add_child(face)
	front_buffer.transparent_bg=true
	dim.color=Color.TRANSPARENT
	shader.shader=CardShader
	card.material=shader
	hide()

func warm(canvas:SubViewport,node:Control) -> void:
	if DisplayServer.get_name()=="headless" or preparing or prepared or not is_instance_valid(node):return
	if canvas.size.x<8 or canvas.size.y<8:return
	_setup_textures(canvas,node)
	# Prime the same canvas shader offscreen, including capability compilation
	# on the first launch of the game, without drawing anything over Start.
	var lab:=SubViewport.new()
	lab.size=Vector2i(24,24)
	lab.disable_3d=true
	lab.render_target_update_mode=SubViewport.UPDATE_ONCE
	add_child(lab)
	var chip:=ColorRect.new()
	chip.size=Vector2(24,24)
	var warm_shader:=ShaderMaterial.new()
	warm_shader.shader=CardShader
	warm_shader.set_shader_parameter("front_face",front_buffer.get_texture())
	warm_shader.set_shader_parameter("back_face",back_buffer.get_texture())
	warm_shader.set_shader_parameter("canvas_dimensions",Vector2(24,24))
	warm_shader.set_shader_parameter("card_bounds",Vector4(0,0,24,24))
	chip.material=warm_shader
	lab.add_child(chip)
	back_buffer.render_target_update_mode=SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	if is_instance_valid(lab):lab.queue_free()

func _setup_textures(canvas:SubViewport,node:Control) -> void:
	var logical:=Vector2i(node.size).max(Vector2i(2,2))
	var data:Dictionary=node.model
	var recipe:=hash(data)
	if front_layout!=logical or front_key!=recipe:
		front_layout=logical
		front_key=recipe
		var raster:=clampf(950./float(maxi(logical.x,logical.y)),1.5,2.75)
		front_buffer.size=Vector2i(Vector2(logical)*raster)
		front_buffer.size_2d_override=logical
		front_buffer.size_2d_override_stretch=true
		front_buffer.oversampling_override=raster
		face.size=Vector2(logical)
		face.configure(data)
		front_buffer.render_target_update_mode=SubViewport.UPDATE_ONCE
	if back_buffer.size!=canvas.size:back_buffer.size=canvas.size

func clear() -> void:
	capture_epoch+=1
	if is_instance_valid(bound_tile):bound_tile.visible=tile_was_visible
	bound_tile=null
	if is_instance_valid(mounted_page) and is_instance_valid(page_parent):
		mounted_page.reparent(page_parent,false)
		mounted_page.theme=previous_theme
	mounted_page=null
	page_parent=null
	previous_theme=null
	preparing=false
	prepared=false
	pose={}
	hide()

func prepare(canvas:SubViewport,start:Control,destination:Control,options:Dictionary) -> bool:
	clear()
	if DisplayServer.get_name()=="headless":return false
	var epoch:=capture_epoch
	preparing=true
	start.show()
	var backwards:=bool(options.get("fresh_reverse",false))
	if backwards and not bool(options.get("cached_start",false)):
		# Leave the outgoing page visible above Start while the saved scroll
		# and responsive grid positions are restored on a settled Back.
		destination.show()
		await RenderingServer.frame_post_draw
		if epoch!=capture_epoch or not is_instance_valid(start) or not is_instance_valid(destination):return false
	var node:=start.find_child(str(options.get("tile_name","Tile_launch_demo")),true,false) as Control
	if not is_instance_valid(node):
		clear()
		return false
	var resting:=Rect2(node.global_position,node.size)
	if node.has_meta("metro_grid"):
		var parent:=node.get_parent() as Control
		resting.position=parent.get_global_transform()*node.position
	basis=Vector2(canvas.size)
	var clip:=Rect2(Vector2.ZERO,basis)
	var ancestor:=node.get_parent()
	while ancestor is Control and ancestor!=start:
		if ancestor.clip_contents:clip=clip.intersection(ancestor.get_global_rect())
		ancestor=ancestor.get_parent()
	var measured:Rect2=options.get("pressed_rect",resting)
	origin=(resting if backwards else measured).intersection(clip)
	if not origin.has_area():
		clear()
		return false
	_setup_textures(canvas,node)
	mounted_page=destination
	page_parent=destination.get_parent()
	previous_theme=destination.theme
	var root_theme:Theme=page_parent.theme
	if root_theme==null and page_parent.get_parent() is Control:root_theme=page_parent.get_parent().theme
	destination.theme=root_theme if previous_theme==null else previous_theme
	destination.reparent(back_buffer,false)
	destination.position=Vector2.ZERO
	destination.size=basis
	destination.show()
	back_buffer.render_target_update_mode=SubViewport.UPDATE_ONCE
	bound_tile=node
	tile_was_visible=node.visible
	node.hide()
	shader.set_shader_parameter("front_face",front_buffer.get_texture())
	shader.set_shader_parameter("back_face",back_buffer.get_texture())
	prepared=true
	paint(1. if backwards else 0.,basis,options.get("press_tilt",Vector2.ZERO))
	show()
	# Let the two render targets populate on the same Godot render tick.
	await RenderingServer.frame_post_draw
	if epoch!=capture_epoch:return false
	preparing=false
	return true

static func sample(t:float,source:Rect2,end:Rect2,initial:Vector2) -> Dictionary:
	var u:=clampf(t,0.,1.)
	# Commit to direction early, put accelerated rotation and expansion on
	# the same beat, then leave a short firm landing instead of a long tail.
	var shift:=Ease.cubic(u,Vector4(.22,.57,.46,.93))
	var grow:=Ease.cubic(u,Vector4(.24,.40,.33,.95))
	var axis:=Ease.cubic(u,Vector4(.32,.08,.25,.98))
	var sign_y:=-1. if initial.y<-.025 else 1.
	var theta:=lerpf(initial.y,PI*sign_y,axis)
	var pitch:=initial.x*(1.-smoothstep(0.,.29,u))
	var center:=source.get_center().lerp(end.get_center(),shift)
	var bounds:=source.size.lerp(end.size,grow)
	# Apply a continuous perspective bound: no special-case freestanding
	# frame at the start and no clamp change at the face handoff.
	var eye:=maxf(650.,end.size.x*1.48)
	var near:=maxf(.40,1.-absf(sin(theta))*bounds.x*.5/eye)
	var clearance:=maxf(1.,minf(center.y-end.position.y,end.end.y-center.y))
	bounds.y=minf(bounds.y,2.*clearance*near*1.018)
	return {"box":Rect2(center-bounds*.5,bounds),"yaw":theta,"pitch":pitch,"back_face":cos(theta)<0.,"scale":grow}

func paint(t:float,vp:Vector2,start_tilt:Vector2) -> void:
	if not prepared:return
	var factor:=vp/basis.max(Vector2.ONE)
	var src:=Rect2(origin.position*factor,origin.size*factor)
	pose=sample(t,src,Rect2(Vector2.ZERO,vp),start_tilt)
	var region:Rect2=pose.box
	shader.set_shader_parameter("canvas_dimensions",vp)
	shader.set_shader_parameter("camera_distance",maxf(650.,vp.x*1.48))
	shader.set_shader_parameter("card_bounds",Vector4(region.position.x,region.position.y,region.size.x,region.size.y))
	shader.set_shader_parameter("tilt_amount",Vector2(pose.pitch,pose.yaw))
	dim.color=Color(0.,0.,0.,.23*smoothstep(0.,.68,t))
