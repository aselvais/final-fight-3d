extends Node3D
## STEEL JAW - game director: modes, camera, waves, scoring, audio, effects.

enum Mode { TITLE, PLAY, CONTINUE, GAMEOVER, CLEAR }

const CAM_Y := 3.6
const CAM_Z := 10.5
const CAM_PITCH := -8.0
const HALF_VIEW := 6.4
const PLAYER_MARGIN := 5.0
const MAX_TOKENS := 2
const HISCORE_PATH := "user://hiscore.txt"
const DOCKS_X := 100.0  # where the warehouse district (and its music) starts

const ZONES := [
	{"x": 12.0, "waves": [["punk", "punk"], ["punk2", "punk", "punk"]]},
	{"x": 34.0, "waves": [["punk", "slick"], ["punk2", "punk2", "bruiser"]]},
	{"x": 58.0, "waves": [["slick", "punk", "punk2"], ["bruiser", "slick", "punk"]]},
	{"x": 82.0, "waves": [["punk", "punk2", "punk", "slick"], ["bruiser", "bruiser"]]},
	{"x": 112.0, "waves": [["slick", "slick", "punk2"], ["punk", "punk", "bruiser", "punk2"]]},
	{"x": 140.0, "waves": [["boss", "punk", "punk2"]], "boss": true},
]
const BREAKABLES := [
	[7.0, "barrel", "food_small"], [10.0, "trashcan", "cash"], [26.0, "crate", "watch"],
	[31.0, "boxes", "food_big"], [47.0, "trashcan", "soda"], [55.0, "barrel", "apple"],
	[69.0, "crate", "food_big"], [78.0, "trashcan", "gem"], [96.0, "boxes", "sushi"],
	[106.0, "crate", "cash"], [118.0, "barrel", "food_small"], [127.0, "crate", "food_big"],
	[133.0, "trashcan", "goldbar"],
]

# --- stage 2: Krome Steelworks ---
const ZONES2 := [
	{"x": 14.0, "waves": [["welder", "punk2"], ["wrench", "welder", "punk"]]},
	{"x": 38.0, "waves": [["drone", "wrench", "welder"], ["bruiser", "drone", "welder"]]},
	{"x": 62.0, "waves": [["slick", "wrench", "drone"], ["welder", "wrench", "welder", "drone"]]},
	{"x": 86.0, "waves": [["wrench", "wrench", "drone", "punk2"], ["bruiser", "welder", "slick", "drone"]]},
	{"x": 112.0, "lift": true, "drop": true, "waves": [["welder", "punk2", "drone"],
		["wrench", "slick", "drone", "welder"], ["bruiser", "wrench", "drone"]]},
	{"x": 150.0, "waves": [["vulka"]], "boss": true},
]
const BREAKABLES2 := [
	[6.0, "toolbox", "pipe"], [10.5, "oildrum", ""], [22.0, "steelcrate", "lunchbox"], [28.0, "locker", "silver"],
	[33.0, "oildrum", ""], [45.0, "toolbox", "rivetgun"], [51.0, "hazbarrel", "donut"], [74.0, "locker", "rage"],
	[77.0, "steelcrate", "thermos"], [82.5, "oildrum", ""], [89.5, "oildrum", ""], [95.0, "toolbox", "hammer"],
	[99.0, "cart", "turkey"], [108.0, "steelcrate", "clock"], [116.5, "locker", "oneup"], [128.0, "toolbox", "pipe"],
	[134.0, "hazbarrel", "trophy"], [144.5, "oildrum", ""], [146.0, "steelcrate", "turkey"], [155.5, "oildrum", ""],
	[157.0, "locker", "rivetgun"],
]
const STAGES := {
	1: {"title": "RUST CITY", "sub": "STAGE 1 - LOWER MARKET", "music": "stage", "boss_music": "boss",
		"voice": ["intro_game", "intro_level_downtown"], "boss_voice": "intro_boss",
		"boss_msg": "BARON KROME APPROACHES", "zones": ZONES, "breakables": BREAKABLES,
		"reinforce": [["punk", "slick"], ["punk2", "bruiser"]]},
	2: {"title": "KROME STEELWORKS", "sub": "STAGE 2 - THE CRUCIBLE", "music": "foundry", "boss_music": "boss2",
		"voice": ["intro_level_foundry"], "boss_voice": "intro_boss2",
		"boss_msg": "VULKA THE IRON MATRON", "zones": ZONES2, "breakables": BREAKABLES2,
		"reinforce": [["drone", "welder"], ["wrench", "drone"]], "defer_x": 120.0},
}
const LAST_STAGE := 2

