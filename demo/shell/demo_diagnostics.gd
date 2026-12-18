extends RefCounted
## Opt-in boot flags for the demo. No flags: no verification script is loaded.
const RUNS=[
	["METRO_FULL_SELFTEST","full_smoke",false],
	["METRO_MOTION_SELFTEST","motion_smoke",false],
	["METRO_CLASSIC_SELFTEST","classic_nav_smoke",false],
	["METRO_AUDIT_SELFTEST","route_audit",true],
	["METRO_MANIPULATION_SELFTEST","manipulation_audit",true],
	["METRO_LAUNCH_SELFTEST","launch_smoke",true],
	["METRO_LAUNCH_PERF","launch_perf",true],
	["METRO_LAUNCH_VARIANTS","launch_variants_smoke",true],
	["METRO_PHONE_POLISH","phone_polish_smoke",true],
	["METRO_GAMEPAD_SELFTEST","controller_smoke",true],
	["METRO_DIALOG_SELFTEST","dialog_smoke",true],
	["METRO_POINTER_SELFTEST","start_pointer_smoke",true],
]
var runs:Array=[]
var capture_method:=""
var recorder:RefCounted
var isolation:=false
var allow_fixture_routes:=true

func _init()->void:
	for row in RUNS:
		var value:=OS.get_environment(row[0])
		var enabled:bool=(value=="1") if row[0]!="METRO_LAUNCH_PERF" else (value in ["before","after"])
		if enabled:
			runs.append(row)
	for row in RUNS.slice(0,4):
		if row in runs:allow_fixture_routes=false
	var flags:=OS.get_cmdline_user_args()
	isolation=not runs.is_empty() or Array(flags).any(func(a):return str(a).begins_with("--metro-"))
	if "--metro-capture" in flags:capture_method="_capture"
	elif "--metro-film" in flags:capture_method="_film"
	elif "--metro-zh" in flags or "--metro-zh-film" in flags:capture_method="_capture_zh"

func schedule(demo:Control)->void:
	if not capture_method.is_empty():
		recorder=load("res://tests/recordings/legacy_captures.gd").new(demo)
		recorder.call_deferred(capture_method)
	for row in runs:_run.call_deferred(demo,row)

func _run(demo:Control,row:Array)->void:
	var script:=load("res://tests/runtime/"+str(row[1])+".gd") as GDScript
	var runner=script.new() if row[2] else script
	await runner.run(demo)
