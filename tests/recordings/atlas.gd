extends RefCounted
const API=preload("res://addons/metro/metro.gd")
# Mounted inside the real main scene during --metro-capture; no desktop pixels are read.
static func run(root: Control) -> void:
	var layer:=ColorRect.new()
	layer.color=Color("#102b38")
	root.add_child(layer)
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var names:=API.Templates.names()
	var metrics: Array=[]
	for batch in 8:
		for c in layer.get_children():
			layer.remove_child(c)
			c.queue_free()
		var heading:=API.Tokens.label("Tile index    /    %02d—%02d"%[batch*10,batch*10+9],32,Color.WHITE,true)
		heading.position=Vector2(24,12)
		layer.add_child(heading)
		var tiles: Array=[]
		for j in 10:
			var idx:=batch*10+j
			var key: String=names[idx]
			var images: Array=[]
			for k in 6: images.append("res://addons/metro/art/land%d.svg"%(k%3))
			if key.contains("IconWithBadge"):images[0]="res://addons/metro/art/mail.svg"
			var texts: Array=["17","Harbor","East bank","Station","08","stops","Local","On time","Line 04","Central"]
			while texts.size()<22:texts.append("Stop %d"%texts.size())
			var d:=API.Templates.build(key,{"id":str(idx),"label":key,"texts":texts,"images":images,"color":"#086d77","badge":"4"})
			var dims: Array=d._base
			var factor:=minf(200./float(dims[0]),235./float(dims[1]))
			var tile:=API.Tile.new()
			tile.setup(d)
			tile.live=false
			tile.reduced_motion=true
			tile.size=Vector2(dims[0],dims[1])*factor
			var p:=Vector2(22+(j%5)*221,73+floori(j/5.)*310)
			tile.position=p
			layer.add_child(tile)
			tiles.append(tile)
			var label:=API.Tokens.label("%02d  /  %s"%[idx,key.trim_prefix("Tile").replace("Square310x310","Large").replace("Wide310x150","Wide")],12,Color.WHITE)
			label.position=p+Vector2(0,243)
			label.custom_minimum_size.x=209
			label.size.x=209
			label.autowrap_mode=TextServer.AUTOWRAP_ARBITRARY
			layer.add_child(label)
		await RenderingServer.frame_post_draw
		var img:=root.get_viewport().get_texture().get_image()
		var result:=img.save_png(ProjectSettings.globalize_path("res://validation/catalog-%02d-front.png"%batch))
		if result!=OK:push_error("Atlas front save failed")
		var has_back:=false
		for tile in tiles:
			if tile.frames.size()>1:
				tile.advance()
				has_back=true
		if has_back:
			await root.get_tree().process_frame
			await RenderingServer.frame_post_draw
			result=root.get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://validation/catalog-%02d-back.png"%batch))
			if result!=OK:push_error("Atlas back save failed")
		metrics.append({"start":batch*10,"count":tiles.size(),"backs":has_back})
	print("METRO_ATLAS ",JSON.stringify(metrics))
	layer.queue_free()
