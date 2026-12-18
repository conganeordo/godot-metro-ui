extends RefCounted
## Small routes/screens. UI construction uses explicit values and commands.
const T=preload("res://addons/metro/metro_tokens.gd")
const UI=preload("res://demo/shell/demo_ui.gd")
const Gallery=preload("res://addons/metro/metro_gallery.gd")
const MAIL_SUBJECTS=["工作室来信","时刻表有更新","博物馆今晚开放"]
const PHOTO_TITLES=["落日","海湾对岸","暮色"]

static func title(id:String,details:Dictionary) -> String:
	if id.begins_with("letter_"):return MAIL_SUBJECTS[clampi(id.get_slice("_",1).to_int(),0,2)]
	if id.begins_with("picture_"):return PHOTO_TITLES[clampi(id.get_slice("_",1).to_int(),0,2)]
	var fixed:Dictionary={"start":"开始","all":"全部页面","controls":"设置","settings":"设置","panorama":"全景","classic":"经典旋转门","classic_basic":"日程","classic_feather":"时刻表","pins":"固定磁贴","library":"磁贴样式","live_lab":"动态磁贴试玩","launch_demo":"应用预览","launch_demo_legacy":"应用预览","launch_demo_hybrid":"应用预览","inbox_detail":"工作室来信","phone":"手机开始屏"}
	return str(fixed.get(id,details.get(id,{}).get("label",id.capitalize())))

static func directory(stack:VBoxContainer,details:Dictionary,muted:Color,reduced:bool,navigate:Callable)->void:
	var directory:Array=[
		["应用",["inbox","calendar","photos","weather","departures","map","route","music","camera"]],
		["样式与布局",["phone","library","live_lab","panorama","classic","controls","pins"]]]
	for group in directory:
		var section:=VBoxContainer.new()
		section.add_theme_constant_override("separation",12)
		stack.add_child(section)
		section.add_child(T.label(group[0],22,muted,true))
		var row:=HFlowContainer.new()
		row.add_theme_constant_override("h_separation",10)
		row.add_theme_constant_override("v_separation",9)
		section.add_child(row)
		for key in group[1]:
			var id:=str(key)
			var entry:=UI.button(row,title(id,details),func():navigate.call(id),reduced)
			entry.name="Open_"+id
			entry.custom_minimum_size=Vector2(148,48)
			entry.alignment=HORIZONTAL_ALIGNMENT_LEFT

static func live_lab(stack:VBoxContainer)->void:
	var lab:=preload("res://demo/screens/live_tiles/live_tiles_play.gd").new()
	lab.name="EmbeddedLiveLab"
	lab.embedded=true
	lab.custom_minimum_size=Vector2(0,540)
	stack.add_child(lab)

static func classic_destination(stack:VBoxContainer,page:String,day:bool,fg:Color)->void:
	var set_:Array=["09:00   去车站","14:30   交通展览","18:00   夜间班次"] if page=="classic_basic" else ["3 分钟   中央站","8 分钟   港东站","12 分钟   南城站"]
	for i in set_.size():
		var panel:=PanelContainer.new()
		panel.name="FoldBand_%s"%i
		panel.add_theme_stylebox_override("panel",T.box(Color("#d3e6e2") if day else Color("#164854")))
		stack.add_child(panel)
		var l:=T.label(set_[i],24,fg,true)
		panel.add_child(l)

static func letter(stack:VBoxContainer,index:int,fg:Color,muted:Color)->void:
	var notes:Array=[
		["工作室","周四外出记录","我们在中央站见。到站后往东出口走，在站名牌旁集合。"],
		["交通服务台","港口线临时调整","今天最后一班列车在 23:40 从中央站发出，23:52 抵达港口站。"],
		["城市博物馆","夜间开放","今晚开放至 21:00。夜间入口设在靠公园一侧，不需要从主入口排队。"]]
	var sender:=T.label(notes[index][0],19,muted)
	sender.name="FoldBand_0"
	stack.add_child(sender)
	var subject:=T.label(notes[index][1],24,fg)
	subject.name="FoldBand_1"
	subject.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(subject)
	var page_body:=VBoxContainer.new()
	page_body.name="FoldBand_2"
	page_body.add_theme_constant_override("separation",14)
	stack.add_child(page_body)
	var rule:=ColorRect.new()
	rule.custom_minimum_size.y=1.
	rule.color=Color(muted,.42)
	page_body.add_child(rule)
	var body:=T.label(notes[index][2],20,fg)
	body.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	page_body.add_child(body)

