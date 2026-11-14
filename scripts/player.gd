class_name Player
extends Fighter
## DEX "STEEL JAW" MARLOWE - the player character.

const SPEED_X := 3.3
const SPEED_Z := 2.1
const JUMP_V := 7.6

const PUNCHES := [
	{"anim": ["punch1", "punch1", "idle0"], "fps": 14.0, "active": Vector2(0.03, 0.11), "dur": 0.2,
		"dmg": 5, "reach": 0.55, "width": 0.3, "stun": 0.38},
	{"anim": ["punch2", "punch2", "idle0"], "fps": 14.0, "active": Vector2(0.03, 0.11), "dur": 0.2,
		"dmg": 6, "reach": 0.55, "width": 0.3, "stun": 0.38},
	{"anim": ["punch3", "punch3", "punch3", "idle0"], "fps": 10.0, "active": Vector2(0.04, 0.16), "dur": 0.38,
		"dmg": 11, "reach": 0.5, "width": 0.35, "knock": true, "kx": 3.8, "ky": 6.0, "heavy": true},
]
const JUMPKICK := {"anim": ["jumpkick"], "fps": 1.0, "active": Vector2(0.0, 9.0), "dur": 9.0,
	"dmg": 12, "reach": 0.5, "width": 0.4, "knock": true, "kx": 4.0, "heavy": true}
const THROW := {"anim": ["throw", "throw", "throw", "idle0"], "fps": 8.0, "active": Vector2(9.0, 9.0), "dur": 0.45}

var combo_step := 0
var combo_timer := 0.0
var last_hit := false
var attack_buffer := 0.0
var knees := 0
var knee_t := 0.0
var special_paid := false
var dead_reported := false


func _init() -> void:
	team = 0
	max_hp = 100
	display_name = "DEX"
	down_time = 1.1


func input_vec() -> Vector2:
	if not game.player_control():
		return Vector2.ZERO
	return Vector2(Input.get_axis("left", "right"), Input.get_axis("up", "down"))


func tick(delta: float) -> void:
	combo_timer = maxf(0.0, combo_timer - delta)
	attack_buffer = maxf(0.0, attack_buffer - delta)
	var ctrl: bool = game.player_control()
	var inp := input_vec()
	var atk_p := ctrl and Input.is_action_just_pressed("attack")
	var jmp_p := ctrl and Input.is_action_just_pressed("jump")
	var spc_p := ctrl and (Input.is_action_just_pressed("special")
		or (atk_p and Input.is_action_pressed("jump")) or (jmp_p and Input.is_action_pressed("attack")))
	if atk_p:
		attack_buffer = 0.25

	match state:
		S.IDLE, S.WALK:
			if spc_p:
				_special()
				return
			if jmp_p:
				_jump(inp)
				return
			if attack_buffer > 0.0:
				attack_buffer = 0.0
				_punch()
				return
			vel.x = inp.x * SPEED_X
			vel.z = inp.y * SPEED_Z
			if absf(inp.x) > 0.1:
				facing = 1 if inp.x > 0 else -1
			if inp.length() > 0.1:
				state = S.WALK
				play(["walk0", "walk1", "walk2", "walk3"], 9.0)
				if absf(inp.x) > 0.1:
					_try_grab()
			else:
				state = S.IDLE
				play(["idle0", "idle1"], 3.0)
		S.ATTACK:
			vel.x = move_toward(vel.x, 0.0, 20.0 * delta)
			vel.z = 0.0
			process_attack()
			if state_t >= atk.get("dur", 0.3):
				atk = {}
				set_state(S.IDLE)
				combo_timer = 0.4
		S.JUMP:
			play(["jump"], 1.0, false)
			if atk_p:
				attack_buffer = 0.0
				var v := vel
				start_attack(JUMPKICK, S.AIR_ATTACK)
				vel = v
		S.AIR_ATTACK:
			process_attack()
		S.GRAB:
			_grab_tick(delta, inp)
		S.SPECIAL:
			_special_tick()
		S.WIN:
			vel = Vector3.ZERO
			play(["win"], 1.0, false)


func _apply_motion(delta: float) -> void:
	super._apply_motion(delta)
	var b: Vector2 = game.player_x_bounds()
	position.x = clampf(position.x, b.x, b.y)


func _jump(inp: Vector2) -> void:
	set_state(S.JUMP)
	vel = Vector3(inp.x * SPEED_X, JUMP_V, inp.y * SPEED_Z * 0.6)
	height = 0.01
	game.sfx("jump")