var stage := 1
var start_stage := 1  # picked on the title menu
var zones: Array = ZONES
var hazard: Props.Hazard
var cam_pull := 0.0  # 0..1: camera pulls back and tilts for the lift and the final boss
var _leaving := false
var mode: int = Mode.TITLE
var level: Level
var actors: Node3D
var camera: Camera3D
var player: Player
var enemies: Array = []
var pickups: Array = []
var tokens: Array = []
var hud: Control
var music: AudioStreamPlayer
var mobile_controls := false  # on-screen touch controls; on by default on touch devices
var menu_sel := 0  # title menu: 0 = START, 1 = STAGE, 2 = MOBILE CONTROLS
var voice: AudioStreamPlayer
var _voice_queue: Array = []
var _sfx_players: Array = []
var _sfx_i := 0
var _sounds := {}

var z_min := -1.85
var z_max := 2.3
var cam_x := 6.0
var lock := false
var lock_center := 0.0
var zone_i := 0
var wave_i := 0
var spawn_queue: Array = []
var spawn_t := 0.0
var wave_delay := 0.0
var boss: Enemy = null
var reinforce := 0

var score := 0
var hiscore := 20000
var lives := 3
var time_left := 99.0
var message := ""
var submessage := ""
var msg_t := 0.0
var show_go := false
var last_foe: Node = null
var foe_timer := 0.0
var fade := 1.0
var paused := false
var continue_t := 0.0
var shake := 0.0
var t := 0.0
var end_t := 0.0
var respawn_t := -1.0


func _ready() -> void:
	randomize()
	_setup_input()
	_load_hiscore()
	actors = Node3D.new()
	add_child(actors)
	hazard = Props.Hazard.new()
	add_child(hazard)
	for a in OS.get_cmdline_user_args():  # e.g. "-- --stage=2" to preview a stage on the title screen
		if a.begins_with("--stage="):
			start_stage = clampi(a.get_slice("=", 1).to_int(), 1, LAST_STAGE)
	camera = Camera3D.new()
	camera.fov = 40.0
	camera.rotation_degrees.x = CAM_PITCH
	camera.position = Vector3(cam_x, CAM_Y, CAM_Z)
	add_child(camera)
	camera.make_current()
	_setup_audio()
	_build_stage(1)
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = preload("res://scripts/hud.gd").new()
	hud.game = self
	layer.add_child(hud)
	mobile_controls = _is_mobile()
	var touch_layer := CanvasLayer.new()
	touch_layer.layer = 10
	add_child(touch_layer)
	var touch: Control = preload("res://scripts/touch_controls.gd").new()
	touch.game = self
	touch_layer.add_child(touch)
	play_music("title")


# ------------------------------------------------------------------ setup
func _setup_input() -> void:
	var keys := {
		"left": [KEY_LEFT, KEY_A], "right": [KEY_RIGHT, KEY_D], "up": [KEY_UP, KEY_W], "down": [KEY_DOWN, KEY_S],
		"attack": [KEY_J, KEY_Z], "jump": [KEY_K, KEY_X, KEY_SPACE], "special": [KEY_L, KEY_C],
		"start": [KEY_ENTER, KEY_KP_ENTER],
	}
	var pads := {
		"left": JOY_BUTTON_DPAD_LEFT, "right": JOY_BUTTON_DPAD_RIGHT, "up": JOY_BUTTON_DPAD_UP,
		"down": JOY_BUTTON_DPAD_DOWN, "attack": JOY_BUTTON_X, "jump": JOY_BUTTON_A,
		"special": JOY_BUTTON_B, "start": JOY_BUTTON_START,
	}
	for action in keys:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, 0.3)
		for k in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
		var jb := InputEventJoypadButton.new()
		jb.button_index = pads[action]
		InputMap.action_add_event(action, jb)
	var axes := {"left": [JOY_AXIS_LEFT_X, -1.0], "right": [JOY_AXIS_LEFT_X, 1.0],
		"up": [JOY_AXIS_LEFT_Y, -1.0], "down": [JOY_AXIS_LEFT_Y, 1.0]}
	for action in axes:
		var jm := InputEventJoypadMotion.new()
		jm.axis = axes[action][0]
		jm.axis_value = axes[action][1]
		InputMap.action_add_event(action, jm)


