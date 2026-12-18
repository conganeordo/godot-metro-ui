extends Control
## Screen-space two-sided card, composited outside the sampled SubViewport.
## A short render fence takes endpoint textures, not a timed loading screen.
const CardShader=preload("res://addons/metro/metro_card.gdshader")
const Ease=preload("res://addons/metro/metro_flight.gd")
const Face=preload("res://addons/metro/metro_face.gd")
var front_buffer:SubViewport
var frozen:=TextureRect.new()
var background:=TextureRect.new()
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

func _ready() -> void:
	mouse_filter=MOUSE_FILTER_STOP
	z_index=30
	for node in [background,dim,card,frozen]:
		add_child(node)
		node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		node.mouse_filter=MOUSE_FILTER_IGNORE
	for node in [background,frozen]:
		node.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		node.stretch_mode=TextureRect.STRETCH_SCALE
	dim.color=Color.TRANSPARENT
	shader.shader=CardShader
	card.material=shader
	hide()

func clear() -> void:
	capture_epoch+=1
	if is_instance_valid(bound_tile):bound_tile.visible=tile_was_visible
	bound_tile=null
	if is_instance_valid(front_buffer):
		remove_child(front_buffer)
		front_buffer.queue_free()
	front_buffer=null
	preparing=false
	prepared=false
	pose={}
	frozen.texture=null
	background.texture=null
	shader.set_shader_parameter("front_face",null)
	shader.set_shader_parameter("back_face",null)
	hide()

func prepare(canvas:SubViewport,start:Control,destination:Control,options:Dictionary) -> bool:
	clear()
	if DisplayServer.get_name()=="headless":return false
	var epoch:=capture_epoch
	preparing=true
	var current:=canvas.get_texture().get_image()
	if current.is_empty():
		clear()
		return false
	frozen.texture=ImageTexture.create_from_image(current)
	frozen.show()
	card.hide()
	background.hide()
	dim.hide()
	show()
	start.show()
	destination.hide()
	# After the restored Start finishes layout and scroll, take its real tile
	# face at rest. The animated card still originates at the pressed bounds.
	await RenderingServer.frame_post_draw
	if epoch!=capture_epoch or not is_instance_valid(start) or not is_instance_valid(destination):return false
	var node:=start.find_child(str(options.get("tile_name","Tile_launch_demo")),true,false) as Control
	if not is_instance_valid(node):
		clear()
		return false
	var resting:=Rect2(Vector2(node.global_position),node.size)
	if node.has_meta("metro_grid"):
		var parent:=node.get_parent() as Control
		resting.position=parent.get_global_transform()*node.position
	basis=Vector2(canvas.size)
	var tile_clip:=Rect2i(resting).intersection(Rect2i(Vector2i.ZERO,canvas.size))
	if not tile_clip.has_area():
		clear()
		return false
	var measured:Rect2=options.get("pressed_rect",Rect2(tile_clip))
	if bool(options.get("fresh_reverse",false)):measured=Rect2(tile_clip)
	origin=measured.intersection(Rect2(Vector2.ZERO,basis))
	if not origin.has_area():origin=Rect2(tile_clip)
	# Render the real tile recipe directly at high resolution; don't enlarge
	# dark fringe pixels from a pressed tile clipped against the Start screen.
	front_buffer=SubViewport.new()
	var logical:=Vector2i(node.size).max(Vector2i(2,2))
	var raster:=clampf(1050./float(maxi(logical.x,logical.y)),1.5,3.)
	front_buffer.size=Vector2i(Vector2(logical)*raster)
	front_buffer.size_2d_override=logical
	front_buffer.size_2d_override_stretch=true
	front_buffer.oversampling_override=raster
	front_buffer.transparent_bg=true
	front_buffer.disable_3d=true
	front_buffer.render_target_update_mode=SubViewport.UPDATE_ONCE
	add_child(front_buffer)
	var tile_face:=Face.new()
	tile_face.size=Vector2(logical)
	front_buffer.add_child(tile_face)
	tile_face.configure(node.model)
	bound_tile=node
	tile_was_visible=node.visible
	node.hide()
	await RenderingServer.frame_post_draw
	if epoch!=capture_epoch or not is_instance_valid(destination):return false
	var shell:=canvas.get_texture().get_image()
	start.hide()
	destination.show()
	await RenderingServer.frame_post_draw
	if epoch!=capture_epoch:return false
	var app:=canvas.get_texture().get_image()
	if shell.is_empty() or app.is_empty():
		clear()
		return false
	background.texture=ImageTexture.create_from_image(shell)
	shader.set_shader_parameter("front_face",front_buffer.get_texture())
	shader.set_shader_parameter("back_face",ImageTexture.create_from_image(app))
	preparing=false
	prepared=true
	frozen.hide()
	background.show()
	dim.show()
	card.show()
	return true

static func sample(t:float,source:Rect2,end:Rect2,initial:Vector2) -> Dictionary:
	var u:=clampf(t,0.,1.)
	# Separate translation and scale from angular timing. The image hinges
	# through edge-on around the midpoint and continues to settle into place.
	var shift:=Ease.cubic(u,Vector4(.24,.68,.32,1.))
	var grow:=Ease.cubic(u,Vector4(.36,.08,.34,1.))
	var axis:=Ease.cubic(u,Vector4(.36,.02,.62,1.))
	var sign_y:=-1. if initial.y<-.025 else 1.
	var theta:=lerpf(initial.y,PI*sign_y,axis)
	var pitch:=initial.x*(1.-smoothstep(0.,.38,u))
	var center:=source.get_center().lerp(end.get_center(),shift)
	var bounds:=source.size.lerp(end.size,grow)
	# Keep the incoming headline inside the viewport even on the near edge.
	# This leaves a small cinematic overscan without cutting off the back face.
	var eye:=maxf(620.,end.size.x*1.40)
	var near:=maxf(.35,1.-absf(sin(theta))*bounds.x*.5/eye)
	var clearance:=maxf(1.,minf(center.y-end.position.y,end.end.y-center.y))
	if u>.01:bounds.y=minf(bounds.y,2.*clearance*near*1.013)
	return {"box":Rect2(center-bounds*.5,bounds),"yaw":theta,"pitch":pitch,"back_face":cos(theta)<0.,"scale":grow}

func paint(t:float,vp:Vector2,start_tilt:Vector2) -> void:
	if not prepared:return
	var factor:=vp/basis.max(Vector2.ONE)
	var src:=Rect2(origin.position*factor,origin.size*factor)
	pose=sample(t,src,Rect2(Vector2.ZERO,vp),start_tilt)
	var region:Rect2=pose.box
	shader.set_shader_parameter("canvas_dimensions",vp)
	shader.set_shader_parameter("camera_distance",maxf(620.,vp.x*1.40))
	shader.set_shader_parameter("card_bounds",Vector4(region.position.x,region.position.y,region.size.x,region.size.y))
	shader.set_shader_parameter("tilt_amount",Vector2(pose.pitch,pose.yaw))
	dim.color=Color(0.,0.,0.,.33*smoothstep(0.,.74,t))
