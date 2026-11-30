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

## Weapons found in toolboxes. Each is a separate pixel-art sprite swung in 3D
## around Dex's hand, so no extra character frames are needed.
const WEAPONS := {
	"pipe": {"uses": 12, "hold": 62.0, "atk": {"anim": ["punch2", "punch2", "punch3", "idle0"], "fps": 12.0,
		"active": Vector2(0.06, 0.18), "dur": 0.34, "dmg": 13, "reach": 0.8, "width": 0.45, "stun": 0.45,
		"push": 1.5, "heavy": true}},
	"hammer": {"uses": 7, "hold": 75.0, "atk": {"anim": ["grab", "grab", "punch3", "punch3", "punch3", "idle0"], "fps": 10.0,
		"active": Vector2(0.22, 0.36), "dur": 0.62, "dmg": 24, "reach": 0.85, "width": 0.5, "knock": true,
		"kx": 5.2, "ky": 6.5, "heavy": true, "quake": true}},
	"rivetgun": {"uses": 10, "hold": 0.0, "atk": {"anim": ["punch1", "punch1", "idle0"], "fps": 12.0,
		"active": Vector2(9.0, 9.0), "dur": 0.28, "shoot": true}},
}
const RAGE_TIME := 10.0

var weapon := ""
var weapon_uses := 0
var weapon_pivot: Node3D
var weapon_sprite: Sprite3D
var rage_t := 0.0
var rage_light: OmniLight3D
var _swing_counted := false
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


func setup(g: Node, sheet: String, fh: int) -> void:
	super.setup(g, sheet, fh)
	weapon_pivot = Node3D.new()
	weapon_pivot.visible = false
	add_child(weapon_pivot)
	weapon_sprite = Props.make_sprite("res://assets/sprites/pipe.png")
	weapon_pivot.add_child(weapon_sprite)
	# a real light that follows Dex while the rage power-up burns
	rage_light = OmniLight3D.new()
	rage_light.light_color = Color(1.0, 0.45, 0.12)
	rage_light.light_energy = 3.0
	rage_light.omni_range = 4.5
	rage_light.visible = false
	add_child(rage_light)


func input_vec() -> Vector2:
	if not game.player_control():
		return Vector2.ZERO
	return Vector2(Input.get_axis("left", "right"), Input.get_axis("up", "down"))


func tick(delta: float) -> void:
	rage_t = maxf(0.0, rage_t - delta)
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
			var boost := 1.2 if rage_t > 0.0 else 1.0
			vel.x = inp.x * SPEED_X * boost
			vel.z = inp.y * SPEED_Z * boost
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
	if weapon != "":
		_weapon_attack()
		return
	start_attack(PUNCHES[combo_step - 1])


## Rage doubles the damage of every blow.
func start_attack(data: Dictionary, as_state: int = S.ATTACK) -> void:
	if rage_t > 0.0 and data.has("dmg"):
		data = data.duplicate()
		data["dmg"] = int(data["dmg"]) * 2
	super.start_attack(data, as_state)


func on_hit_landed(_t) -> void:
	last_hit = true
	if atk.get("weapon", false) and not _swing_counted:
		_swing_counted = true
		game.sfx("weapon_hit", 0.12)
		if atk.get("quake", false):
			game.sfx("hammer", 0.1)
			game.shake = maxf(game.shake, 0.25)
			game.spawn_dust(_t.global_position)
		_use_weapon()


func on_hurt() -> void:
	combo_step = 0
	knee_t = 0.0
	if state == S.FALL:
		drop_weapon()


# ------------------------------------------------------------------ weapons and power-ups
func equip(kind: String, uses := -1) -> void:
	weapon = kind
	weapon_uses = uses if uses > 0 else int(WEAPONS[kind]["uses"])
	weapon_sprite.texture = load("res://assets/sprites/%s.png" % kind)
	# pivot on the grip: the left end of the art, or the middle for the gun
	weapon_sprite.offset = Vector2(0, 2) if kind == "rivetgun" else Vector2(weapon_sprite.texture.get_width() / 2.0 - 4.0, 0)
	game.sfx("weapon_pick", 0.05)


func drop_weapon() -> void:
	if weapon == "":
		return
	game.spawn_pickup(weapon, position + Vector3(-facing * 0.6, 0, 0), weapon_uses)
	game.sfx("clang", 0.1)
	weapon = ""


func start_rage() -> void:
	rage_t = RAGE_TIME


func _weapon_attack() -> void:
	var d: Dictionary = (WEAPONS[weapon]["atk"] as Dictionary).duplicate()
	d["weapon"] = true
	if weapon == "pipe" and combo_step == 3:
		d["knock"] = true
		d["kx"] = 4.2
	_swing_counted = false
	start_attack(d)
	if d.get("shoot", false):
		game.sfx("rivet", 0.08)
		game.spawn_projectile(self, "rivet", Vector3(position.x + facing * 0.75, 1.12, position.z), 11.0,
			{"dmg": 20 if rage_t > 0.0 else 10, "stun": 0.4, "push": 1.4, "heavy": true}, 0.0, "hit", true)
		game.spawn_flash(Vector3(position.x + facing * 0.8, 1.1, position.z + 0.2), Color(1.0, 0.8, 0.4), 3.0, 0.12)
		_use_weapon()


func _use_weapon() -> void:
	weapon_uses -= 1
	if weapon_uses <= 0:
		weapon = ""
		game.sfx("break", 0.1)
		for i in 3:
			game.spawn_debris(global_position + Vector3(facing * 0.4, 1.0, 0), float(facing))


func _update_visual() -> void:
	super._update_visual()
	if weapon_pivot == null:
		return
	rage_light.visible = rage_t > 0.0
	rage_light.position = Vector3(0, height + 1.0, 0.5)
	if rage_t > 0.0 and flash_t <= 0.0:
		var blink := rage_t > 2.0 or int(rage_t * 8.0) % 2 == 0
		sprite.modulate = Color(1.0, 0.72 + 0.2 * sin(game.t * 14.0), 0.42) if blink else Color(1, 1, 1)
	var shown := weapon != "" and sprite.visible and state in [S.IDLE, S.WALK, S.ATTACK, S.JUMP, S.AIR_ATTACK, S.HURT, S.WIN]
	weapon_pivot.visible = shown
	if not shown:
		return
	var ang: float = WEAPONS[weapon]["hold"]
	var off := Vector3(0.2, 0.98, 0.03)
	if weapon == "rivetgun":
		off = Vector3(0.42, 1.12, 0.03)
		if state == S.ATTACK and atk.get("shoot", false):
			off.x -= 0.1 * maxf(0.0, 1.0 - state_t / 0.12)  # recoil
	elif state == S.ATTACK and atk.get("weapon", false):
		var a: Vector2 = atk["active"]
		var k := clampf((state_t - a.x * 0.3) / (a.y - a.x * 0.3), 0.0, 1.0)
		ang = lerpf(130.0, -30.0, k)
		off = Vector3(0.3, 1.15, 0.03)
	weapon_pivot.scale.x = float(facing)
	weapon_pivot.position = Vector3(off.x * facing, height + off.y, off.z)
	weapon_sprite.rotation_degrees.z = ang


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
					if rage_t <= 0.0:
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
	rage_t = 0.0
	set_state(S.JUMP)
	sprite.visible = true
