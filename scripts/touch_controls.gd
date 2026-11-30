extends Control
## On-screen touch controls: a virtual stick and buttons drawn over the game.
## Touches are turned into the same input actions the keyboard and gamepad use,
## so the fighters need no changes. Also handles taps on the title menu.

var game: Node
var _touches := {}  # finger index -> action name, "joy" or "" (nothing held)
var _joy_vec := Vector2.ZERO
var _joy_held := {}  # direction action -> true while the stick holds it
var _joy_base := Vector2(60, 172)
var _joy_r := 36.0
var _buttons := {
	"attack": [Vector2(352, 184), 20.0, "ATK"],
	"jump": [Vector2(384, 156), 20.0, "JMP"],
	"special": [Vector2(320, 156), 20.0, "SPC"],
}
var _pause_rect := Rect2(344, 3, 52, 14)
# Title menu rows, in base 400x225 coordinates (see hud.gd _draw_title).
var _menu_rects := [Rect2(70, 119, 260, 16), Rect2(40, 135, 320, 16), Rect2(40, 151, 320, 16)]


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _active() -> bool:
	return game != null and game.mobile_controls and game.mode != game.Mode.TITLE


func _input(event: InputEvent) -> void:
	if game == null:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_press(event.index, event.position)
		else:
			_release(event.index)
	elif event is InputEventScreenDrag:
		if _touches.get(event.index, "") == "joy":
			_update_joy(event.position)


func _press(idx: int, p: Vector2) -> void:
	if game.mode == game.Mode.TITLE:
		for i in _menu_rects.size():
			if _menu_rects[i].has_point(p):
				game.menu_sel = i
				game.menu_activate(i)
		return
	if not _active():
		return
	if _pause_rect.has_point(p):
		_touches[idx] = "start"
		Input.action_press("start")
		return
	if p.distance_to(_joy_base) <= _joy_r * 1.6:
		_touches[idx] = "joy"
		_update_joy(p)
		return
	for name in _buttons:
		if p.distance_to(_buttons[name][0]) <= _buttons[name][1] + 6.0:
			_touches[idx] = name
			Input.action_press(name)
			return
	# Outside play (game over, continue, clear), a tap anywhere acts as Enter.
	if game.mode != game.Mode.PLAY:
		_touches[idx] = "start"
		Input.action_press("start")


func _release(idx: int) -> void:
	var k: String = _touches.get(idx, "")
	_touches.erase(idx)
	if k == "joy":
		_joy_vec = Vector2.ZERO
	elif k != "":
		Input.action_release(k)


func _update_joy(p: Vector2) -> void:
	var v := (p - _joy_base) / _joy_r
	if v.length() > 1.0:
		v = v.normalized()
	_joy_vec = v


func _process(_delta: float) -> void:
	if not _active() and not _touches.is_empty():
		for idx in _touches:
			var k: String = _touches[idx]
			if k != "" and k != "joy":
				Input.action_release(k)
		_touches.clear()
		_joy_vec = Vector2.ZERO
	# stick -> direction actions, with a small dead zone
	var want := {"left": -_joy_vec.x, "right": _joy_vec.x, "up": -_joy_vec.y, "down": _joy_vec.y}
	for a in want:
		var s: float = want[a]
		if s > 0.25:
			Input.action_press(a, s)
			_joy_held[a] = true
		elif _joy_held.get(a, false):
			Input.action_release(a)
			_joy_held[a] = false
	queue_redraw()


func _draw() -> void:
	if not _active():
		return
	draw_circle(_joy_base, _joy_r, Color(1, 1, 1, 0.12))
	draw_arc(_joy_base, _joy_r, 0.0, TAU, 32, Color(1, 1, 1, 0.35), 1.0)
	var knob := _joy_base + _joy_vec * _joy_r
	draw_circle(knob, 13.0, Color(1, 1, 1, 0.5 if _joy_vec != Vector2.ZERO else 0.25))
	var held := _touches.values()
	for name in _buttons:
		var b: Array = _buttons[name]
		var down: bool = held.has(name)
		draw_circle(b[0], b[1], Color(1.0, 0.86, 0.25, 0.5 if down else 0.22))
		draw_arc(b[0], b[1], 0.0, TAU, 24, Color(1, 1, 1, 0.5), 1.0)
		PixelFont.draw_centered(self, b[0].x, b[0].y - 3.0, b[2], Color(1, 1, 1, 0.9))
	draw_rect(_pause_rect, Color(0, 0, 0, 0.35))
	PixelFont.draw_centered(self, _pause_rect.position.x + 26.0, _pause_rect.position.y + 3.0, "PAUSE", Color(1, 1, 1, 0.85))
