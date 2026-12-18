extends Node
const TouchMotion=preload("res://addons/metro/internal/touch_scroll.gd")
var inertia:=TouchMotion.new()
var touch_bars:Array[Range]=[]
var gliding:=false
var stop_tap:=false
## Optional same-group direct manipulation. The board owns committed grid data;
## this controller previews with the original live controls and commits once.
var board:Control
var candidate:Control
var slot:Control
var destination:Control
var previous_destination:Control
var scroll:ScrollContainer
var overlay:Panel
var original:Array=[]
var proposed:Array=[]
var previous_preview:Array=[]
var active:=false
var valid_drop:=false
var origin:=Vector2.ZERO
var pointer:=Vector2.ZERO
var grip:=Vector2.ZERO
var finger:=-1
var elapsed:=0.
var previous_z:=0
# A single physical pointer owns the gesture from down to up. An emulated
# second event must never give BaseButton or ScrollContainer another click.
var tracking:=false
var armed:=false
var panning:=false
var pan_axis:=-1
var pan_value:=0.
var down_rect:=Rect2()
var from_gap:=false
var scrolling:=0.
const DISTANCE:=8.
const HOLD_SECONDS:=.48

func _ready() -> void:
	get_window().focus_exited.connect(cancel)
	get_window().mouse_exited.connect(func():
		if tracking and finger<0:cancel())
	board.visibility_changed.connect(func():
		if not board.is_visible_in_tree():cancel())

func _arm(tile:Control,point:Vector2,index:int) -> void:
	stop_tap=gliding
	_stop_glide()
	tracking=true
	candidate=tile
	from_gap=tile==null
	slot=tile.get_parent() if tile else null
	down_rect=tile.get_global_rect() if tile else Rect2()
	origin=point
	pointer=point
	finger=index
	elapsed=0.
	scroll=board.scroll_host()
	# BaseButton keeps keyboard/accessibility semantics, but this physical
	# down/up pair is handled here, without forwarding an emulated twin.
	if tile:tile.begin_pointer_action(tile.get_global_transform().affine_inverse()*point)

func _allowed(tile:Control) -> bool:
	return is_instance_valid(tile) and not tile.disabled and board.is_visible_in_tree() and not board.modifiers_block_reorder() and (board.cross_group_reorder and board.visual_groups().size()>1 or board.group_order(str(tile.model.id)).size()>1)

func _at(point:Vector2) -> Control:
	if board.pointer_blocked():return null
	for tile in board.tiles.values():
		if is_instance_valid(tile) and not tile.disabled and board.tile_contains(tile,point):return tile
	return null

func _pan_gap(point:Vector2) -> bool:
	# Treat narrow spaces between tiles like the board, but don't capture the
	# native scrollbar or app chrome from outside the board's clipped area.
	if board.pointer_blocked() or not board.tile_contains(board,point):return false
	var host:ScrollContainer=board.scroll_host()
	if not is_instance_valid(host):return false
	for bar in [host.get_h_scroll_bar(),host.get_v_scroll_bar()]:
		if bar.visible and bar.get_global_rect().has_point(point):return false
	return true

func _take() -> void:
	get_viewport().set_input_as_handled()

func _input(e:InputEvent) -> void:
	if not board.is_visible_in_tree():return
	if e.is_action_pressed("ui_cancel") and not e.is_echo() and cancel():
		_take()
		# A SubViewportContainer can dispatch into the board before the
		# Window's own Back handler. Consume this SAME Escape at both levels.
		get_window().set_input_as_handled()
		return
	if e is InputEventScreenTouch or e is InputEventScreenDrag or e is InputEventMouseMotion or (e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT):
		var mouse:=e is InputEventMouseMotion or e is InputEventMouseButton
		var down:=e is InputEventMouseButton or e is InputEventScreenTouch
		if e.device==InputEvent.DEVICE_ID_EMULATION:
			# Ghost presses/releases for the paired physical mouse/touch are
			# ignored over the board; ordinary widgets elsewhere keep emulation.
			if tracking or (down and (_at(e.position)!=null or _pan_gap(e.position))):_take()
			return
		if not tracking:
			if not down or not e.pressed or e.canceled:return
			var hit:=_at(e.position)
			if hit==null and not _pan_gap(e.position):return
			_arm(hit,e.position,-1 if mouse else e.index)
			_take()
			return
		if mouse!=(finger<0) or (not mouse and e.index!=finger):
			# A second finger or another device can't commit/click this gesture.
			_take()
			return
		# A reduced-motion click can replace the scene synchronously from
		# _release(). Consume the event while this viewport is still attached.
		_take()
		if down:
			if e.canceled:cancel()
			elif not e.pressed:_release(e.position)
		else:_move_pointer(e.position)

