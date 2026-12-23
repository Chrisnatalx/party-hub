## Lo que se mueve solo en el bosque: hojas que caen, polvo en los rayos, rayos de sol, pajaritos
## que picotean y salen volando, y lo que levantan las pisadas. Casi todo lo mueve la placa.
## Uso: `setup(alto_del_suelo, caja, dónde_hay_rayos)` y `update(...)` en cada cuadro.
class_name CineLife
extends Node3D

const PUFFS := 160
const KICKS := 140
const BIRDS := 9

var height: Callable
var now := 0.0
var mats: Array = []  # los que necesitan viento, magia y pisadas
var _falling: MultiMesh
var _motes: MultiMesh
var _rays := MultiMeshInstance3D.new()
var _fall_mat: ShaderMaterial
var _mote_mat: ShaderMaterial
var _kick: MultiMesh
var _kick_mat: ShaderMaterial
var _puff: MultiMesh
var _puff_mat: ShaderMaterial
var _kick_i := 0
var _puff_i := 0
var _flock: MultiMesh
var _birds: Array = []  # [posición, velocidad, estado, tiempo, azar, meta, aleteo, abierta]
var _rng := RandomNumberGenerator.new()

static func ground_map(h: Callable, box: Rect2) -> ImageTexture:
	var w := int(box.size.x)
	var d := int(box.size.y)
	var img := Image.create(w, d, false, Image.FORMAT_RF)
	for y in d:
		for x in w:
			img.set_pixel(x, y, Color(h.call(box.position.x + x, box.position.y + y), 0, 0))
	return ImageTexture.create_from_image(img)

func _swarm(m: Mesh, count: int, mat: Material, label: String) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.use_colors = true
	mm.mesh = m
	mm.instance_count = count
	mm.custom_aabb = AABB(Vector3(-9000, -200, -9000), Vector3(18000, 500, 18000))
	var mi := MultiMeshInstance3D.new()
	mi.name = label
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(mi)
	return mm

static func leaf_mat(way: int, ground: Texture2D, box: Rect2) -> ShaderMaterial:
	return CineKit._shader("loose", {"c_tex": CineKit.tex("loose_c"), "n_tex": CineKit.tex("loose_n"), "way": way, "ground_tex": ground, "ground_box": Vector4(box.position.x, box.position.y, box.size.x, box.size.y)})

func setup(p_height: Callable, box: Rect2, sunny: Array, sun: Vector3) -> void:
	height = p_height
	_rng.seed = 77
	var ground := ground_map(height, box)
	_fall_mat = leaf_mat(1, ground, box)
	_kick_mat = leaf_mat(2, ground, box)
	mats = [_fall_mat, _kick_mat]
	_falling = _swarm(CineProps.leaf(), 190, _fall_mat, "Caen")
	for i in _falling.instance_count:
		_falling.set_instance_transform(i, Transform3D(Basis(), Vector3(_rng.randf() * 46, 0, _rng.randf() * 46)))
		_falling.set_instance_custom_data(i, Color(_rng.randi() % 8, _rng.randf(), 0, 0))
	_kick = _swarm(CineProps.leaf(), KICKS, _kick_mat, "Vuelan")
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	_puff_mat = CineKit._shader("puff", {})
	_puff = _swarm(quad, PUFFS, _puff_mat, "Polvareda")
	for i in KICKS:
		_kick.set_instance_custom_data(i, Color(-99, 0.01, 0, 0))
	for i in PUFFS:
		_puff.set_instance_custom_data(i, Color(-99, 0.01, 0, 0))
	_mote_mat = CineKit._shader("mote", {})
	_motes = _swarm(quad, 620, _mote_mat, "Polvo")
	for i in _motes.instance_count:
		_motes.set_instance_transform(i, Transform3D(Basis(), Vector3(_rng.randf() * 26, _rng.randf() * 7, _rng.randf() * 26)))
		_motes.set_instance_custom_data(i, Color(0, _rng.randf(), 0, 0))
	# rayos
	var sheet := QuadMesh.new()
	sheet.size = Vector2(1, 1)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = sheet
	mm.instance_count = sunny.size()
	for i in sunny.size():
		var p: Vector3 = sunny[i]
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(_rng.randf_range(1.6, 3.8), _rng.randf_range(14.0, 20.0), 1.0)), p))
		mm.set_instance_custom_data(i, Color(0, _rng.randf(), 0, 0))
	mm.custom_aabb = AABB(Vector3(-9000, -200, -9000), Vector3(18000, 500, 18000))
	_rays.multimesh = mm
	var ray := CineKit._shader("ray", {"sun": sun})
	mats.append(ray)
	_rays.material_override = ray
	_rays.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rays.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_rays.sorting_offset = 5.0
	_rays.name = "Rayos"
	add_child(_rays)
	_flock = _swarm(CineProps.bird(), BIRDS, null, "Pajaros")
	for i in BIRDS:
		_birds.append([Vector3.INF, Vector3.ZERO, "away", _rng.randf_range(0.0, 1.2), _rng.randf(), Vector3.ZERO, _rng.randf() * 6.0, 0.0, 0.0])

