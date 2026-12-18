extends Control
# Screen-only record harness: real Metro tiles, no change to starts, data or addon.
const Metro=preload("res://addons/metro/metro.gd")
const ThemeKit=preload("res://addons/metro/metro_tokens.gd")
const INK=Color("#102b38")
const MUTE=Color("#b3d0d5")
const WHITE=Color("#f3fbfa")
const MAIL="res://addons/metro/art/mail.svg"
const P0="res://addons/metro/art/land0.svg"
const P1="res://addons/metro/art/land1.svg"
const P2="res://addons/metro/art/land2.svg"
var scene: Control
var footer: Label
var n:=0
var errors:=0
var changes:=0
var samples:Array=[]
func _ready() -> void:
	var bg:=ColorRect.new()
	bg.color=INK
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	call_deferred("_showcase")
func text(value: String, font_size: int, x: float, y: float, col:=WHITE,light:=false) -> Label:
	var l:=ThemeKit.label(value,font_size,col,light)
	l.position=Vector2(x,y)
	scene.add_child(l)
	return l
func chapter(title: String,sub: String) -> void:
	if is_instance_valid(scene):
		remove_child(scene)
		scene.queue_free()
	scene=Control.new()
	add_child(scene)
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	n+=1
	samples.append({"chapter":title,"frame":Engine.get_process_frames()})
	text("%02d"%n,18,55,29,MUTE)
	text(title,42,53,61,WHITE,true)
	text(sub,19,55,124,MUTE)
	var line:=ColorRect.new()
	line.position=Vector2(55,168)
	line.size=Vector2(1030,2)
	line.color=Color("#365761")
	scene.add_child(line)
	footer=text("",19,55,692,MUTE)
func tile(d: Dictionary, at: Vector2, dims: Vector2) -> BaseButton:
	var b:=Metro.Tile.new()
	b.setup(d)
	b.live=false
	b.position=at
	b.size=dims
	scene.add_child(b)
	return b
func hold(s: float) -> void:
	await get_tree().create_timer(s).timeout
func step(b: BaseButton, name_: String) -> void:
	var expected: int=(b.current+1)%b.frames.size()
	b.advance()
	if b.current==expected:changes+=1
	else:
		errors+=1
		push_error("LIVE_TILE did not advance: "+name_)
	samples.append({"label":name_,"frame":Engine.get_process_frames(),"index":b.current})
func still(name_:String) -> void:
	await RenderingServer.frame_post_draw
	var img:=get_viewport().get_texture().get_image()
	if img.save_png("res://validation/live-tiles-"+name_+".png")!=OK:errors+=1
