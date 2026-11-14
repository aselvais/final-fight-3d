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


class Breakable extends Node3D:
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
			game.sfx("break")
			game.add_score(100)
			for i in 6:
				game.spawn_debris(global_position + Vector3(0, 0.4, 0), float(signf(position.x - attacker.position.x)))
			if drop != "":
				game.spawn_pickup(drop, position)
			queue_free()

	func _process(delta: float) -> void:
		if shake_t > 0.0:
			shake_t -= delta
			sprite.position.x = (randf() - 0.5) * 0.08
		else:
			sprite.position.x = 0.0


class Pickup extends Node3D:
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
