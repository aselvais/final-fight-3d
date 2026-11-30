class_name Level2
extends Level
## Stage 2 - Krome Steelworks. Three connected sets built from boxes and
## SpriteLab pixel art: the smelting hall (molten channel, conveyor, presses),
## a freight lift that really travels up its shaft, and the rooftop crucible.

const BACK_Z := -3.6        # back wall; the strip in front of it holds the molten channel
const HALL_END := 104.0
const LIFT_X0 := 104.5
const LIFT_X1 := 119.5
const RIDE := 36.0          # metres the lift climbs
const LIFT_SPEED := 6.0
const SHAFT_TILE := 10.69   # shaft texture height in metres
const PRESS_PERIOD := 4.0


class Press extends Node3D:
	var facing := 1
	var head: MeshInstance3D
	var lamp: OmniLight3D
	var mark: MeshInstance3D
	var t := 0.0
	var hit_done := false


var lower: Node3D           # the hall: sinks away when the lift leaves
var upper: Node3D           # the roof: comes down to meet the lift
var shaft: Node3D           # shaft back and right wall
var shaft_left: Node3D
var rings: Array = []       # girders with lamps passing by during the ride
var presses: Array = []
var belts: Array = []       # [Rect2 over x/z, speed]
var scrolls: Array = []     # [material, uv speed]
var fires: Array = []       # [light, base energy, speed]
var flames: Array = []      # pixel-art flames on the 3D smokestacks
var lift_state := 0         # 0 parked, 1 leaving the hall, 2 cruising, 3 arriving, 4 at the roof
var lift_v := 0.0
var _shaft_mat: StandardMaterial3D
var _side_mat: StandardMaterial3D
var _left_mat: StandardMaterial3D
var _env: Environment
var _t := 0.0


func build() -> void:
	length = 172.0
	_rng.seed = 2049
	lower = Node3D.new()
	add_child(lower)
	upper = Node3D.new()
	upper.position.y = RIDE
	add_child(upper)
	shaft = Node3D.new()
	add_child(shaft)
	shaft_left = Node3D.new()
	add_child(shaft_left)
	build_parent = lower
	_build_hall()
	build_parent = self
	_build_lift()
	build_parent = upper
	_build_roof()
	build_parent = self
	_build_lighting2()


# ------------------------------------------------------------------ helpers
func omni(pos: Vector3, col: Color, energy: float, rng: float, fire := false) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	l.position = pos
	put(l)
	if fire:
		fires.append([l, energy, _rng.randf_range(5.0, 9.0)])
	return l


func glow_mat(c: Color, energy := 2.0) -> StandardMaterial3D:
	var key := "glow|%s|%s" % [c, energy]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	_mats[key] = m
	return m


func backdrop(tex_name: String, center: Vector3, total_w: float, h: float) -> void:
	var tex: Texture2D = load("res://assets/env/%s.png" % tex_name)
	var w := h * tex.get_width() / tex.get_height()
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(total_w, h)
	mi.mesh = qm
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.uv1_scale = Vector3(total_w / w, 1, 1)
	m.disable_fog = true
	mi.material_override = m
	mi.position = center
	put(mi)


func panel(tex_name: String, x: float, ppm: float) -> Vector2:
	var path := "res://assets/env/s2_%s.png" % tex_name
	var tex: Texture2D = load(path)
	var size := Vector2(tex.get_width(), tex.get_height()) / ppm
	quad(path, size / Fighter.PIXEL, Vector3(x + size.x / 2.0, size.y / 2.0, BACK_Z))
	return size


func sprite(kind: String, x: float, z: float) -> void:
	var s := Props.make_sprite("res://assets/sprites/%s.png" % kind)
	s.position = Vector3(x, s.texture.get_height() * Fighter.PIXEL / 2.0, z)
	put(s)


