extends SubViewportContainer
const EFFECT = preload("res://addons/metro/turnstile.gdshader")
const NAV_PROJECTION=preload("res://addons/metro/metro_route_turnstile.gdshader")
const Timing = preload("res://addons/metro/metro_timing.gd")
const Cascade = preload("res://addons/metro/metro_cascade.gd")
signal transitioned
signal motion_phase(kind: String, opening: bool, backwards: bool)
var surface: Control
var canvas: SubViewport
var fx: ShaderMaterial
var projected_navigation:=ShaderMaterial.new()
var classic_trace:=""
var busy := false
var reduced_motion := false
## Kept as a speed control for callers using the old API.
## Default .30 = 1× the original asymmetric 10/15-frame timings.
var duration := .23
## Opt in only when the parent handles physical gamepad events.
var external_joypad:=false

func _propagate_input_event(event:InputEvent)->bool:
	return not external_joypad or not (event is InputEventJoypadButton or event is InputEventJoypadMotion)
var content_left := 0.
func _ready() -> void:
	stretch=true
	mouse_filter=MOUSE_FILTER_PASS
	canvas=SubViewport.new()
	canvas.transparent_bg=true
	canvas.disable_3d=true
	canvas.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(canvas)
	surface=Control.new()
	canvas.add_child(surface)
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fx=ShaderMaterial.new()
	fx.shader=EFFECT
	material=fx
	projected_navigation.shader=NAV_PROJECTION
func render_classic(state:Dictionary) -> void:
	if OS.get_environment("METRO_TRACE_CLASSIC")=="1":
		var key:="settled" if state.is_empty() else ("%s %s %s %s"%[state.kind,state.page,"back" if state.back else "forward","incoming" if state.incoming else "outgoing"])
		if key!=classic_trace:
			classic_trace=key
			print("METRO_CLASSIC_OPERATOR ",key," window_frame=",Engine.get_process_frames())
	if state.is_empty():
		material=fx
		return
	for key in ["hinge","chrome","angles","tops","ends","shown","paper"]:
		projected_navigation.set_shader_parameter("base" if key=="paper" else key,state[key])
	projected_navigation.set_shader_parameter("enabled",true)
	material=projected_navigation
func turn(swap: Callable, backwards := false, staggered := false, elements := Callable()) -> void:
	await _perform(swap,backwards,staggered,elements,Callable())
## Shell launch/return is distinct from ordinary in-app navigation.
## shell() returns {"selected":Control,"others":Array[Control],"chrome":Array[Control]}.
func launch(swap: Callable, backwards: bool, shell: Callable) -> void:
	await _perform(swap,backwards,false,Callable(),shell)
func fly(swap:Callable,tile:Control,bottom:=50.) -> void:
	if busy:return
	busy=true
	canvas.gui_disable_input=true
	fx.set_shader_parameter("angle_degrees",0.)
	if reduced_motion:swap.call()
	else:
		motion_phase.emit("desktop_flight",false,false)
		await preload("res://addons/metro/metro_flight.gd").play(self,swap,tile,bottom)
	canvas.gui_disable_input=false
	busy=false
	transitioned.emit()
func _perform(swap: Callable, back: bool, feather: bool, elements: Callable, shell: Callable) -> void:
	if busy:return
	busy=true
	canvas.gui_disable_input=true
	var a:=modulate.a
	for step in 2:
		var entering:=step==1
		if entering:swap.call()
		if reduced_motion:continue
		var shell_half:=shell.is_valid() and entering==back
		if shell_half:
			fx.set_shader_parameter("angle_degrees",0.)
			motion_phase.emit("shell",entering,back)
			await Cascade.play(self,shell,entering,back,true)
		elif feather and elements.is_valid():
			fx.set_shader_parameter("angle_degrees",0.)
			motion_phase.emit("feather",entering,back)
			await Cascade.play(self,elements,entering,back,false)
		else:
			motion_phase.emit("basic",entering,back)
			await _fold(entering,back,a)
	modulate.a=a
	fx.set_shader_parameter("angle_degrees",0.)
	canvas.gui_disable_input=false
	busy=false
	transitioned.emit()
func _fold(entering: bool, back: bool, alpha: float) -> void:
	var track:=Timing.phase(entering,back)
	fx.set_shader_parameter("axis_inset",content_left+Timing.AXIS_INSET)
	fx.set_shader_parameter("angle_degrees",track.x)
	if entering:
		# Layout new controls before exposing the first incoming frame.
		await RenderingServer.frame_post_draw
	modulate.a=alpha
	var tw:=create_tween()
	tw.tween_method(func(n: float):fx.set_shader_parameter("angle_degrees",Timing.at(track,n,entering)),0.,track.z,track.z*seconds_per_frame())
	await tw.finished
	if not entering:modulate.a=0.
func seconds_per_frame() -> float:
	return maxf(.001,duration/.30/Timing.FPS)
