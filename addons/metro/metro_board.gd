extends VBoxContainer
const Grid=preload("res://addons/metro/internal/grid_packing.gd")
const Tile = preload("res://addons/metro/metro_tile.gd")
const T = preload("res://addons/metro/metro_tokens.gd")
const SPANS = {"small":Vector2i(1,1),"medium":Vector2i(2,2),"wide":Vector2i(4,2),"large":Vector2i(4,4),"tall":Vector2i(2,4)}
signal activated(id: String)
signal selection_changed(ids: Array)
signal context_requested(id:String)
var context_on_hold:=false
var tiles: Dictionary={}
var selected_ids: Array=[]
var selection_mode := false
var reduced_motion := false
var live := true
func populate(groups: Array, cell := 75, gutter := 6, day := false) -> void:
	cancel_reorder()
	day_palette=day
	adaptive_cell=cell
	adaptive_gutter=gutter
	for c in get_children():
		if c==arrange:continue
		remove_child(c)
		c.queue_free()
	tiles.clear()
	selected_ids.clear()
	var wrap:=HFlowContainer.new()
	wrap.add_theme_constant_override("h_separation",34)
	wrap.add_theme_constant_override("v_separation",25)
	add_child(wrap)
	move_child(wrap,0)
	for data in groups:
		if not data is Dictionary: continue
		var col:=VBoxContainer.new()
		col.add_theme_constant_override("separation",12)
		wrap.add_child(col)
		col.add_child(T.label(str(data.get("title","")),21,Color("#324c54") if day else Color("#d3e6e7"),true))
		var page:=Control.new()
		page.set_meta("metro_group_id",str(data.get("id",wrap.get_child_count()-1)))
		col.add_child(page)
		var columns:=clampi(int(data.get("columns",4)),1,12)
		var occupied: Dictionary={}
		var bottom:=0
		for spec in data.get("tiles",[]):
			if not spec is Dictionary: continue
			if spec.has("template") and not spec.has("_ops"):
				spec=preload("res://addons/metro/metro_templates.gd").build(str(spec.template),spec,bool(spec.get("phone_peek",false)))
			var id:=str(spec.get("id",""))
			if id.is_empty() or tiles.has(id):
				push_warning("MetroBoard skips missing/duplicate id: "+id)
				continue
			var span: Vector2i=SPANS.get(spec.get("size","medium"),Vector2i(2,2))
			span.x=mini(span.x,columns)
			var packed:=Grid.place(occupied,span,columns)
			var at:=Vector2i(packed.x,packed.y)
			bottom=maxi(bottom,packed.y+packed.w)
			var b:=Tile.new()
			b.name="Tile_"+id.validate_node_name()
			b.setup(spec)
			b.reduced_motion=reduced_motion
			b.context_on_hold=context_on_hold
			b.context_requested.connect(func(key:String):context_requested.emit(key))
			b.selection_mode=selection_mode
			b.live=live
			b.position=Vector2(at*(cell+gutter))
			b.size=Vector2(span*(cell+gutter)-Vector2i(gutter,gutter))
			b.set_meta("metro_grid",packed)
			page.add_child(b)
			tiles[id]=b
			b.activated.connect(func(key: String): activated.emit(key))
			b.selection_changed.connect(_select)
			b.reorder_enabled=is_instance_valid(arrange)
			b.reorder_cross=cross_group_reorder
			b.accessibility_description=reorder_help if arrange else ""

			b.reorder_key.connect(func(key:String,delta:int):nudge_tile(key,delta))
			b.reorder_group_key.connect(func(key:String,delta:int):nudge_group(key,delta))
		page.set_meta("metro_capacity",Vector2i(columns,bottom))
		page.custom_minimum_size=Vector2(columns*(cell+gutter)-gutter,_minimum_height(bottom))
		if is_instance_valid(arrange):_update_reorder_semantics(page)
var adaptive_cell:=0
var adaptive_gutter:=8
var reorder_motion:Dictionary={}
func relayout(cell:int,gutter:=8) -> void:
	if (adaptive_cell==cell and adaptive_gutter==gutter) or get_child_count()==0:return
	cancel_reorder()
	adaptive_cell=cell
	adaptive_gutter=gutter
	for value in reorder_motion.values():
		if value:value.kill()
	reorder_motion.clear()
	for col in get_child(0).get_children():
		var slot:Control=col.get_child(1)
		var extent:Vector2i=slot.get_meta("metro_capacity")
		slot.custom_minimum_size=Vector2(extent.x*(cell+gutter)-gutter,_minimum_height(extent.y))
		for tile in slot.get_children():
			if not tile.has_meta("metro_grid"):continue
			var grid:Vector4i=tile.get_meta("metro_grid")
			tile.position=Vector2(grid.x,grid.y)*(cell+gutter)
			tile.size=Vector2(grid.z,grid.w)*(cell+gutter)-Vector2.ONE*gutter