func _punch() -> void:
	if combo_timer > 0.0 and last_hit and combo_step < 3:
		combo_step += 1
	else:
		combo_step = 1
	last_hit = false
	start_attack(PUNCHES[combo_step - 1])


func on_hit_landed(_t) -> void:
	last_hit = true


func on_hurt() -> void:
	combo_step = 0
	knee_t = 0.0


# ------------------------------------------------------------------ grabs
func _try_grab() -> void:
	for e in game.enemies:
		if not is_instance_valid(e) or not e.grabbable or e.height > 0.0:
			continue
		if e.state not in [S.IDLE, S.WALK, S.HURT]:
			continue
		var dx: float = e.position.x - position.x
		if signf(dx) != float(facing):
			continue
		if absf(dx) < 0.75 and absf(e.position.z - position.z) < 0.22:
			_start_grab(e)
			return


func _start_grab(e: Fighter) -> void:
	grab_partner = e
	e.grab_partner = self
	e.atk = {}
	e.set_state(S.GRABBED)
	e.facing = -facing
	game.release_token(e)
	set_state(S.GRAB)
	vel = Vector3.ZERO
	knees = 0
	knee_t = 0.0
	game.sfx("grab")


func _grab_tick(delta: float, inp: Vector2) -> void:
	vel = Vector3.ZERO
	var e := grab_partner
	if e == null or not is_instance_valid(e) or e.state != S.GRABBED:
		grab_partner = null
		set_state(S.IDLE)
		return
	e.position.x = position.x + facing * 0.5
	e.position.z = position.z + 0.01
	if knee_t > 0.0:
		var before := knee_t
		knee_t -= delta
		play(["knee"], 1.0, false)
		if before > 0.12 and knee_t <= 0.12:
			knees += 1
			var data := {"dmg": 7}
			e._take_damage(7)
			e.flash_t = 0.15
			hitstop = 0.06
			game.on_fighter_hit(e, self, data)
			if knees >= 3 or e.hp <= 0:
				_release()
				e.knockdown(float(facing), 3.6, 5.5)
				game.sfx("hit_heavy")
				return
		return
	play(["grab"], 1.0, false)
	if attack_buffer > 0.0:
		attack_buffer = 0.0
		if absf(inp.x) > 0.3 and signf(inp.x) != float(facing):
			_throw(-facing)
		else:
			knee_t = 0.22
		return
	if state_t > 2.2:
		_release()
		e.vel.x = facing * 1.5
		e.set_state(S.HURT)
		e.stun = 0.2


func _release() -> void:
	if grab_partner and is_instance_valid(grab_partner):
		grab_partner.grab_partner = null
	grab_partner = null
	set_state(S.IDLE)


func _throw(dir: int) -> void:
	var e := grab_partner
	_release()
	facing = dir
	e.thrown_by = self
	e.facing = -dir
	e.position.x = position.x + dir * 0.2
	e.vel = Vector3(dir * 6.5, 6.5, 0.0)
	e.height = 0.8
	e.set_state(S.THROWN)
	start_attack(THROW)
	game.add_score(100)


# ------------------------------------------------------------------ special
func _special() -> void:
	set_state(S.SPECIAL)
	atk_hits.clear()
	special_paid = false
	invuln = 0.6
	vel = Vector3.ZERO
	play(["special0", "special1"], 14.0, true)
	game.sfx("special")


func _special_tick() -> void:
	vel = Vector3.ZERO
	if state_t > 0.05 and state_t < 0.45:
		for t in game.targets_for(self):
			if t in atk_hits or not t.can_be_hit():
				continue
			if absf(t.position.x - position.x) < 1.15 and absf(t.position.z - position.z) < 0.5:
				atk_hits.append(t)
				t.receive_hit(self, {"dmg": 14, "knock": true, "kx": 4.4, "ky": 6.0, "heavy": true})
				if not special_paid and t is Fighter:
					special_paid = true
					hp = maxi(1, hp - 6)
	if state_t >= 0.5:
		set_state(S.IDLE)


# ------------------------------------------------------------------ life cycle
func on_dead() -> void:
	dead_reported = false


func on_removed() -> void:
	if not dead_reported:
		dead_reported = true
		game.on_player_dead()


func respawn(x: float, z: float) -> void:
	position = Vector3(x, 0.0, z)
	hp = max_hp
	height = 4.0
	vel = Vector3.ZERO
	invuln = 2.5
	atk = {}
	grab_partner = null
	dead_reported = false
	set_state(S.JUMP)
	sprite.visible = true
