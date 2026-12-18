extends RefCounted
## Compatibility for the historical --metro-* captures. Only the harness may
## inspect the composed demo, never the other way around.
var host:Control

func _init(demo:Control)->void:
	host=demo

func _capture_zh() -> void:
	var film:bool="--metro-zh-film" in OS.get_cmdline_user_args()
	var log:Array=[]
	var count:=func(key:String):log.append({"event":key,"frame":Engine.get_process_frames()})
	host.frame.motion_phase.connect(func(kind:String, incoming:bool, back:bool):count.call("%s_%s_%s"%[kind,incoming,back]))
	await host.get_tree().create_timer(.32).timeout
	if not film:await _shot("v3-01-start-zh")
	var desktop_tile:Control=host.board.tiles.inbox
	desktop_tile._down()
	count.call("desktop_down")
	await host.get_tree().create_timer(.08).timeout
	if not film:await _shot("v3-02-desktop-press")
	desktop_tile._up()
	count.call("desktop_release")
	desktop_tile._pressed()
	await host.get_tree().create_timer(.07).timeout
	if not film:await _shot("v3-03-desktop-early-flight")
	await host.get_tree().create_timer(.115).timeout
	if not film:await _shot("v3-04-desktop-back-face")
	if host.frame.busy:await _settle()
	count.call("desktop_settled")
	if not film:await _shot("v3-05-mail-zh")
	await host.get_tree().create_timer(.29).timeout
	host.go_back()
	await _settle()
	host.navigate("phone")
	await _settle()
	for b in host.phone_board.tiles.values():b.live=false
	if not film:await _shot("v3-06-phone-zh")
	await host.get_tree().create_timer(.35).timeout
	var phone_tile:Control=host.phone_board.tiles.inbox
	phone_tile._down()
	count.call("phone_down")
	await host.get_tree().create_timer(.06).timeout
	phone_tile._up()
	count.call("phone_release")
	phone_tile._pressed()
	await host.get_tree().create_timer(.06).timeout
	if not film:await _shot("v3-07-phone-early")
	await host.get_tree().create_timer(.11).timeout
	if not film:await _shot("v3-08-phone-peel")
	if host.frame.busy:await _settle()
	count.call("phone_settled")
	await host.get_tree().create_timer(.28).timeout
	host.go_back()
	await _settle()
	if not film:await _shot("v3-09-phone-restored")
	if not film:
		host.go_back()
		await _settle()
		host.navigate("library")
		await _settle()
		await _shot("v3-10-tile-catalog-zh")
		host.get_window().size=Vector2i(420,760)
		await host.get_tree().create_timer(.22).timeout
		await _shot("v3-12-compact-catalog-zh")
		host.navigation.clear()
		host._move("start",true)
		await _settle()
		await _shot("v3-11-compact-zh")
		var file:=FileAccess.open("res://validation/v3-timing.json",FileAccess.WRITE)
		if file:file.store_string(JSON.stringify(log,"  "))
	print("METRO_ZH_VALIDATION_OK")
	host.get_tree().quit()

func _film() -> void:
	await host.get_tree().create_timer(.30).timeout
	host.navigate("phone")
	await _settle()
	await host.get_tree().create_timer(.45).timeout
	host.phone_board.tiles.inbox.toggle_selection()
	await host.get_tree().create_timer(.42).timeout
	host.phone_board.tiles.inbox.toggle_selection()
	host.phone_board.tiles.inbox.advance()
	await host.get_tree().create_timer(.7).timeout
	host.frame.duration=.30
	host.navigate("inbox")
	await _settle()
	await host.get_tree().create_timer(.45).timeout
	host.navigate("letter_0")
	await _settle()
	await host.get_tree().create_timer(.65).timeout
	host.go_back()
	await _settle()
	host.go_back()
	await _settle()
	await host.get_tree().create_timer(.5).timeout
	print("METRO_FILM_OK")
	host.get_tree().quit()

