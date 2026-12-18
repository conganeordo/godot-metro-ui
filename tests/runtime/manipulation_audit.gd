extends RefCounted
var app:Control
var failed:Array[String]=[]
var passed:Array[String]=[]
var proof:=false
func run(host:Control) -> void:
	app=host
	proof=OS.get_environment("METRO_REORDER_PROOF")=="1"
	await _tick(.65)
	var b:Control=app.board
	var id:="inbox"
	var original:Array=b.group_order(id)
	var source:Control=b.tiles[id]
	var peer:Control=b.tiles["departures"]
	var p:=_center(source)
	var index:int=b.tiles.keys().find(id)
	var alive:int=source.get_instance_id()
	var position:Vector2=source.position
	var visible_frame:int=source.current
	_check("actual full launcher in Start with named tile semantics",app.page=="start" and source.accessibility_name=="邮件" and not source.accessibility_description.is_empty())
	_check("invalid duplicates rejected atomically",not b.reorder_group([id,id,id]) and b.group_order(id)==original and source.position==position)
	_button(p,true)
	await _tick(.05)
	_move(p+Vector2(3.,2.))
	_check("short movement retains ordinary pressed state",not b.arrange.active)
	await _tick(.51)
	_check("hold arms without lifting or changing layout",b.arrange.armed and source.pointer_armed and not b.arrange.active and source.position==position)
	var q:=_center(peer)
	_move(p.lerp(q,.60))
	await _tick(.055)
	_move(q)
	await _tick(.16)
	_check("real pointer lifts tile and outlines a packed legal destination",b.arrange.active and b.arrange.overlay.visible and b.arrange.proposed!=original)
	_check("preview does not mutate committed order, pin data or live node",b.group_order(id)==original and app._pinned_group(id)==original and source.get_instance_id()==alive and source.current==visible_frame)
	await _capture("metro-reorder-desktop-preview")
	_key(KEY_ESCAPE)
	_button(q,false)
	await _tick(.23)
	_check("Esc rolls back preview and does not navigate",app.page=="start" and b.group_order(id)==original and source.position.is_equal_approx(position) and not b.arrange.active)
	_button(p,true)
	await _tick(.54)
	_move(q)
	await _tick(.12)
	var outside:=Vector2(1120.,70.)
	_move(outside)
	await _tick(.08)
	_check("out-of-board release is not a legal drop",not b.arrange.valid_drop)
	_button(outside,false)
	await _tick(.22)
	_check("invalid drop rolls back with same pinned order",app._pinned_group(id)==original and b.group_order(id)==original and not source.reordering)
	_button(_center(source),true)
	await _tick(.54)
	_move(q)
	await _tick(.11)
	var preview:Array=b.arrange.proposed.duplicate()
	_button(q,false)
	await _tick(.28)
	_check("drop commits exactly once under the same live tile",preview!=original and b.group_order(id)==preview and app._pinned_group(id)==preview and b.tiles.values()[index].get_instance_id()==alive and app.page=="start")
	_check("anchor gridded and keyboard focus stays on moved tile",source.position.is_equal_approx(b.grid_position(source.get_meta("metro_grid"))) and source.has_focus())
	await _capture("metro-reorder-desktop-after")
	_key(KEY_RIGHT,true)
	await _tick(.23)
	_check("Alt+Right moves one logical position and updates pinned order",b.group_order(id).find(id)==preview.find(id)+1 and b.group_order(id)==app._pinned_group(id))
	var committed:Array=b.group_order(id)
	app._refresh_route()
	await _tick(.25)
	b=app.board
	_check("Start rebuild retains committed permutation",b.group_order(id)==committed)
	var post:=_center(b.tiles[id])
	await _click(post)
	await _tick(.70)
	_check("ordinary tile click still opens application",app.page=="inbox")
	_key(KEY_ESCAPE)
	await _tick(.70)
	_check("return follows actual settled history and preserves order",app.page=="start" and app.board.group_order(id)==committed)
	await _cross_groups()
	app.navigate("phone")
	await _tick(.71)
	b=app.phone_board
	var phone_original:Array=b.group_order(id)
	var small:Control=b.tiles[id]
	var cal:Control=b.tiles["calendar"]
	var phone_start:=_center(small)
	var to:=_center(cal)+Vector2(-25.,-12.)
	_touch(0,phone_start,true)
	_finger(0,phone_start+Vector2(0.,-26.))
	await _tick(.63)
	_check("pre-hold touch motion does not lift, select or alter order",not b.arrange.active and b.group_order(id)==phone_original and b.selected_ids.is_empty())
	_touch(0,phone_start+Vector2(0.,-26.),false)
	b.scroll_host().scroll_vertical=0
	await _tick(.13)
	_touch(0,phone_start,true)
	await _tick(.56)
	_check("native screen touch event holds tile without selecting it",b.arrange.armed and small.pointer_armed and not b.arrange.active and b.selected_ids.is_empty())
	_finger(0,to)
	await _tick(.16)
	_check("native screen-drag updates candidate without commit",b.arrange.valid_drop and b.arrange.proposed!=phone_original and b.group_order(id)==phone_original)
	await _capture("metro-reorder-phone-preview")
	_touch(0,to,false,true)
	await _tick(.23)
	_check("OS-style cancelled touch rolls back without a launch",b.group_order(id)==phone_original and app.page=="phone" and not b.arrange.active)
	_touch(1,phone_start,true)
	await _tick(.54)
	_finger(1,to)
	await _tick(.12)
	var phone_preview:Array=b.arrange.proposed.duplicate()
	_touch(1,to,false)
	await _tick(.24)
	_check("touch drop updates phone order independently from desktop",phone_preview!=phone_original and b.group_order(id)==phone_preview and app.phone_order==phone_preview and app.pinned.has(id))
	await _capture("metro-reorder-phone-after")
	app._refresh_route()
	await _tick(.32)
	_check("phone route rebuild retains user order",app.phone_board.group_order(id)==phone_preview)
	var fixture:="res://validation/metro-manipulation-test-preferences.cfg"
	app._save(fixture)
	app.pinned=[]
	app.phone_order=[]
	app.tile_buckets={}
	app._load_preferences(fixture)
	_check("actual preference serialization restores both permutations and cross-group placement",app._pinned_group(id)==committed and app.phone_order==phone_preview and app._bucket("photos")=="2")
	app._command("motion")
	await _tick(.26)
	b=app.phone_board
	b.tiles[id].grab_focus()
	_key(KEY_LEFT,true)
	await _tick(.035)
	_check("reduced motion rearranges final anchor without a position tween",app.reduced and b.reorder_motion.is_empty() and b.tiles[id].position.is_equal_approx(b.grid_position(b.tiles[id].get_meta("metro_grid"))))
	app._command("motion")
	await _tick(.25)
	await _gallery()
	await _panorama()
	var report:={"passed":passed,"failed":failed}
	FileAccess.open("res://validation/metro-manipulation-audit.json",FileAccess.WRITE).store_string(JSON.stringify(report,"  ",false))
	print("METRO_MANIPULATION_RESULT ",JSON.stringify({"pass":passed.size(),"fail":failed}))
	app.get_tree().quit(0 if failed.is_empty() else 3)