func _move_pointer(point:Vector2) -> void:
	var step:=point-pointer
	pointer=point
	if not tracking:return
	if active:
		_position_drag()
		return
	var offset:=pointer-origin
	var mobile:=finger>=0 and board.has_meta("android_touch")
	var touch_axis:=TouchMotion.axis_for(offset) if mobile else -1
	if not panning and (touch_axis>=0 if mobile else offset.length()>DISTANCE):
		if armed and _allowed(candidate):
			_lift()
			_position_drag()
			return
		panning=true
		if is_instance_valid(candidate):candidate.cancel_pointer_action()
		if mobile:
			pan_axis=touch_axis
			touch_bars=TouchMotion.chain(board,null,pan_axis)
			inertia.measure(0.)
			return
		if is_instance_valid(scroll):
			# Lock to the dominant direction; an unavailable axis stays
			# inert rather than borrowing the perpendicular component.
			var axis:=0 if absf(offset.x)>absf(offset.y) else 1
			var mode:=scroll.horizontal_scroll_mode if axis==0 else scroll.vertical_scroll_mode
			var bar:=scroll.get_h_scroll_bar() if axis==0 else scroll.get_v_scroll_bar()
			if mode!=ScrollContainer.SCROLL_MODE_DISABLED and bar.max_value-bar.page>bar.min_value+.5:
				pan_axis=axis
				pan_value=float(scroll.scroll_horizontal if axis==0 else scroll.scroll_vertical)
	if mobile and pan_axis>=0:
		var moved:float=-step[pan_axis]
		if absf(moved)>.05:
			TouchMotion.move(touch_bars,moved)
			inertia.measure(moved)
		return
	if pan_axis>=0 and is_instance_valid(scroll):
		if pan_axis==0:scroll.scroll_horizontal=roundi(pan_value-offset.x)
		else:scroll.scroll_vertical=roundi(pan_value-offset.y)

func _process(dt:float) -> void:
	if not tracking:
		if gliding and (not board.is_visible_in_tree() or board.pointer_blocked() or not inertia.glide(touch_bars,dt)):_stop_glide()
		return
	if (not from_gap and (not is_instance_valid(candidate) or not candidate.is_visible_in_tree())) or board.pointer_blocked():
		cancel()
		return
	elapsed+=dt
	if not active:
		if not from_gap and not panning and not armed and elapsed>=HOLD_SECONDS:
			armed=true
			if _allowed(candidate):candidate.arm_pointer_reorder(true)
		return
	if not is_instance_valid(scroll):return
	var view:=scroll.get_global_rect()
	if pointer.x<view.position.x or pointer.x>view.end.x:return
	if finger>=0 and board.has_meta("android_touch") and scroll.horizontal_scroll_mode!=ScrollContainer.SCROLL_MODE_DISABLED:
		var edge:=38.
		var force:=clampf((pointer.x-(view.end.x-edge))/edge,0.,1.)-clampf(((view.position.x+edge)-pointer.x)/edge,0.,1.)
		if absf(force)>.01:
			TouchMotion.move(TouchMotion.chain(board,null,0),force*330.*dt)
			_position_drag()
	var start:=view.position.y+37.
	var end:=view.end.y-37.
	var speed:=0.
	if pointer.y<start and pointer.y>=view.position.y-4.:speed=-240.*clampf((start-pointer.y)/37.,0.,1.)
	if pointer.y>end and pointer.y<=view.end.y+4.:speed=240.*clampf((pointer.y-end)/37.,0.,1.)
	if is_zero_approx(speed):
		scrolling=0.
		return
	scrolling+=speed*dt
	var pixels:=int(scrolling)
	if pixels==0:return
	scrolling-=pixels
	scroll.scroll_vertical+=pixels
	_position_drag()

func _lift() -> void:
	if not _allowed(candidate):
		_clear()
		return
	var id:=str(candidate.model.id)
	original=board.group_order(id)
	proposed=original.duplicate()
	previous_preview=original.duplicate()
	previous_destination=slot
	destination=slot
	active=true
	candidate.begin_reorder()
	candidate.grab_focus()
	board._stop_movement(id)
	previous_z=candidate.z_index
	candidate.z_index=39
	grip=slot.get_global_transform().affine_inverse()*origin-candidate.position
	overlay=Panel.new()
	overlay.name="MetroDropOutline"
	overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE
	overlay.z_index=6
	var box:=StyleBoxFlat.new()
	box.bg_color=Color("#465d7060") if board.day_palette else Color("#a6c6df20")
	box.border_color=Color("#2b4859") if board.day_palette else Color("#d5e5ed")
	box.set_border_width_all(2)
	overlay.add_theme_stylebox_override("panel",box)
	slot.add_child(overlay)

