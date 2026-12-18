extends Control
const T = preload("res://addons/metro/metro_tokens.gd")
const Templates=preload("res://addons/metro/metro_templates.gd")
var legacy_images: Array=[]
var spec: Dictionary
var pic: Texture2D
var glyph: Texture2D
func configure(d: Dictionary) -> void:
	spec = d
	legacy_images=Templates.textures(d) if d.get("kind","")=="legacy" else []
	mouse_filter = MOUSE_FILTER_IGNORE
	var ic=d.get("icon","")
	if ic is Texture2D: glyph=ic
	elif str(ic).begins_with("res://") and ResourceLoader.exists(str(ic)): glyph=load(str(ic)) as Texture2D
	else: glyph=T.icon(str(ic))
	var p: String = str(d.get("image",""))
	pic = load(p) as Texture2D if p.begins_with("res://") and ResourceLoader.exists(p) else null
	queue_redraw()
func words(s: String, x: float, baseline: float, fs: int, col := Color.WHITE, light := false, span := -1.0) -> void:
	var font:Font=T.for_text(s,light)
	var maxw := maxf(0.,size.x-x-12.) if span < 0 else span
	draw_string(font,Vector2(x,baseline),T.fit_text(s,font,fs,maxw),HORIZONTAL_ALIGNMENT_LEFT,-1,fs,col)
func _draw() -> void:
	if spec.is_empty(): return
	var sz := size
	var bg := Color.from_string(str(spec.get("color","#007d82")),T.ACCENT)
	draw_rect(Rect2(Vector2.ZERO,sz),bg)
	if spec.get("kind","")=="legacy":
		Templates.paint(self,spec,legacy_images)
		return
	var fg:=Color.from_string(str(spec.get("foreground","#ffffff")),Color.WHITE)
	if pic:fg=Color.WHITE
	var typ: String = str(spec.get("kind","icon"))
	var tiny := minf(sz.x,sz.y)<98.
	var pad := 10. if tiny else 15.
	if pic:
		var tex_size := pic.get_size()
		var scale_factor := maxf(sz.x/tex_size.x,sz.y/tex_size.y)
		var crop := sz/scale_factor
		draw_texture_rect_region(pic,Rect2(Vector2.ZERO,sz),Rect2((tex_size-crop)*0.5,crop))
		draw_rect(Rect2(0,sz.y-54.,sz.x,54.),Color(0.03,0.09,0.13,.78))
	if typ in ["icon","badge","iconic"] and glyph:
		var side := minf(sz.x,sz.y)*(.42 if tiny else .34)
		var offset := Vector2((sz.x-side)*.5,(sz.y-side)*.5-(2. if tiny else 6.))
		draw_texture_rect(glyph,Rect2(offset,Vector2.ONE*side),false,fg)
	var kicker := str(spec.get("eyebrow",""))
	if not kicker.is_empty() and not tiny:
		words(kicker,pad,25,12,fg)
	var large := str(spec.get("value",""))
	if not large.is_empty():
		words(large,pad,sz.y*.62,roundi(minf(sz.y*.43,68.)),fg,true)
	if typ=="list":
		var rows: Array = spec.get("rows",[])
		for i in mini(3,rows.size()):
			var line_y:=minf(48.,sz.y*.42)+i*minf(22.,sz.y*.17)
			if line_y<sz.y-23.:words(str(rows[i]),pad,line_y,clampi(roundi(sz.y*.145),13,16),fg)
	if typ=="route":
		var y := sz.y*.56
		draw_line(Vector2(pad,y),Vector2(sz.x-pad,y),fg,2,true)
		for n in 6:
			var pos := Vector2(lerpf(pad,sz.x-pad,n/5.),y)
			draw_circle(pos,5.,bg,true,-1,true)
			draw_arc(pos,5.,0,TAU,20,fg,2,true)
	if typ=="badge" and spec.has("badge"):
		words(str(spec.badge),sz.x-49,30,23,fg,true,44)
	if not tiny or spec.get("small_label",false):
		var caption := str(spec.get("label",""))
		var subtitle := str(spec.get("subtitle",""))
		if not subtitle.is_empty() and sz.y>=132:
			words(caption,pad,sz.y-31,22,fg,true)
			words(subtitle,pad,sz.y-11,13,fg)
		else:
			words(caption,pad,sz.y-12,16,fg)