var arrange:Node
var day_palette:=false
var reorder_help:=""
var reorder_blocked:Callable
signal order_changed(id:String,order:Array)
signal group_changed(id:String,previous:String,destination:String,order:Array)
var cross_group_reorder:=false
func configure_reorder(enabled:bool,help:="",blocked:=Callable(),cross_group:=false) -> void:
	cross_group_reorder=enabled and cross_group
	reorder_help=help
	reorder_blocked=blocked
	if enabled and not is_instance_valid(arrange):
		arrange=preload("res://addons/metro/metro_board_reorder.gd").new()
		arrange.board=self
		add_child(arrange)
	if not enabled and is_instance_valid(arrange):
		arrange.cancel()
		remove_child(arrange)
		arrange.queue_free()
		arrange=null
	for tile in tiles.values():
		tile.reorder_enabled=enabled
		tile.reorder_cross=cross_group_reorder
		tile.accessibility_description=""
	if enabled and get_child_count()>0 and get_child(0) is HFlowContainer:
		for slot in visual_groups():
			var extent:Vector2i=slot.get_meta("metro_capacity")
			slot.custom_minimum_size.y=_minimum_height(extent.y)
			_update_reorder_semantics(slot)
func _update_reorder_semantics(group:Control) -> void:
	var siblings:=_group_tiles(group)
	for i in siblings.size():
		var tile:Control=siblings[i]
		tile.accessibility_description="%s %d / %d"%[reorder_help,i+1,siblings.size()]
func pointer_blocked() -> bool:
	return reorder_blocked.is_valid() and reorder_blocked.call()
func modifiers_block_reorder() -> bool:
	return selection_mode or pointer_blocked()
func cancel_reorder() -> bool:
	return is_instance_valid(arrange) and arrange.cancel()
func scroll_host() -> ScrollContainer:
	var parent:=get_parent()
	while is_instance_valid(parent):
		if parent is ScrollContainer:return parent
		parent=parent.get_parent()
	return null
func tile_contains(tile:Control,point:Vector2) -> bool:
	if not tile.is_visible_in_tree() or not tile.get_global_rect().has_point(point):return false
	var ancestor:=tile.get_parent()
	while ancestor is Control:
		if ancestor.clip_contents and not ancestor.get_global_rect().has_point(point):return false
		ancestor=ancestor.get_parent()
	return true
func group_order(id:String) -> Array:
	if not tiles.has(id):return []
	return order_for(tiles[id].get_parent())
func order_for(group:Control) -> Array:
	return _group_tiles(group).map(func(tile):return str(tile.model.id))
func _minimum_height(rows:int) -> float:
	return maxf(float(adaptive_cell) if cross_group_reorder else 0.,float(rows*(adaptive_cell+adaptive_gutter)-adaptive_gutter))
func visual_groups() -> Array:
	if get_child_count()==0 or not get_child(0) is HFlowContainer:return []
	return Array(get_child(0).get_children()).map(func(column):return column.get_child(1))
func _group_tiles(group:Control) -> Array:
	return Array(group.get_children()).filter(func(tile):return tile.has_meta("metro_grid"))
func nudge_tile(id:String,delta:int) -> bool:
	if modifiers_block_reorder():return false
	var order:=group_order(id)
	var source:=order.find(id)
	var destination:=source+delta
	if source<0 or destination<0 or destination>=order.size():return false
	order.remove_at(source)
	order.insert(destination,id)
	return commit_order(id,order)
func commit_order(id:String,order:Array) -> bool:
	if not order.has(id) or group_order(id)==order:return false
	if not reorder_group(order):return false
	order_changed.emit(id,order.duplicate())
	return true
func grid_position(grid:Vector4i) -> Vector2:
	return Vector2(grid.x,grid.y)*float(adaptive_cell+adaptive_gutter)
func plan_order(ids:Array,group:Control=null,moving_id:="") -> Dictionary:
	if not is_instance_valid(group):
		if ids.is_empty() or not tiles.has(ids[0]):return {}
		group=tiles[ids[0]].get_parent()
	var expected:=order_for(group)
	if not moving_id.is_empty():
		expected.erase(moving_id)
		if ids.has(moving_id):expected.append(moving_id)
	if expected.size()!=ids.size():return {}
	var ext:Vector2i=group.get_meta("metro_capacity")
	var occupied:Dictionary={}
	var planned:Dictionary={}
	var bottom:=0
	for id in ids:
		var tile:Control=tiles.get(id)
		if not is_instance_valid(tile) or not expected.has(id) or (tile.get_parent()!=group and id!=moving_id) or planned.has(id):return {}
		var grid:Vector4i=tile.get_meta("metro_grid")
		var span:=Vector2i(grid.z,grid.w)
		if span.x>ext.x:return {}
		var packed:=Grid.place(occupied,span,ext.x)
		planned[id]=packed
		bottom=maxi(bottom,packed.y+packed.w)
	return {"group":group,"extent":Vector2i(ext.x,bottom),"tiles":planned}
