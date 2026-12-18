extends RefCounted
const Data=preload("res://addons/metro/template_data.gd")
const T=preload("res://addons/metro/metro_tokens.gd")
static func names() -> Array:
	return Data.LAYOUTS.keys()
static func resolve(name_: String) -> String:
	if Data.LAYOUTS.has(name_):return name_
	var alias:=name_.replace("TileSquare150x150","TileSquare").replace("TileWide310x150","TileWide")
	return alias if Data.LAYOUTS.has(alias) else ""
static func build(template: String, payload: Dictionary, phone_peek := false) -> Dictionary:
	var key:=resolve(template)
	if key.is_empty():
		push_warning("Unknown Metro template: "+template)
		return {}
	var defs: Array=Data.LAYOUTS[key]
	var w:int=defs[0]
	var h:int=defs[1]
	var size_name: String="small" if w==71 else ("tall" if w==150 and h==310 else ("medium" if w==150 else ("wide" if h==150 else "large")))
	var d:=payload.duplicate(true)
	d["size"]=size_name
	d["kind"]="legacy"
	d["template"]=key
	d["_base"]=[w,h]
	d["_ops"]=defs[2]
	if not defs[3].is_empty():
		d["animation"]="flip" if phone_peek else "peek"
		d["frames"]=[{"_ops":defs[3]}]
	return d
static func textures(spec: Dictionary) -> Array:
	var out: Array=[]
	for p in spec.get("images",[]):
		if p is Texture2D:out.append(p)
		elif str(p).begins_with("res://") and ResourceLoader.exists(str(p)):out.append(load(str(p)))
		else:out.append(null)
	return out
static func paint(c: Control,d: Dictionary,images: Array) -> void:
	var base: Array=d["_base"]
	var sx:=c.size.x/float(base[0])
	var sy:=c.size.y/float(base[1])
	var col:=Color.from_string(str(d.get("foreground","#ffffff")),Color.WHITE)
	var words: Array=d.get("texts",[])
	var scale_xy:=Vector2(sx,sy)
	for op in d["_ops"]:
		var typ: String=op[0]
		var n:int=op[1]
		var pos:=Vector2(float(op[2]),float(op[3]))*scale_xy
		if typ=="shade":
			c.draw_rect(Rect2(pos,Vector2(float(op[4]),float(op[5]))*scale_xy),Color(0,0,0,.70))
		elif typ in ["image","icon"]:
			if n>=images.size() or images[n]==null:continue
			var tex: Texture2D=images[n]
			var box:=Vector2(float(op[4]),float(op[5]))*scale_xy
			var tex_size:=tex.get_size()
			if typ=="icon":
				var ratio:=minf(box.x/tex_size.x,box.y/tex_size.y)
				c.draw_texture_rect(tex,Rect2(pos+(box-tex_size*ratio)*.5,tex_size*ratio),false)
			else:
				var factor:=maxf(box.x/tex_size.x,box.y/tex_size.y)
				var crop:=box/factor
				c.draw_texture_rect_region(tex,Rect2(pos,box),Rect2((tex_size-crop)*.5,crop))
		else:
			var phrase:=str(d.get("badge","")) if typ=="badge" else (str(words[n]) if n<words.size() else "")
			var source_size:=int(op[5])
			var fs:=maxi(1,roundi(source_size*sy))
			var font:Font=T.LIGHT if source_size>=21 else T.REGULAR
			var origin:=pos.round()+Vector2(0,roundf(font.get_ascent(fs)))
			if int(op[6])==1:c.draw_string(font,origin,phrase,HORIZONTAL_ALIGNMENT_LEFT,float(op[4])*sx,fs,col)
			else:c.draw_multiline_string(font,origin,phrase,HORIZONTAL_ALIGNMENT_LEFT,float(op[4])*sx,fs,int(op[6]),col,TextServer.BREAK_MANDATORY|TextServer.BREAK_WORD_BOUND|TextServer.BREAK_ADAPTIVE)
