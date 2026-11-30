extends Control
## Arcade HUD drawn directly at the 400x225 native resolution.

var game: Node
var logo: Texture2D = preload("res://assets/ui/logo.png")
var go_tex: Texture2D = preload("res://assets/ui/go.png")
var t := 0.0
var hp_lag := 1.0
var foe_lag := 0.0
var _last_foe: Node = null

const YELLOW := Color(1.0, 0.86, 0.25)
const RED := Color(0.85, 0.15, 0.2)
const WHITE := Color(1, 1, 1)
const CYAN := Color(0.4, 0.9, 1.0)
const PINK := Color(1.0, 0.4, 0.75)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	t += delta
	queue_redraw()


func _bar(pos: Vector2, w: int, frac: float, lag: float, col: Color) -> void:
	draw_rect(Rect2(pos - Vector2(1, 1), Vector2(w + 2, 7)), Color(0.05, 0.02, 0.1))
	draw_rect(Rect2(pos, Vector2(w, 5)), Color(0.35, 0.05, 0.1))
	draw_rect(Rect2(pos, Vector2(roundf(w * lag), 5)), Color(1, 1, 1))
	draw_rect(Rect2(pos, Vector2(roundf(w * frac), 5)), col)
	draw_rect(Rect2(pos, Vector2(roundf(w * frac), 1)), col.lightened(0.5))


func _draw() -> void:
	if game == null:
		return
	var W := 400.0
	match game.mode:
		game.Mode.TITLE:
			_draw_title()
			_draw_fade()
			return
	var p: Player = game.player
	# player panel
	PixelFont.draw(self, Vector2(8, 5), "1P", CYAN)
	PixelFont.draw(self, Vector2(26, 5), "DEX", WHITE)
	var frac := float(p.hp) / p.max_hp
	hp_lag = move_toward(hp_lag, frac, get_process_delta_time() * 0.5)
	if hp_lag < frac:
		hp_lag = frac
	_bar(Vector2(8, 15), 110, frac, hp_lag, YELLOW)
	PixelFont.draw(self, Vector2(8, 24), "%07d" % game.score, WHITE)
	PixelFont.draw(self, Vector2(60, 5), "=%d" % maxi(0, game.lives), YELLOW)
	PixelFont.draw(self, Vector2(60, 24), "HI %07d" % game.hiscore, Color(0.7, 0.7, 0.8))
	# weapon in hand and rage timer
	if p.weapon != "":
		var wt: Texture2D = load("res://assets/sprites/%s.png" % p.weapon)
		draw_texture(wt, Vector2(8, 34 + (16 - wt.get_height()) / 2.0))
		PixelFont.draw(self, Vector2(14 + wt.get_width(), 38), "x%d" % p.weapon_uses, YELLOW)
	if p.rage_t > 0.0:
		PixelFont.draw(self, Vector2(78, 38), "RAGE", RED if int(t * 6.0) % 2 == 0 else YELLOW)
		draw_rect(Rect2(104, 39, roundf(40.0 * p.rage_t / p.RAGE_TIME), 4), Color(1.0, 0.5, 0.15))
	# timer
	PixelFont.draw_centered(self, W / 2.0 + 30, 4, "TIME", YELLOW)
	var tm := int(ceil(game.time_left))
	PixelFont.draw_centered(self, W / 2.0 + 30, 13, "%02d" % tm, WHITE if tm > 15 or int(t * 4) % 2 == 0 else RED, 2)
	# foe panel
	var foe = game.last_foe
	if foe != null and is_instance_valid(foe) and game.foe_timer > 0.0:
		if foe != _last_foe:
			_last_foe = foe
			foe_lag = float(foe.hp) / foe.max_hp
		var ff: float = float(foe.hp) / foe.max_hp
		foe_lag = move_toward(foe_lag, ff, get_process_delta_time() * 0.6)
		PixelFont.draw(self, Vector2(W - 120, 5), foe.display_name, PINK)
		_bar(Vector2(W - 120, 15), 110, ff, maxf(foe_lag, ff), Color(1.0, 0.5, 0.2))
	# GO arrow
	if game.show_go and int(t * 3.0) % 2 == 0:
		draw_texture(go_tex, Vector2(W - 52, 96))
	# center message
	if game.message != "":
		var y := 86.0
		PixelFont.draw_centered(self, W / 2.0, y, game.message, YELLOW, 2)
		if game.submessage != "":
			PixelFont.draw_centered(self, W / 2.0, y + 22, game.submessage, WHITE)
	if game.mode == game.Mode.CONTINUE:
		PixelFont.draw_centered(self, W / 2.0, 70, "CONTINUE?", CYAN, 3)
		PixelFont.draw_centered(self, W / 2.0, 100, str(int(ceil(game.continue_t))), YELLOW, 4)
		PixelFont.draw_centered(self, W / 2.0, 140, "PRESS ENTER", WHITE)
	if game.paused:
		draw_rect(Rect2(0, 0, W, 225), Color(0, 0, 0, 0.45))
		PixelFont.draw_centered(self, W / 2.0, 100, "PAUSE", YELLOW, 3)
	_draw_fade()


func _draw_title() -> void:
	draw_rect(Rect2(0, 0, 400, 225), Color(0.03, 0.01, 0.08, 0.35))
	var bob := roundf(sin(t * 2.0) * 2.0)
	draw_texture(logo, Vector2(200 - logo.get_width() / 2.0, 5 + bob))
	PixelFont.draw_centered(self, 200, 110, "RUST CITY BRAWL", CYAN)
	# menu: START, STAGE and MOBILE CONTROLS (Enter / tap to choose, arrows / tap to change)
	var rows := ["START", "STAGE: %d %s" % [game.start_stage, String(game.STAGES[game.start_stage]["title"])],
		"MOBILE CONTROLS: " + ("ON" if game.mobile_controls else "OFF")]
	for i in rows.size():
		var sel: bool = game.menu_sel == i
		var txt: String = (">  " if sel else "   ") + String(rows[i])
		PixelFont.draw_centered(self, 200, 121 + i * 16, txt, YELLOW if sel else WHITE, 2)
	var c := Color(0.85, 0.85, 0.95)
	if game.mobile_controls:
		PixelFont.draw_centered(self, 200, 172, "LEFT PAD: MOVE   RIGHT: ATK  JMP  SPC", c)
		PixelFont.draw_centered(self, 200, 182, "WALK INTO A THUG TO GRAB   BACK+ATK: THROW", c)
	else:
		PixelFont.draw_centered(self, 200, 172, "MOVE: ARROWS/WASD   PUNCH: J/Z   JUMP: K/X", c)
		PixelFont.draw_centered(self, 200, 182, "SPECIAL: L/C OR PUNCH+JUMP", c)
		PixelFont.draw_centered(self, 200, 192, "WALK INTO A THUG TO GRAB   BACK+PUNCH: THROW", c)
	PixelFont.draw_centered(self, 200, 204, "HI SCORE %07d" % game.hiscore, PINK)


func _draw_fade() -> void:
	if game.fade > 0.0:
		draw_rect(Rect2(0, 0, 400, 225), Color(0, 0, 0, game.fade))
