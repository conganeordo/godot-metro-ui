extends RefCounted
## Builds a desktop Start from a dataset and event callbacks. No scene singleton.
const T=preload("res://addons/metro/metro_tokens.gd")
const Board=preload("res://addons/metro/metro_board.gd")
const Grid=preload("res://addons/metro/internal/grid_packing.gd")

static func compose(stack:VBoxContainer,groups_source:Array,details:Dictionary,pinned:Array,
		bucket:Callable,view:Dictionary,actions:Dictionary)->Dictionary:
	var choosing:bool=view.choosing
	var live:bool=view.live
	var reduced:bool=view.reduced
	var day:bool=view.day
	var muted:Color=view.muted
	var window_width:float=view.width
	var board:=Board.new()
	var groups: Array=groups_source.duplicate(true)
	for i in groups.size():
		groups[i].id=str(i)
		groups[i].tiles=[]
	for id in pinned:
		var key:=str(bucket.call(id)).to_int()
		var data:Dictionary=details[id].duplicate(true)
		# In compact Android Full, medium tiles can drop below the Face
		# default caption cutoff. Keep app names; truly small tiles stay iconic.
		if view.get("keep_labels",false) and data.get("size","medium")!="small":data["small_label"]=true
		groups[key].tiles.append(data)
	if pinned.is_empty():groups.clear()
	stack.add_child(board)
	board.configure(choosing,live,reduced)
	board.context_on_hold=true
	var cell:=clampi(floori((maxf(window_width,320.)-62.-27.)/4.),43,68)
	board.populate(groups,cell,8,day)
	board.activated.connect(func(id:String):actions["launch"].call(id))
	board.selection_changed.connect(actions["selected"])
	board.context_requested.connect(actions["context"])
	board.configure_reorder(true,"滑动滚屏。按住后拖动换位置。Alt 加左右键在组内移动，Alt 加上下键换组。",actions["blocked"],true)
	board.order_changed.connect(actions["order"])
	board.group_changed.connect(actions["group"])
	var line:=HFlowContainer.new()
	line.add_theme_constant_override("h_separation",18)
	stack.add_child(line)
	var hint:=T.label("",15,muted)
	line.add_child(hint)
	hint.visible=choosing or pinned.is_empty()
	var unpin:=Button.new()
	unpin.name="Unpin"
	unpin.text="取消固定"
	unpin.visible=false
	unpin.pressed.connect(actions["unpin"])
	line.add_child(unpin)
	if pinned.is_empty(): hint.text="还没有固定磁贴"
	return {"board":board,"hint":hint}

static func flow(board:Control,scroll:ScrollContainer,single_row:bool)->void:
	# Keep the board/group/reorder scene topology intact. Only the width offered
	# to HFlow changes, so existing group packing and hit tests remain valid.
	var strip:=board.get_child(0) as HFlowContainer
	if not board.has_meta("android_strip_layout") or board.get_meta("android_strip_layout")!=single_row:
		board.set_meta("android_strip_layout",single_row)
		board.cancel_reorder()
		for col in strip.get_children():_pack_strip_group(board,col.get_child(1),single_row)
	var width:=0.
	var spacing:=strip.get_theme_constant("h_separation")
	if single_row:
		for col in strip.get_children():
			var caption:Control=col.get_child(0)
			var slot:Control=col.get_child(1)
			if width>0.:width+=spacing
			width+=maxf(slot.custom_minimum_size.x,caption.get_combined_minimum_size().x)
	strip.custom_minimum_size.x=width+1. if single_row and width>0. else 0.
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_SHOW_NEVER if single_row else ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus=single_row
	if not single_row:scroll.scroll_horizontal=0

static func _pack_strip_group(board:Control,slot:Control,single_row:bool)->void:
	var original:int=int(slot.get_meta("natural_columns",slot.get_meta("metro_capacity").x))
	slot.set_meta("natural_columns",original)
	var children:=slot.get_children()
	var shape:Array[Vector4i]=[]
	var columns:=original
	var rows:=0
	for count in range(original,(12 if single_row else original)+1):
		shape.clear()
		rows=0
		var used:Dictionary={}
		for tile in children:
			var wanted:Vector2i=Board.SPANS.get(tile.model.get("size","medium"),Vector2i(2,2))
			wanted.x=mini(wanted.x,count)
			var placed:=Grid.place(used,wanted,count)
			shape.append(placed)
			rows=maxi(rows,placed.y+placed.w)
		columns=count
		if rows<=4:break
	var cell:int=board.adaptive_cell
	var gap:int=board.adaptive_gutter
	slot.set_meta("metro_capacity",Vector2i(columns,rows))
	slot.custom_minimum_size=Vector2(columns*(cell+gap)-gap,maxf(cell,rows*(cell+gap)-gap))
	for i in children.size():
		var tile:Control=children[i]
		var rc:=shape[i]
		tile.set_meta("metro_grid",rc)
		tile.position=Vector2(rc.x,rc.y)*(cell+gap)
		tile.size=Vector2(rc.z,rc.w)*(cell+gap)-Vector2.ONE*gap