func _setup_audio() -> void:
	for n in ["whoosh", "hit", "hit_heavy", "thud", "jump", "pickup", "break", "grab", "go", "lose",
			"special", "clear", "blip", "weapon_hit", "hammer", "rivet", "flame", "explode", "zap", "drone",
			"throw", "clang", "powerup", "oneup", "weapon_pick", "elevator", "press", "alarm", "metal_break"]:
		_sounds[n] = load("res://assets/audio/%s.wav" % n)
	for i in 10:
		var p := AudioStreamPlayer.new()
		p.volume_db = -4.0
		add_child(p)
		_sfx_players.append(p)
	music = AudioStreamPlayer.new()
	music.volume_db = -12.0
	add_child(music)
	voice = AudioStreamPlayer.new()
	voice.volume_db = -8.2
	voice.finished.connect(_next_voice)
	add_child(voice)


func sfx(n: String, pitch_var := 0.08) -> void:
	if not _sounds.has(n):
		return
	var p: AudioStreamPlayer = _sfx_players[_sfx_i]
	_sfx_i = (_sfx_i + 1) % _sfx_players.size()
	p.stream = _sounds[n]
	p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
	p.play()


## Music tracks live in assets/music: title, stage, docks, boss.
func play_music(n: String) -> void:
	var s: AudioStream = load("res://assets/music/%s.mp3" % n)
	if music.stream == s and music.playing:
		return
	if s is AudioStreamMP3:
		s.loop = true
	music.stream = s
	music.play()


## Spoken lines live in assets/voice. Queued lines play one after another.
func say(n: String) -> void:
	_voice_queue.append(n)
	if not voice.playing:
		_next_voice()


func _next_voice() -> void:
	if _voice_queue.is_empty():
		return
	voice.stream = load("res://assets/voice/%s.mp3" % _voice_queue.pop_front())
	voice.play()


## Track for where the player is: the Docks and the lift get their own themes.
func _stage_music() -> String:
	if stage == 2:
		return "elevator" if level.lift_state > 0 else "foundry"
	return "docks" if player and player.position.x >= DOCKS_X else "stage"


func _load_hiscore() -> void:
	if FileAccess.file_exists(HISCORE_PATH):
		hiscore = maxi(hiscore, FileAccess.get_file_as_string(HISCORE_PATH).strip_edges().to_int())