func _group_at(point:Vector2) -> Control:
	if is_instance_valid(scroll) and not scroll.get_global_rect().has_point(point):return null
	var sites:Array=board.visual_groups() if board.cross_group_reorder else [slot]
	var pad:=minf(13.,float(board.adaptive_gutter)+5.)
	for region in sites:
		var rect:Rect2=region.get_global_rect()
		# The empty named group retains one row and accepts tiles again.
		if rect.grow(pad).has_point(point):return region
	return null
func _position_drag() -> void:
	if not active or not is_instance_valid(candidate):return
	var id:=str(candidate.model.id)
	var local:=slot.get_global_transform().affine_inverse()*pointer
	candidate.position=local-grip
	var proposed_slot:=_group_at(pointer)
	var target:Vector2=board.grid_position(candidate.get_meta("metro_grid"))
	proposed=[]
	if is_instance_valid(proposed_slot):
		var peers:Array=board.order_for(proposed_slot)
		peers.erase(id)
		var best:=INF
		var anchor:Vector2=proposed_slot.get_global_transform().affine_inverse()*pointer-grip
		var source:=original.find(id)
		# Compare actual packed tile anchors rather than moving neighbours.
		for index in peers.size()+1:
			var option:=peers.duplicate()
			option.insert(index,id)
			var positions:Dictionary=board.plan_order(option,proposed_slot,id).get("tiles",{})
			if not positions.has(id):continue
			var placement:Vector2=board.grid_position(positions[id])
			var cost:=anchor.distance_squared_to(placement)+absf(index-source)*8.
			if cost<best:
				best=cost
				proposed=option
				target=placement
		if proposed.is_empty():proposed_slot=null
	if previous_destination!=proposed_slot or previous_preview!=proposed:
		if is_instance_valid(previous_destination) and previous_destination!=slot and previous_destination!=proposed_slot:
			board.reset_preview(previous_destination)
		if proposed_slot!=slot:
			var rest:=original.duplicate()
			if is_instance_valid(proposed_slot):rest.erase(id)
			board.preview_order(rest,id,slot)
		if is_instance_valid(proposed_slot):board.preview_order(proposed,id,proposed_slot)
		previous_destination=proposed_slot
		previous_preview=proposed.duplicate()
	destination=proposed_slot
	valid_drop=is_instance_valid(destination)
	overlay.visible=valid_drop
	if valid_drop:
		if overlay.get_parent()!=destination:overlay.reparent(destination,false)
		overlay.position=target
		overlay.size=candidate.size
func _release(point:Vector2) -> void:
	# Check the actual release coordinate if the OS coalesced the last move.
	_move_pointer(point)
	if active:
		_finish(valid_drop)
		return
	var tile:=candidate
	var open_context:=armed and not panning
	var tap:=not stop_tap and not armed and not panning and down_rect.has_point(point)
	gliding=finger>=0 and board.has_meta("android_touch") and panning and not board.reduced_motion and not touch_bars.is_empty() and inertia.can_glide()
	if not gliding:_stop_glide()
	_clear()
	if not is_instance_valid(tile):return
	if open_context:tile._request_context()
	elif tap:
		if tile.focus_mode!=Control.FOCUS_NONE:tile.grab_focus()
		tile.commit_pointer_tap()

func _stop_glide()->void:
	gliding=false
	inertia.reset()
	touch_bars.clear()

func cancel() -> bool:
	_stop_glide()
	var was_tracking:=tracking
	if active:_finish(false)
	else:_clear()
	return was_tracking

func _finish(commit:bool) -> void:
	if is_instance_valid(candidate):
		var id:=str(candidate.model.id)
		candidate.z_index=previous_z
		candidate.end_reorder()
		var transferred:=false
		if commit and is_instance_valid(destination):
			if destination!=slot:transferred=board.transfer(id,destination,proposed)
			elif proposed!=original:transferred=board.commit_order(id,proposed)
		if not transferred:board.reset_preview(slot)
		if is_instance_valid(previous_destination) and previous_destination!=slot and not transferred:
			board.reset_preview(previous_destination)
	_clear()
func _clear() -> void:
	if is_instance_valid(candidate):
		candidate.arm_pointer_reorder(false)
		candidate.cancel_pointer_action()
	tracking=false
	from_gap=false
	armed=false
	panning=false
	pan_axis=-1
	if is_instance_valid(overlay):
		overlay.hide()
		overlay.queue_free()
	overlay=null
	scroll=null
	slot=null
	destination=null
	previous_destination=null
	candidate=null
	finger=-1
	active=false
	valid_drop=false
	original=[]
	proposed=[]
	previous_preview=[]
	scrolling=0.

