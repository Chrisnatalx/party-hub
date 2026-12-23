## El paisaje del capítulo 2: arrecife, bosque de algas, ciudad hundida, jardín de almejas,
## fosa, el cañón del viaje en manta y el anillo del pulpo. Como en el valle, el color vuelve
## con `bloom`.
class_name ReefWorld
extends AdventureWorld

const FAR := 105.0  # más allá el agua ya lo tapa todo

var _abyss := ShaderMaterial.new()
var _gloom := 0.0

func build() -> void:
	moonlit = 2.0
	_rng.seed = 33
	_mats = [_living, _leaf]
	_water_look()
	_floor()
	_reef()
	_carpet()
	_city()
	_walls()
	_ring()
	_canyon()
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("sea", 1.0)
	update(0.0, Vector3.ZERO, 20.0)

## Los materiales se comparten con los otros capítulos: al irse quedan como estaban.
func _exit_tree() -> void:
	for m: ShaderMaterial in [_living, _leaf]:
		m.set_shader_parameter("sea", 0.0)
		m.set_shader_parameter("gloom", 0.0)

func _at(p: Vector2, lift := 0.0) -> Vector3:
	return ReefMap.ground(p, lift)

func _water_look() -> void:
	_sky()
	_abyss.shader = load(AdventureModels.DIR + "abyss.gdshader")
	env.sky.sky_material = _abyss
	env.tonemap_exposure = 0.82
	env.fog_sky_affect = 0.0
	env.fog_sun_scatter = 0.0
	env.fog_aerial_perspective = 0.15
	env.volumetric_fog_albedo = Color("7fd0dc")
	env.adjustment_saturation = 1.22
	env.adjustment_contrast = 1.08
	env.glow_intensity = 0.7
	sun.light_volumetric_fog_energy = 1.6
	if sun.is_inside_tree():
		sun.look_at_from_position(Vector3(-0.35, 0.85, 0.38), Vector3.ZERO)
	_abyss.set_shader_parameter("sun_dir", Vector3(-0.35, 0.85, 0.38))
	_lake = _shade("surface")
	var top := PlaneMesh.new()
	top.size = Vector2(700, 360)
	top.subdivide_width = 6
	var roof := _put(top, Transform3D(Basis(), Vector3(215, ReefMap.SURFACE, -40)))
	roof.material_override = _lake
	roof.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# rayos de sol, inclinados como el sol
	var mat := _shade("shaft")
	var quad := QuadMesh.new()
	quad.size = Vector2(9, 44)
	for i in 74:
		var x := -20.0 + i * 6.8
		if x > 312.0 and x < 432.0:
			continue
		var tilt := Basis(Vector3.BACK, -0.38) * Basis(Vector3.UP, _rng.randf_range(-0.3, 0.3))
		var n := _put(quad, Transform3D(tilt.scaled(Vector3(_rng.randf_range(0.6, 1.5), 1, 1)), Vector3(x, 14.0, _rng.randf_range(-30, 6))), self, FAR)
		n.material_override = mat
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _floor() -> void:
	var mat := _shade("seabed")
	var tint := func(px: float, _y: float, pz: float) -> Color:
		var city := smoothstep(178.0, 184.0, px) * smoothstep(246.0, 240.0, px) * smoothstep(26.0, 23.0, absf(pz))
		return Color(smoothstep(3.2, 0.8, absf(pz - ReefMap.path_z(px))) * (1.0 - city), city, 0)
	var x := -72.0
	while x < 492.0:
		_grid(x, x + 62.0, -96.0, 72.0, 2.0, ReefMap.height, tint, mat)
		x += 62.0

func _busy(p: Vector2, r: float) -> bool:
	for q in ReefMap.near(p.x):
		if p.distance_to(q[0]) < r + q[1]:
			return true
	for q in ReefMap.CORALS:
		if p.distance_to(Vector2(q.x, q.z)) < r:
			return true
	for q in ReefMap.CLAMS + [ReefMap.HOME, ReefMap.START, ReefMap.MANTA]:
		if p.distance_to(q) < r + 1.5:
			return true
	for g in ReefMap.GATES:
		if absf(p.x - g) < 4.0:
			return true
	return p.x > 177.0 and p.x < 247.0 and absf(p.y) < 25.0

