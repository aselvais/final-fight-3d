class_name Level
extends Node3D
## Builds the 3D street of Rust City out of boxes and pixel-art textures.
## Triplanar world-space UVs keep a constant 32 texels per metre everywhere,
## so the 3D world and the sprites share the same pixel density.

const FACADE_Z := -2.2
const LENGTH := 150.0

var game: Node
var length := LENGTH
var z_min := -1.85
var z_max := 2.3
var build_parent: Node = null  # where box() / quad() put their meshes (defaults to the level)
var flicker: Array = []  # [light, mesh material, base energy]
var _mats := {}
var _rng := RandomNumberGenerator.new()


func build() -> void:
	_rng.seed = 1984
	_build_sky()
	_build_ground()
	_build_buildings()
	_build_lamps()
	_build_lighting()


# ------------------------------------------------------------------ materials
func mat(tex: String, tile: Vector2, unshaded := false, emission := 0.0) -> StandardMaterial3D:
	var key := "%s|%s|%s|%s" % [tex, tile, unshaded, emission]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/env/%s.png" % tex)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(1.0 / tile.x, 1.0 / tile.y, 1.0 / tile.x)
	m.roughness = 1.0
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if emission > 0.0:
		m.emission_enabled = true
		m.emission_texture = m.albedo_texture
		m.emission_energy_multiplier = emission
	_mats[key] = m
	return m


func color_mat(c: Color, unshaded := false) -> StandardMaterial3D:
	var key := "col|%s|%s" % [c, unshaded]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 1.0
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mats[key] = m
	return m


## Per-frame hook for moving scenery (conveyors, presses, lifts).
func tick(_delta: float) -> void:
	pass


## Sideways speed of the floor under a point (conveyor belts).
func floor_push(_p: Vector3) -> float:
	return 0.0


func put(n: Node) -> Node:
	(build_parent if build_parent else self).add_child(n)
	return n


