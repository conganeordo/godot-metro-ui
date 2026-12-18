extends Node
## Turns physical joypad events into logical UI commands without synthesizing
## repeated OS/Godot events. The host decides where commands may go.
signal moved(direction:Vector2i)
signal command(action:StringName)
signal command_released(action:StringName)
signal mode_changed(active:bool)

const DEFAULT_BUTTONS={
	"metro_pad_left":JOY_BUTTON_DPAD_LEFT,"metro_pad_right":JOY_BUTTON_DPAD_RIGHT,
	"metro_pad_up":JOY_BUTTON_DPAD_UP,"metro_pad_down":JOY_BUTTON_DPAD_DOWN,
	"metro_pad_accept":JOY_BUTTON_A,"metro_pad_back":JOY_BUTTON_B,
	"metro_pad_context":JOY_BUTTON_X,"metro_pad_menu":JOY_BUTTON_Y,
	"metro_pad_previous":JOY_BUTTON_LEFT_SHOULDER,"metro_pad_next":JOY_BUTTON_RIGHT_SHOULDER,
}
const BUTTON_CAPTIONS={
	JOY_BUTTON_A:"A",JOY_BUTTON_B:"B",JOY_BUTTON_X:"X",JOY_BUTTON_Y:"Y",
	JOY_BUTTON_BACK:"View",JOY_BUTTON_START:"Menu",
	JOY_BUTTON_LEFT_SHOULDER:"LB",JOY_BUTTON_RIGHT_SHOULDER:"RB",
	JOY_BUTTON_LEFT_STICK:"L3",JOY_BUTTON_RIGHT_STICK:"R3",
	JOY_BUTTON_DPAD_LEFT:"←",JOY_BUTTON_DPAD_RIGHT:"→",JOY_BUTTON_DPAD_UP:"↑",JOY_BUTTON_DPAD_DOWN:"↓",
}
const DIRECTIONS={
	"metro_pad_left":Vector2i.LEFT,"metro_pad_right":Vector2i.RIGHT,
	"metro_pad_up":Vector2i.UP,"metro_pad_down":Vector2i.DOWN,
}
@export var enabled:=true
@export var engage:=.58
@export var release:=.37
@export var delay:=.36
@export var interval:=.11
@export var horizontal_axis:=JOY_AXIS_LEFT_X
@export var vertical_axis:=JOY_AXIS_LEFT_Y
## Set only by an isolated host fixture to keep user interaction out of tests.
var fixture_device:=-1
var active:=false
var device:=-1
var held_directions:Array[String]=[]
var held_buttons:Dictionary={}
var stick:=Vector2.ZERO
var stick_direction:=Vector2i.ZERO
var direction:=Vector2i.ZERO
var remaining:=0.

func _ready()->void:
	for action in DEFAULT_BUTTONS:
		# Persisted Input Map edits, including an intentionally empty action,
		# always win over the fallback set for addon consumers.
		if InputMap.has_action(action):continue
		InputMap.add_action(action)
		var event:=InputEventJoypadButton.new()
		event.device=-1
		event.button_index=DEFAULT_BUTTONS[action]
		InputMap.action_add_event(action,event)
	get_window().focus_exited.connect(func():if fixture_device<0:clear_holds())
	Input.joy_connection_changed.connect(_connection)

static func caption(action:String)->String:
	var key:="metro_pad_"+action
	if not InputMap.has_action(key):return "—"
	for event in InputMap.action_get_events(key):
		if event is InputEventJoypadButton:
			return str(BUTTON_CAPTIONS.get(event.button_index,"#"+str(event.button_index)))
	return "—"

func _connection(index:int,connected:bool)->void:
	if index==device and not connected:
		clear_holds()
		_set_active(false)

func clear_holds()->void:
	held_directions.clear()
	held_buttons.clear()
	stick=Vector2.ZERO
	stick_direction=Vector2i.ZERO
	direction=Vector2i.ZERO
	device=-1
	remaining=0.

func _set_active(value:bool)->void:
	if value==active:return
	active=value
	mode_changed.emit(value)

func _input(event:InputEvent)->void:
	if not enabled:return
	if fixture_device>=0 and event.device!=fixture_device:
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed or event is InputEventMouseButton and event.pressed or event is InputEventScreenTouch and event.pressed or event is InputEventMouseMotion and event.device!=InputEvent.DEVICE_ID_EMULATION and event.relative.length()>3.:
		clear_holds()
		_set_active(false)
		return
	if not (event is InputEventJoypadButton or event is InputEventJoypadMotion):return
	# Suppress the default ui_accept/ui_cancel/arrow mappings before callbacks,
	# since a callback can swap the underlying view synchronously.
	get_viewport().set_input_as_handled()
	if event.device!=device and device!=-1 and (not held_buttons.is_empty() or direction!=Vector2i.ZERO):return
	if event is InputEventJoypadButton:
		for action in DEFAULT_BUTTONS:
			if not event.is_action(action):continue
			if event.pressed:
				if held_buttons.has(action):return
				device=event.device
				held_buttons[action]=true
				_set_active(true)
				if DIRECTIONS.has(action):
					held_directions.append(action)
					_update_direction()
				else:command.emit(StringName(action.trim_prefix("metro_pad_")))
			else:
				if event.device!=device:return
				var matched:=held_buttons.erase(action)
				held_directions.erase(action)
				_update_direction()
				if matched and not DIRECTIONS.has(action):command_released.emit(StringName(action.trim_prefix("metro_pad_")))
			return
	elif event.axis in [horizontal_axis,vertical_axis]:
		if event.device!=device:
			device=event.device
			stick=Vector2.ZERO
			stick_direction=Vector2i.ZERO
		if event.axis==horizontal_axis:stick.x=event.axis_value
		else:stick.y=event.axis_value
		_update_axis()
		if stick_direction!=Vector2i.ZERO:_set_active(true)
		_update_direction()

func _update_axis()->void:
	if stick_direction!=Vector2i.ZERO:
		var current:=stick.dot(Vector2(stick_direction))
		var other:=absf(stick.y if stick_direction.x!=0 else stick.x)
		# Schmitt-trigger deadzone and small diagonal lock. Do not alternate
		# rows/columns as an analog stick jitters near a diagonal.
		if current>=release and other<=current+.16:return
	if maxf(absf(stick.x),absf(stick.y))<engage:
		stick_direction=Vector2i.ZERO
	elif absf(stick.x)>absf(stick.y):stick_direction=Vector2i(signi(roundi(stick.x*100.)),0)
	else:stick_direction=Vector2i(0,signi(roundi(stick.y*100.)))

func _update_direction()->void:
	var next:Vector2i=DIRECTIONS[held_directions.back()] if not held_directions.is_empty() else stick_direction
	if next==direction:return
	direction=next
	remaining=delay
	if direction!=Vector2i.ZERO:moved.emit(direction)

func _process(delta:float)->void:
	if not enabled or direction==Vector2i.ZERO:return
	remaining-=delta
	if remaining<=0.:
		# Never burst a queue of moves after one long frame.
		remaining=interval
		moved.emit(direction)