func _motion_capture() -> void:
	host.frame.duration=.30
	for tile in host.phone_board.tiles.values():tile.live=false
	await _shot("v2-01-phone-before-tap")
	var phase_trace:Array=[]
	var trace:=func(kind: String, entering: bool, back: bool):
		phase_trace.append({"motion":kind,"in":entering,"back":back,"frame":Engine.get_process_frames()})
	host.frame.motion_phase.connect(trace)
	var tile:Control=host.phone_board.tiles.inbox
	# Go through the same tile signal as an actual activation, not a parallel demo.
	tile.activated.emit("inbox")
	await host.get_tree().create_timer(.55).timeout
	await _shot("v2-02-shell-only-mail")
	await host.get_tree().create_timer(.33).timeout
	await _shot("v2-03-shell-mail-flips")
	if host.frame.busy:await _settle()
	await _shot("v2-04-mail-settled")
	host.staggered=true
	host.navigate("inbox_detail")
	await host.get_tree().create_timer(7./30.).timeout
	await _shot("v2-09-feather-mail-list")
	if host.frame.busy:await _settle()
	host.go_back()
	await _settle()
	host.staggered=false
	host.go_back()
	await host.get_tree().create_timer(.79).timeout
	await _shot("v2-05-return-mail-first")
	if host.frame.busy:await _settle()
	await _shot("v2-06-return-settled")
	var live_tile:Control=host.phone_board.tiles.inbox
	live_tile.advance()
	await host.get_tree().create_timer(.12).timeout
	await _shot("v2-07-live-tilt")
	await host.get_tree().create_timer(.4).timeout
	await _shot("v2-08-live-back")
	host.frame.motion_phase.disconnect(trace)
	var result:=FileAccess.open("res://validation/wp7-phase-trace.json",FileAccess.WRITE)
	if result:result.store_string(JSON.stringify(phase_trace,"  "))

func _shot(name_: String) -> void:
	await RenderingServer.frame_post_draw
	var path: String=ProjectSettings.globalize_path("res://validation/"+name_+".png")
	var err:=host.get_viewport().get_texture().get_image().save_png(path)
	print("METRO_SHOT ",name_," ",error_string(err))
	if err!=OK: host.get_tree().quit(2)

func _capture() -> void:
	await host.get_tree().create_timer(.45).timeout
	await _shot("01-start")
	host.board.tiles.inbox.toggle_selection()
	await _shot("02-selection")
	host.board.tiles.inbox.toggle_selection()
	host.board.tiles.inbox.advance()
	await host.get_tree().create_timer(.47).timeout
	await _shot("03-live-flip-back")
	host.frame.duration=.85
	host.navigate("photos")
	await host.get_tree().create_timer(.42).timeout
	await _shot("04-turnstile-forward-out")
	await host.get_tree().create_timer(.75).timeout
	await _shot("05-turnstile-forward-in")
	await _settle()
	await _shot("06-photo-pivot")
	# Keep legacy filenames, but exercise the current accessible album routes.
	host.navigate("picture_0")
	await _settle()
	await _shot("07-pivot-details")
	host.go_back()
	await _settle()
	host.go_back()
	await host.get_tree().create_timer(.44).timeout
	await _shot("08-turnstile-back")
	await _settle()
	host.frame.duration=.1
	host.navigate("controls")
	await _settle()
	await _shot("09a-typography")
	host.pivot.select(1)
	await host.get_tree().create_timer(.3).timeout
	await _shot("09-controls")
	host._confirm("恢复开始屏？","示例磁贴将重新固定。",func():pass)
	await host.get_tree().create_timer(.35).timeout
	await _shot("10-dialog")
	host.dialog.close()
	await host.get_tree().process_frame
	host.go_back()
	await _settle()
	host._command("theme")
	await _shot("11-light")
	host.get_window().size=Vector2i(420,760)
	await host.get_tree().create_timer(.4).timeout
	await _shot("12-compact")
	host.get_window().size=Vector2i(1140,760)
	await host.get_tree().create_timer(.2).timeout
	host._command("theme")
	host.navigate("library")
	await _settle()
	await _shot("13-template-gallery")
	host.navigate("panorama")
	await _settle()
	await _shot("14-panorama")
	await preload("res://tests/recordings/atlas.gd").run(host)
	await host.get_tree().process_frame
	host._move("start",true)
	await _settle()
	host.staggered=true
	host.frame.duration=.7
	host.navigate("photos")
	await host.get_tree().create_timer(.39).timeout
	await _shot("15-turnstile-staggered")
	await _settle()
	host.staggered=false
	host.frame.duration=.12
	host.navigate("phone")
	await _settle()
	await _shot("16-phone-start")
	await _motion_capture()
	print("METRO_VALIDATION_OK")
	host.get_tree().quit()

func _settle()->void:
	if host.frame.busy:await host.frame.transitioned
	else:await host.get_tree().process_frame