func cyl(r_top: float, r_bottom: float, h: float, center: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bottom
	cm.height = h
	cm.radial_segments = 10
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = m
	mi.position = center
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	put(mi)
	return mi


# ------------------------------------------------------------------ the smelting hall
const WALLS_A := [["wall_furnace", 30.0], ["wall_pipes", 34.0], ["wall_furnace", 30.0], ["wall_windows", 27.0]]
const WALLS_B := [["wall_pipes", 34.0], ["wall_windows", 27.0], ["wall_pipes", 34.0], ["wall_furnace", 30.0]]
const WALL_LIGHT := {"wall_furnace": Color(1.0, 0.45, 0.15), "wall_pipes": Color(0.3, 0.9, 0.8),
	"wall_windows": Color(0.45, 0.55, 1.0)}


func _build_hall() -> void:
	var plate := mat("s2_tex_plate", Vector2(12, 12))
	var rust := mat("s2_tex_rust", Vector2(8, 8))
	var dark := color_mat(Color(0.07, 0.06, 0.09))
	var lava := mat("s2_tex_lava", Vector2(8, 8), true, 1.6)
	scrolls.append([lava, Vector3(0.06, 0, 0.015)])
	var hazard := color_mat(Color(0.95, 0.72, 0.1))
	# floor: walkway plates, with the molten channel (then a glowing grate) along the back wall
	var x := -20.0
	while x < HALL_END:
		var w := minf(10.0, HALL_END - x)
		var cx := x + w / 2.0
		box(Vector3(w, 0.2, 10.7), Vector3(cx, -0.1, 3.25), plate)
		if x < 48.0:
			box(Vector3(w, 0.2, 1.5), Vector3(cx, -0.5, -2.85), lava)
			box(Vector3(w, 0.5, 0.1), Vector3(cx, -0.25, BACK_Z + 0.03), dark)
			omni(Vector3(cx, 0.5, -2.6), Color(1.0, 0.45, 0.1), 1.8, 5.0, true)
		else:
			box(Vector3(w, 0.2, 1.5), Vector3(cx, -0.1, -2.85), mat("s2_tex_grate", Vector2(4, 4), false, 0.7))
		box(Vector3(w, 0.1, 0.14), Vector3(cx, 0.03, -2.05), hazard)
		x += 10.0
	# far end of the hall, glimpsed through the open bays
	backdrop("s2_far_hall", Vector3(45, 9.5, -40), 380.0, 26.0)
	box(Vector3(180, 0.2, 40), Vector3(40, -0.6, BACK_Z - 20.2), dark)
	# back wall: SpriteLab panels between steel columns, an open bay every third panel
	x = -24.0
	var i := 0
	while x < HALL_END - 9.0:
		var e: Array = (WALLS_A if x < 48.0 else WALLS_B)[i % 4]
		box(Vector3(0.6, 8.2, 0.6), Vector3(x + 0.3, 4.1, BACK_Z + 0.1), rust)
		x += 0.6
		var size := panel(e[0], x, e[1])
		box(Vector3(size.x, 3.4, 0.4), Vector3(x + size.x / 2.0, size.y + 1.7, BACK_Z - 0.2), rust)
		var l := omni(Vector3(x + size.x / 2.0, 1.6, BACK_Z + 1.5), WALL_LIGHT[e[0]], 1.7, 5.0, e[0] == "wall_furnace")
		if e[0] == "wall_pipes" and _rng.randf() < 0.5:
			flicker.append([l, null, 1.7])
		if x > -4.0 and _rng.randf() < 0.6:
			sprite(["anvil", "ingots", "cylinders", "cart"][_rng.randi() % 4], x + _rng.randf_range(1.0, size.x - 1.0), -2.3)
		x += size.x
		i += 1
		if i % 3 == 0:
			_open_bay(x, 3.2, rust)
			x += 3.2
	if HALL_END + 0.5 - x > 0.2:
		box(Vector3(HALL_END + 0.5 - x, 8.2, 0.5), Vector3((x + HALL_END + 0.5) / 2.0, 4.1, BACK_Z - 0.1), rust)
	# roof girders with hanging lamps and chains
	var bx := -18.0
	var n := 0
	while bx < HALL_END - 2.0:
		box(Vector3(0.35, 0.45, 13.0), Vector3(bx, 5.45, 2.0), dark)
		if n % 2 == 0:
			box(Vector3(0.04, 0.9, 0.04), Vector3(bx, 4.9, 0.2), dark)
			box(Vector3(0.55, 0.16, 0.55), Vector3(bx, 4.4, 0.2), glow_mat(Color(1.0, 0.85, 0.5), 1.5))
			omni(Vector3(bx, 3.9, 0.4), Color(1.0, 0.8, 0.5), 2.0, 7.0)
		else:
			box(Vector3(0.05, 2.4, 0.05), Vector3(bx + 1.5, 4.1, -2.7), dark)
			box(Vector3(0.3, 0.3, 0.08), Vector3(bx + 1.5, 2.8, -2.7), dark)
		bx += 6.0
		n += 1
	# foreground: columns and a pipe rail passing in front of the camera
	var fg := color_mat(Color(0.04, 0.03, 0.06), true)
	var fx := 8.0
	while fx < HALL_END - 6.0:
		box(Vector3(0.5, 9.0, 0.5), Vector3(fx, 4.5, 3.9), fg)
		box(Vector3(0.9, 0.3, 0.9), Vector3(fx, 0.15, 3.9), fg)
		fx += 12.0
	box(Vector3(HALL_END + 24.0, 0.06, 0.06), Vector3((HALL_END - 24.0) / 2.0, 0.64, 4.35), fg)
	var rx := -22.0
	while rx < HALL_END:
		box(Vector3(0.06, 0.64, 0.06), Vector3(rx, 0.32, 4.35), fg)
		rx += 2.4
	_build_conveyor(52.0, 72.0)
	_build_press(58.5, 0.0)
	_build_press(65.5, 2.0)
	# doorway to the lift
	box(Vector3(0.7, 1.4, 13.0), Vector3(HALL_END - 0.2, 6.2, 2.0), rust)
	box(Vector3(0.5, 5.6, 0.5), Vector3(HALL_END - 0.2, 2.8, BACK_Z + 0.3), hazard)


func _open_bay(x: float, w: float, rust: Material) -> void:
	var bars := color_mat(Color(0.3, 0.26, 0.3))
	for k in 3:
		box(Vector3(w, 0.06, 0.06), Vector3(x + w / 2.0, 0.35 + k * 0.35, BACK_Z), bars)
	box(Vector3(w, 3.2, 0.4), Vector3(x + w / 2.0, 6.6, BACK_Z - 0.2), rust)
	box(Vector3(w + 6.0, 0.1, 5.0), Vector3(x + w / 2.0, -0.4, BACK_Z - 5.0), mat("s2_tex_lava", Vector2(8, 8), true, 1.6))
	omni(Vector3(x + w / 2.0, 1.5, BACK_Z - 2.5), Color(1.0, 0.4, 0.1), 2.6, 7.0, true)


func _build_conveyor(x0: float, x1: float) -> void:
	var w := x1 - x0
	var belt := mat("s2_tex_conveyor", Vector2(2.0, 1.5))
	scrolls.append([belt, Vector3(0.5, 0, 0)])
	box(Vector3(w, 0.06, 1.8), Vector3((x0 + x1) / 2.0, 0.0, 0.6), belt)
	var rail := color_mat(Color(0.85, 0.65, 0.1))
	box(Vector3(w, 0.1, 0.08), Vector3((x0 + x1) / 2.0, 0.05, -0.34), rail)
	box(Vector3(w, 0.1, 0.08), Vector3((x0 + x1) / 2.0, 0.05, 1.54), rail)
	belts.append([Rect2(x0, -0.3, w, 1.8), -1.0])


func _build_press(px: float, phase: float) -> void:
	var p := Press.new()
	p.position = Vector3(px, 0.0, 0.6)
	p.t = phase
	put(p)
	var steel := color_mat(Color(0.32, 0.34, 0.4))
	var dark := color_mat(Color(0.12, 0.11, 0.15))
	box(Vector3(0.5, 5.0, 0.5), Vector3(px, 2.5, -2.9), dark)
	box(Vector3(0.6, 0.6, 5.4), Vector3(px, 4.9, -0.4), dark)
	box(Vector3(1.7, 0.012, 1.5), Vector3(0, 0.036, 0), color_mat(Color(0.55, 0.42, 0.08)), p)
	p.head = box(Vector3(1.6, 0.6, 1.4), Vector3(0, 3.6, 0), steel, p)
	box(Vector3(1.62, 0.12, 1.42), Vector3(0, -0.26, 0), color_mat(Color(0.95, 0.72, 0.1)), p.head)
	box(Vector3(0.35, 4.0, 0.35), Vector3(0, 2.3, 0), dark, p.head)
	p.mark = box(Vector3(1.6, 0.012, 1.4), Vector3(0, 0.05, 0), glow_mat(Color(1.0, 0.15, 0.1), 2.5), p)
	p.mark.visible = false
	p.lamp = OmniLight3D.new()
	p.lamp.light_color = Color(1.0, 0.15, 0.1)
	p.lamp.omni_range = 4.0
	p.lamp.light_energy = 0.0
	p.lamp.position = Vector3(0, 1.6, 1.0)
	p.add_child(p.lamp)
	presses.append(p)


# ------------------------------------------------------------------ the freight lift
func _build_lift() -> void:
	var cx := (LIFT_X0 + LIFT_X1) / 2.0
	var w := LIFT_X1 - LIFT_X0
	var hazard := color_mat(Color(0.95, 0.72, 0.1))
	var dark := color_mat(Color(0.1, 0.09, 0.13))
	box(Vector3(w + 0.5, 0.3, 12.3), Vector3(cx - 0.25, -0.15, 2.45), mat("s2_tex_grate", Vector2(4, 4), false, 0.08))
	box(Vector3(w, 0.03, 0.22), Vector3(cx, 0.015, -2.0), hazard)
	box(Vector3(w, 0.03, 0.22), Vector3(cx, 0.015, 2.75), hazard)
	box(Vector3(0.22, 0.03, 4.75), Vector3(LIFT_X0 + 0.3, 0.015, 0.375), hazard)
	box(Vector3(0.22, 0.03, 4.75), Vector3(LIFT_X1 - 0.3, 0.015, 0.375), hazard)
	# back railing, corner posts and the lamp cage riding with the platform
	for k in 8:
		box(Vector3(0.08, 1.1, 0.08), Vector3(LIFT_X0 + 0.5 + k * 2.0, 0.55, BACK_Z + 0.35), dark)
	box(Vector3(w - 1.0, 0.07, 0.07), Vector3(cx, 1.1, BACK_Z + 0.35), hazard)
	box(Vector3(w - 1.0, 0.07, 0.07), Vector3(cx, 0.6, BACK_Z + 0.35), dark)
	for px in [LIFT_X0 + 0.4, LIFT_X1 - 0.4]:
		box(Vector3(0.25, 5.2, 0.25), Vector3(px, 2.6, BACK_Z + 0.3), dark)
	box(Vector3(w - 0.6, 0.25, 0.25), Vector3(cx, 5.2, BACK_Z + 0.3), dark)
	for lx in [cx - 4.0, cx + 4.0]:
		box(Vector3(0.6, 0.14, 0.4), Vector3(lx, 5.0, BACK_Z + 0.6), glow_mat(Color(1.0, 0.9, 0.7), 1.5))
		omni(Vector3(lx, 4.2, BACK_Z + 1.6), Color(1.0, 0.85, 0.6), 2.2, 8.0)
	# shaft walls. The back and right wall stand still and scroll their texture
	# while the lift travels; they physically sink at the top to reveal the roof.
	build_parent = shaft
	_shaft_mat = StandardMaterial3D.new()
	_shaft_mat.albedo_texture = load("res://assets/env/s2_shaft.png")
	_shaft_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_shaft_mat.roughness = 1.0
	_shaft_mat.emission_enabled = true
	_shaft_mat.emission_texture = _shaft_mat.albedo_texture
	_shaft_mat.emission_energy_multiplier = 0.35
	var h := RIDE + 4.0
	_shaft_mat.uv1_scale = Vector3(18.0 / (SHAFT_TILE / 2.0), h / SHAFT_TILE, 1)
	var back := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(18.0, h)
	back.mesh = qm
	back.material_override = _shaft_mat
	back.position = Vector3(cx, RIDE - h / 2.0, BACK_Z - 0.4)
	put(back)
	_side_mat = _local_rust()
	box(Vector3(0.4, h, 14.0), Vector3(LIFT_X1 + 0.4, RIDE - h / 2.0, 2.6), _side_mat)
	build_parent = shaft_left
	_left_mat = _local_rust()
	var lh := 2.0 * RIDE - 1.0
	box(Vector3(0.4, lh, 14.0), Vector3(LIFT_X0 - 0.45, 5.5 + lh / 2.0, 2.6), _left_mat)
	build_parent = self
	# girders with warning lamps sweeping past
	for k in 4:
		var r := Node3D.new()
		r.position.y = 6.0 + k * 10.0
		add_child(r)
		box(Vector3(18.0, 0.4, 0.35), Vector3(cx, 0, BACK_Z - 0.15), dark, r)
		for sx in [-6.0, 6.0]:
			box(Vector3(0.5, 0.3, 0.2), Vector3(cx + sx, 0, BACK_Z + 0.05), glow_mat(Color(1.0, 0.3, 0.1), 2.5), r)
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.35, 0.1)
		l.light_energy = 2.4
		l.omni_range = 8.0
		l.position = Vector3(cx, 0, BACK_Z + 1.6)
		r.add_child(l)
		rings.append(r)


