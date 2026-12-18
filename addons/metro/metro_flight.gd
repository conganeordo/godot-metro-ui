extends RefCounted
## A shell-specific shared object. No project loading delay is injected.
const SHADER=preload("res://addons/metro/metro_card.gdshader")
const TOTAL:=.43
static func cubic(v:float,b:Vector4)->float:
	var x:=clampf(v,0.,1.)
	if x<=0. or x>=1.:return x
	var lo:=0.
	var hi:=1.
	for i in 14:
		var q:=(lo+hi)*.5
		var a:=1.-q
		var px:=3.*a*a*q*b.x+3.*a*q*q*b.z+q*q*q
		if px<x:lo=q
		else:hi=q
	var t:=(lo+hi)*.5
	var k:=1.-t
	return 3.*k*k*t*b.y+3.*k*t*t*b.w+t*t*t
static func pose(u:float,start:Rect2,end:Rect2,tilt:Vector2)->Dictionary:
	# Tune motion in independent axes; the front becomes the actual app before
	# the card fills the target instead of hiding behind a fake loader.
	var a:=cubic(u,Vector4(.19,1.,.22,1.))
	var b:=cubic(u,Vector4(.165,.84,.44,1.))
	var side:= -1. if tilt.y<0. else 1.
	var r:=Rect2(start.position.lerp(end.position,b),start.size.lerp(end.size,b))
	var pitch:=lerpf(tilt.x,0.,cubic(minf(1.,u*2.),Vector4(.22,.61,.36,1.)))
	var yaw:=lerpf(tilt.y,PI*side,a)
	return {"box":r,"tilt":Vector2(pitch,yaw),"expanded":b}
static func play(frame: SubViewportContainer,swap: Callable,tile:Control,bottom: float) -> void:
	var viewport:SubViewport=frame.canvas
	var view_size:=Vector2(viewport.size)
	var lim:=Rect2i(Vector2i.ZERO,viewport.size)
	var origin:=Rect2i(tile.get_global_rect()).intersection(lim)
	if not origin.has_area():
		swap.call()
		return
	var prior:Vector2=tile.press_tilt
	var old_alpha:=frame.modulate.a
	var scene:=viewport.get_texture().get_image()
	var face:=scene.get_region(origin)
	
	var cover:=TextureRect.new()
	cover.texture=ImageTexture.create_from_image(scene)
	cover.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	cover.mouse_filter=Control.MOUSE_FILTER_STOP
	frame.get_parent().add_child(cover)
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cover.z_index=8
	var curtain:=ColorRect.new()
	cover.add_child(curtain)
	curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	curtain.color=Color(0,0,0,0)
	curtain.mouse_filter=Control.MOUSE_FILTER_IGNORE
	# Mask the source footprint so a second static tile doesn't stay underneath.
	var blank:=ColorRect.new()
	blank.color=frame.surface.get_child(0).color
	curtain.add_child(blank)
	blank.position=Vector2(origin.position)
	blank.size=Vector2(origin.size)
	var stage:=ColorRect.new()
	cover.add_child(stage)
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var m:=ShaderMaterial.new()
	m.shader=SHADER
	m.set_shader_parameter("front_face",ImageTexture.create_from_image(face))
	m.set_shader_parameter("canvas_dimensions",view_size)
	m.set_shader_parameter("camera_distance",maxf(760.,view_size.x*.98))
	stage.material=m
	var start:=Rect2(origin)
	var target:=Rect2(Vector2.ZERO,view_size-Vector2(0,bottom))
	var set_pose:=func(u:float):
		var state:=pose(u,start,target,prior)
		var r:Rect2=state.box
		m.set_shader_parameter("card_bounds",Vector4(r.position.x,r.position.y,r.size.x,r.size.y))
		m.set_shader_parameter("tilt_amount",state.tilt)
		curtain.color.a=.15*float(state.expanded)
		cover.self_modulate.a=1.-smoothstep(.10,.58,u)
		blank.modulate.a=cover.self_modulate.a
	set_pose.call(0.)
	frame.modulate.a=0.
	swap.call()
	await RenderingServer.frame_post_draw
	var clean_page:=viewport.get_texture().get_image()
	m.set_shader_parameter("back_face",ImageTexture.create_from_image(clean_page.get_region(Rect2i(target))))
	var tween:=frame.create_tween()
	tween.tween_method(set_pose,0.,1.,TOTAL)
	await tween.finished
	frame.modulate.a=old_alpha
	cover.hide()
	cover.queue_free()
