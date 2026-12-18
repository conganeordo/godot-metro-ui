extends VBoxContainer
const T=preload("res://addons/metro/metro_tokens.gd")
const Press=preload("res://addons/metro/metro_press.gd")
const Timing=preload("res://addons/metro/metro_timing.gd")
const Fold=preload("res://addons/metro/metro_classic_fold.gdshader")
var stage:=Control.new()
var sample:=Button.new()
var family:=false
var reduced_motion:=false
var day:=false
var panels:Array=[]
var sets:Array=[]
var current:=0
var from:=0
var to:=1
var intended:=0
var length:=25.
var sample_frame:=0.
var running:=false
var motion:Tween

func build(light:bool,less:bool) -> void:
	day=light
	reduced_motion=less
	add_theme_constant_override("separation",18)
	var row:=HFlowContainer.new()
	row.add_theme_constant_override("h_separation",8)
	row.add_theme_constant_override("v_separation",8)
	add_child(row)
	for i in 2:
		var b:=Button.new()
		b.name="ClassicBasic" if i==0 else "ClassicFeather"
		b.text="Basic 整页" if i==0 else "Feather 错峰"
		b.pressed.connect(func():_select_family(i==1))
		row.add_child(b)
		Press.bind(b,func():return reduced_motion)
	row.add_child(sample)
	sample.name="ClassicRun"
	sample.pressed.connect(change)
	Press.bind(sample,func():return reduced_motion)
	add_child(stage)
	stage.clip_contents=true
	stage.custom_minimum_size.y=285.
	stage.resized.connect(_layout)
	_select_family(false)
func _select_family(feather:bool) -> void:
	if motion:motion.kill()
	running=false
	family=feather
	for node in stage.get_children():
		stage.remove_child(node)
		node.queue_free()
	sets.clear()
	panels.clear()
	for side in 2:
		var stack:Array[SubViewportContainer]=[]
		for row in (3 if feather else 1):
			var layer:=SubViewportContainer.new()
			layer.stretch=true
			layer.mouse_filter=MOUSE_FILTER_IGNORE
			layer.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
			stage.add_child(layer)
			var mat:=ShaderMaterial.new()
			mat.shader=Fold
			mat.set_shader_parameter("hinge",26.+Timing.AXIS_INSET)
			layer.material=mat
			var vp:=SubViewport.new()
			vp.disable_3d=true
			vp.transparent_bg=true
			vp.gui_disable_input=true
			vp.render_target_update_mode=SubViewport.UPDATE_WHEN_VISIBLE
			layer.add_child(vp)
			var accent:=Color("#087480") if side==0 else Color("#754b79")
			var card:=ColorRect.new()
			card.color=accent.darkened(.34) if day else accent.darkened(.55)
			vp.add_child(card)
			layer.set_meta("card_view",card)
			var inner:=MarginContainer.new()
			inner.add_theme_constant_override("margin_left",18)
			inner.add_theme_constant_override("margin_right",9)
			card.add_child(inner)
			inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			var v:=VBoxContainer.new()
			v.alignment=BoxContainer.ALIGNMENT_CENTER
			inner.add_child(v)
			var title:=T.label(["收件箱","日程"][side] if not feather else [["工作室来信","时刻表有更新","博物馆今晚开放"],["上午 · 去车站","下午 · 交通展览","傍晚 · 夜间班次"]][side][row],32 if not feather else 22,Color.WHITE,true)
			v.add_child(title)
			if not feather:v.add_child(T.label("3 封未读" if side==0 else "12 月 17 日",17,Color("#dce9eb")))
			stack.append(layer)
			panels.append(layer)
		sets.append(stack)
	current=0
	intended=0
	sample_frame=0.
	_layout()
	_show_rest()
func _layout() -> void:
	for set_ in sets:
		for i in set_.size():
			var panel:SubViewportContainer=set_[i]
			var padding:=Vector2(26.,24. if family else 32.)
			var view:=Vector2(maxf(30.,minf(662.,stage.size.x-54.)),62. if family else 200.)
			panel.position=Vector2(0.,i*75.)
			panel.size=Vector2(maxf(68.,stage.size.x),view.y+padding.y*2.)
			var content:ColorRect=panel.get_meta("card_view")
			content.position=padding
			content.size=view
			panel.material.set_shader_parameter("card",Vector4(padding.x,padding.y,view.x,view.y))
func _caption() -> void:
	sample.text="返回 ↶" if intended==1 else "进入 ↗"
func change() -> void:
	intended=1-intended
	_caption()
	if reduced_motion:
		current=intended
		_show_rest()
		return
	if motion:motion.kill()
	if not running:
		from=current
		to=1-current
		sample_frame=0.
		length=Timing.OUT+Timing.IN+(Timing.FEATHER_STEP*2. if family else 0.)
	var endpoint:=length if intended==to else 0.
	if is_equal_approx(sample_frame,endpoint):
		current=intended
		_show_rest()
		return
	running=true
	motion=create_tween()
	# Track interpolation uses the classic per-phase timing. Seeking the same
	# frame parameter in the opposite direction makes interruption continuous.
	motion.tween_method(_pose,sample_frame,endpoint,absf(endpoint-sample_frame)/Timing.FPS)
	motion.finished.connect(func():
		current=intended
		_show_rest())
func _show_rest() -> void:
	running=false
	for side in 2:
		for view in sets[side]:
			view.visible=side==current
			view.material.set_shader_parameter("angle_degrees",0.)
	_caption()
func _pose(f:float) -> void:
	sample_frame=f
	var back:=from==1
	var out_track:=Timing.phase(false,back)
	var in_track:=Timing.phase(true,back)
	var outbound:Array=sets[from]
	var inbound:Array=sets[to]
	for i in outbound.size():
		var local:=f-(i*Timing.FEATHER_STEP if family else 0.)
		outbound[i].visible=local<Timing.OUT
		inbound[i].visible=local>=Timing.OUT
		outbound[i].material.set_shader_parameter("angle_degrees",Timing.at(out_track,clampf(local,0.,Timing.OUT),false))
		inbound[i].material.set_shader_parameter("angle_degrees",Timing.at(in_track,clampf(local-Timing.OUT,0.,Timing.IN),true))
