extends Node
## Android Full Start motion; real interactive groups remain in their original layout.
const DURATION:=.62
const STAGGER:=.11
const START_SCALE:=.90
const EDGE_LEAD:=12.
const OPAQUE_PROGRESS:=.43
const MAX_STAGGER_INDEX:=4
var elapsed:=0.
var stamp:=0
var flow:Container
var clip:ScrollContainer
var homes:Dictionary={}
var group_ink:Dictionary={}
var travel:=0.
var play_count:=0

func _ready()->void:
	set_process(false)

func begin(board:Control)->void:
	finish()
	var layout:=board.get_child(0) as Container
	if not is_instance_valid(layout) or layout.get_child_count()==0:return
	flow=layout
	clip=board.scroll_host()
	elapsed=0.
	if DisplayServer.get_name()=="headless":_presented()
	play_count+=1
	flow.sort_children.connect(_fit)
	flow.queue_sort()
	set_process(true)

func _fit()->void:
	# Reflow can change resting geometry during an Android rotation. Retarget the
	# same running entrance, never expose a mask or replay it.
	homes.clear()
	for group:Control in flow.get_children():
		homes[group]=group.position
		if not group_ink.has(group):group_ink[group]=group.modulate
	travel=_edge_travel()
	_sample()
	if stamp==0 and not RenderingServer.frame_post_draw.is_connected(_presented):
		RenderingServer.frame_post_draw.connect(_presented,CONNECT_ONE_SHOT)

func _edge_travel()->float:
	var viewport:=flow.get_viewport_rect()
	var area:=clip.get_global_rect() if is_instance_valid(clip) else viewport
	var first_x:=area.end.x
	for group:Control in homes:
		var origin:Vector2=flow.get_global_transform()*Vector2(homes[group])
		first_x=minf(first_x,origin.x)
	# Use a common throw so columns never overtake one another. First leading
	# edge starts beyond the actual scroller edge, not merely its own slot.
	return maxf(area.size.x*.80,area.end.x+EDGE_LEAD-first_x)

func _presented()->void:
	stamp=Time.get_ticks_usec()

func _sample()->void:
	var i:=0
	var floor_exp:=pow(2.,-10.)
	for group:Control in homes:
		var t:=clampf((elapsed-mini(i,MAX_STAGGER_INDEX)*STAGGER)/DURATION,0.,1.)
		var remaining:=(pow(2.,-10.*t)-floor_exp)/(1.-floor_exp)
		group.pivot_offset=Vector2(0.,group.size.y*.5)
		group.position=Vector2(homes[group])+Vector2(travel*remaining,0.)
		group.scale=Vector2.ONE*lerpf(1.,START_SCALE,remaining)
		# No global fade: each real group gains opacity on its own running track.
		var ink:Color=group_ink[group]
		group.modulate=Color(ink,ink.a*smoothstep(0.,OPAQUE_PROGRESS,t))
		i+=1

func _process(_dt:float)->void:
	if not is_instance_valid(flow) or not flow.is_visible_in_tree():
		finish()
		return
	# Only count wall time after the first displaced pose actually drew.
	if stamp==0 or homes.is_empty():return
	elapsed=float(Time.get_ticks_usec()-stamp)/1000000.
	if elapsed>=DURATION+mini(homes.size()-1,MAX_STAGGER_INDEX)*STAGGER:finish()
	else:_sample()

func finish()->void:
	if RenderingServer.frame_post_draw.is_connected(_presented):RenderingServer.frame_post_draw.disconnect(_presented)
	if is_instance_valid(flow):
		if flow.sort_children.is_connected(_fit):flow.sort_children.disconnect(_fit)
		for group in homes:
			if not is_instance_valid(group):continue
			group.position=homes[group]
			group.scale=Vector2.ONE
			group.pivot_offset=Vector2.ZERO
			if group_ink.has(group):group.modulate=group_ink[group]
	homes.clear()
	group_ink.clear()
	travel=0.
	flow=null
	clip=null
	stamp=0
	set_process(false)
