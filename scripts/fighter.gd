class_name Fighter
extends Node3D
## Shared body for the player and enemies: sprite animation, belt-scroller
## movement (x = along the street, z = depth, height = jump), hits and knockdowns.

const FRAME_NAMES := ["idle0", "idle1", "walk0", "walk1", "walk2", "walk3",
	"punch1", "punch2", "punch3", "jump", "jumpkick", "hurt",
	"fall", "down", "getup", "grab", "knee", "throw",
	"special0", "special1", "windup", "kick", "win", "grabbed"]

enum S { IDLE, WALK, ATTACK, JUMP, AIR_ATTACK, HURT, FALL, DOWN, GETUP, GRAB, GRABBED, THROWN, SPECIAL, DEAD, WIN }

const GRAVITY := 24.0
const PIXEL := 0.03
const Z_HIT := 0.34

var game: Node
var sprite: Sprite3D
var shadow: Sprite3D
var frame_h := 64
var display_name := ""
var max_hp := 100
var hp := 100
var team := 0
var facing := 1
var state: int = S.IDLE
var state_t := 0.0
var vel := Vector3.ZERO
var height := 0.0
var invuln := 0.0
var flash_t := 0.0
var hitstop := 0.0
var stun := 0.3
var body_half_w := 0.3
var armor := 0
var armor_left := 0
var grabbable := true
var grab_partner: Fighter = null
var thrown_by: Fighter = null
var atk: Dictionary = {}
var atk_hits: Array = []
var down_time := 1.0

var _anim: Array = ["idle0"]
var _anim_fps := 6.0
var _anim_loop := true
var _anim_t := 0.0
var _frame_index := {}


func setup(g: Node, sheet: String, fh: int) -> void:
	game = g
	frame_h = fh
	for i in FRAME_NAMES.size():
		_frame_index[FRAME_NAMES[i]] = i
	shadow = Sprite3D.new()
	shadow.texture = load("res://assets/sprites/shadow.png")
	shadow.pixel_size = PIXEL * (float(fh) / 72.0) * 1.15
	shadow.rotation_degrees.x = -90.0
	shadow.position.y = 0.02
	shadow.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	shadow.shaded = false
	add_child(shadow)
	sprite = Sprite3D.new()
	sprite.texture = load("res://assets/sprites/%s.png" % sheet)
	sprite.hframes = FRAME_NAMES.size()
	sprite.pixel_size = PIXEL
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.shaded = false
	add_child(sprite)
	hp = max_hp
	_update_visual()


# ------------------------------------------------------------------ animation
func play(frames: Array, fps := 8.0, loop := true) -> void:
	if frames == _anim and loop == _anim_loop:
		return
	_anim = frames
	_anim_fps = fps
	_anim_loop = loop
	_anim_t = 0.0


func _update_anim(delta: float) -> void:
	_anim_t += delta
	var idx := int(_anim_t * _anim_fps)
	if _anim_loop:
		idx = idx % _anim.size()
	else:
		idx = mini(idx, _anim.size() - 1)
	sprite.frame = _frame_index.get(_anim[idx], 0)


func _update_visual() -> void:
	sprite.flip_h = facing < 0
	var shake_x := 0.0
	if hitstop > 0.0:
		shake_x = (randf() - 0.5) * 0.06
	sprite.position = Vector3(shake_x, height + (frame_h / 2.0 - 4.0) * PIXEL, 0.0)
	var s := clampf(1.0 - height * 0.15, 0.4, 1.0)
	shadow.scale = Vector3(s, s, s)
	if flash_t > 0.0:
		sprite.modulate = Color(1.0, 0.35, 0.3) if int(flash_t * 40.0) % 2 == 0 else Color(1, 1, 1)
	elif state == S.DEAD:
		sprite.visible = int(state_t * 16.0) % 2 == 0
	elif invuln > 0.0 and team == 0 and state != S.SPECIAL:
		sprite.modulate = Color(1, 1, 1, 1)
		sprite.visible = int(invuln * 20.0) % 2 == 0
	else:
		sprite.modulate = Color(1, 1, 1)
		sprite.visible = true


# ------------------------------------------------------------------ main loop
func _physics_process(delta: float) -> void:
	if game == null or not game.is_simulating():
		return
	if hitstop > 0.0:
		hitstop -= delta
		_update_visual()
		return
	state_t += delta
	invuln = maxf(0.0, invuln - delta)
	flash_t = maxf(0.0, flash_t - delta)
	tick(delta)
	_common_states(delta)
	_apply_motion(delta)
	_update_anim(delta)
	_update_visual()


## Override in subclasses for control / AI.
func tick(_delta: float) -> void:
	pass


func set_state(s: int) -> void:
	state = s
	state_t = 0.0


func is_airborne_state() -> bool:
	return state in [S.JUMP, S.AIR_ATTACK, S.FALL, S.THROWN]