## Rust texture mapped in object space, so it travels with a moving wall.
func _local_rust() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/env/s2_tex_rust.png")
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(1.0 / 8.0, 1.0 / 8.0, 1.0 / 8.0)
	m.roughness = 1.0
	return m


# ------------------------------------------------------------------ the rooftop
func _build_roof() -> void:
	var roof := mat("s2_tex_roof", Vector2(8, 8))
	var wall := color_mat(Color(0.2, 0.16, 0.24))
	var dark := color_mat(Color(0.09, 0.07, 0.12))
	var stack := color_mat(Color(0.17, 0.11, 0.15))
	var x := LIFT_X1
	while x < length + 30.0:
		box(Vector3(10, 0.2, 12.3), Vector3(x + 5.0, -0.1, 2.45), roof)
		x += 10.0
	x = 100.0
	while x < length + 30.0:
		box(Vector3(10, 0.2, 14.0), Vector3(x + 5.0, -0.1, BACK_Z - 7.0), roof)
		x += 10.0
	backdrop("s2_roof_sky", Vector3(150, 10.0, -78), 560.0, 40.0)
	# parapet with floodlights
	box(Vector3(length + 40.0 - LIFT_X1, 0.8, 0.3), Vector3((LIFT_X1 + length + 40.0) / 2.0, 0.4, BACK_Z - 0.2), wall)
	box(Vector3(length + 40.0 - LIFT_X1, 0.08, 0.4), Vector3((LIFT_X1 + length + 40.0) / 2.0, 0.84, BACK_Z - 0.2), dark)
	var fx := LIFT_X1 + 5.0
	while fx < length + 10.0:
		box(Vector3(0.12, 3.6, 0.12), Vector3(fx, 1.8, BACK_Z - 0.3), dark)
		box(Vector3(0.7, 0.3, 0.3), Vector3(fx, 3.6, BACK_Z - 0.1), glow_mat(Color(0.75, 0.85, 1.0), 1.6))
		omni(Vector3(fx, 3.0, BACK_Z + 1.6), Color(0.6, 0.7, 1.0), 2.0, 7.5)
		fx += 14.0
	# 3D smokestacks crowned with pixel-art flames
	var stacks := [[126.0, -13.0, 17.0, 1.3], [135.0, -22.0, 24.0, 2.0], [141.0, -11.0, 14.0, 1.1],
		[161.0, -12.0, 16.0, 1.3], [168.0, -24.0, 26.0, 2.2], [178.0, -14.0, 18.0, 1.5], [112.0, -16.0, 20.0, 1.6]]
	for s in stacks:
		cyl(s[3] * 0.75, s[3], s[2], Vector3(s[0], s[2] / 2.0, s[1]), stack)
		cyl(s[3] * 0.84, s[3] * 0.86, 0.5, Vector3(s[0], s[2] * 0.72, s[1]), glow_mat(Color(0.8, 0.1, 0.1), 1.2))
		var f := Sprite3D.new()
		f.texture = load("res://assets/fx/boom.png")
		f.hframes = 4
		f.pixel_size = s[3] * 0.075
		f.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		f.shaded = false
		f.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		f.position = Vector3(s[0], s[2] + s[3] * 1.6, s[1])
		put(f)
		flames.append(f)
		omni(Vector3(s[0], s[2] - 1.0, s[1] + s[3] + 1.0), Color(1.0, 0.45, 0.15), 3.0, 12.0, true)
	# roof clutter behind the parapet
	for u in [[124.0, -6.5, 2.2], [131.5, -8.0, 1.6], [158.0, -7.5, 2.0], [165.0, -6.0, 1.4], [174.0, -8.5, 2.4]]:
		box(Vector3(u[2] * 1.4, u[2], u[2]), Vector3(u[0], u[2] / 2.0, u[1]), wall)
		box(Vector3(u[2] * 1.5, 0.12, u[2] * 1.1), Vector3(u[0], u[2] + 0.06, u[1]), dark)
	# the crucible: a ladle on a gantry pouring into a molten pool behind the boss arena
	var lava := mat("s2_tex_lava", Vector2(8, 8), true, 1.6)
	for tx in [143.0, 157.0]:
		box(Vector3(0.8, 9.0, 0.8), Vector3(tx, 4.5, -6.0), dark)
	box(Vector3(15.0, 0.8, 0.8), Vector3(150.0, 9.2, -6.0), dark)
	box(Vector3(0.15, 2.2, 0.15), Vector3(148.9, 7.8, -6.0), dark)
	box(Vector3(0.15, 2.2, 0.15), Vector3(151.1, 7.8, -6.0), dark)
	cyl(1.7, 1.3, 2.4, Vector3(150.0, 5.6, -6.0), stack)
	cyl(1.55, 1.55, 0.1, Vector3(150.0, 6.78, -6.0), lava)
	box(Vector3(0.4, 5.4, 0.4), Vector3(151.5, 2.75, -6.0), glow_mat(Color(1.0, 0.6, 0.15), 3.0))
	box(Vector3(6.0, 0.5, 3.0), Vector3(150.5, 0.25, -6.0), dark)
	box(Vector3(5.5, 0.08, 2.5), Vector3(150.5, 0.52, -6.0), lava)
	omni(Vector3(151.0, 1.8, -4.4), Color(1.0, 0.5, 0.12), 4.5, 11.0, true)
	omni(Vector3(149.0, 3.0, -1.0), Color(1.0, 0.45, 0.2), 1.6, 9.0, true)
	# foreground parapet and aerials passing in front of the camera
	var fg := color_mat(Color(0.04, 0.03, 0.07), true)
	box(Vector3(length + 40.0 - LIFT_X1, 0.55, 0.3), Vector3((LIFT_X1 + length + 40.0) / 2.0, 0.27, 4.45), fg)
	var ax := 130.5
	while ax < length + 10.0:
		box(Vector3(0.08, 7.0, 0.08), Vector3(ax, 3.5, 4.4), fg)
		box(Vector3(0.9, 0.06, 0.06), Vector3(ax, 5.4, 4.4), fg)
		box(Vector3(0.6, 0.06, 0.06), Vector3(ax, 4.8, 4.4), fg)
		ax += 13.0
	for d in [[123.0, "cylinders"], [139.0, "hazbarrel"], [162.5, "cylinders"], [167.0, "ingots"]]:
		sprite(d[1], d[0], -2.6)