static func picture(stack:VBoxContainer,index:int,reduced:bool,changed:Callable)->Control:
	var gallery:=Gallery.new()
	gallery.name="PhotoGallery"
	gallery.reduced_motion=reduced
	stack.add_child(gallery)
	var images:Array[Texture2D]=[]
	for i in 3:images.append(load("res://addons/metro/art/land%d.svg"%i))
	var names:Array[String]=[]
	names.assign(PHOTO_TITLES)
	gallery.build(index,images,names)
	gallery.changed.connect(changed)
	return gallery

static func launch_preview(stack:VBoxContainer,day:bool,fg:Color,reduced:bool,go_back:Callable)->void:
	var intro:=T.label("工作台",31,fg,true)
	stack.add_child(intro)
	var gallery:=HFlowContainer.new()
	gallery.add_theme_constant_override("h_separation",16)
	gallery.add_theme_constant_override("v_separation",12)
	stack.add_child(gallery)
	for content in [["今日","3 项示例"],["状态","本地演示"]]:
		var panel:=PanelContainer.new()
		panel.custom_minimum_size=Vector2(188,104)
		panel.add_theme_stylebox_override("panel",T.box(Color("#e5dbf4") if day else Color("#332549")))
		gallery.add_child(panel)
		var col:=VBoxContainer.new()
		panel.add_child(col)
		col.add_child(T.label(content[0],18,fg))
		col.add_child(T.label(content[1],24,fg,true))
	var commands:=HFlowContainer.new()
	commands.add_theme_constant_override("h_separation",14)
	stack.add_child(commands)
	UI.button(commands,"返回开始屏",go_back,reduced).name="LaunchReturn"

static func pins(stack:VBoxContainer,all_ids:Array,details:Dictionary,pinned:Array,fg:Color,reduced:bool,toggled:Callable,home:Callable)->void:
	stack.add_child(T.label("选择要固定的磁贴。",22,fg,true))
	var flow:=HFlowContainer.new()
	stack.add_child(flow)
	for id in all_ids:
		var b:=CheckBox.new()
		b.text=str(details[id].label)
		b.button_pressed=pinned.has(id)
		b.custom_minimum_size=Vector2(156,36)
		b.toggled.connect(func(v):toggled.call(id,v))
		flow.add_child(b)
	UI.button(stack,"返回开始",home,reduced)

static func panorama(stack:VBoxContainer,reduced:bool)->void:
	var pan:=preload("res://addons/metro/metro_panorama.gd").new()
	pan.reduced_motion=reduced
	pan.wrap_enabled=true
	pan.mouse_pan_enabled=true
	stack.add_child(pan)
	pan.name="PanoramaView"
	pan.set_image(preload("res://addons/metro/art/land2.svg"))
	pan.add_section("市区",T.label("中央站",17,Color.WHITE))
	var connections:=HBoxContainer.new()
	connections.add_theme_constant_override("separation",16)
	for station in [["中央站","1 分钟"],["海东站","7 分钟"],["博物馆","12 分钟"],["港东站","17 分钟"]]:
		var block:=PanelContainer.new()
		block.custom_minimum_size.x=144
		block.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		block.add_theme_stylebox_override("panel",T.box(Color("#17343ce0")))
		connections.add_child(block)
		var caption:=VBoxContainer.new()
		block.add_child(caption)
		caption.add_child(T.label(station[1],25,Color.WHITE,true))
		caption.add_child(T.label(station[0],17,Color.WHITE))
	pan.add_section("换乘",connections,1.32)
	pan.add_section("港口",T.label("线路终点",17,Color.WHITE))
	var row:=HBoxContainer.new()
	stack.add_child(row)
	UI.button(row,"上一节",func():pan.step(-1),reduced).name="PanoramaPrevious"
	UI.button(row,"下一节",func():pan.step(1),reduced).name="PanoramaNext"