func _save_hiscore() -> void:
	var f := FileAccess.open(HISCORE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(str(hiscore))


var _char_meta := {}


func frame_h(sheet: String) -> int:
	if _char_meta.is_empty():
		_char_meta = JSON.parse_string(FileAccess.get_file_as_string("res://assets/sprites/characters.json"))
	return int(_char_meta[sheet]["frame_h"])


# ------------------------------------------------------------------ queries used by fighters
func is_simulating() -> bool:
	return (mode == Mode.PLAY or mode == Mode.CLEAR) and not paused


func player_control() -> bool:
	return mode == Mode.PLAY and not paused


func player_targetable() -> bool:
	return player != null and mode == Mode.PLAY and player.state not in [Fighter.S.DEAD, Fighter.S.WIN]


func player_x_bounds() -> Vector2:
	return Vector2(cam_x - PLAYER_MARGIN, cam_x + PLAYER_MARGIN)


func on_screen(x: float, margin := 0.0) -> bool:
	return absf(x - cam_x) < HALF_VIEW - margin


func floor_push(p: Vector3) -> float:
	return level.floor_push(p)


func projectile_targets(team: int) -> Array:
	if team == 0:
		return targets_for(player)
	return [player] if player_targetable() else []


func targets_for(f: Node3D) -> Array:
	if f.team == 0:
		var out: Array = []
		for e in enemies:
			if is_instance_valid(e):
				out.append(e)
		for c in actors.get_children():
			if c is Props.Breakable:
				out.append(c)
		return out
	if player_targetable():
		return [player]
	return []


func teammates_of(f: Fighter) -> Array:
	return enemies.filter(func(e): return is_instance_valid(e)) if f.team == 1 else []


func request_token(e: Enemy) -> bool:
	tokens = tokens.filter(func(x): return is_instance_valid(x) and x.state in [Fighter.S.IDLE, Fighter.S.WALK, Fighter.S.ATTACK])
	if e in tokens:
		return true
	if tokens.size() < MAX_TOKENS:
		tokens.append(e)
		return true
	return false


func release_token(e: Node) -> void:
	tokens.erase(e)


# ------------------------------------------------------------------ events
func add_score(n: int) -> void:
	score += n
	if score > hiscore:
		hiscore = score


func on_fighter_hit(target: Node, attacker: Node, data: Dictionary) -> void:
	var heavy: bool = data.get("heavy", false) or data.get("knock", false)
	sfx("hit_heavy" if heavy else "hit")
	spawn_spark(target.global_position + Vector3(-signf(target.position.x - attacker.position.x) * 0.15, 1.15 + target.height, 0.08))
	if heavy:
		shake = maxf(shake, 0.12)
	if attacker is Props.Projectile:
		attacker = attacker.shooter
	if attacker == player and target is Enemy:
		last_foe = target
		foe_timer = 3.0
		add_score(10 * int(data.get("dmg", 5)))
	elif target == player:
		pass


func on_body_slam(f: Fighter) -> void:
	sfx("thud")
	shake = maxf(shake, 0.18)
	spawn_dust(f.global_position)


func on_enemy_dead(e: Enemy) -> void:
	add_score(e.score_value)
	release_token(e)
	if e == boss:
		_boss_defeated()


func forget_enemy(e: Node) -> void:
	enemies.erase(e)
	tokens.erase(e)


func on_player_dead() -> void:
	lives -= 1
	if lives > 0:
		respawn_t = 0.8
	else:
		mode = Mode.CONTINUE
		continue_t = 9.99
		sfx("lose")
		music.stop()


# ------------------------------------------------------------------ spawning / fx
func spawn_enemy(kind: String, drop := false) -> Enemy:
	var e := Enemy.new()
	e.configure(kind)
	var names: Array = (Enemy.TYPES[kind]["names"] as Array).duplicate()
	names.shuffle()
	var used := enemies.filter(func(x): return is_instance_valid(x)).map(func(x): return x.display_name)
	for n in names:
		if n not in used:
			e.display_name = n
			break
	e.setup(self, e.sheet_name(), frame_h(e.sheet_name()))
	var side := 1.0 if randf() < 0.6 else -1.0
	if e.is_boss:
		side = 1.0
	e.position = Vector3(cam_x + side * (HALF_VIEW + 1.5 + randf() * 1.5), 0.0, randf_range(z_min, z_max))
	e.facing = -int(side)
	if drop:
		# on the lift nobody can walk in: they jump down from the shaft above
		e.position.x = cam_x + randf_range(-4.5, 4.5)
		e.height = randf_range(7.0, 8.5)
		if not e.flying:
			e.set_state(Fighter.S.JUMP)
			e.play(["jump"], 1.0, false)
	elif e.flying:
		e.height = Enemy.FLY_H
	actors.add_child(e)
	enemies.append(e)
	if e.is_boss:
		boss = e
	return e


func spawn_spark(pos: Vector3) -> void:
	var s := Props.AnimFx.new()
	s.texture = preload("res://assets/fx/spark.png")
	s.hframes = 3
	s.frames_n = 3
	s.fps = 22.0
	s.pixel_size = Fighter.PIXEL
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.shaded = false
	s.no_depth_test = true
	s.render_priority = 10
	s.position = pos
	actors.add_child(s)


func spawn_dust(pos: Vector3) -> void:
	var s := Props.AnimFx.new()
	s.texture = preload("res://assets/fx/dust.png")
	s.hframes = 4
	s.frames_n = 4
	s.fps = 12.0
	s.pixel_size = Fighter.PIXEL * 1.3
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.shaded = false
	s.position = Vector3(pos.x, 0.25, pos.z + 0.05)
	actors.add_child(s)


func spawn_debris(pos: Vector3, dir: float) -> void:
	var d := Props.Debris.new()
	d.texture = preload("res://assets/sprites/debris.png")
	d.pixel_size = Fighter.PIXEL
	d.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	d.shaded = false
	d.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	d.position = pos
	d.vel = Vector3(dir * randf_range(1.0, 4.0) + randf_range(-1.5, 1.5), randf_range(3.0, 6.5), randf_range(-0.6, 0.6))
	actors.add_child(d)


func spawn_boom(pos: Vector3, size := 1.0) -> void:
	var s := Props.AnimFx.new()
	s.texture = preload("res://assets/fx/boom.png")
	s.hframes = 4
	s.frames_n = 4
	s.fps = 11.0
	s.pixel_size = Fighter.PIXEL * 1.5 * size
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.shaded = false
	s.position = pos + Vector3(0, 0.7 * size, 0.1)
	actors.add_child(s)


func spawn_flash(pos: Vector3, col: Color, energy := 4.0, life := 0.3) -> void:
	var l := Props.FlashLight.new()
	l.light_color = col
	l.e0 = energy
	l.light_energy = energy
	l.life = life
	l.omni_range = 6.0
	l.position = pos
	actors.add_child(l)


func spawn_projectile(from: Fighter, tex: String, pos: Vector3, speed: float, data: Dictionary, spin := 0.0,
		hit_sfx := "hit", glow := false) -> void:
	var p := Props.Projectile.new()
	p.game = self
	p.shooter = from
	p.team = from.team
	p.facing = from.facing
	p.speed = speed
	p.spin = spin
	p.data = data
	p.hit_sfx = hit_sfx
	p.sprite = Props.make_sprite("res://assets/sprites/%s.png" % tex)
	p.sprite.flip_h = from.facing < 0
	p.add_child(p.sprite)
	if glow:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.6, 0.2)
		l.light_energy = 2.5
		l.omni_range = 3.5
		p.add_child(l)
	p.position = pos
	actors.add_child(p)