func _build_lighting2() -> void:
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(0.75, 0.55, 0.6)
	sun.light_energy = 0.5
	sun.rotation_degrees = Vector3(-42, -28, 0)
	add_child(sun)
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color(0.05, 0.02, 0.05)
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.62, 0.48, 0.5)
	_env.ambient_light_energy = 0.85
	_env.glow_enabled = true
	_env.glow_intensity = 0.8
	_env.glow_bloom = 0.06
	_env.glow_hdr_threshold = 0.9
	_env.fog_enabled = true
	_env.fog_light_color = Color(0.3, 0.12, 0.06)
	_env.fog_density = 0.012
	_env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)


# ------------------------------------------------------------------ moving parts
func tick(delta: float) -> void:
	_t += delta
	for s in scrolls:
		s[0].uv1_offset += s[1] * delta
	for f in fires:
		f[0].light_energy = f[1] * (0.8 + 0.3 * sin(_t * f[2]) * sin(_t * f[2] * 0.37 + 1.7))
	for i in flames.size():
		flames[i].frame = (int(_t * 7.0) + i) % 2
	if lift_state == 0:
		_tick_presses(delta)
	else:
		_tick_lift(delta)


func floor_push(p: Vector3) -> float:
	if lift_state != 0:
		return 0.0
	for b in belts:
		if b[0].has_point(Vector2(p.x, p.z)):
			return b[1]
	return 0.0


