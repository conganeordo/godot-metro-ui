extends RefCounted
## Axis-locked nested scroll motion, in the logical UI coordinate space.
const SLOP:=8.
const IDLE:=105000
var velocity:=0.
var last_sample:=0

static func axis_for(delta:Vector2,advantage:=1.15)->int:
	if delta.length()<SLOP:return -1
	if absf(delta.x)>absf(delta.y)*advantage:return 0
	if absf(delta.y)>absf(delta.x)*advantage:return 1
	if delta.length()<SLOP*1.65:return -1
	return 0 if absf(delta.x)>absf(delta.y) else 1

static func chain(start:Control,stop:Control,axis:int)->Array[Range]:
	var bars:Array[Range]=[]
	var node:Node=start
	while node is Control:
		var bar:Range
		if node is ScrollContainer:
			var mode:int=node.horizontal_scroll_mode if axis==0 else node.vertical_scroll_mode
			if mode!=ScrollContainer.SCROLL_MODE_DISABLED:
				bar=node.get_h_scroll_bar() if axis==0 else node.get_v_scroll_bar()
		elif node is ItemList:
			bar=node.get_v_scroll_bar() if axis==1 else node.get_h_scroll_bar()
		elif node is TextEdit:
			bar=node.get_h_scroll_bar() if axis==0 else node.get_v_scroll_bar()
		if is_instance_valid(bar) and bar.max_value-bar.page>bar.min_value+.5 and not bars.has(bar):bars.append(bar)
		if node==stop:break
		node=node.get_parent()
	return bars

static func move(bars:Array[Range],distance:float)->float:
	var remainder:=distance
	for bar in bars:
		if not is_instance_valid(bar) or not bar.is_inside_tree() or absf(remainder)<.2:continue
		var from:=bar.value
		bar.value=clampf(from+remainder,bar.min_value,maxf(bar.min_value,bar.max_value-bar.page))
		remainder-=bar.value-from
	return distance-remainder

func measure(distance:float)->void:
	var now:=Time.get_ticks_usec()
	if last_sample!=0:
		var elapsed:=clampf(float(now-last_sample)/1000000.,.008,.052)
		var next:=clampf(distance/elapsed,-2600.,2600.)
		velocity=lerpf(velocity,next,.48)
	last_sample=now

func can_glide()->bool:
	if Time.get_ticks_usec()-last_sample>IDLE or absf(velocity)<140.:
		reset()
		return false
	return true

func glide(bars:Array[Range],dt:float)->bool:
	var step:=minf(dt,.04)
	var delta:=velocity*step
	var moved:=move(bars,delta)
	velocity*=exp(-8.5*step)
	if absf(velocity)<35. or absf(moved)<.2:
		reset()
		return false
	return true

func reset()->void:
	last_sample=0
	velocity=0.