func box(size: Vector3, center: Vector3, m: Material, parent: Node = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.position = center
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if parent:
		parent.add_child(mi)
	else:
		put(mi)
	return mi


func quad(tex_path: String, px_size: Vector2, center: Vector3, unshaded := true, emission := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = px_size * Fighter.PIXEL
	mi.mesh = qm
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(tex_path)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if emission > 0.0:
		m.emission_enabled = true
		m.emission_texture = m.albedo_texture
		m.emission_energy_multiplier = emission
	mi.material_override = m
	mi.position = center
	put(mi)
	return mi


# ------------------------------------------------------------------ pieces
func _build_sky() -> void:
	# SpriteLab skyline panorama, far behind the street
	var tex: Texture2D = load("res://assets/env/sl_skyline.png")
	var h := 34.0
	var w := h * tex.get_width() / tex.get_height()
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(440, h)
	mi.mesh = qm
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.uv1_scale = Vector3(440.0 / w, 1, 1)
	m.disable_fog = true
	mi.material_override = m
	mi.position = Vector3(75, 9, -70)
	add_child(mi)


func _build_ground() -> void:
	var x := -20.0
	while x < LENGTH + 20.0:
		var cx := x + 5.0
		var docks := x >= 104.0
		# sidewalk (back) and road (front); split in 10m chunks so every chunk
		# only receives the handful of lamps/neons near it.
		box(Vector3(10, 0.2, 1.8), Vector3(cx, -0.1, FACADE_Z + 0.9),
			mat("planks" if docks else "sidewalk", Vector2(2, 2)))
		box(Vector3(10, 0.2, 9.0), Vector3(cx, -0.1, -0.4 + 4.5), mat("asphalt", Vector2(2, 2)))
		box(Vector3(10, 0.06, 0.18), Vector3(cx, 0.0, -0.4), mat("curb", Vector2(2, 0.5)))
		x += 10.0
	# lane dashes in the foreground
	var dx := -18.0
	while dx < LENGTH + 18.0:
		box(Vector3(1.4, 0.02, 0.12), Vector3(dx, 0.005, 3.3), color_mat(Color(0.85, 0.8, 0.5)))
		dx += 3.0


## Facade texture + the light it throws on the street (SpriteLab art).
const FACADES := {
	"bld_ramen": Color(1.0, 0.35, 0.25), "bld_pawn": Color(1.0, 0.8, 0.35),
	"bld_bar": Color(1.0, 0.35, 0.75), "bld_hotel": Color(0.3, 0.9, 1.0),
	"bld_arcade": Color(0.85, 0.35, 1.0), "bld_shutter": Color(0.4, 0.5, 1.0),
	"bld_market": Color(0.6, 1.0, 0.75),
}
const DISTRICTS := [
	["bld_ramen", "bld_pawn", "bld_market", "bld_shutter", "bld_bar"],
	["bld_hotel", "bld_arcade", "bld_bar", "bld_ramen", "bld_market", "bld_pawn"],
]
const FACADE_PX_PER_M := 21.0
const WAREHOUSE_PX_PER_M := 40.0
const DECOR := ["hydrant", "cone", "newsbox", "woodbarrel", "dumpster"]


func facade(tex_name: String, x: float, fz: float, px_per_m: float) -> Vector2:
	var tex: Texture2D = load("res://assets/env/sl_%s.png" % tex_name)
	var w := tex.get_width() / px_per_m
	var h := tex.get_height() / px_per_m
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(w, h)
	mi.mesh = qm
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.disable_fog = true
	mi.material_override = m
	mi.position = Vector3(x + w / 2.0, h / 2.0, fz + 0.01)
	add_child(mi)
	# solid block behind it so the building has real depth (side walls, roof)
	var img := tex.get_image()
	var side := img.get_pixel(int(img.get_width() * 0.04), int(img.get_height() * 0.4)).darkened(0.35)
	box(Vector3(w, h, 6.0), Vector3(x + w / 2.0, h / 2.0, fz - 3.0), color_mat(side, true))
	box(Vector3(w + 0.1, 0.2, 6.2), Vector3(x + w / 2.0, h + 0.1, fz - 3.0), color_mat(side.darkened(0.5), true))
	return Vector2(w, h)


func _build_buildings() -> void:
	var x := -24.0
	var last := ""
	while x < LENGTH + 24.0:
		if x >= 104.0 and x < LENGTH + 4.0:
			x = _build_warehouse(x)
			continue
		if _rng.randf() < 0.15 and x > 0.0:
			_build_alley(x, 2.0)
			x += 2.0
			continue
		var pool: Array = DISTRICTS[0] if x < 48.0 else DISTRICTS[1]
		var fname: String = pool[_rng.randi() % pool.size()]
		while fname == last:
			fname = pool[_rng.randi() % pool.size()]
		last = fname
		var fz := FACADE_Z + (0.0 if _rng.randf() < 0.6 else -0.35)
		var size := facade(fname, x, fz, FACADE_PX_PER_M)
		# coloured spill from the shop front onto the pavement
		var l := OmniLight3D.new()
		l.light_color = FACADES[fname]
		l.light_energy = 1.6
		l.omni_range = 4.5
		l.position = Vector3(x + size.x / 2.0, 1.4, fz + 1.3)
		add_child(l)
		if fname in ["bld_bar", "bld_hotel", "bld_arcade"] and _rng.randf() < 0.6:
			flicker.append([l, null, 1.6])
		# street furniture on the sidewalk
		if x > -6.0 and _rng.randf() < 0.55:
			_decor(DECOR[_rng.randi() % DECOR.size()], x + _rng.randf_range(0.6, size.x - 0.6), FACADE_Z + 0.35)
		x += size.x


func _decor(kind: String, x: float, z: float) -> void:
	var s := Props.make_sprite("res://assets/sprites/%s.png" % kind)
	s.position = Vector3(x, s.texture.get_height() * Fighter.PIXEL / 2.0, z)
	add_child(s)


func _build_alley(x: float, w: float) -> void:
	# dark recess with a chain-link fence; the skyline shows through
	box(Vector3(w, 0.2, 10.0), Vector3(x + w / 2.0, -0.1, FACADE_Z - 5.0), mat("asphalt", Vector2(2, 2)))
	var fence := color_mat(Color(0.35, 0.38, 0.42))
	for k in 5:
		box(Vector3(0.03, 2.2, 0.03), Vector3(x + k * 0.5, 1.1, FACADE_Z - 1.8), fence)
	for k in 6:
		box(Vector3(w, 0.03, 0.03), Vector3(x + w / 2.0, 0.2 + k * 0.4, FACADE_Z - 1.8), fence)
	var l := OmniLight3D.new()
	l.light_color = Color(0.4, 0.6, 1.0)
	l.light_energy = 1.0
	l.omni_range = 4.0
	l.position = Vector3(x + w / 2.0, 3.0, FACADE_Z - 4.0)
	add_child(l)


func _build_warehouse(x: float) -> float:
	# The Docks: dockside warehouse walls, water and cranes behind
	var fz := FACADE_Z - 0.2
	var size := facade("warehouse", x, fz, WAREHOUSE_PX_PER_M)
	var w := size.x
	var l := OmniLight3D.new()
	l.light_color = Color(0.3, 0.85, 1.0)
	l.light_energy = 1.4
	l.omni_range = 5.0
	l.position = Vector3(x + w / 2.0, 3.0, fz + 1.4)
	add_child(l)
	if _rng.randf() < 0.6:
		_decor(["woodbarrel", "dumpster", "cone"][_rng.randi() % 3], x + _rng.randf_range(0.8, w - 0.8), FACADE_Z + 0.4)
	box(Vector3(w, 0.1, 40.0), Vector3(x + w / 2.0, -1.0, fz - 30.0), mat("water", Vector2(2, 2), false, 0.3))
	if int(x) % 3 == 0:
		var crane := color_mat(Color(0.25, 0.12, 0.12))
		box(Vector3(0.6, 14, 0.6), Vector3(x + 2.0, 7.0, fz - 22.0), crane)
		box(Vector3(12, 0.6, 0.6), Vector3(x + 5.0, 14.0, fz - 22.0), crane)
		box(Vector3(0.05, 6, 0.05), Vector3(x + 9.0, 11.0, fz - 22.0), crane)
	return x + w


func _build_lamps() -> void:
	var x := 4.0
	while x < LENGTH:
		var pole := color_mat(Color(0.14, 0.13, 0.18))
		box(Vector3(0.14, 4.0, 0.14), Vector3(x, 2.0, FACADE_Z + 1.5), pole)
		box(Vector3(0.9, 0.1, 0.12), Vector3(x + 0.4, 4.0, FACADE_Z + 1.5), pole)
		box(Vector3(0.4, 0.12, 0.25), Vector3(x + 0.8, 3.92, FACADE_Z + 1.5), color_mat(Color(1.0, 0.9, 0.6), true))
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.78, 0.5)
		l.light_energy = 2.4
		l.omni_range = 7.5
		l.omni_attenuation = 1.2
		l.position = Vector3(x + 0.8, 3.6, FACADE_Z + 1.9)
		add_child(l)
		x += 13.0


func _build_lighting() -> void:
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(0.55, 0.55, 0.95)
	sun.light_energy = 0.55
	sun.rotation_degrees = Vector3(-40, -30, 0)
	add_child(sun)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.06, 0.04, 0.12)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.45, 0.7)
	env.ambient_light_energy = 0.85
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 0.9
	env.fog_enabled = true
	env.fog_light_color = Color(0.18, 0.1, 0.28)
	env.fog_density = 0.012
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


func update_flicker(t: float) -> void:
	for f in flicker:
		var l: OmniLight3D = f[0]
		var on := fmod(t * 1.7 + l.position.x, 5.0) > 0.35 or randf() < 0.3
		l.light_energy = f[2] if on else 0.3