func _showcase() -> void:
	chapter("动态磁贴 · 实机检验","同一个 Godot 项目，同一套磁贴组件。不是页面转场录像。")
	text("翻面   ·   上推   ·   轮播",53,54,235,WHITE,true)
	text("角标更新与 18 个双面模板",27,56,344)
	text("本片按章节触发信息切换，方便看清前后。",22,56,465,MUTE)
	text("最后单独验证一枚磁贴的自动计时。",22,56,506,MUTE)
	await hold(2.3)
	chapter("开始屏上已经在用的四枚","直接读取 demo/data/start.json，沿用原有内容和动画。")
	var src: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://demo/data/start.json"))
	var real:Dictionary={}
	for group in src.groups:
		for data in group.tiles:real[data.id]=data
	var mail:=tile(real.inbox,Vector2(55,220),Vector2(184,184))
	var weather:=tile(real.weather,Vector2(263,220),Vector2(184,184))
	var train:=tile(real.departures,Vector2(55,428),Vector2(392,172))
	var photos:=tile(real.photos,Vector2(664,220),Vector2(366,366))
	text("3 封未读 → 邮件摘要",19,53,622,MUTE)
	text("18° → 16°，下一班车 → 新时刻",19,285,622,MUTE)
	text("照片按顺序轮播",19,664,622,MUTE)
	footer.text="当前为原始数据的第一面；以下按顺序触发。"
	await hold(1.25)
	step(mail,"开始屏／邮件")
	await hold(.62)
	step(weather,"开始屏／天气")
	await hold(.55)
	step(train,"开始屏／列车")
	await hold(.60)
	step(photos,"开始屏／照片第 2 面")
	footer.text="邮件、气温、时刻和照片都确实换了内容。"
	await hold(.80)
	await still("homepage")
	step(photos,"开始屏／照片第 3 面")
	await hold(1.05)
	chapter("Flip · 透视翻面","小／中／宽是三种尺寸，不是三套不同的动作。")
	var flip_tiles:Array[BaseButton]=[]
	var flip_cards:Array=[["小型",62,108.],["中型",257,215.],["宽型",575,420.]]
	for item in flip_cards:
		var xx:float=item[1]
		var width:float=item[2]
		var start:Dictionary={"id":"flip","label":"未读","small_label":true,"kind":"badge","icon":"mail","badge":"3","color":"#325da2","animation":"flip","frames":[{"label":"已读","badge":"0","kind":"badge","color":"#237b62"}]}
		if item[0]!="小型":
			start.frames=[{"kind":"list","rows":["车站通知","列车有更新"],"label":"两条新消息","color":"#237b62"}]
		text(str(item[0]),22,xx,209)
		var marker:=ColorRect.new()
		marker.color=Color("#405362")
		marker.position=Vector2(xx+width+6.,260.)
		marker.size=Vector2(32.,minf(width,215.)-6.)
		scene.add_child(marker)
		flip_tiles.append(tile(start,Vector2(xx,257),Vector2(width,minf(width,215.))))
	footer.text="翻到侧面时换背面；朝向你的近边可以凸出磁贴边界。"
	await hold(1.2)
	for i in flip_tiles.size():
		step(flip_tiles[i],"翻面／"+str(flip_cards[i][0]))
		await hold(.23)
	await hold(.42)
	footer.text="小型换数字和标签；中型和宽型换摘要。都是同一个翻面实现。"
	await still("flip")
	await hold(1.25)
	for i in flip_tiles.size():step(flip_tiles[i],"翻面／返回正面")
	await hold(.72)
	chapter("Peek · 同一款宽磁贴","左边运行桌面上推；右边给同一个模板启用手机式翻面。")
	var peek_payload:Dictionary={"id":"wide","label":"交通提示","color":"#007682","images":[P0],"texts":["末班车更新","中央站  23:40","港口站  23:52","夜间线路正常","留意站台广播"]}
	var k:="TileWidePeekImage02"
	var left:=tile(Metro.Templates.build(k,peek_payload),Vector2(55,275),Vector2(470,228))
	var right:=tile(Metro.Templates.build(k,peek_payload,true),Vector2(610,275),Vector2(470,228))
	text("桌面：内容上推",26,55,211)
	text("手机：透视翻面",26,610,211)
	footer.text="正面是图片，背面是同一组发车信息。"
	await hold(1.35)
	step(left,"Peek／桌面宽磁贴")
	step(right,"Peek／手机宽磁贴")
	await hold(.85)
	await still("peek")
	footer.text="同一个布局型号，两种切换路径。并不是每个布局独有动画。"
	await hold(1.15)
	step(left,"Peek／桌面回正面")
	step(right,"Peek／手机回正面")
	await hold(.70)
	chapter("Cycle · 照片轮播","宽、大片都支持轮播；代码里的 fade 和 cycle 共用淡化与微缩放。")
	var cycle_data:Dictionary={"id":"cycle","kind":"photo","label":"落日","image":P0,"animation":"cycle","frames":[{"image":P1,"label":"海湾"},{"image":P2,"label":"暮色"}]}
	var cycle:=tile(cycle_data,Vector2(60,240),Vector2(445,214))
	var alternate:Dictionary=cycle_data.duplicate(true)
	alternate.animation="fade"
	var fade:=tile(alternate,Vector2(668,240),Vector2(345,345))
	text("宽磁贴 · cycle",22,60,194)
	text("大磁贴 · fade（同一实现）",22,668,194)
	footer.text="落日 → 海湾 → 暮色 → 落日；不是一张固定图片。"
	await hold(.93)
	for i in 3:
		step(cycle,"Cycle／照片 "+str(i+1))
		step(fade,"fade／照片 "+str(i+1))
		await hold(1.40)
		if i==1:await still("cycle")
	chapter("Iconic · 图标和计数","图标＋角标是一个布局，不自带翻转。在本片用本地数据模拟通知更新。")
	var icon_names:=["TileSquare71x71IconWithBadge","TileSquare150x150IconWithBadge","TileWide310x150IconWithBadgeAndText"]
	var badge_tiles:Array[BaseButton]=[]
	var xs:=[55.,290.,605.]
	var widths:=[131.,206.,451.]
	for i in 3:
		var title: String=["小型","中型","宽型图文"][i]
		text(title,22,xs[i],211)
		var data:=Metro.Templates.build(icon_names[i],{"id":"badge"+str(i),"images":[MAIL],"badge":"3","color":"#2c698c","texts":["本地收件箱","工作室来信","机场时刻有更新"]})
		badge_tiles.append(tile(data,Vector2(xs[i],256),Vector2(widths[i],minf(218.,widths[i]))))
	footer.text="角标最初是 3。"
	await hold(1.50)
	for b in badge_tiles:
		var changed:Dictionary=b.model.duplicate(true)
		changed.badge="7"
		b.setup(changed)
		if b.model.badge!="7" or b.current!=0:errors+=1
	footer.text="本地把 3 改成 7，立即更新；没有系统推送，也不会自动翻转。"
	await hold(.5)
	await still("badge")
	await hold(1.35)
	await _template_gallery()
	chapter("确实会自动刷新，但不等于原版 Shell","下面的气温磁贴设为每 2 秒自动切换，本幕不调用 advance()。")
	var auto:=tile({"id":"auto","kind":"text","value":"18°","label":"白天气温","color":"#19729a","interval":2.,"animation":"peek","frames":[{"value":"16°","label":"夜间气温"}]},Vector2(55,216),Vector2(286,286))
	auto.live=true
	text("有：本地计时、数据面、翻面、上推、图片轮播。",19,390,251)
	text("没有：Windows 通知队列、锁屏或系统推送。",19,390,305)
	text("图片拼贴整面切换，没有 Windows 的独立小块轮转。",19,390,359)
	text("80 是模板布局数量，不是动效数量。",19,390,413)
	footer.text="本地样例数据；不把时代风格近似冒充成原机逐帧一致。"
	await hold(2.65)
	if auto.current!=1:errors+=1
	await still("automatic")
	await hold(.83)
	print("METRO_LIVE_TILE_VIDEO ",JSON.stringify({"chapters":n,"manual_advances":changes,"failures":errors,"samples":samples}))
	get_tree().quit(0 if not errors else 1)