func _cross_groups() -> void:
	var b:Control=app.board
	var tile:Control=b.tiles.photos
	var source:Control=tile.get_parent()
	var dest:Control=b.tiles.weather.get_parent()
	var obj:=tile.get_instance_id()
	var other:Array=b.order_for(dest)
	var p:=_center(tile)
	var q:Vector2=dest.get_global_rect().position+Vector2(125.,122.)
	var moves:=[0]
	b.group_changed.connect(func(_id:String,_from:String,_to:String,_order:Array):moves[0]+=1)
	_button(p,true)
	await _tick(.54)
	_move(q)
	await _tick(.15)
	_check("cross-group placement previews destination without moving the existing node or changing data",b.arrange.active and b.arrange.destination==dest and b.arrange.overlay.get_parent()==dest and b.order_for(dest)==other and tile.get_parent()==source)
	await _capture("metro-reorder-cross-group")
	_key(KEY_ESCAPE)
	_button(q,false)
	await _tick(.23)
	_check("cross-group Escape restores both groups and emits no change",b.order_for(dest)==other and b.order_for(source)==["photos"] and moves[0]==0)
	_button(_center(tile),true)
	await _tick(.54)
	_move(q)
	await _tick(.14)
	_button(q,false)
	await _tick(.26)
	_check("cross-group drop transfers exactly one existing live tile and retains focus",moves[0]==1 and tile.get_instance_id()==obj and tile.get_parent()==dest and tile.has_focus() and b.order_for(source).is_empty() and app._bucket("photos")=="2")
	_check("former group remains visible with a legal empty-slot region",source.custom_minimum_size.y>10. and source.is_visible_in_tree())
	_key(KEY_UP,true)
	await _tick(.25)
	_check("Alt+Up moves focused tile into the previous currently empty group",moves[0]==2 and tile.get_parent()==source and app._bucket("photos")=="1")
	_key(KEY_DOWN,true)
	await _tick(.25)
	_check("Alt+Down moves tile into next group again and updates accessibility positions",moves[0]==3 and tile.get_parent()==dest and app._bucket("photos")=="2" and tile.accessibility_description.ends_with(" / %d"%b.order_for(dest).size()))
	app._refresh_route()
	await _tick(.25)
	_check("ordinary Start rebuild keeps new group membership",app.board.tiles.photos.get_parent()==app.board.tiles.weather.get_parent())

