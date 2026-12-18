extends RefCounted

static func usable(control:Control)->bool:
	return is_instance_valid(control) and control.is_visible_in_tree() and control.get_focus_mode_with_override()==Control.FOCUS_ALL and not (control is BaseButton and control.disabled) and (not control.has_meta("metro_no_pad_focus"))

static func points(root:Control)->Array[Control]:
	var options:Array[Control]=[]
	if not is_instance_valid(root):return options
	for node in root.find_children("*","Control",true,false):
		if usable(node):options.append(node)
	return options

static func adjacent(current:Control,options:Array[Control],direction:Vector2i)->Control:
	var from:=current.get_global_rect()
	var along:=Vector2(direction)
	var cross:=Vector2(-along.y,along.x)
	var selected:Control
	var best:=INF
	for candidate in options:
		if candidate==current:continue
		var target:=candidate.get_global_rect()
		var diff:=target.get_center()-from.get_center()
		var lead:=diff.dot(along)
		if lead<2.:continue
		var side:=absf(diff.dot(cross))
		var combined_side:=absf((from.size+target.size).dot(cross))*.5
		var gap:=maxf(0.,side-combined_side)
		var lane_penalty:=0. if gap<.5 else 34.
		# Prefer an aligned control, but allow diagonals in uneven tile grids.
		var score:=lead+side*.34+gap*3.4+lane_penalty
		if score<best:
			selected=candidate
			best=score
	return selected

static func reveal(control:Control)->void:
	var node:=control.get_parent()
	while node is Control:
		if node is ScrollContainer:node.ensure_control_visible(control)
		node=node.get_parent()

static func clipped_rect(control:Control)->Rect2:
	var rect:=control.get_global_rect()
	var node:=control.get_parent()
	while node is Control:
		if node.clip_contents:rect=rect.intersection(node.get_global_rect())
		node=node.get_parent()
	return rect.intersection(Rect2(Vector2.ZERO,control.get_viewport_rect().size))
