extends RefCounted
## Owns the user:// schema and migration; has no dependency on any UI node.
const T=preload("res://addons/metro/metro_tokens.gd")
const PATH:="user://nightline_metro.cfg"

static func read(path:String,ids:Array,group_count:int)->Dictionary:
	var cfg:=ConfigFile.new()
	if cfg.load(path)!=OK:return {}
	var result:={"day":cfg.get_value("display","day",false),
		"accent":Color.from_string(str(cfg.get_value("display","accent","#007a83")),T.ACCENT),
		"reduced":cfg.get_value("display","reduced",false), "live":cfg.get_value("display","live",true)}
	result["android_full_strip"]=bool(cfg.get_value("start","android_full_strip",true))
	var pins=cfg.get_value("start","pinned",ids)
	if pins is Array:result["pinned"]=pins.filter(func(id):return ids.has(id))
	var phone=cfg.get_value("start","phone_order",[])
	if phone is Array:result["phone_order"]=phone.filter(func(id):return ids.has(id))
	var buckets:Dictionary={}
	var overrides=cfg.get_value("start","desktop_groups",{})
	if overrides is Dictionary:
		for id in overrides:
			var group:=str(overrides[id])
			if ids.has(id) and group.is_valid_int() and group.to_int()>=0 and group.to_int()<group_count:buckets[id]=group
	result["tile_buckets"]=buckets
	if not bool(cfg.get_value("start","launch_demo_added",false)):
		var updated:Array=result.get("pinned",ids.duplicate())
		if ids.has("launch_demo") and not updated.has("launch_demo"):updated.append("launch_demo")
		result["pinned"]=updated
		cfg.set_value("start","pinned",updated)
		cfg.set_value("start","launch_demo_added",true)
		cfg.save(path)
	return result

static func write(path:String,state:Dictionary)->Error:
	var cfg:=ConfigFile.new()
	cfg.set_value("display","day",state.day)
	cfg.set_value("display","accent",state.accent.to_html())
	cfg.set_value("display","reduced",state.reduced)
	cfg.set_value("display","live",state.live)
	cfg.set_value("start","pinned",state.pinned)
	cfg.set_value("start","phone_order",state.phone_order)
	cfg.set_value("start","desktop_groups",state.tile_buckets)
	cfg.set_value("start","launch_demo_added",true)
	cfg.set_value("start","android_full_strip",state.get("android_full_strip",true))
	return cfg.save(path)