func _stop_movement(id:String) -> void:
	if reorder_motion.has(id):
		reorder_motion[id].kill()
		reorder_motion.erase(id)
func _place(id:String,target:Vector2) -> void:
	var tile:Control=tiles[id]
	_stop_movement(id)
	if reduced_motion:tile.position=target
	elif not tile.position.is_equal_approx(target):
		var movement:=tile.create_tween()
		reorder_motion[id]=movement
		movement.tween_property(tile,"position",target,.20).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		movement.finished.connect(func():reorder_motion.erase(id))
func preview_order(ids:Array,skip:String,group:Control=null) -> void:
	var plan:=plan_order(ids,group,skip)
	if plan.is_empty():return
	for id in ids:
		if id!=skip:_place(id,grid_position(plan.tiles[id]))
## Apply a full permutation atomically, retaining live controls, focus and faces.
## Returns false for an invalid sequence; no changes are made to valid members.
func reorder_group(ids:Array) -> bool:
	var plan:=plan_order(ids)
	if plan.is_empty():return false
	_apply_plan(plan,ids)
	return true
func _apply_plan(plan:Dictionary,ids:Array) -> void:
	var group:Control=plan.group
	for i in ids.size():
		var id:String=ids[i]
		var tile:Control=tiles[id]
		var grid:Vector4i=plan.tiles[id]
		tile.set_meta("metro_grid",grid)
		group.move_child(tile,i)
		_place(id,grid_position(grid))
	group.set_meta("metro_capacity",plan.extent)
	group.custom_minimum_size.y=_minimum_height(plan.extent.y)
	if is_instance_valid(arrange):_update_reorder_semantics(group)
func reset_preview(group:Control) -> void:
	var members:=order_for(group)
	_apply_plan(plan_order(members,group),members)
func nudge_group(id:String,direction:int) -> bool:
	if not cross_group_reorder or modifiers_block_reorder() or not tiles.has(id):return false
	var groups:=visual_groups()
	var dest:=groups.find(tiles[id].get_parent())+direction
	if dest<0 or dest>=groups.size():return false
	var order:=order_for(groups[dest])
	order.append(id)
	return transfer(id,groups[dest],order)
func transfer(id:String,destination:Control,new_order:Array) -> bool:
	if not cross_group_reorder or not tiles.has(id) or not new_order.has(id) or not visual_groups().has(destination):return false
	var tile:Control=tiles[id]
	var source:Control=tile.get_parent()
	if source==destination:return false
	var remaining:=order_for(source)
	remaining.erase(id)
	var leaving:=plan_order(remaining,source,id)
	var entering:=plan_order(new_order,destination,id)
	if leaving.is_empty() or entering.is_empty():return false
	var focus:=tile.has_focus()
	_stop_movement(id)
	tile.reparent(destination,true)
	_apply_plan(leaving,remaining)
	_apply_plan(entering,new_order)
	if focus:tile.grab_focus()
	group_changed.emit(id,str(source.get_meta("metro_group_id")),str(destination.get_meta("metro_group_id")),new_order.duplicate())
	return true
func welcome() -> void:
	if reduced_motion:return
	var n:=0
	for b in tiles.values():
		var dest: Vector2=b.position
		b.position.x+=42.
		b.modulate.a=0.
		var tw:Tween=b.create_tween()
		tw.tween_interval(minf(n*.016,.16))
		tw.tween_property(b,"position",dest,.29).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(b,"modulate:a",1.,.20)
		n+=1
func _select(id: String, yes: bool) -> void:
	if yes and not selected_ids.has(id): selected_ids.append(id)
	if not yes: selected_ids.erase(id)
	selection_changed.emit(selected_ids.duplicate())
func clear_selection() -> void:
	for b in tiles.values(): b.set_selected(false)
	selected_ids.clear()
	selection_changed.emit([])
func configure(selecting: bool, animate: bool, reduce: bool) -> void:
	if selecting or reduce!=reduced_motion:cancel_reorder()
	selection_mode=selecting
	live=animate
	reduced_motion=reduce
	for b in tiles.values():
		b.selection_mode=selecting
		b.live=animate
		b.reduced_motion=reduce
func update_tile(id: String, patch: Dictionary) -> bool:
	if not tiles.has(id): return false
	var b=tiles[id]
	var data: Dictionary=b.model.duplicate(true)
	data.merge(patch,true)
	data.id=id
	b.setup(data)
	return true


