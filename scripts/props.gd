class_name Props
extends RefCounted
## Breakable street props, pickups and small sprite effects.


static func make_sprite(path: String, discard := true) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = load(path)
	s.pixel_size = Fighter.PIXEL
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.shaded = false
	if discard:
		s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	return s


## Stands in as the "attacker" for hits that come from the scenery.
class Hazard extends Node3D:
	var facing := 1


class Breakable extends Node3D:
	const TOUGH := {"steelcrate": 3, "locker": 3, "cart": 3}
	const METAL := ["steelcrate", "locker", "toolbox", "hazbarrel", "cart", "oildrum"]
	var game: Node
	var height := 0.0
	var body_half_w := 0.3
	var facing := 1
	var drop := ""
	var hits := 2
	var sprite: Sprite3D
	var shake_t := 0.0
	var kind := "barrel"

	func setup(g: Node, k: String, drop_item: String) -> void:
		game = g
		kind = k
		drop = drop_item
		hits = TOUGH.get(k, 2)
		sprite = Props.make_sprite("res://assets/sprites/%s.png" % k)
		var h: float = sprite.texture.get_height()
		sprite.position.y = h * Fighter.PIXEL / 2.0 - 0.03
		add_child(sprite)
		var sh := Props.make_sprite("res://assets/sprites/shadow.png", false)
		sh.rotation_degrees.x = -90
		sh.position.y = 0.02
		sh.pixel_size = Fighter.PIXEL * 0.8
		add_child(sh)

	func can_be_hit() -> bool:
		return hits > 0

	func receive_hit(attacker: Node3D, _data: Dictionary) -> void:
		hits -= 1
		shake_t = 0.15
		game.sfx("hit", 0.1)
		game.spawn_spark(global_position + Vector3(0, 0.5, 0.1))
		if hits <= 0:
			game.sfx("metal_break" if kind in METAL else "break")
			game.add_score(100)
			for i in 6:
				game.spawn_debris(global_position + Vector3(0, 0.4, 0), float(signf(position.x - attacker.position.x)))
			if drop != "":
				game.spawn_pickup(drop, position)
			queue_free()
			if kind == "oildrum":
				# oil drums blow up: bad news for anyone close, except the one who lit it
				game.explode(position, 1.7, 22, attacker != game.player)

	func _process(delta: float) -> void:
		if shake_t > 0.0:
			shake_t -= delta
			sprite.position.x = (randf() - 0.5) * 0.08
		else:
			sprite.position.x = 0.0


class Pickup extends Node3D:
	var uses := -1  # weapons dropped by the player remember how worn they are
	var kind := "food_small"
	var sprite: Sprite3D
	var t := 0.0
	var life := 14.0

	func setup(k: String) -> void:
		kind = k
		sprite = Props.make_sprite("res://assets/sprites/%s.png" % k)
		add_child(sprite)
		var sh := Props.make_sprite("res://assets/sprites/shadow.png", false)
		sh.rotation_degrees.x = -90
		sh.position.y = 0.02
		sh.pixel_size = Fighter.PIXEL * 0.5
		add_child(sh)

	func _process(delta: float) -> void:
		t += delta
		life -= delta
		sprite.position.y = 0.25 + absf(sin(t * 4.0)) * 0.08
		if life < 3.0:
			sprite.visible = int(life * 10.0) % 2 == 0
		if life <= 0.0:
			queue_free()


class AnimFx extends Sprite3D:
	var frames_n := 3
	var fps := 20.0
	var t := 0.0

	func _process(delta: float) -> void:
		t += delta
		var f := int(t * fps)
		if f >= frames_n:
			queue_free()
		else:
			frame = f


class Debris extends Sprite3D:
	var vel := Vector3.ZERO
	var life := 1.2

	func _process(delta: float) -> void:
		vel.y -= 20.0 * delta
		position += vel * delta
		rotation.z += delta * 10.0 * signf(vel.x)
		if position.y < 0.05:
			position.y = 0.05
			vel.y = absf(vel.y) * 0.35
			vel.x *= 0.6
		life -= delta
		if life <= 0.0:
			queue_free()


## A short-lived light: muzzle flashes, explosions, flame bursts.
class FlashLight extends OmniLight3D:
	var life := 0.3
	var t := 0.0
	var e0 := 4.0

	func _process(delta: float) -> void:
		t += delta
		light_energy = e0 * maxf(0.0, 1.0 - t / life)
		if t >= life:
			queue_free()


## Thrown wrenches and rivets: a sprite flying along the street in 3D.
class Projectile extends Node3D:
	var game: Node
	var shooter: Node
	var team := 1
	var facing := 1
	var speed := 6.0
	var spin := 0.0
	var data := {}
	var hit_sfx := "hit"
	var sprite: Sprite3D

	func _process(delta: float) -> void:
		if not game.is_simulating():
			return
		position.x += facing * speed * delta
		sprite.rotation.z -= facing * spin * delta
		if not game.on_screen(position.x, -1.5):
			queue_free()
			return
		for t in game.projectile_targets(team):
			if not t.can_be_hit() or absf(t.position.z - position.z) > 0.32:
				continue
			if absf(t.position.x - position.x) > 0.25 + t.body_half_w:
				continue
			if absf(t.height + 0.9 - position.y) > 0.9:
				continue
			t.receive_hit(self, data)
			game.sfx(hit_sfx, 0.1)
			queue_free()
			return


## Molten slag lobbed from above: a growing shadow warns where it lands.
class FireDrop extends Node3D:
	var game: Node
	var t := 0.0
	var fall := 1.0
	var blob: Sprite3D
	var shade: Sprite3D

	func setup(g: Node) -> void:
		game = g
		shade = Props.make_sprite("res://assets/sprites/shadow.png", false)
		shade.rotation_degrees.x = -90
		shade.position.y = 0.03
		shade.modulate = Color(1.0, 0.3, 0.1)
		add_child(shade)
		blob = Props.make_sprite("res://assets/fx/boom.png")
		blob.hframes = 4
		blob.pixel_size = Fighter.PIXEL * 0.5
		add_child(blob)
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.5, 0.15)
		l.light_energy = 2.5
		l.omni_range = 4.0
		blob.add_child(l)

	func _process(delta: float) -> void:
		if not game.is_simulating():
			return
		t += delta
		var k := clampf(t / fall, 0.0, 1.0)
		blob.position.y = lerpf(9.0, 0.3, k * k)
		blob.frame = int(t * 10.0) % 2
		shade.pixel_size = Fighter.PIXEL * lerpf(0.3, 1.1, k)
		shade.visible = int(t * 14.0) % 2 == 0 or k > 0.7
		if t >= fall:
			game.explode(position, 0.85, 12, true, false)
			queue_free()
