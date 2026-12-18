extends Control
const Metro=preload("res://addons/metro/metro.gd")
var prefix:="after"
var boxes:Array[BaseButton]=[]
var status: Label
func _ready() -> void:
	if "--before" in OS.get_cmdline_user_args():prefix="before"
	var bg:=ColorRect.new()
	bg.color=Color("#0d1d27")
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var t:=Metro.Tokens.label("磁贴翻面 · 边界和清晰度",38,Color.WHITE,true)
	t.position=Vector2(48,22)
	add_child(t)
	status=Metro.Tokens.label("固定画布、字体和磁贴位置；相邻色块验证叠放顺序。",18,Color("#bedaeb"))
	status.position=Vector2(48,76)
	add_child(status)
	var area:=Control.new()
	add_child(area)
	for entry in [[Vector2(65,166),Vector2(112,112),"#2a6be0","小"],[Vector2(286,162),Vector2(193,193),"#009876","中"],[Vector2(605,162),Vector2(325,192),"#c25528","宽"]]:
		var label:=Metro.Tokens.label(entry[3],20,Color.WHITE)
		label.position=entry[0]-Vector2(0,29)
		add_child(label)
		var r:=ColorRect.new()
		r.color=Color("#475368")
		r.position=entry[0]+Vector2(entry[1].x+6,3)
		r.size=Vector2(33,entry[1].y-6)
		area.add_child(r)
		boxes.append(_make(area,entry[0],entry[1],entry[2]))
	var clip:=ScrollContainer.new()
	clip.clip_contents=true
	clip.position=Vector2(803,412)
	clip.size=Vector2(288,174)
	clip.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_SHOW_NEVER
	clip.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	add_child(clip)
	var boundary:=ColorRect.new()
	boundary.position=Vector2(801,410)
	boundary.size=Vector2(292,178)
	boundary.color=Color("#8fa9bc")
	add_child(boundary)
	move_child(boundary,clip.get_index())
	var inner:=Control.new()
	inner.custom_minimum_size=Vector2(338,174)
	clip.add_child(inner)
	boxes.append(_make(inner,Vector2(121,14),Vector2(196,140),"#ac497c"))
	var hint:=Metro.Tokens.label("滚动区边界内展示；滚动区外仍应被裁掉。",16,Color("#bedaeb"))
	hint.position=Vector2(789,606)
	add_child(hint)
	var d:=Metro.Templates.build("TileWidePeekImage02",{"id":"text","color":"#126480","images":["res://addons/metro/art/land0.svg"],"texts":["末班车更新","中央站 23:40","港口站 23:52","留意站台广播","夜间线路正常"]})
	d.frames=[]
	d._ops=preload("res://addons/metro/template_data.gd").LAYOUTS.TileWidePeekImage02[3]
	_tile(d,self,Vector2(48,435),Vector2(555,268))
	call_deferred("_run")
func _make(parent: Control,p: Vector2,sz: Vector2,color: String)->BaseButton:
	return _tile({"id":"probe","kind":"list","rows":["列车有更新"],"label":"邮件","color":color,"animation":"flip","frames":[{"label":"两条新消息","rows":["中央站  23:40","港口站  23:52"]}]},parent,p,sz)
func _tile(d:Dictionary,parent:Control,p:Vector2,sz:Vector2)->BaseButton:
	var b:=Metro.Tile.new()
	b.setup(d)
	b.live=false
	b.mouse_filter=Control.MOUSE_FILTER_IGNORE
	b.position=p
	b.size=sz
	parent.add_child(b)
	return b
func _shot(key:String)->void:
	await RenderingServer.frame_post_draw
	var img:=get_viewport().get_texture().get_image()
	var err:=img.save_png("res://validation/flip-qa-"+prefix+"-"+key+".png")
	if err!=OK:push_error("PNG save failed")
func _run()->void:
	await get_tree().create_timer(.42).timeout
	await _shot("rest")
	for b in boxes:b.advance()
	for i in 30:
		await get_tree().process_frame
		if i in [4,7,9,11,13,17,21]:
			await _shot("%02d"%i)
	await _shot("settled")
	var ok:=true
	for b in boxes:
		if b.current!=1 or b._flipping or not b.clip_contents:
			ok=false
	print("FLIP_QA ",prefix," clipped_at_rest=",ok)
	get_tree().quit(0 if ok else 1)
