extends RefCounted
const T=preload("res://addons/metro/metro_tokens.gd")
const Press=preload("res://addons/metro/metro_press.gd")
const DetailMap=preload("res://demo/screens/apps/route_diagram.gd")
const UI=preload("res://demo/shell/demo_ui.gd")
const Labels=preload("res://demo/screens/workshops/route_pages.gd")

class PageContext extends RefCounted:
	var fg:Color
	var muted:Color
	var day:bool
	var reduced:bool
	var title:String
	var open:Callable

	func _button(parent:Control,text:String,action:Callable)->Button:
		return UI.button(parent,text,action,reduced)

	func navigate(id:String)->void:
		open.call(id)

static func build(host:VBoxContainer,id:String,palette:Dictionary,title:String,navigate:Callable) -> void:
	var app:=PageContext.new()
	app.fg=palette.fg
	app.muted=palette.muted
	app.day=palette.day
	app.reduced=palette.reduced
	app.title=title
	app.open=navigate
	match id:
		"inbox":_mail(app,host)
		"calendar":_calendar(app,host)
		"photos","camera":_photos(app,host,id=="camera")
		"weather":_weather(app,host)
		"departures":_departures(app,host)
		"map","route":_map(app,host,id=="route")
		"music":_music(app,host)
		_:_label(host,app.title,24,app.fg)
static func _label(parent:Control,value:String,points:int,color:Color,light:=false) -> Label:
	var l:=T.label(value,points,color,light)
	l.autowrap_mode=TextServer.AUTOWRAP_OFF if parent is HFlowContainer else TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l
static func _column(parent:Control,spacing:=12) -> VBoxContainer:
	var v:=VBoxContainer.new()
	v.add_theme_constant_override("separation",spacing)
	parent.add_child(v)
	return v
static func _flow(parent:Control) -> HFlowContainer:
	var row:=HFlowContainer.new()
	row.add_theme_constant_override("h_separation",12)
	row.add_theme_constant_override("v_separation",12)
	parent.add_child(row)
	return row
static func _divider(parent:Control,color:Color) -> void:
	var line:=ColorRect.new()
	line.custom_minimum_size.y=1.
	line.color=color
	line.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(line)
static func _mail(app:PageContext,host:VBoxContainer) -> void:
	var section:=_column(host,2)
	_label(section,"收件箱   3 封未读",22,app.muted,true)
	var senders:=["林晓雨","交通调度台","城市博物馆"]
	var times:=["21:46","20:08","18:25"]
	for i in 3:
		var group:=_column(section,2)
		group.name="FoldBand_%d"%i
		_divider(group,Color(app.muted,.3))
		var row:Button=app._button(group,Labels.MAIL_SUBJECTS[i],func():app.navigate("letter_%d"%i))
		row.name="Letter_%d"%i
		row.alignment=HORIZONTAL_ALIGNMENT_LEFT
		row.custom_minimum_size.y=47
		row.add_theme_font_size_override("font_size",20)
		row.flat=true
		row.accessibility_name="%s，%s，%s"%[senders[i],Labels.MAIL_SUBJECTS[i],times[i]]
		_label(group,"%s   %s"%[senders[i],times[i]],14,app.muted)