func _coral(i: int) -> Mesh:
	var v := _rng.randi() % 6
	match i % 7:
		0, 1: return ReefModels.staghorn(v)
		2: return ReefModels.brain(v % 3)
		3: return ReefModels.tubes(v)
		4: return ReefModels.fan(v % 3)
		5: return ReefModels.table(v % 3)
	return ReefModels.anemone(v % 3)

func _reef() -> void:
	var i := 0
	for q in ReefMap.solids():
		if q[3] == "stack":
			_put(ReefModels.stack(snappedf(q[1], 0.4), snappedf(q[2], 2.0), i % 2), Transform3D(_turn(i * 1.1), _at(q[0])), self, FAR + 30.0)
		i += 1
	for j in 620:  # corales grandes, más juntos cuanto más atrás
		var p := Vector2(_rng.randf_range(-40, 476), _rng.randf_range(-46, 24))
		var deep := p.x > 318.0 and p.x < 424.0
		var kelp := p.x > 92.0 and p.x < 170.0
		if absf(p.y - ReefMap.path_z(p.x)) < 4.5 or _busy(p, 2.6) or (deep and j % 4 > 0):
			continue
		if p.y > 14.0 and j % 2 == 0:
			continue
		if deep:
			_put(AdventureWorld.gem(j % 4), Transform3D(_turn(j, _rng.randf_range(0.5, 1.0)), _at(p)), self, FAR)
			if j % 8 == 0:
				_glow(_at(p, 1.4), BosqueWorld.TONES[j / 4 % 4], 1.6, 6.5)
		elif kelp and j % 3 > 0 and (p.y < -8.0 or p.y > 17.0):
			_put(ReefModels.kelp(j % 4), Transform3D(_turn(j, _rng.randf_range(0.8, 1.25)), _at(p)), self, FAR + 25.0)
		else:
			var s := _rng.randf_range(0.8, 1.5) * (1.7 if p.y < -25.0 else 1.0)
			_put(_coral(j), Transform3D(_turn(_rng.randf_range(-0.7, 0.7) if j % 7 == 4 else float(j), s), _at(p, -0.1)), self, FAR)
	_put(ReefModels.anemone(0, true), Transform3D(_turn(0.0, 3.0), _at(ReefMap.HOME, -0.2)))
	_glow(_at(ReefMap.HOME, 3.6), Color("ffb0d8"), 3.0, 12.0)