func spawn_firedrop(pos: Vector3) -> void:
	var d := Props.FireDrop.new()
	d.setup(self)
	d.position = Vector3(clampf(pos.x, cam_x - HALF_VIEW + 0.5, cam_x + HALF_VIEW - 0.5), 0.0, clampf(pos.z, z_min, z_max))
	actors.add_child(d)


## Scenery hits (presses, shockwaves, blasts): everyone inside the box gets it.
func hazard_hit(pos: Vector3, rx: float, rz: float, data: Dictionary, hit_player := true, hit_enemies := true,
		max_h := 1.5) -> void:
	hazard.position = pos
	var list: Array = []
	if hit_enemies:
		list.append_array(enemies.filter(func(e): return is_instance_valid(e)))
	if hit_player and player_targetable():
		list.append(player)
	for f in list:
		if not f.can_be_hit() or f.height > max_h:
			continue
		if absf(f.position.x - pos.x) > rx + f.body_half_w or absf(f.position.z - pos.z) > rz:
			continue
		f.receive_hit(hazard, data)


func explode(pos: Vector3, radius := 1.7, dmg := 22, hit_player := true, hit_enemies := true) -> void:
	sfx("explode", 0.12)
	shake = maxf(shake, 0.3 * minf(1.0, radius))
	spawn_boom(pos, radius / 1.5)
	spawn_flash(pos + Vector3(0, 0.9, 0.4), Color(1.0, 0.6, 0.2), 6.0, 0.4)
	hazard_hit(pos, radius, radius * 0.6, {"dmg": dmg, "knock": true, "kx": 4.5, "ky": 6.5, "heavy": true},
		hit_player, hit_enemies)
	if hit_enemies:  # chain reaction with other breakables
		for c in actors.get_children():
			if c is Props.Breakable and c.can_be_hit() and absf(c.position.x - pos.x) < radius \
					and absf(c.position.z - pos.z) < radius:
				c.hits = 1
				c.receive_hit(hazard, {})


func press_slam(p: Node3D) -> void:
	if on_screen(p.position.x, -2.0):
		sfx("press", 0.05)
		shake = maxf(shake, 0.2)
		spawn_dust(p.position + Vector3(-0.7, 0, 0.5))
		spawn_dust(p.position + Vector3(0.7, 0, 0.5))
	hazard_hit(p.position, 0.8, 0.72, {"dmg": 14, "knock": true, "kx": 3.5, "ky": 3.5, "heavy": true}, true, true, 1.2)


## Vulka's hammer: the direct blow is a normal attack, this is the ground shockwave.
func boss_slam(e: Enemy) -> void:
	var c := e.position + Vector3(e.facing * 0.95, 0, 0)
	sfx("hammer", 0.05)
	shake = maxf(shake, 0.35)
	spawn_flash(c + Vector3(0, 0.5, 0.4), Color(1.0, 0.5, 0.15), 6.0, 0.35)
	for i in 6:
		spawn_dust(c + Vector3((i - 2.5) * 0.9, 0, randf_range(-0.3, 0.3)))
	hazard_hit(c, 2.7, 1.1, {"dmg": 10, "knock": true, "kx": 3.5, "ky": 6.5, "heavy": true}, true, false, 0.25)


func on_boss_enraged(_e: Enemy) -> void:
	sfx("alarm", 0.0)
	_show_message("VULKA IS FURIOUS!", "WATCH THE SKY - SLAG INCOMING", 2.4)


func on_lift_arrived() -> void:
	sfx("thud", 0.05)
	shake = maxf(shake, 0.25)
	_spawn_breakables(STAGES[stage].get("defer_x", INF), INF)


func spawn_pickup(kind: String, pos: Vector3, uses := -1) -> void:
	var p := Props.Pickup.new()
	p.uses = uses
	p.setup(kind)
	p.position = Vector3(pos.x, 0.0, pos.z + 0.15)
	actors.add_child(p)
	pickups.append(p)


# ------------------------------------------------------------------ flow
## Mobile controls are on by default when the game runs on a touch device.
func _is_mobile() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios") \
		or DisplayServer.is_touchscreen_available()