func set_quality(level: int) -> void:
	_motes.visible_instance_count = [0, 260, 480, 620][level]
	_falling.visible_instance_count = [70, 120, 160, 190][level]
	_rays.visible = level >= 1

func update(dt: float, center: Vector3, look: Vector3, heroes: Array, breeze: Vector2) -> void:
	now += dt
	_puff_mat.set_shader_parameter("now", now)
	_kick_mat.set_shader_parameter("now", now)
	_fall_mat.set_shader_parameter("center", center)
	_mote_mat.set_shader_parameter("center", center + Vector3(0, 2.6, 0))
	_mote_mat.set_shader_parameter("breeze", breeze)
	_fly(minf(dt, 0.1), center, look, heroes)

# ---------------------------------------------------------------- lo que levantan los pies

func puff(p: Vector3, v: Vector3, size: float, life: float, c: Color, grow := 1.2, weight := -0.1, drag := 2.2) -> void:
	_puff.set_instance_transform(_puff_i, Transform3D(v, Vector3(size, weight, drag), Vector3.BACK, p))
	_puff.set_instance_color(_puff_i, c)
	_puff.set_instance_custom_data(_puff_i, Color(now, life, grow, _rng.randf()))
	_puff_i = (_puff_i + 1) % PUFFS

func kick(p: Vector3, v: Vector3) -> void:
	_kick.set_instance_transform(_kick_i, Transform3D(v, Vector3(_rng.randf_range(0.09, 0.16), _rng.randf_range(1.1, 1.9), 1.7), Vector3.BACK, p))
	_kick.set_instance_custom_data(_kick_i, Color(now, _rng.randf_range(2.2, 4.0), _rng.randi() % 8, _rng.randf()))
	_kick_i = (_kick_i + 1) % KICKS

## Una pisada: tierra en el sendero, hojas en el bosque. `force` 0..1; una caída, más de 1.
func stomp(p: Vector3, v: Vector3, force: float, dirt: float) -> void:
	var back := -v * 0.22
	for i in int(ceilf(2.0 * force + 5.0 * maxf(0.0, force - 1.0))):
		var d := Vector3(_rng.randfn(), 0, _rng.randfn()) * 0.35 * force
		puff(p + Vector3(d.x * 0.3, 0.07, d.z * 0.3), back + d + Vector3(0, 0.30, 0), _rng.randf_range(0.16, 0.30) * (0.7 + 0.5 * force), _rng.randf_range(0.7, 1.3), Color(0.42, 0.32, 0.22, 0.20 + 0.22 * dirt))
	if _rng.randf() < 0.35 + 0.6 * (1.0 - dirt) or force > 1.0:
		for i in int(1 + 7 * maxf(0.0, force - 0.8)):
			kick(p + Vector3(_rng.randf_range(-0.2, 0.2), 0.06, _rng.randf_range(-0.2, 0.2)), back * 1.5 + Vector3(_rng.randfn() * 0.7, _rng.randf_range(1.0, 2.2) * (0.6 + 0.4 * force), _rng.randfn() * 0.7))

# ---------------------------------------------------------------- pajaritos

