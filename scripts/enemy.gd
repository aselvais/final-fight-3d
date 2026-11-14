class_name Enemy
extends Fighter
## Street thugs and the boss. Simple "attack token" AI: only a couple of
## enemies commit to attacking at once, the rest circle at a distance.

const TYPES := {
	"punk": {"sheet": "punk", "hp": 36, "speed": 2.0, "zspeed": 1.3,
		"names": ["JAG", "RIX", "SPUD", "NAILS", "SKID"], "score": 300, "attacks": ["punch"], "dmg": 5},
	"punk2": {"sheet": "punk2", "hp": 40, "speed": 2.2, "zspeed": 1.4,
		"names": ["ZIGGY", "BOLT", "DUKE", "FUZZ"], "score": 350, "attacks": ["punch", "kick"], "dmg": 7},
	"slick": {"sheet": "slick", "hp": 44, "speed": 3.2, "zspeed": 1.9,
		"names": ["VEX", "SLY", "ACE"], "score": 500, "attacks": ["kick", "dash"], "dmg": 8},
	"bruiser": {"sheet": "bruiser", "hp": 110, "speed": 1.45, "zspeed": 1.0, "armor": 1,
		"names": ["MOOSE", "TANK", "BUBBA"], "score": 900, "attacks": ["heavy", "punch"], "dmg": 13, "half_w": 0.4},
	"boss": {"sheet": "boss", "hp": 320, "speed": 1.9, "zspeed": 1.3, "armor": 2,
		"names": ["BARON KROME"], "score": 10000, "attacks": ["heavy", "charge", "punch"], "dmg": 15,
		"half_w": 0.45, "grabbable": false},
}

var kind := "punk"
var cfg: Dictionary
var speed := 2.0
var zspeed := 1.3
var base_dmg := 6
var score_value := 300
var cooldown := 1.0
var think_t := 0.0
var hover_off := Vector2.ZERO
var side := 1
var dash_dir := 0
var is_boss := false


func configure(k: String) -> void:
	kind = k
	cfg = TYPES[k]
	team = 1
	max_hp = cfg["hp"]
	speed = cfg["speed"] * randf_range(0.9, 1.1)
	zspeed = cfg["zspeed"]
	base_dmg = cfg["dmg"]
	score_value = cfg["score"]
	armor = cfg.get("armor", 0)
	armor_left = armor
	grabbable = cfg.get("grabbable", true)
	body_half_w = cfg.get("half_w", 0.3)
	var names: Array = cfg["names"]
	display_name = names[randi() % names.size()]
	is_boss = k == "boss"
	cooldown = randf_range(0.6, 1.6)
	down_time = 0.9 if not is_boss else 0.7
	_reroll_hover()


func sheet_name() -> String:
	return cfg["sheet"]


func _reroll_hover() -> void:
	hover_off = Vector2(randf_range(1.9, 3.0), randf_range(-0.9, 0.9))
	think_t = randf_range(1.2, 2.6)


func _attack_data(name: String) -> Dictionary:
	match name:
		"punch":
			return {"anim": ["windup", "windup", "windup", "punch1", "punch1", "idle0"], "fps": 11.0,
				"active": Vector2(0.27, 0.40), "dur": 0.58, "dmg": base_dmg, "reach": 0.55, "width": 0.3, "stun": 0.35}
		"kick":
			return {"anim": ["windup", "windup", "kick", "kick", "kick", "idle0"], "fps": 10.0,
				"active": Vector2(0.2, 0.42), "dur": 0.6, "dmg": base_dmg + 2, "reach": 0.65, "width": 0.35,
				"knock": randf() < 0.3}
		"heavy":
			return {"anim": ["windup", "windup", "windup", "windup", "punch2", "punch2", "punch2", "idle0"], "fps": 10.0,
				"active": Vector2(0.4, 0.62), "dur": 0.85, "dmg": base_dmg, "reach": 0.7, "width": 0.4,
				"knock": true, "kx": 4.5, "heavy": true}
		"dash":
			return {"anim": ["windup", "windup", "kick"], "fps": 8.0, "active": Vector2(0.25, 0.7), "dur": 0.85,
				"dmg": base_dmg, "reach": 0.5, "width": 0.4, "knock": true, "dash": 6.5}
		"charge":
			return {"anim": ["windup", "windup", "windup", "windup", "windup", "punch2"], "fps": 10.0,
				"active": Vector2(0.5, 1.5), "dur": 1.6, "dmg": base_dmg + 5, "reach": 0.6, "width": 0.5,
				"knock": true, "kx": 5.0, "heavy": true, "dash": 7.5}
	return {}