## Row 0 starts the game, row 1 picks the stage, row 2 switches the on-screen controls.
func menu_activate(i: int) -> void:
	sfx("blip")
	if i == 0:
		_start_game()
	elif i == 1:
		start_stage = start_stage % LAST_STAGE + 1
	else:
		mobile_controls = not mobile_controls


func _start_game() -> void:
	score = 0
	lives = 3
	player = Player.new()
	player.setup(self, "dex", frame_h("dex"))
	player.position = Vector3(2.5, 0.0, 0.6)
	actors.add_child(player)
	_begin_stage(start_stage)


## Tear down the current world and build stage n (level, breakables, wave state).
func _build_stage(n: int) -> void:
	stage = n
	var st: Dictionary = STAGES[n]
	zones = st["zones"]
	if level:
		remove_child(level)
		level.free()
	for c in actors.get_children():
		if c != player:
			c.queue_free()
	enemies.clear()
	pickups.clear()
	tokens.clear()
	spawn_queue.clear()
	boss = null
	last_foe = null
	reinforce = 0
	zone_i = 0
	wave_i = 0
	wave_delay = 0.0
	lock = false
	show_go = false
	level = Level2.new() if n == 2 else Level.new()
	level.game = self
	add_child(level)
	move_child(level, 0)
	level.build()
	z_min = level.z_min
	z_max = level.z_max
	_spawn_breakables(-INF, st.get("defer_x", INF))


func _spawn_breakables(from_x: float, to_x: float) -> void:
	for b in STAGES[stage]["breakables"]:
		if b[0] < from_x or b[0] >= to_x:
			continue
		var br := Props.Breakable.new()
		br.setup(self, b[1], b[2])
		br.position = Vector3(b[0], 0.0, randf_range(-1.7, -1.2))
		actors.add_child(br)


func _begin_stage(n: int) -> void:
	if n != stage or zone_i > 0:
		_build_stage(n)
	var st: Dictionary = STAGES[n]
	mode = Mode.PLAY
	_leaving = false
	fade = 1.0
	time_left = 99.0
	cam_x = 6.0
	cam_pull = 0.0
	player.respawn(2.5, 0.6)
	player.invuln = 0.0
	_show_message(st["title"], st["sub"], 2.6)
	play_music(st["music"])
	_voice_queue.clear()
	for v in st["voice"]:
		say(v)
	sfx("go")


## Debug builds only: F2 knocks out everyone on screen, F3 warps to the next fight, F4 skips one,
## F5 cycles weapons, F6 starts rage and drops the boss to half health.
func _unhandled_key_input(event: InputEvent) -> void:
	if not OS.is_debug_build() or mode != Mode.PLAY or not event.is_pressed() or event.is_echo():
		return
	if event.keycode == KEY_F2:
		spawn_queue.clear()
		for e in enemies:
			if is_instance_valid(e) and e.state != Fighter.S.DEAD:
				e.hp = 0
				e.knockdown(1.0, 2.0, 4.0)
	elif event.keycode == KEY_F5:
		var order := ["pipe", "hammer", "rivetgun"]
		player.equip(order[(order.find(player.weapon) + 1) % 3])
	elif event.keycode == KEY_F6:
		player.start_rage()
		if boss and is_instance_valid(boss):
			boss.hp = mini(boss.hp, boss.max_hp / 2 - 1)
	elif event.keycode == KEY_F4 and not lock:
		zone_i = mini(zone_i + 1, zones.size() - 1)  # skip a fight without playing it
	elif event.keycode == KEY_F3 and not lock and zone_i < zones.size():
		player.position.x = zones[zone_i]["x"] - 4.5
		cam_x = player.position.x


func _show_message(m: String, sub := "", dur := 2.0) -> void:
	message = m
	submessage = sub
	msg_t = dur