func _gallery() -> void:
	app._command("home")
	await _tick(.63)
	var moved:Control=app.board.tiles.photos
	app.scroll.ensure_control_visible(moved)
	await _tick(.10)
	await _click(_center(moved))
	await _tick(.72)
	var photo:=app.bg.find_child("Photo_0",true,false) as Control
	await _click(_center(photo))
	await _tick(.63)
	var g:Control=app.bg.find_child("PhotoGallery",true,false)
	if not is_instance_valid(g):
		_check("gallery reachable through actual photo tile",false)
		return
	var viewport_center:=_center(g.stage)
	await _capture("metro-gallery-zoom-before")
	_touch(0,viewport_center-Vector2(30.,0.),true)
	_touch(1,viewport_center+Vector2(30.,0.),true)
	_finger(0,viewport_center-Vector2(61.,0.))
	_finger(1,viewport_center+Vector2(61.,0.))
	await _tick(.09)
	_check("two separate native finger indices continuously zoom without changing slide",g.zoom>1.96 and g.zoom<2.10 and g.current==0)
	var zoom:float=g.zoom
	var original_offset:Vector2=g.view_offset
	var base_photo:Vector2=g.frames[0].size
	var bounds:Vector2=((base_photo*zoom-g.stage.size)*.5).max(Vector2.ZERO)
	var expected:Vector2=(original_offset+Vector2(13.,22.)).clamp(-bounds,bounds)
	_finger(0,viewport_center+Vector2(-48.,22.))
	_finger(1,viewport_center+Vector2(74.,22.))
	await _tick(.10)
	_check("two-finger centroid pans the same content with bounded empty edges and no zoom jump",absf(g.zoom-zoom)<.04 and g.view_offset.distance_to(expected)<1.0 and absf(g.view_offset.y-original_offset.y)>20.)
	await _capture("metro-gallery-zoom-pan")
	_touch(1,viewport_center+Vector2(74.,22.),false)
	var before:Vector2=g.view_offset
	_finger(0,viewport_center+Vector2(-66.,32.))
	await _tick(.07)
	_check("remaining finger continues same-image pan after pinch",g.current==0 and g.view_offset.distance_to(before)>9.)
	_touch(0,viewport_center+Vector2(-66.,32.),false)
	_button(viewport_center,true)
	_move(viewport_center+Vector2(28.,-22.))
	_button(viewport_center+Vector2(28.,-22.),false)
	await _tick(.10)
	_check("mouse can pan a zoomed photo and does not step",g.current==0 and g.zoom>1.96 and g.view_offset.distance_to(before)>9.)
	var forward:=app.bg.find_child("NextPhoto",true,false) as Control
	var backward:=app.bg.find_child("PreviousPhoto",true,false) as Control
	await _click(_center(forward))
	await _tick(.055)
	await _click(_center(backward))
	await _tick(.30)
	_check("rapid next/previous retains earlier interruptible slide behavior; zoom resets",g.current==0 and is_equal_approx(g.zoom,1.) and absf(g.anchors[0])<.001)