func _fly(dt: float, center: Vector3, look: Vector3, heroes: Array) -> void:
	for i in BIRDS:
		var b: Array = _birds[i]
		b[3] -= dt
		if b[0] == Vector3.INF or (b[2] == "away" and (b[3] <= 0.0 and b[0].distance_to(center) > 22.0)):
			if b[3] > 0.0:
				_flock.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), center - Vector3(0, 50, 0)))
				continue
			# vuelve a bajar adelante del grupo, en bandada
			var g := i / 3
			var a := sin(now * 0.05 + g * 2.1) * 0.6 + g * 0.5 - 0.5
			var at := center + look.rotated(Vector3.UP, a) * (9.0 + 3.0 * g) + Vector3(_rng.randf_range(-1.4, 1.4), 0, _rng.randf_range(-1.4, 1.4))
			at.y = height.call(at.x, at.z) + 0.055
			b[5] = at
			b[0] = at + Vector3(_rng.randf_range(-7, 7), _rng.randf_range(6, 9), _rng.randf_range(-7, 7))
			b[1] = Vector3.ZERO
			b[2] = "down"
			b[3] = 9.0
		var near := 99.0
		var from := Vector3.ZERO
		for h in heroes:
			if h.p.distance_to(b[0]) < near:
				near = h.p.distance_to(b[0])
				from = h.p
		var open := 1.0
		var nod := 0.0
		match b[2]:
			"down":
				var to: Vector3 = b[5] - b[0]
				b[1] = b[1].lerp(to.normalized() * minf(5.0, 0.6 + to.length() * 1.8), 1.0 - exp(-3.0 * dt))
				if to.length() < 0.10 or b[3] < 0.0:
					b[0] = b[5]
					b[1] = Vector3.ZERO
					b[2] = "peck"
					b[3] = _rng.randf_range(0.4, 1.5)
			"peck":
				open = 0.0
				nod = maxf(0.0, sin(now * 9.0 + b[4] * 20.0)) * step_(sin(now * 0.9 + b[4] * 30.0), 0.1)
				if b[3] < 0.0:  # un saltito
					b[3] = _rng.randf_range(0.7, 2.6)
					b[8] += _rng.randf_range(-1.4, 1.4)
					var hop: Vector3 = b[0] + Vector3(sin(b[8]), 0, cos(b[8])) * 0.22
					b[5] = Vector3(hop.x, height.call(hop.x, hop.z) + 0.055, hop.z)
				var was: Vector3 = b[0]
				b[0] = b[0].lerp(b[5], 1.0 - exp(-11.0 * dt))
				b[0].y += clampf(Vector2(was.x - b[5].x, was.z - b[5].z).length(), 0.0, 0.2) * 0.25
				if near < 3.4 + 1.3 * b[4] or b[0].distance_to(center) > 34.0:
					var away: Variant = (b[0] - from) * Vector3(1, 0, 1)
					b[1] = (away.normalized() * 2.6 + Vector3(_rng.randfn() * 0.8, 3.4, _rng.randfn() * 0.8))
					b[2] = "away"
					b[3] = _rng.randf_range(7.0, 10.0)
					b[8] = atan2(b[1].x, b[1].z)
					puff(b[0], Vector3(0, 0.3, 0), 0.12, 0.6, Color(0.42, 0.32, 0.22, 0.2))
			"away":
				var side := Vector3(b[1].z, 0, -b[1].x).normalized() * sin(now * 1.7 + b[4] * 9.0) * 2.4
				b[1] = (b[1] + (side + Vector3(b[1].x, 0, b[1].z).normalized() * 2.6 + Vector3(0, 0.5 * sin(now * 2.3 + b[4] * 7.0), 0)) * dt).limit_length(7.5)
		b[0] += b[1] * dt
		b[7] = lerpf(b[7], open, 1.0 - exp(-14.0 * dt))
		b[6] += dt * (34.0 if b[1].y > 0.4 else 22.0)
		if Vector2(b[1].x, b[1].z).length() > 0.3:
			b[8] = lerp_angle(b[8], atan2(b[1].x, b[1].z), 1.0 - exp(-8.0 * dt))
		var pitch := clampf(-b[1].y * 0.12, -0.6, 0.6)
		_flock.set_instance_transform(i, Transform3D(Basis(Vector3.UP, b[8]) * Basis(Vector3.RIGHT, pitch) * Basis.from_scale(Vector3.ONE * (1.5 + 0.3 * b[4])), b[0]))
		_flock.set_instance_custom_data(i, Color(b[7], b[6], nod, b[4]))

static func step_(x: float, edge: float) -> float:
	return 1.0 if x > edge else 0.0