func _process(delta: float) -> void:
	t += delta
	level.update_flicker(t)
	if is_simulating():
		level.tick(delta)
	if fade > 0.0 and mode != Mode.GAMEOVER and not _leaving:
		fade = maxf(0.0, fade - delta * 1.5)
	if msg_t > 0.0:
		msg_t -= delta
		if msg_t <= 0.0:
			message = ""
			submessage = ""
	foe_timer = maxf(0.0, foe_timer - delta)
	var start := Input.is_action_just_pressed("start")
	match mode:
		Mode.TITLE:
			cam_x = 70.0 - cos(t * 0.06) * 62.0
			if Input.is_action_just_pressed("down"):
				menu_sel = (menu_sel + 1) % 3
				sfx("blip")
			if Input.is_action_just_pressed("up"):
				menu_sel = (menu_sel + 2) % 3
				sfx("blip")
			if menu_sel > 0 and (Input.is_action_just_pressed("left") or Input.is_action_just_pressed("right")):
				menu_activate(menu_sel)
			if start:
				menu_activate(menu_sel)
		Mode.PLAY:
			if start:
				paused = not paused
				sfx("blip")
			if not paused:
				_play_update(delta)
		Mode.CONTINUE:
			continue_t -= delta
			if start:
				lives = 3
				score = 0
				mode = Mode.PLAY
				player.respawn(cam_x - 2.0, 0.6)
				_blast_enemies()
				time_left = 99.0
				play_music(STAGES[stage]["boss_music"] if boss and is_instance_valid(boss) else _stage_music())
			elif continue_t <= 0.0:
				mode = Mode.GAMEOVER
				end_t = 0.0
				_show_message("GAME OVER", "", 99.0)
				_save_hiscore()
		Mode.GAMEOVER:
			end_t += delta
			if end_t > 3.0:
				fade = minf(1.0, fade + delta)
			if end_t > 4.5:
				get_tree().reload_current_scene()
		Mode.CLEAR:
			end_t += delta
			if stage < LAST_STAGE:
				# on to the next stage: fade out, rebuild the world, fade back in
				if end_t > 3.2 and message == "STAGE CLEAR!":
					_show_message("NEXT: " + String(STAGES[stage + 1]["title"]), "FOLLOW THE TRAIL TO THE FURNACES", 999.0)
				if end_t > 6.0 or (end_t > 3.4 and start):
					_leaving = true
				if _leaving:
					fade = minf(1.0, fade + delta * 2.0)
					if fade >= 1.0:
						_save_hiscore()
						_begin_stage(stage + 1)
			else:
				if end_t > 3.5 and message == "STAGE CLEAR!":
					_show_message("RUST CITY IS FREE", "FINAL SCORE %07d - PRESS ENTER" % score, 999.0)
					say("ending")
				if end_t > 4.0 and start:
					_save_hiscore()
					get_tree().reload_current_scene()
	_update_camera(delta)


func _play_update(delta: float) -> void:
	# switch to the Docks theme on entering the warehouse district (not during the boss)
	if music.stream and music.stream.resource_path.ends_with("stage.mp3") and _stage_music() == "docks":
		play_music("docks")
		say("intro_level_docks")
	# timer
	if player.state != Fighter.S.DEAD:
		time_left -= delta * 0.5
		if time_left <= 0.0:
			time_left = 99.0
			player.hp = 0
			player.knockdown(-float(player.facing), 1.0, 4.0)
	# respawn after losing a life
	if respawn_t > 0.0:
		respawn_t -= delta
		if respawn_t <= 0.0:
			player.respawn(cam_x - 1.5, 0.6)
			_blast_enemies()
			time_left = 99.0
	# pickups
	for p in pickups.duplicate():
		if not is_instance_valid(p):
			pickups.erase(p)
			continue
		if player.state in [Fighter.S.IDLE, Fighter.S.WALK] and absf(p.position.x - player.position.x) < 0.5 and absf(p.position.z - player.position.z) < 0.4:
			_collect(p)
	# zones and waves
	_update_zone(delta)


func _collect(p: Props.Pickup) -> void:
	match p.kind:
		"food_big":
			player.hp = player.max_hp
			add_score(500)
		"food_small", "sushi":
			player.hp = mini(player.max_hp, player.hp + 40)
			add_score(200)
		"soda", "apple":
			player.hp = mini(player.max_hp, player.hp + 20)
			add_score(100)
		"cash":
			add_score(2000)
		"watch":
			add_score(3000)
		"gem", "goldbar":
			add_score(5000)
		# --- stage 2 ---
		"turkey":
			player.hp = player.max_hp
			add_score(500)
		"lunchbox":
			player.hp = mini(player.max_hp, player.hp + 40)
			add_score(200)
		"thermos", "donut":
			player.hp = mini(player.max_hp, player.hp + 20)
			add_score(100)
		"silver":
			add_score(3000)
		"trophy":
			add_score(8000)
		"clock":
			time_left = 99.0
			add_score(1000)
		"oneup":
			lives += 1
			sfx("oneup", 0.0)
			_show_message("1UP!", "EXTRA LIFE", 1.2)
		"rage":
			player.start_rage()
			sfx("powerup", 0.0)
			_show_message("STEEL RAGE!", "DOUBLE DAMAGE", 1.2)
		"pipe", "hammer", "rivetgun":
			player.equip(p.kind, p.uses)
	sfx("pickup", 0.0)
	pickups.erase(p)
	p.queue_free()