## Pasto marino, coralitos, estrellas y piedritas por todo el fondo.
func _carpet() -> void:
	var mat := _shade("grass")
	var kinds := []
	for q in 3:
		var k := MeshKit.new()
		var r := RandomNumberGenerator.new()
		r.seed = q
		for i in 10:
			var d := Vector3(cos(i * 2.4), 0, sin(i * 2.4))
			var s := Vector3(-d.z, 0, d.x) * r.randf_range(0.028, 0.045)
			var tall := r.randf_range(0.5, 1.35)
			var bend := d * r.randf_range(0.08, 0.26)
			var root := d * (0.05 + 0.24 * sqrt(r.randf()))
			var tone: Color = [Color("3fae7a"), Color("8fc850"), Color("2f9fb0")][q].lightened(0.14 * r.randf())
			var from := k.v.size()
			for j in 4:  # cinta en tramos, para que ondule
				var t := j / 3.0
				k.paint(tone.lerp(Color("e8ffb0"), 0.35 * t * t))
				var p := root + bend * t * t + Vector3.UP * tall * t
				var w := s * (1.0 - 0.85 * t * t)
				k.vert(p - w, Vector3.UP, Vector2(0, t))
				k.vert(p + w, Vector3.UP, Vector2(1, t))
			for j in 3:
				var o := from + j * 2
				k.idx.append_array([o, o + 1, o + 3, o, o + 3, o + 2])
		kinds.append(k.commit(mat))
	for q in 5:
		var k := MeshKit.new()
		var r := RandomNumberGenerator.new()
		r.seed = 50 + q
		var c: Color = ReefModels.TONES[q]
		match q:
			0, 1:
				for i in 6:
					var d := Vector3(cos(i * 1.05), 1.4, sin(i * 1.05))
					k.paint(c, 0.7).tube([Vector3(d.x * 0.08, -0.05, d.z * 0.08), Vector3(d.x * 0.2, 0.22, d.z * 0.2), Vector3(d.x * 0.34, 0.3 + 0.2 * r.randf(), d.z * 0.34)], [0.055, 0.05, 0.035], 5)
					k.paint(c.lightened(0.5), 0.5, 0.0, 0.3).ball(Vector3(d.x * 0.34, 0.4, d.z * 0.34), Vector3.ONE * 0.05, 5, 4)
			2:
				for i in 5:
					k.paint(c, 0.75).ball(Vector3(cos(i * 2.4) * 0.09 * i, 0.08, sin(i * 2.4) * 0.09 * i), Vector3.ONE * r.randf_range(0.12, 0.22), 8, 6)
			3:  # estrella de mar
				for i in 5:
					var d := Vector3(cos(i * TAU / 5.0), 0, sin(i * TAU / 5.0))
					k.paint(Color("ff7a4a"), 0.7, 0.0, 0.05).tube([Vector3(0, 0.08, 0), d * 0.2 + Vector3(0, 0.07, 0), d * 0.4 + Vector3(0, 0.02, 0)], [0.12, 0.085, 0.02], 7)
			4:
				for i in 5:
					k.paint(c, 0.7).lathe_at(Vector3(cos(i * 1.3) * 0.13, -0.03, sin(i * 1.3) * 0.13), Vector3(cos(i * 1.3) * 0.3, 1, sin(i * 1.3) * 0.3), [Vector2(0.05, 0), Vector2(0.085, 0.3 + 0.1 * (i % 3)), Vector2(0.03, 0.31 + 0.1 * (i % 3))], 7)
		kinds.append(k.commit(AdventureModels.living()))
	var tiles := {}
	for i in 56000:
		var p := Vector2(_rng.randf_range(-40, 468), _rng.randf_range(-34, 27))
		var city := p.x > 180.0 and p.x < 244.0
		if absf(p.y - ReefMap.path_z(p.x)) < 1.8 + _rng.randf() or (city and i % 9 > 0) or (p.x > 322.0 and p.x < 420.0 and i % 4 > 0):
			continue
		var kind := 3 + i % 5 if i % 7 == 0 else i % 3
		if kind < 3 and ReefMap.n(p.x * 2.5, p.y * 2.5) < -0.05:
			continue
		var key := Vector3i(int(floor(p.x / TILE)), int(floor(p.y / TILE)), kind)
		if not tiles.has(key):
			tiles[key] = []
		tiles[key].append(Transform3D(_turn(_rng.randf() * TAU, _rng.randf_range(0.8, 1.7)), _at(p, -0.03)))
	_scatter(kinds, tiles, 75.0)