func _template_gallery() -> void:
	var keys:Array=[]
	for key in Metro.Templates.names():
		var sample:=Metro.Templates.build(str(key),{})
		if sample.has("frames"):keys.append(key)
	if keys.size()!=18:errors+=1
	for part in 3:
		chapter("双面模板图鉴  %d / 3"%[part+1],"全 18 种实录：这一页每个模板先看正面，再同时切到内容面。")
		var six:Array[BaseButton]=[]
		for i in 6:
			var key:String=keys[part*6+i]
			var p:=Vector2(55+(i%3)*352,216+floori(i/3.)*222)
			var payload:Dictionary={"id":str(i),"images":[P0,P1,P2,P1,P2,P0],"texts":["沿线摄影","中央站有新消息","下一班 23:40","港口线正常","留出换乘时间"],"color":"#146e76"}
			var d:=Metro.Templates.build(key,payload)
			var scale_ratio:=minf(320./float(d._base[0]),163./float(d._base[1]))
			six.append(tile(d,p,Vector2(d._base[0],d._base[1])*scale_ratio))
			text(key.trim_prefix("Tile"),15,p.x,p.y+174,MUTE)
		footer.text="正面 · 图片或拼贴"
		await hold(1.12)
		for i in 6:step(six[i],str(keys[part*6+i]))
		await hold(.56)
		footer.text="内容面 · 标题、摘要或小图配文"
		await still("catalog-%d"%[part+1])
		await hold(1.50)
