extends RefCounted
## No autoload, editor plugin or external packages required.
const Gamepad = preload("res://addons/metro/metro_gamepad.gd")
const Board = preload("res://addons/metro/metro_board.gd")
const Tile = preload("res://addons/metro/metro_tile.gd")
const Frame = preload("res://addons/metro/metro_frame.gd")
const Routes = preload("res://addons/metro/metro_routes.gd")
const Choice = preload("res://addons/metro/metro_choice.gd")
const Gallery = preload("res://addons/metro/metro_gallery.gd")
const Press = preload("res://addons/metro/metro_press.gd")
const Context = preload("res://addons/metro/metro_context.gd")
const Toggle = preload("res://addons/metro/metro_toggle.gd")
const Ink = preload("res://addons/metro/metro_ink.gd")
const ScrollFeedback = preload("res://addons/metro/metro_scroll_fx.gd")
const Panorama = preload("res://addons/metro/metro_panorama.gd")
const Pivot = preload("res://addons/metro/metro_pivot.gd")
const AppBar = preload("res://addons/metro/metro_appbar.gd")
const Notice = preload("res://addons/metro/metro_notice.gd")
const Progress = preload("res://addons/metro/metro_progress.gd")
const Tokens = preload("res://addons/metro/metro_tokens.gd")
const Motion = preload("res://addons/metro/metro_motion.gd")
const Templates = preload("res://addons/metro/metro_templates.gd")
static func make_board(parent: Control,groups: Array,options: Dictionary={}) -> Control:
	var board:=Board.new()
	parent.add_child(board)
	board.configure(bool(options.get("select",false)),bool(options.get("live",true)),bool(options.get("reduced_motion",false)))
	board.populate(groups,int(options.get("cell",73)),int(options.get("gap",6)),bool(options.get("light",false)))
	if bool(options.get("reorder",false)):
		var allow_groups:=bool(options.get("cross_group",false))
		var default_help:="Drag to reorder. Alt+Left/Right moves within a group; Alt+Up/Down moves between groups." if allow_groups else "Drag to move within this group, or press Alt+Left or Alt+Right."
		board.configure_reorder(true,str(options.get("reorder_help",default_help)),Callable(),allow_groups)
	return board