func _city() -> void:
	var i := 0
	for q in ReefMap.solids():
		if q[3] == "pillar":
			_put(ReefModels.pillar(false), Transform3D(_turn(i * PI * 0.5), _at(q[0], -0.1)))
			i += 1
		elif q[3] == "stump":
			_put(ReefModels.stump(), Transform3D(_turn(q[0].x), _at(q[0], -0.1)))
	for q in [[190, -36, 0, 1.3], [206, -44, 1, 1.5], [224, -37, 2, 1.25], [240, -46, 0, 1.7], [178, -50, 1, 1.4], [214, -64, 2, 2.0]]:
		_put(ReefModels.dome(q[2]), Transform3D(_turn(q[0], q[3]), Vector3(q[0], maxf(0.0, ReefMap.height(q[0], q[1])) - 1.0, q[1])))
		_glow(Vector3(q[0], ReefMap.height(q[0], q[1]) + 4.0, q[1] + 9.0), Color("ffe0a0"), 3.0, 13.0)
	for x in [192.0, 210.0, 229.0]:  # columnas rotas entre las casas
		_put(ReefModels.pillar(true), Transform3D(Basis(Vector3(0.2, 0, 1).normalized(), 0.06) * _turn(x), _at(Vector2(x, -26.0), -0.2)))
	for q in ReefMap.WHEELS:
		_put(ReefModels.wheel_base(), Transform3D(Basis(), _at(q)))
	for x in [184.0, 218.0]:
		for z in [-20.0, 19.0]:
			_glow(_at(Vector2(x + 3.0, z * 0.8), 4.0), Color("8dfff0"), 1.6, 9.0)

func _walls() -> void:
	for g in ReefMap.GATES:
		var z := ReefMap.path_z(g)
		_put(ReefModels.gate(), Transform3D(Basis(), Vector3(g, ReefMap.height(g, z) - 0.3, z)))
		var wall := Node3D.new()
		add_child(wall)
		_gates.append(wall)
		_gate_open.append(0.0)
		var a := -ReefMap.HALF - 5.0
		while a < ReefMap.HALF + 5.0:
			_put(ReefModels.black_coral(), Transform3D(_turn(0.0 if int(a) % 2 == 0 else PI, 1.25), Vector3(g + sin(a) * 0.5, ReefMap.height(g, a) - 0.4, a)), wall)
			a += 7.0

func _ring() -> void:
	var c := Vector3(ReefMap.ARENA.x, ReefMap.ARENA_Y, ReefMap.ARENA.y)
	var mat: ShaderMaterial = _mats[-1]
	for m: ShaderMaterial in _mats:
		if m.shader.resource_path.ends_with("seabed.gdshader"):
			mat = m
	_grid(c.x - 70.0, c.x + 70.0, c.z - 80.0, c.z + 46.0, 2.0, ReefMap.height, func(x: float, _y: float, z: float) -> Color:
		return Color(0, smoothstep(16.5, 15.0, Vector2(x, z).distance_to(ReefMap.ARENA)), 0), mat)
	var k := MeshKit.new()
	for q in [[15.6, 0.12], [9.0, 0.09]]:
		k.paint(Color("8dfff0"), 0.3, 0.0, 0.55).tube(RaceProps.arc(Vector3(0, 0.12, 0), Vector3.RIGHT, Vector3.BACK, q[0], 0, TAU, 64), q[1], 6)
	for i in 16:
		var a := TAU * i / 16.0
		k.tube([Vector3(cos(a) * 9.6, 0.12, sin(a) * 9.6), Vector3(cos(a + 0.14) * 14.9, 0.12, sin(a + 0.14) * 14.9)], 0.07, 5)
	_put(k.commit(AdventureModels.living()), Transform3D(Basis(), c))
	for i in 74:  # muralla de corales alrededor, baja adelante
		var a := i * 2.4
		var far := _rng.randf_range(21.5, 40.0)
		var p := ReefMap.ARENA + Vector2(cos(a), sin(a)) * far
		if sin(a) > 0.35 and far < 34.0:
			continue
		if i % 4 == 0 and sin(a) < 0.2:
			_put(ReefModels.stack(2.0, 6.0 + 2.0 * (i % 3), i % 2), Transform3D(_turn(i, _rng.randf_range(1.0, 1.6)), _at(p)))
		elif i % 4 == 1 and sin(a) < 0.0:
			_put(ReefModels.kelp(i % 4), Transform3D(_turn(i, 1.2), _at(p)))
		else:
			_put(_coral(i), Transform3D(_turn(i, _rng.randf_range(1.2, 2.2)), _at(p, -0.1)))
	for i in 7:
		var a := lerpf(PI * 1.05, PI * 1.95, i / 6.0)
		_put(ReefModels.pillar(i % 2 == 0), Transform3D(_turn(i), _at(ReefMap.ARENA + Vector2(cos(a), sin(a)) * 21.0, -0.4)))
		_glow(_at(ReefMap.ARENA + Vector2(cos(a), sin(a)) * 18.0, 3.0), [Color("ff7ac0"), Color("7affe0"), Color("ffc070")][i % 3], 2.6, 12.0)
	for sg in [-1.0, 1.0]:  # luz de frente para el pulpo
		_glow(c + Vector3(sg * 7.0, 8.0, -1.0), Color("ffd0c0"), 5.5, 17.0)
	_prize(Color("6fb8ff"), c + Vector3(0, 1.6, -1))