func _blast_enemies() -> void:
	for e in enemies:
		if is_instance_valid(e) and e.can_be_hit() and absf(e.position.x - player.position.x) < 4.0:
			e.knockdown(signf(e.position.x - player.position.x), 3.0, 4.0)


func _update_zone(delta: float) -> void:
	if zone_i >= zones.size():
		return
	var z: Dictionary = zones[zone_i]
	var st: Dictionary = STAGES[stage]
	cam_pull = move_toward(cam_pull, 1.0 if lock and (z.get("lift", false) or (stage == 2 and z.get("boss", false))) else 0.0,
		delta * 0.8)
	if not lock:
		if player.position.x >= z["x"] - 3.0:
			lock = true
			lock_center = z["x"]
			show_go = false
			wave_i = 0
			_queue_wave(z["waves"][0])
			if z.get("boss", false):
				play_music(st["boss_music"])
				say(st["boss_voice"])
				_show_message("WARNING!", st["boss_msg"], 2.5)
			if z.get("lift", false):
				level.start_lift()
				play_music("elevator")
				say("intro_elevator")
				sfx("elevator", 0.0)
				shake = maxf(shake, 0.2)
				_show_message("GOING UP!", "FREIGHT LIFT TO THE ROOF", 2.2)
		return
	# spawn queued enemies one by one
	if not spawn_queue.is_empty():
		spawn_t -= delta
		if spawn_t <= 0.0:
			spawn_enemy(spawn_queue.pop_front(), z.get("drop", false))
			spawn_t = 0.55
		return
	var alive := enemies.filter(func(e): return is_instance_valid(e) and e.state != Fighter.S.DEAD)
	if z.get("boss", false):
		if boss and is_instance_valid(boss) and boss.hp > 0 and alive.size() <= 1 and reinforce < 3:
			wave_delay += delta
			if wave_delay > 2.5:
				wave_delay = 0.0
				reinforce += 1
				_queue_wave(st["reinforce"][0] if reinforce % 2 == 1 else st["reinforce"][1])
		return
	if alive.is_empty():
		wave_delay += delta
		if wave_delay < 0.8:
			return
		wave_delay = 0.0
		wave_i += 1
		var waves: Array = z["waves"]
		if wave_i < waves.size():
			_queue_wave(waves[wave_i])
		elif z.get("lift", false) and not level.dock_lift():
			wave_i = waves.size() - 1  # hold the lock until the lift has reached the roof
			wave_delay = 0.8
		else:
			if z.get("lift", false):
				_show_message("ROOFTOP", "THE CRUCIBLE", 2.2)
			lock = false
			zone_i += 1
			show_go = true
			time_left = 99.0
			sfx("go")


func _queue_wave(w: Array) -> void:
	spawn_queue = w.duplicate()
	spawn_t = 0.3


func _boss_defeated() -> void:
	mode = Mode.CLEAR
	end_t = 0.0
	show_go = false
	for e in enemies:
		if is_instance_valid(e) and e != boss and e.state != Fighter.S.DEAD:
			e.hp = 0
			e.knockdown(signf(e.position.x - player.position.x), 3.0, 5.0)
	Engine.time_scale = 0.3
	get_tree().create_timer(0.6, true, false, true).timeout.connect(_finish_clear)


func _finish_clear() -> void:
	Engine.time_scale = 1.0
	var bonus := int(time_left) * 100
	add_score(bonus)
	_show_message("STAGE CLEAR!", "TIME BONUS %d" % bonus, 999.0)
	music.stop()
	sfx("clear", 0.0)
	player.vel = Vector3.ZERO
	player.atk = {}
	player.grab_partner = null
	player.height = 0.0
	player.set_state(Fighter.S.WIN)


func _update_camera(delta: float) -> void:
	if mode != Mode.TITLE and player != null:
		var target: float
		if lock:
			target = lock_center
		else:
			target = maxf(cam_x, player.position.x + 1.2)
		target = clampf(target, HALF_VIEW - 1.0, level.length - HALF_VIEW + 2.0)
		cam_x = move_toward(cam_x, target, 7.0 * delta)
		if show_go and player.position.x > cam_x + 1.5:
			show_go = false
	shake = maxf(0.0, shake - delta)
	var off := Vector3.ZERO
	if shake > 0.0:
		off = Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake * 0.6
	# snap to the texel grid to keep the pixels stable while scrolling
	var pull := smoothstep(0.0, 1.0, cam_pull)
	camera.rotation_degrees.x = CAM_PITCH - 2.5 * pull
	camera.position = Vector3(snappedf(cam_x, 1.0 / 32.0), CAM_Y + 0.9 * pull, CAM_Z + 1.8 * pull) + off
