extends RefCounted
## First-fit row packing, shared by board mount and live reorder preview.
## The caller owns the per-group occupancy, validated positive sizes and columns.
static func place(used:Dictionary,span:Vector2i,columns:int)->Vector4i:
	var at:=Vector2i.ZERO
	while not _fits(used,at,span,columns):
		at.x+=1
		if at.x>=columns:at=Vector2i(0,at.y+1)
	for y in span.y:
		for x in span.x:used[at+Vector2i(x,y)]=true
	return Vector4i(at.x,at.y,span.x,span.y)

static func _fits(used:Dictionary,at:Vector2i,span:Vector2i,columns:int)->bool:
	if at.x+span.x>columns:return false
	for y in span.y:
		for x in span.x:
			if used.has(at+Vector2i(x,y)):return false
	return true