# ---------------------------------------------------------------- el cañón de la manta

static func canyon(x: float, d: float) -> float:
	var bend := 7.0 * sin(d * 0.011) + 5.0 * sin(d * 0.027)
	var off := absf(x - bend * 0.3)
	return -19.0 + 2.5 * ReefMap.n(x * 1.5, d * 1.5) + smoothstep(24.0, 62.0, off) * (34.0 + 26.0 * ReefMap.n(x * 0.7, d * 0.7))

func _canyon() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 6
	var mat: ShaderMaterial
	for m: ShaderMaterial in _mats:
		if m.shader.resource_path.ends_with("seabed.gdshader"):
			mat = m
	var total := FLY_LONG
	var d := -80.0
	while d < total + 260.0:  # piso y paredes, por tramos
		var k := MeshKit.new()
		var nx := 26
		var nz := 20
		var hs := []
		for iz in nz + 3:
			var row := PackedFloat32Array()
			for ix in nx + 3:
				row.append(canyon(-78.0 + (ix - 1) * 6.0, d + (iz - 1) * 6.0))
			hs.append(row)
		k.color = Color(0, 0, 0)
		for iz in nz + 1:
			for ix in nx + 1:
				k.vert(Vector3(-78.0 + ix * 6.0, hs[iz + 1][ix + 1], -iz * 6.0), Vector3(hs[iz + 1][ix] - hs[iz + 1][ix + 2], 12.0, hs[iz + 2][ix + 1] - hs[iz][ix + 1]))
		for iz in nz:
			for ix in nx:
				var i := ix + iz * (nx + 1)
				k.tri(i, i + 1, i + nx + 1)
				k.tri(i + 1, i + nx + 2, i + nx + 1)
		_put(k.commit(mat), Transform3D(Basis(), FLIGHT + Vector3(0, 0, -d)), self, 420.0)
		d += 120.0
	d = -60.0
	var i := 0
	while d < total + 220.0:
		var t := d / total
		for sg in [-1.0, 1.0]:
			var x: float = sg * r.randf_range(20.0, 44.0)
			var at := FLIGHT + Vector3(x, canyon(x, d) - 0.5, -d)
			var turn := _turn(r.randf() * TAU, r.randf_range(2.2, 4.2))
			if t < 0.34 and i % 2 == 0:
				_put(ReefModels.kelp(i % 4), Transform3D(_turn(r.randf() * TAU, r.randf_range(1.6, 2.6)), at), self, 230.0)
			elif t > 0.36 and t < 0.70 and i % 3 == 0:
				_put(ReefModels.dome(i % 3) if absf(x) > 32.0 else ReefModels.pillar(i % 2 == 0), Transform3D(_turn(r.randf() * TAU, 1.7 if absf(x) > 32.0 else 2.4), at), self, 260.0)
			elif t > 0.70 and i % 2 == 0:
				_put(AdventureWorld.gem(i % 4), Transform3D(turn, at), self, 230.0)
			else:
				_put(_coral(i + int(sg)), Transform3D(turn, at), self, 190.0)
			if i % 5 == 0:
				_put(ReefModels.stack(2.0, 8.0, i % 2), Transform3D(_turn(i, r.randf_range(2.0, 3.0)), FLIGHT + Vector3(sg * r.randf_range(40, 50), canyon(sg * 45.0, d) - 6.0, -d)), self, 260.0)
		d += 17.0
		i += 1
	for q in 9:  # arcos gigantes para pasar por abajo
		var at := 420.0 + q * 590.0
		_put(ReefModels.gate(), Transform3D(Basis(Vector3.UP, PI * 0.5).scaled(Vector3.ONE * 4.4), FLIGHT + Vector3(0, -24, -at)), self, 330.0)
	var shaft: Material
	for m: ShaderMaterial in _mats:
		if m.shader.resource_path.ends_with("shaft.gdshader"):
			shaft = m
	var quad := QuadMesh.new()
	quad.size = Vector2(22, 90)
	d = 0.0
	while d < total * 0.7:
		var n := _put(quad, Transform3D(Basis(Vector3.BACK, -0.3), FLIGHT + Vector3(r.randf_range(-34, 34), 12.0, -d)), self, 130.0)
		n.material_override = shaft
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		d += 30.0