func _common_states(delta: float) -> void:
	match state:
		S.HURT:
			vel.x = move_toward(vel.x, 0.0, 8.0 * delta)
			vel.z = 0.0
			play(["hurt"], 1.0, false)
			if state_t >= stun:
				set_state(S.IDLE)
		S.FALL, S.THROWN:
			play(["fall"], 1.0, false)
			if state == S.THROWN:
				_thrown_collisions()
		S.DOWN:
			vel.x = move_toward(vel.x, 0.0, 10.0 * delta)
			play(["down"], 1.0, false)
			if state_t >= down_time:
				if hp <= 0:
					set_state(S.DEAD)
					on_dead()
				else:
					set_state(S.GETUP)
		S.GETUP:
			play(["getup"], 1.0, false)
			if state_t >= 0.35:
				set_state(S.IDLE)
				invuln = 0.9 if team == 0 else 0.35
		S.DEAD:
			play(["down"], 1.0, false)
			if state_t >= 1.0:
				on_removed()
		S.GRABBED:
			play(["grabbed"], 1.0, false)
			vel = Vector3.ZERO
			if grab_partner == null or not is_instance_valid(grab_partner) or grab_partner.state not in [S.GRAB, S.ATTACK]:
				grab_partner = null
				set_state(S.IDLE)
				invuln = 0.3


func _apply_motion(delta: float) -> void:
	position.x += vel.x * delta
	position.z += vel.z * delta
	position.z = clampf(position.z, game.z_min, game.z_max)
	if height <= 0.0:
		position.x += game.floor_push(position) * delta  # conveyor belts
	if height > 0.0 or vel.y > 0.0 or is_airborne_state():
		vel.y -= GRAVITY * delta
		height += vel.y * delta
		if height <= 0.0:
			height = 0.0
			var impact := vel.y
			vel.y = 0.0
			on_land(impact)


func on_land(impact: float) -> void:
	match state:
		S.FALL, S.THROWN:
			if state == S.THROWN:
				_take_damage(thrown_landing_damage())
			game.on_body_slam(self)
			if impact < -7.0 and hp > 0 and state == S.FALL:
				# small bounce
				vel.y = 3.0
				height = 0.01
				vel.x *= 0.5
				return
			vel.x *= 0.3
			set_state(S.DOWN)
			thrown_by = null
		S.JUMP, S.AIR_ATTACK:
			vel.x = 0.0
			vel.z = 0.0
			atk = {}
			set_state(S.IDLE)
			game.spawn_dust(global_position)


func thrown_landing_damage() -> int:
	return 16


# ------------------------------------------------------------------ attacks
func start_attack(data: Dictionary, as_state: int = S.ATTACK) -> void:
	atk = data
	atk_hits.clear()
	set_state(as_state)
	play(data.get("anim", ["punch1"]), data.get("fps", 12.0), false)
	game.sfx("whoosh", 0.15)


func process_attack() -> void:
	if atk.is_empty():
		return
	var active: Vector2 = atk.get("active", Vector2(0.05, 0.15))
	if state_t < active.x or state_t > active.y:
		return
	var reach: float = atk.get("reach", 0.6)
	var w: float = atk.get("width", 0.3)
	var cx := position.x + facing * reach
	for t in game.targets_for(self):
		if t in atk_hits or not t.can_be_hit():
			continue
		if absf(t.position.z - position.z) > atk.get("zr", Z_HIT):
			continue
		if absf(t.position.x - cx) > w + t.body_half_w:
			continue
		if absf(t.height - height) > 1.2:
			continue
		atk_hits.append(t)
		t.receive_hit(self, atk)
		hitstop = 0.06
		on_hit_landed(t)


func on_hit_landed(_target) -> void:
	pass


func can_be_hit() -> bool:
	return invuln <= 0.0 and state not in [S.FALL, S.DOWN, S.GETUP, S.DEAD, S.THROWN, S.WIN]


func receive_hit(attacker: Node3D, data: Dictionary) -> void:
	var dmg: int = data.get("dmg", 5)
	var dir := signf(position.x - attacker.position.x)
	if dir == 0.0:
		dir = float(attacker.facing)
	_take_damage(dmg)
	flash_t = 0.18
	hitstop = 0.06
	game.on_fighter_hit(self, attacker, data)
	_break_grab()
	var knock: bool = data.get("knock", false)
	if hp <= 0 or knock or height > 0.05:
		knockdown(dir, data.get("kx", 3.4), data.get("ky", 5.5))
		return
	if armor_left > 0 and state != S.HURT:
		armor_left -= 1
		return
	facing = int(-dir)
	armor_left = armor
	vel.x = dir * data.get("push", 0.8)
	set_state(S.HURT)
	stun = data.get("stun", 0.32)
	on_hurt()


func on_hurt() -> void:
	pass


func _take_damage(dmg: int) -> void:
	hp = maxi(0, hp - dmg)


func knockdown(dir: float, kx := 3.4, ky := 5.5) -> void:
	_break_grab()
	atk = {}
	facing = int(-dir) if dir != 0.0 else facing
	vel = Vector3(dir * kx, ky, 0.0)
	height = maxf(height, 0.02)
	armor_left = armor
	set_state(S.FALL)
	on_hurt()


func _break_grab() -> void:
	if grab_partner and is_instance_valid(grab_partner):
		var p := grab_partner
		grab_partner = null
		if p.grab_partner == self:
			p.grab_partner = null
			if p.state == S.GRAB:
				p.set_state(S.IDLE)


func _thrown_collisions() -> void:
	# a thrown body bowls over its own teammates
	for t in game.teammates_of(self):
		if t == self or not t.can_be_hit():
			continue
		if absf(t.position.x - position.x) < 0.6 and absf(t.position.z - position.z) < 0.4:
			t.receive_hit(thrown_by if thrown_by else self, {"dmg": 12, "knock": true, "kx": 3.0})


func on_dead() -> void:
	pass


func on_removed() -> void:
	queue_free()


func is_alive() -> bool:
	return state != S.DEAD and is_inside_tree()
