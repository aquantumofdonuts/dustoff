extends RefCounted

var id: int
var model: int
var kit: int
var seats: int
var hull: int
var max_hull: int
var speed: float
var lift: float
var pos := Vector2.ZERO
var vel := Vector2.ZERO
var facing := 1
var grounded := true
var load_count := 0
var fuel := 100.0
var escort := 0.0
var shield := 0.0
var invulnerable := 0.0
var fire_cd := 0.0
var respawn := 0.0
var boarding := 0.0
var target := -1
var perfect := false
var emergency := false
var threat := 0.0
var shake := 0.0
var zoom := 1.0
var hint := ""
var device := -1
var stick := Vector2.ZERO
var firing := false
var touch_id := -1
var fire_id := -1

func _init(number: int, craft: int, gear: int) -> void:
	id = number
	model = craft
	kit = gear
	var spec: Array = Dustoff.FLEET[craft]
	seats = spec[1]
	speed = spec[2]
	max_hull = spec[3] + (2 if kit == 1 else 0)
	lift = spec[4]
	hull = max_hull

func damage() -> String:
	if hull <= 1 or fuel <= 0: return "CRITICAL"
	if hull == max_hull: return ""
	if hull <= max_hull-4: return "FUEL LEAK"
	if hull <= max_hull-3: return "TAIL"
	if hull <= max_hull-2: return "ENGINE"
	return "LIGHT"

func controls(duo: bool) -> void:
	var pads := Input.get_connected_joypads()
	# One controller plus a keyboard puts the controller on the second aircraft.
	var pad := 0 if duo and pads.size() == 1 and id == 1 else id
	device = pads[pad] if pads.size() > pad and not (duo and pads.size()==1 and id==0) else -1
	if touch_id == -1:
		stick = Vector2.ZERO
		if not duo or id == 0:
			stick = keys(KEY_A,KEY_D,KEY_W,KEY_S)
		if not duo or id == 1:
			stick += keys(KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN)
		if device != -1:
			var axis := Vector2(Input.get_joy_axis(device,JOY_AXIS_LEFT_X),Input.get_joy_axis(device,JOY_AXIS_LEFT_Y))
			if axis.length() > 0.18:
				stick += axis
			stick += Vector2(int(button(JOY_BUTTON_DPAD_RIGHT))-int(button(JOY_BUTTON_DPAD_LEFT)),
				int(button(JOY_BUTTON_DPAD_DOWN))-int(button(JOY_BUTTON_DPAD_UP)))
		stick = stick.limit_length()
	firing = fire_id >= 0 or Input.is_physical_key_pressed(KEY_SPACE if id == 0 else KEY_ENTER) or button(JOY_BUTTON_A)

func keys(left: Key, right: Key, up: Key, down: Key) -> Vector2:
	return Vector2(int(Input.is_physical_key_pressed(right))-int(Input.is_physical_key_pressed(left)),
		int(Input.is_physical_key_pressed(down))-int(Input.is_physical_key_pressed(up)))

func button(code: JoyButton) -> bool:
	return device >= 0 and Input.is_joy_button_pressed(device,code)

func rumble(amount: float) -> void:
	if device >= 0:
		Input.start_joy_vibration(device,amount,amount*0.7,0.2)