const FLY_LONG := AdventureBase.FLY_LENGTH

# ---------------------------------------------------------------- cada cuadro

## "reef", "kelp", "city", "garden", "trench", "ride", "deep" (final del viaje) o "arena".
func mood(name: String, k: float) -> void:
	# niebla, densidad, volumen, sol, color del sol, ambiente, fosa, [arriba, medio, abajo]
	var m: Array = {
		"reef": [Color("0f6f94"), 0.0170, 0.0060, 0.95, Color("e8fff0"), 0.34, 0.0, [Color("5fd0dc"), Color("0d6488"), Color("042844")]],
		"kelp": [Color("0c6460"), 0.0145, 0.0080, 1.05, Color("e6ffc8"), 0.32, 0.0, [Color("8fdca8"), Color("0c5a58"), Color("032a30")]],
		"city": [Color("155a9a"), 0.0150, 0.0070, 0.95, Color("f0f4ff"), 0.34, 0.0, [Color("7cc4f0"), Color("12528c"), Color("061c48")]],
		"garden": [Color("3a5fa8"), 0.0160, 0.0070, 0.95, Color("ffe8f0"), 0.34, 0.0, [Color("a8c0f4"), Color("2c5298"), Color("0e1c4c")]],
		"trench": [Color("040c24"), 0.0300, 0.0060, 0.03, Color("6080ff"), 0.07, 1.0, [Color("0a1c3c"), Color("030a1c"), Color("010206")]],
		"ride": [Color("1174a0"), 0.0095, 0.0, 1.0, Color("f0fff0"), 0.36, 0.0, [Color("74dce8"), Color("0f6c98"), Color("042c4c")]],
		"deep": [Color("22227a"), 0.0110, 0.0, 0.45, Color("b0a0ff"), 0.32, 0.6, [Color("5058d0"), Color("1c1c6c"), Color("060420")]],
		"arena": [Color("1c2f80"), 0.0125, 0.0070, 0.80, Color("ffe8f8"), 0.32, 0.1, [Color("6c90f0"), Color("203a90"), Color("080a30")]],
	}[name]
	env.fog_light_color = env.fog_light_color.lerp(m[0], k)
	env.fog_density = lerpf(env.fog_density, m[1], k)
	env.volumetric_fog_density = lerpf(env.volumetric_fog_density, m[2], k)
	sun.light_energy = lerpf(sun.light_energy, m[3], k)
	sun.light_color = sun.light_color.lerp(m[4], k)
	env.ambient_light_energy = lerpf(env.ambient_light_energy, m[5], k)
	_gloom = lerpf(_gloom, m[6], k)
	for i in 3:
		var key: String = ["top", "mid", "deep"][i]
		var now: Variant = _abyss.get_shader_parameter(key)
		_abyss.set_shader_parameter(key, m[7][i] if now == null else (now as Color).lerp(m[7][i], k))
	for q: ShaderMaterial in _mats:
		q.set_shader_parameter("gloom", _gloom)
	if name != _place:
		_place = name
		env.sdfgi_enabled = _ultra and not name in ["ride", "deep", "trench"]