static func _calendar(app:PageContext,host:VBoxContainer) -> void:
	var nav:=_flow(host)
	var selected:=[1]
	var list:=_column(host,13)
	var today:=T.label("",28,app.fg,true)
	today.name="CalendarDate"
	var schedule:=[["14:00  港口考察"],["09:00  去车站","14:30  交通展览","18:00  晚间班次"],["10:30  整理路线图","16:00  见面"]]
	var redraw:=func():
		today.text="12 月 %d 日"%(16+int(selected[0]))
		for n in list.get_children():
			list.remove_child(n)
			n.queue_free()
		for event in schedule[selected[0]]:
			_divider(list,Color(app.muted,.35))
			_label(list,event,20,app.fg)
		if not app.reduced:
			list.modulate.a=.35
			list.create_tween().tween_property(list,"modulate:a",1.,.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	app._button(nav,"前一天",func():selected[0]=posmod(selected[0]-1,schedule.size());redraw.call()).name="CalendarPrevious"
	nav.add_child(today)
	app._button(nav,"后一天",func():selected[0]=posmod(selected[0]+1,schedule.size());redraw.call()).name="CalendarNext"
	redraw.call()
static func _photos(app:PageContext,host:VBoxContainer,camera:bool) -> void:
	if camera:_label(host,"本地取景预览",22,app.muted)
	var gallery:=_flow(host)
	for i in 3:
		var card:=_column(gallery,3)
		var thumb:=Button.new()
		thumb.name="Photo_%d"%i
		thumb.icon=load("res://addons/metro/art/land%d.svg"%i)
		thumb.expand_icon=true
		thumb.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
		thumb.custom_minimum_size=Vector2(142,108)
		thumb.tooltip_text=Labels.PHOTO_TITLES[i]
		thumb.accessibility_name=thumb.tooltip_text
		thumb.pressed.connect(func():app.navigate("picture_%d"%i))
		card.add_child(thumb)
		Press.bind(thumb,func():return app.reduced)
		_label(card,Labels.PHOTO_TITLES[i],17,app.muted)
static func _weather(app:PageContext,host:VBoxContainer) -> void:
	var hero:=_flow(host)
	var degree:=_label(hero,"18°",69,app.fg,true)
	degree.custom_minimum_size.x=130
	var context:=_column(hero,3)
	context.custom_minimum_size.x=182.
	_label(context,"河岸 · 多云",23,app.fg)
	_label(context,"最高 19°   最低 9°",17,app.muted)
	var forecast:=_flow(host)
	for data in [["现在","18°","局部多云"],["傍晚","16°","有雾"],["夜间","9°","晴"]]:
		var cell:=_column(forecast,5)
		cell.custom_minimum_size.x=88
		_divider(cell,Color(app.muted,.55))
		_label(cell,data[0],15,app.muted)
		_label(cell,data[1],32,app.fg,true)
		_label(cell,data[2],15,app.muted)
static func _departures(app:PageContext,host:VBoxContainer) -> void:
	_label(host,"2 号站台",26,app.muted,true)
	for trip in [["3 分","中央站","北线"],["8 分","港东站","港口线"],["12 分","南城站","南线"]]:
		_divider(host,Color(app.muted,.35))
		var row:=_flow(host)
		var time:=_label(row,trip[0],28,app.fg,true)
		time.custom_minimum_size.x=90
		var dest:=_label(row,trip[1],21,app.fg)
		dest.custom_minimum_size.x=105
		_label(row,trip[2],17,app.muted)
static func _map(app:PageContext,host:VBoxContainer,journey:bool) -> void:
	var heading:=_label(host,"港口线" if journey else "城际线路",24,app.muted,true)
	var map:=DetailMap.new()
	map.ink=app.fg
	map.mid=app.muted
	map.theme_color=Color("#007585") if app.day else Color("#55bec8")
	map.reduced_motion=app.reduced
	map.journey=journey
	map.name="RouteDiagram"
	host.add_child(map)
	var row:=_flow(host)
	for i in 3:
		var name_:String=["中央站","河岸","港口"][i]
		app._button(row,name_,func():map.select(i);heading.text=name_).name="MapStation_%s"%i
static func _music(app:PageContext,host:VBoxContainer) -> void:
	var name_:=_label(host,"夜线电台",27,app.muted,true)
	var player:=AudioStreamPlayer.new()
	player.name="DemoAudio"
	host.add_child(player)
	player.volume_db=-15.
	var fmt:=_flow(host)
	var pause_btn:=Button.new()
	pause_btn.name="PauseAudio"
	pause_btn.text="暂停"
	pause_btn.disabled=true
	fmt.add_child(pause_btn)
	Press.bind(pause_btn,func():return app.reduced)
	pause_btn.pressed.connect(func():
		player.stream_paused=not player.stream_paused
		pause_btn.text="继续" if player.stream_paused else "暂停")
	var stop:Button=app._button(fmt,"停止",func():player.stop();name_.text="夜线电台")
	stop.name="StopAudio"
	stop.disabled=true
	var stopped:=func():
		stop.disabled=true
		pause_btn.disabled=true
		pause_btn.text="暂停"
		name_.text="夜线电台"
	player.finished.connect(stopped)
	for i in 3:
		var title:String=["末班车","河岸","港口之声"][i]
		var button:Button=app._button(host,"%02d     %s"%[i+1,title],func():
			player.stream= _phrase(i)
			player.stream_paused=false
			player.play()
			name_.text=title
			stop.disabled=false
			pause_btn.disabled=false
			pause_btn.text="暂停")
		button.name="Track_%d"%i
		button.alignment=HORIZONTAL_ALIGNMENT_LEFT
	stop.pressed.connect(stopped)
static func _phrase(i:int) -> AudioStreamWAV:
	var tunes:Array=[[55,58,62,65,62,58],[60,64,65,69,65,64],[57,60,64,67,64,60]]
	var hz:=22050
	var data:=PackedByteArray()
	data.resize(hz*2*tunes[i].size())
	for j in tunes[i].size():
		var note:float=440.*pow(2.,(float(tunes[i][j])-69.)/12.)
		for k in hz:
			var t:=float(k)/hz
			var env:=minf(t/.034,1.)*exp(-t*5.)*(1.-smoothstep(.84,1.,t))
			var x:=sin(TAU*t*note)*.78+sin(TAU*t*note*2.)*.18
			data.encode_s16((j*hz+k)*2,roundi(x*env*22500.))
	var sample:=AudioStreamWAV.new()
	sample.format=AudioStreamWAV.FORMAT_16_BITS
	sample.mix_rate=hz
	sample.data=data
	return sample