func tick(delta: float) -> void:
	cooldown -= delta
	match state:
		S.IDLE, S.WALK:
			_think(delta)
		S.ATTACK:
			_attack_tick(delta)


func _think(delta: float) -> void:
	var p: Fighter = game.player
	if p == null or not game.player_targetable():
		vel.x = 0.0
		vel.z = 0.0
		state = S.IDLE
		play(["idle0", "idle1"], 3.0)
		return
	var dx := p.position.x - position.x
	var dz := p.position.z - position.z
	side = -1 if dx > 0.0 else 1  # which side of the player we stand on
	facing = 1 if dx > 0.0 else -1
	think_t -= delta
	if think_t <= 0.0:
		_reroll_hover()

	# no piling on: wait while the player is still reeling from a hit
	var attacking: bool = cooldown <= 0.0 and p.state != S.HURT and game.request_token(self)
	var want := Vector2.ZERO
	var adx := absf(dx)
	if attacking:
		var options: Array = cfg["attacks"]
		# ranged rush attacks
		if "dash" in options and adx > 1.8 and adx < 4.5 and absf(dz) < 0.2 and randf() < 0.04:
			_begin_attack("dash")
			return
		if "charge" in options and adx > 2.2 and absf(dz) < 0.25 and randf() < 0.03:
			_begin_attack("charge")
			return
		# flank: if another attacker already holds this side, go around
		var flank := side
		for o in game.tokens:
			if o != self and is_instance_valid(o) and signf(o.position.x - p.position.x) == float(side) and adx > 1.2:
				flank = -side
		want = Vector2(p.position.x + flank * 0.72, p.position.z + (0.0 if flank == side else 0.5 * signf(position.z - p.position.z + 0.01)))
		if flank != side and absf(dx) < 1.0:
			want.y = p.position.z
		if adx < 0.95 and adx > 0.35 and absf(dz) < 0.16:
			var pick: String = options[randi() % options.size()]
			if pick == "dash" or pick == "charge":
				pick = "kick" if "kick" in options else ("heavy" if "heavy" in options else "punch")
			_begin_attack(pick)
			return
	else:
		want = Vector2(p.position.x + side * hover_off.x, clampf(p.position.z + hover_off.y, game.z_min, game.z_max))

	var to := want - Vector2(position.x, position.z)
	var mv := Vector2.ZERO
	if absf(to.x) > 0.08:
		mv.x = signf(to.x) * speed * (1.0 if attacking or not game.on_screen(position.x, 1.0) else 0.7)
	if absf(to.y) > 0.05:
		mv.y = signf(to.y) * zspeed
	# separation from other enemies
	for o in game.enemies:
		if o == self or not is_instance_valid(o):
			continue
		var d := Vector2(position.x - o.position.x, position.z - o.position.z)
		if d.length() < 0.55 and d.length() > 0.001:
			mv += d.normalized() * 1.2
	vel.x = mv.x
	vel.z = mv.y
	if mv.length() > 0.1:
		state = S.WALK
		play(["walk0", "walk1", "walk2", "walk3"], 7.0 * speed / 2.0)
	else:
		state = S.IDLE
		play(["idle0", "idle1"], 3.0)


func _begin_attack(name: String) -> void:
	var data := _attack_data(name)
	vel = Vector3.ZERO
	dash_dir = facing
	start_attack(data)


func _attack_tick(delta: float) -> void:
	var dash: float = atk.get("dash", 0.0)
	var active: Vector2 = atk.get("active", Vector2.ZERO)
	if dash > 0.0 and state_t >= active.x and state_t <= active.y:
		vel.x = dash_dir * dash
		facing = dash_dir
		if not game.on_screen(position.x, 0.5):
			state_t = active.y
	else:
		vel.x = move_toward(vel.x, 0.0, 18.0 * delta)
	vel.z = 0.0
	process_attack()
	if state_t >= atk.get("dur", 0.5):
		atk = {}
		set_state(S.IDLE)
		game.release_token(self)
		cooldown = randf_range(1.1, 2.4) if not is_boss else randf_range(0.6, 1.3)


func on_hurt() -> void:
	game.release_token(self)
	cooldown = maxf(cooldown, 0.4)


func on_dead() -> void:
	game.on_enemy_dead(self)


func on_removed() -> void:
	game.forget_enemy(self)
	queue_free()


func thrown_landing_damage() -> int:
	return 18
