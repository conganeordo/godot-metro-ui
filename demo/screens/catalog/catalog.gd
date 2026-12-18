extends VBoxContainer
const API=preload("res://addons/metro/metro.gd")
const Choice=preload("res://addons/metro/metro_choice.gd")
const Press=preload("res://addons/metro/metro_press.gd")
var picker:=Choice.new()
var preview:=Control.new()
var notes:=Label.new()
var tile: BaseButton
var day:=false
var reduce:=false
var phone:=false
var template_names:Array=[]
func build(light: bool, reduced: bool) -> void:
	day=light
	reduce=reduced
	add_theme_constant_override("separation",10)
	var row:=HFlowContainer.new()
	add_child(row)
	picker.custom_minimum_size.x=210
	picker.reduced_motion=reduce
	picker.name="TemplateChoice"
	picker.clip_text=true
	template_names=API.Templates.names()
	for i in template_names.size():picker.add_item("%02d  %s"%[i+1,_style_name(str(template_names[i]))])
	picker.item_selected.connect(show_index)
	row.add_child(picker)
	var next:=Button.new()
	next.name="NextTemplate"
	next.text="下一种样式"
	next.pressed.connect(func():show_index((picker.selected+1)%picker.item_count))
	row.add_child(next)
	Press.bind(next,func():return reduce)
	var flip:=Button.new()
	flip.name="FlipTemplate"
	flip.text="切换磁贴面"
	flip.pressed.connect(func(): if is_instance_valid(tile):tile.advance())
	row.add_child(flip)
	Press.bind(flip,func():return reduce)
	var mode:=CheckBox.new()
	mode.name="CatalogPhoneMotion"
	mode.text="手机式翻面"
	mode.toggled.connect(func(v):phone=v;show_index(picker.selected))
	row.add_child(mode)
	Press.bind(mode,func():return reduce)
	add_child(notes)
	add_child(preview)
	show_index(16)
func _style_name(key:String) -> String:
	var size_name:="宽磁贴" if key.begins_with("TileWide") else ("大磁贴" if key.contains("310x310") else ("小磁贴" if key.contains("71x71") else ("高磁贴" if key.begins_with("TileTall") else "中磁贴")))
	var layout:="图文"
	if key.contains("IconWithBadge"):layout="图标与角标"
	elif key.contains("Peek"):layout="翻面预览"
	elif key.contains("Collection"):layout="多图拼贴"
	elif key.contains("Block"):layout="数字"
	elif key.ends_with("Image"):layout="整幅图片"
	elif key.contains("Text") and not key.contains("Image"):layout="文字"
	return size_name+" · "+layout
func show_index(index:int) -> void:
	if index<0 or index>=picker.item_count:return
	picker.select(index)
	var key:=str(template_names[index])
	picker.tooltip_text=key
	if is_instance_valid(tile):
		preview.remove_child(tile)
		tile.queue_free()
	var images: Array=[]
	for i in 6:images.append("res://addons/metro/art/land%d.svg"%(i%3))
	if key.contains("IconWithBadge"):images[0]="res://addons/metro/art/mail.svg"
	var words: Array=["港口线","中央站","东岸","市博物馆","17","站","港口","19:40","普通","准点"]
	while words.size()<22:words.append("%d 号站台"%words.size())
	var data:=API.Templates.build(key,{"id":"preview","label":key,"texts":words,"images":images,"color":"#006f79","badge":"3","interval":4},phone)
	tile=API.Tile.new()
	tile.setup(data)
	tile.reduced_motion=reduce
	var dims: Array=data._base
	tile.size=Vector2(float(dims[0]),float(dims[1]))
	preview.custom_minimum_size=tile.size
	preview.add_child(tile)
	var parts: int=1 if not data.has("frames") else 2
	notes.text="样式 %02d / %02d   ·   %s   ·   %d 面"%[index+1,picker.item_count,str({"small":"小","medium":"中","wide":"宽","large":"大","tall":"高"}.get(data["size"],data["size"])),parts]