func _panorama() -> void:
	app._command("home")
	await _tick(.65)
	app._command("all")
	await _tick(.64)
	var entry:=app.bg.find_child("Open_panorama",true,false) as Control
	app.scroll.ensure_control_visible(entry)
	await _tick(.12)
	await _click(_center(entry))
	await _tick(.68)
	var pano:Control=app.bg.find_child("PanoramaView",true,false)
	if not is_instance_valid(pano):
		_check("Panorama is reachable from the normal directory",false)
		return
	var next:=app.bg.find_child("PanoramaNext",true,false) as Control
	var previous:=app.bg.find_child("PanoramaPrevious",true,false) as Control
	await _click(_center(next))
	await _tick(.39)
	var wide:Control=pano.logical[1]
	var head:Label=wide.get_meta("heading")
	var x:int=pano.scroller.scroll_horizontal
	var mid:=_center(pano)
	await _capture("metro-panorama-wide-before")
	_button(mid,true)
	_move(mid-Vector2(160.,-3.))
	_button(mid-Vector2(160.,-3.),false)
	await _tick(.38)
	var dx:float=pano.scroller.scroll_horizontal-x
	_check("wider official-style Panorama section pans within the same index",pano.current==1 and dx>125. and pano._room(wide)>170.)
	_check("wide heading stays readable while moving slower; narrow heading follows content",absf(head.position.x-pano._lead_in(wide)-dx*.88)<1. and head.get_global_rect().position.x>=pano.get_global_rect().position.x and is_zero_approx(pano.logical[0].get_meta("heading").position.x))
	var width_body:Control=wide.get_child(1)
	_check("fully shaped Chinese Panorama title clears the cards vertically",width_body.get_global_rect().position.y>=head.get_global_rect().end.y+8.)
	await _capture("metro-panorama-wide-pan")
	await _click(_center(previous))
	await _tick(.39)
	_check("wide-pan redispatches previous to regular section without leaking local offset",pano.current==0 and pano.scroller.scroll_horizontal==0)
	_touch(0,mid,true)
	_finger(0,mid+Vector2(-5.,75.))
	_finger(0,mid+Vector2(-85.,95.))
	_touch(0,mid+Vector2(-85.,95.),false)
	await _tick(.39)
	_check("vertical-first touch stays out of the horizontal Panorama route",pano.current==0 and pano.scroller.scroll_horizontal==0)

func _center(control:Control) -> Vector2:
	return control.get_global_rect().get_center()
func _tick(seconds:float) -> void:
	await app.get_tree().create_timer(seconds).timeout
func _button(pos:Vector2,on:bool) -> void:
	var event:=InputEventMouseButton.new()
	event.position=pos
	event.global_position=pos
	event.button_index=MOUSE_BUTTON_LEFT
	event.pressed=on
	app.get_viewport().push_input(event,true)
func _click(pos:Vector2) -> void:
	_move(pos)
	_button(pos,true)
	await _tick(.041)
	_button(pos,false)
func _move(pos:Vector2) -> void:
	var event:=InputEventMouseMotion.new()
	event.position=pos
	event.global_position=pos
	app.get_viewport().push_input(event,true)
func _key(code:Key,alt:=false) -> void:
	var e:=InputEventKey.new()
	e.keycode=code
	e.alt_pressed=alt
	e.pressed=true
	app.get_viewport().push_input(e,true)
	e.pressed=false
	app.get_viewport().push_input(e,true)
func _touch(i:int,p:Vector2,on:bool,cancelled:=false) -> void:
	var event:=InputEventScreenTouch.new()
	event.position=p
	event.index=i
	event.pressed=on
	event.canceled=cancelled
	app.get_viewport().push_input(event,true)
func _finger(i:int,p:Vector2) -> void:
	var event:=InputEventScreenDrag.new()
	event.position=p
	event.index=i
	app.get_viewport().push_input(event,true)
func _capture(name:String) -> void:
	if not proof:return
	await RenderingServer.frame_post_draw
	app.get_viewport().get_texture().get_image().save_png("res://validation/"+name+".png")
func _check(label:String,ok:bool) -> void:
	if ok:passed.append(label)
	else:failed.append(label);push_error(label)
