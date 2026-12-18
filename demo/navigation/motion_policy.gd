extends RefCounted
## One route policy for ordinary interactive commands. A new unregistered
## route is an error, never an accidental scale/fade style.
const DESK=["departures","inbox","calendar","photos","weather","music","map","settings","library","camera","route"]
const PHONE=["inbox","calendar","departures","map","settings","music","camera","photos","route"]
const DIRECTORY=["inbox","calendar","photos","weather","departures","map","route","music","camera","phone","library","live_lab","panorama","classic","controls","pins"]
const HUBS=["all","controls","phone","start"]
const DEV_FIXTURES=["inbox_detail"]
static func route(from:String,to:String,entry:String) -> Dictionary:
	if from==to:return {}
	if entry=="home" and to=="start":return {"kind":"home","seconds":.17,"rule":"root-home"}
	if from=="start" and to=="launch_demo_legacy" and entry=="legacy_launch":
		return {"kind":"launch_card_legacy","seconds":.65,"back_seconds":.52,"rule":"desktop-app-preview-v8","launch_tile":"launch_demo"}
	if from=="start" and to=="launch_demo_hybrid" and entry=="hybrid_launch":
		return {"kind":"launch_card_hybrid","seconds":.43,"back_seconds":.52,"rule":"desktop-app-preview-v9-v8","launch_tile":"launch_demo"}
	if from=="phone" and to=="launch_demo_legacy" and entry=="legacy_launch":
		return {"kind":"launch_card_legacy","seconds":.65,"back_seconds":.52,"rule":"phone-app-preview-v8","launch_tile":"launch_demo"}
	if from=="phone" and to=="launch_demo_hybrid" and entry=="hybrid_launch":
		return {"kind":"launch_card_hybrid","seconds":.43,"back_seconds":.52,"rule":"phone-app-preview-v9-v8","launch_tile":"launch_demo"}
	if entry=="tile":
		if from=="phone" and to=="launch_demo":return {"kind":"launch_card","seconds":.43,"back_seconds":.36,"rule":"phone-app-preview","launch_tile":to}
		if from=="start" and to=="launch_demo":return {"kind":"launch_card","seconds":.43,"back_seconds":.36,"rule":"desktop-app-preview","launch_tile":to}
		if from=="start" and to in DESK:return {"kind":"basic","seconds":.47,"rule":"desktop-launch","launch_tile":to}
		if from=="phone" and to in PHONE:return {"kind":"phone_tile","seconds":.46,"rule":"phone-launch","launch_tile":to}
		return {}
	if from=="inbox" and to in ["letter_0","letter_1","letter_2","inbox_detail"]:return {"kind":"feather","seconds":.60,"rule":"mail-detail"}
	if from in ["photos","camera"] and to in ["picture_0","picture_1","picture_2"]:return {"kind":"gallery","seconds":.22,"rule":"album-picture"}
	if from=="classic" and to in ["classic_basic","classic_feather"]:
		return {"kind":"feather" if to=="classic_feather" else "basic","rule":"classic-workshop-live"}
	if from=="all" and to in DIRECTORY:
		if to in ["pins","controls","live_lab"]:return {"kind":"pane","seconds":.21,"rule":"directory-utility"}
		return {"kind":"content","seconds":.205,"rule":"directory-destination"}
	if from in ["controls","settings"] and to=="panorama":return {"kind":"content","seconds":.205,"rule":"help-panorama"}
	if to in ["all","controls","phone"]:return {"kind":"pane","seconds":.21,"rule":"utility-command"}
	# Older capture entry points intentionally use these exact hidden routes.
	if entry=="fixture" and to in ["inbox","photos","library","panorama","pins"]:
		return {"kind":"content","seconds":.205,"rule":"archived-capture-fixture"}
	return {}