func _tick_presses(delta: float) -> void:
	for p in presses:
		p.t = fmod(p.t + delta, PRESS_PERIOD)
		var y := 3.3
		var warn: bool = p.t > 1.5 and p.t < 2.4
		if p.t >= 2.4 and p.t < 2.52:
			y = lerpf(3.3, 0.06, (p.t - 2.4) / 0.12)
		elif p.t >= 2.52 and p.t < 3.0:
			y = 0.06
		elif p.t >= 3.0:
			y = lerpf(0.06, 3.3, p.t - 3.0)
		p.head.position.y = y + 0.3
		var blink: bool = warn and int(p.t * 10.0) % 2 == 0
		p.lamp.light_energy = 3.0 if blink else 0.0
		p.mark.visible = blink
		if p.t >= 2.5 and not p.hit_done:
			p.hit_done = true
			game.press_slam(p)
		elif p.t < 1.0:
			p.hit_done = false


func start_lift() -> void:
	if lift_state == 0:
		lift_state = 1


## Ask the lift to finish its climb; true once it has docked with the roof.
func dock_lift() -> bool:
	if lift_state == 2:
		lift_state = 3
	return lift_state == 4


func _tick_lift(delta: float) -> void:
	if lift_state == 4:
		return
	var d := 0.0
	match lift_state:
		1:
			lift_v = move_toward(lift_v, LIFT_SPEED, 4.0 * delta)
			d = lift_v * delta
			lower.position.y -= d
			shaft_left.position.y -= d
			_scroll_shaft(d, false)
			if lower.position.y <= -RIDE:
				lower.visible = false
				lift_state = 2
		2:
			lift_v = move_toward(lift_v, LIFT_SPEED, 4.0 * delta)
			d = lift_v * delta
			_scroll_shaft(d, true)
		3:
			var left := upper.position.y
			lift_v = clampf(left * 1.5, 0.7, LIFT_SPEED)
			d = minf(lift_v * delta, left)
			upper.position.y -= d
			shaft.position.y -= d
			shaft_left.position.y -= d
			# the furnace haze gives way to the night air
			var k := 1.0 - upper.position.y / RIDE
			_env.fog_light_color = Color(0.3, 0.12, 0.06).lerp(Color(0.2, 0.08, 0.26), k)
			_env.ambient_light_color = Color(0.62, 0.48, 0.5).lerp(Color(0.52, 0.46, 0.72), k)
			if upper.position.y <= 0.001:
				upper.position.y = 0.0
				lift_state = 4
				lift_v = 0.0
				for r in rings:
					r.queue_free()
				rings.clear()
				game.on_lift_arrived()
	for r in rings:
		r.position.y -= d
		if lift_state < 3 and r.position.y < -4.0:
			r.position.y += 40.0


func _scroll_shaft(d: float, with_left: bool) -> void:
	_shaft_mat.uv1_offset.y -= d / SHAFT_TILE
	_side_mat.uv1_offset.y -= d / 8.0
	if with_left:
		_left_mat.uv1_offset.y -= d / 8.0
