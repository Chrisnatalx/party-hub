## El paisaje del capítulo 3: dunas al atardecer, chorros de arena, templo de los espejos,
## llanura de la tormenta, la gran bajada en tabla y el circo del escorpión de vidrio.
class_name DunesWorld
extends AdventureWorld

const FAR := 150.0

var _sand: ShaderMaterial
var _blow := 0.0

func build() -> void:
	moonlit = 3.0
	breeze = Vector2(-1.0, -0.2)
	_rng.seed = 47
	_mats = [_living, _leaf]
	_living.set_shader_parameter("dry", 1.0)
	_sunset()
	_dunes()
	_wild()
	_carpet()
	_temple()
	_walls()
	_circus()
	_slope()
	update(0.0, Vector3.ZERO, 20.0)

## Los materiales se comparten con los otros capítulos: al irse quedan como estaban.
func _exit_tree() -> void:
	_living.set_shader_parameter("dry", 0.0)

func _at(p: Vector2, lift := 0.0) -> Vector3:
	return DunesMap.ground(p, lift)

func _sunset() -> void:
	_sky()
	var look := {"moon_dir": Vector3(-0.36, 0.17, -0.90).normalized(), "low": Vector3(0.95, 0.42, 0.26), "high": Vector3(0.11, 0.10, 0.36), "rim": Vector3(0.55, 0.26, 0.10),
		"night": 0.35, "sun": 1.15, "sun_tint": Vector3(1.0, 0.62, 0.30), "clouds": 0.75, "cloud_lit": Vector3(1.0, 0.62, 0.46), "cloud_dark": Vector3(0.46, 0.27, 0.46)}
	for q in look:
		_sky_mat.set_shader_parameter(q, look[q])
	env.tonemap_exposure = 0.74
	env.fog_sun_scatter = 0.35
	env.fog_aerial_perspective = 0.35
	env.volumetric_fog_albedo = Color("ffd8b8")
	env.adjustment_saturation = 1.08
	env.adjustment_contrast = 1.10
	if sun.is_inside_tree():
		sun.look_at_from_position(Vector3(-0.80, 0.50, 0.30), Vector3.ZERO)
	_sand = _shade("sand")
	_lake = _sand  # acá no hay agua: la calidad se ajusta sobre la arena

func _dunes() -> void:
	var tint := func(px: float, _y: float, pz: float) -> Color:
		var temple := smoothstep(176.0, 180.0, px) * smoothstep(328.0, 324.0, px) * smoothstep(27.0, 25.0, absf(pz))
		return Color(smoothstep(3.4, 0.8, absf(pz - DunesMap.path_z(px))) * (1.0 - temple), temple, 0)
	var x := -72.0
	while x < 546.0:
		_grid(x, x + 62.0, -96.0, 60.0, 1.55, DunesMap.height, tint, _sand)
		x += 62.0
	var none := func(_a: float, _b: float, _c: float) -> Color: return Color.BLACK
	_grid(-420, 690, -520, -90, 9.0, func(px: float, pz: float) -> float:
		return DunesMap.height(px, pz) - 1.5 * smoothstep(-110.0, -90.0, pz) + smoothstep(-140.0, -400.0, pz) * 16.0, none, _sand)
	for i in 15:  # mesetas en el horizonte
		var p := Vector2(-120 + i * 47 + _rng.randf_range(-12, 12), _rng.randf_range(-330, -150))
		_put(DunesModels.mesa(i % 3), Transform3D(_turn(_rng.randf() * TAU, _rng.randf_range(1.1, 2.3)), _at(p, -3.0)))

func _busy(p: Vector2, r: float) -> bool:
	for q in DunesMap.near(p.x):
		if p.distance_to(q[0]) < r + q[1]:
			return true
	for q in DunesMap.DIGS + DunesMap.JETS + [DunesMap.START, DunesMap.BOARDS]:
		if p.distance_to(q) < r + 2.0:
			return true
	for q in DunesMap.SHELTERS:
		if absf(p.x - q.x + 3.0) < 5.0 and absf(p.y - q.y) < 4.0:
			return true
	for g in DunesMap.GATES:
		if absf(p.x - g) < 4.0:
			return true
	return p.distance_to(DunesMap.DIAL) < 8.0 or (p.x > 172.0 and p.x < 332.0 and absf(p.y) < 26.0)

func _wild() -> void:
	var i := 0
	for q in DunesMap.solids():
		match q[3]:
			"crystal":
				_put(DunesModels.shards(snappedf(q[1], 0.3), snappedf(q[2], 1.0), i % 4), Transform3D(_turn(i * 1.7), _at(q[0])), self, FAR)
				if i % 3 == 0:
					_glow(_at(q[0], 1.6), DunesModels.GLASS[i % 4], 2.0, 7.0)
					CrystalKit.pool(self, _at(q[0]), q[1] * 2.2, DunesModels.GLASS[i % 4], 0.55)
			"rock": _put(DunesModels.rock(snappedf(q[1], 0.2), snappedf(q[2], 0.2), i % 3), Transform3D(_turn(i), Vector3(q[0].x, DunesMap.top_of(q) - snappedf(q[2], 0.2), q[0].y)), self, FAR)
			"obelisk":
				_put(DunesModels.obelisk(), Transform3D(Basis().scaled(Vector3(1, 0.62 if q[0].y > 5.0 else 1.0, 1)), _at(q[0], -0.4)))  # los de adelante, más bajos
		i += 1
	for j in 300:  # palmeras, cactus y cristales fuera del camino
		var p := Vector2(_rng.randf_range(-45, 462), _rng.randf_range(-58, 21))
		var back := p.y < -26.0
		if absf(p.y - DunesMap.path_z(p.x)) < 6.0 or _busy(p, 4.0) or (p.y > 10.0 and j % 3 > 0) or (p.x > 334.0 and p.x < 428.0 and not back):
			continue
		if not back and j % 2 == 0:
			continue
		var oasis := p.x < 26.0 or absf(p.x - 440.0) < 22.0 or absf(p.x - 164.0) < 9.0
		match j % 5:
			0, 1:
				if p.y < 8.0 and (oasis or j % 4 == 0):
					_put(DunesModels.palm(j % 4), Transform3D(_turn(j, _rng.randf_range(0.9, 1.25)), _at(p, -0.2)), self, FAR + 60.0)
			2: _put(DunesModels.cactus(j % 3), Transform3D(_turn(j, _rng.randf_range(0.8, 1.2)), _at(p, -0.2)), self, FAR)
			3: _put(DunesModels.shards(1.4, 4.0, j % 4), Transform3D(_turn(j, _rng.randf_range(0.7, 2.4 if back else 0.9)), _at(p)), self, FAR + 40.0)
			4: _put(DunesModels.rock(2.0, 1.4, j % 3), Transform3D(_turn(j, _rng.randf_range(0.6, 2.2 if back else 0.8)), _at(p, -0.3)), self, FAR + 40.0)
	_put(DunesModels.dial(), Transform3D(Basis(), _at(DunesMap.DIAL)))
	for q in DunesMap.JETS:
		_put(DunesModels.vent(), Transform3D(_turn(q.x), _at(q, -0.1)))
	for q in [Vector2(-6, -9), Vector2(-11, 7), Vector2(9, -8)]:
		_put(DunesModels.palm(int(q.x) & 3), Transform3D(_turn(q.x, 1.1), _at(q, -0.2)))

## Matitas secas, piedras y astillas de cristal.
func _carpet() -> void:
	var mat := _shade("grass")
	var kinds := []
	for q in 2:
		var k := MeshKit.new()
		var r := RandomNumberGenerator.new()
		r.seed = q
		for i in 16:
			var d := Vector3(cos(i * 2.4), 0, sin(i * 2.4))
			var s := Vector3(-d.z, 0, d.x) * 0.020
			var tall := r.randf_range(0.35, 0.95)
			var bend := d * r.randf_range(0.15, 0.42)
			k.paint([Color("c8a860"), Color("8fa468")][q].lightened(0.12 * r.randf()))
			var o := k.vert(d * 0.05 - s, Vector3.UP, Vector2(0, 0))
			k.vert(d * 0.05 + s, Vector3.UP, Vector2(1, 0))
			k.vert(d * 0.05 + bend * 0.4 + s * 0.8 + Vector3.UP * tall * 0.6, Vector3.UP, Vector2(1, 0.6))
			k.vert(d * 0.05 + bend * 0.4 - s * 0.8 + Vector3.UP * tall * 0.6, Vector3.UP, Vector2(0, 0.6))
			k.vert(d * 0.05 + bend + Vector3.UP * tall, Vector3.UP, Vector2(0.5, 1))
			k.idx.append_array([o, o + 1, o + 2, o, o + 2, o + 3, o + 3, o + 2, o + 4])
			if i % 4 == 0:  # penacho: la espiga atrapa la luz y muestra el viento
				for e in 5:
					var p := d * 0.05 + bend * (1.0 + 0.06 * e) + Vector3.UP * (tall * 0.92 + 0.07 * e)
					k.paint(Color("ffe6b0").darkened(0.05 * e), 0.8, 0.0, 0.06)
					var w := k.vert(p - s * (2.2 - 0.35 * e), Vector3.UP, Vector2(0, 1))
					k.vert(p + s * (2.2 - 0.35 * e), Vector3.UP, Vector2(1, 1))
					k.vert(p + Vector3.UP * 0.12 + bend * 0.08, Vector3.UP, Vector2(0.5, 1))
					k.idx.append_array([w, w + 1, w + 2])
		kinds.append(k.commit(mat))
	for q in 3:
		var k := MeshKit.new()
		var r := RandomNumberGenerator.new()
		r.seed = 70 + q
		for i in 5:
			var p := Vector3(cos(i * 2.4) * 0.13 * i, 0.03, sin(i * 2.4) * 0.13 * i)
			if q == 0:
				k.paint(Color("c07a4c").lightened(0.1 * r.randf()), 0.92).ball(p, Vector3(1, 0.7, 0.85) * r.randf_range(0.06, 0.17), 7, 5)
			else:
				k.paint(DunesModels.GLASS[(q * 2 + i) % 4], 0.10, 0.12, 0.18).lathe_at(p, Vector3(r.randf_range(-0.6, 0.6), 1, r.randf_range(-0.6, 0.6)), [Vector2(0.04, -0.05), Vector2(0.055, r.randf_range(0.1, 0.3)), Vector2(0, 0.38)], 5)
		kinds.append(k.commit(AdventureModels.living()))
	var tiles := {}
	for i in 34000:
		var p := Vector2(_rng.randf_range(-40, 466), _rng.randf_range(-34, 24))
		var stone := p.x > 176.0 and p.x < 328.0 and p.y > -26.0
		if absf(p.y - DunesMap.path_z(p.x)) < 1.8 + _rng.randf() or (stone and i % 12 > 0):
			continue
		var kind := 2 + i % 3 if i % 5 == 0 or stone else i % 2
		if kind < 2 and DunesMap.n(p.x * 3.0, p.y * 3.0) < 0.12:  # las matas crecen en manchones
			continue
		var key := Vector3i(int(floor(p.x / TILE)), int(floor(p.y / TILE)), kind)
		if not tiles.has(key):
			tiles[key] = []
		tiles[key].append(Transform3D(_turn(_rng.randf() * TAU, _rng.randf_range(0.8, 1.6)), _at(p, -0.02)))
	_scatter(kinds, tiles, 75.0)

func _temple() -> void:
	for q in DunesMap.solids():
		match q[3]:
			"column": _put(DunesModels.column(int(q[0].x) % 5 == 2), Transform3D(_turn(q[0].x), _at(q[0], -0.1)))
			"mirror": _put(DunesModels.mirror_base(), Transform3D(Basis(), _at(q[0])))
			"block": _put(DunesModels.block(), Transform3D(_turn(PI / 8.0), _at(q[0])))
	for room in DunesMap.ROOMS:
		for q in room.rays:
			_put(DunesModels.source(true), Transform3D(Basis(), _at(q[0])))
			_glow(_at(q[0], 2.4), Color("ffd88a"), 3.0, 8.0)
	var x := 184.0
	while x < 324.0:
		_put(DunesModels.rampart(), Transform3D(Basis(), Vector3(x, DunesMap.FLOOR - 0.4, -28.5)))
		x += 12.2
	for q in [Vector2(163, -33), Vector2(340, -33), Vector2(224, -44), Vector2(286, -44)]:
		_put(DunesModels.statue(), Transform3D(_turn(0.12 * sin(q.x), 1.5 if q.y < -40.0 else 1.1), _at(q, -0.8 if q.y > -40.0 else 0.5)))
	for q in [192.0, 216.0, 240.0, 270.0, 294.0, 318.0]:  # braseros del muro
		_glow(Vector3(q, 5.0, -24.5), Color("ff9a4a"), 2.4, 11.0)

func _walls() -> void:
	for g in DunesMap.GATES:
		var z := DunesMap.path_z(g)
		_put(DunesModels.gate(), Transform3D(Basis(), Vector3(g, DunesMap.height(g, z) - 0.4, z)))
		var wall := Node3D.new()
		add_child(wall)
		_gates.append(wall)
		_gate_open.append(0.0)
		var a := -DunesMap.HALF - 5.0
		while a < DunesMap.HALF + 5.0:
			_put(DunesModels.barrier(), Transform3D(_turn(0.0 if int(a) % 2 == 0 else PI), Vector3(g + sin(a) * 0.4, DunesMap.height(g, a) - 0.3, a)), wall)
			a += 8.6

func _circus() -> void:
	var c := _at(DunesMap.ARENA)
	_grid(c.x - 80.0, c.x + 80.0, c.z - 100.0, c.z + 46.0, 1.6, DunesMap.height, func(x: float, _y: float, z: float) -> Color:
		return Color(0, smoothstep(20.5, 19.0, Vector2(x, z).distance_to(DunesMap.ARENA)), 0), _sand)
	var k := MeshKit.new()
	for q in [[19.4, 0.16], [12.0, 0.10], [5.0, 0.08]]:
		k.paint(DunesModels.TURQ, 0.3, 0.0, 0.5).tube(RaceProps.arc(Vector3(0, 0.06, 0), Vector3.RIGHT, Vector3.BACK, q[0], 0, TAU, 72), q[1], 6)
	for i in 16:
		var a := TAU * i / 16.0
		k.paint(DunesModels.GOLD, 0.28, 0.8, 0.12).tube([Vector3(cos(a) * 12.6, 0.05, sin(a) * 12.6), Vector3(cos(a) * 18.6, 0.05, sin(a) * 18.6)], [0.16, 0.05], 5)
	_put(k.commit(AdventureModels.living()), Transform3D(Basis(), c))
	for q in DunesMap.MIRRORS:
		_put(DunesModels.mirror_base(), Transform3D(_turn(0.0, 1.25), _at(DunesMap.ARENA + q)))
	for i in 11:  # columnas y estatuas alrededor, abierto adelante
		var a := lerpf(PI * 0.98, PI * 2.02, i / 10.0)
		var p := DunesMap.ARENA + Vector2(cos(a), sin(a)) * 25.0
		_put(DunesModels.column(i % 3 == 1), Transform3D(_turn(i, 1.15), _at(p, -0.6)))
		_glow(_at(DunesMap.ARENA + Vector2(cos(a), sin(a)) * 21.5, 3.0), [Color("ff8ac0"), Color("7affe0"), Color("ffb060")][i % 3], 2.6, 12.0)
	for sg in [-1.0, 1.0]:
		_put(DunesModels.statue(), Transform3D(_turn(-sg * 0.5, 1.4), _at(DunesMap.ARENA + Vector2(sg * 24.0, -31.0), -0.8)))
		_glow(c + Vector3(sg * 8.0, 8.0, -3.0), Color("ffc8a0"), 5.0, 17.0)
	for i in 46:
		var a := i * 2.4
		var p := DunesMap.ARENA + Vector2(cos(a), sin(a)) * _rng.randf_range(29.0, 62.0)
		if sin(a) > 0.2:
			continue
		if i % 4 == 0:
			_put(DunesModels.palm(i % 4), Transform3D(_turn(i, 1.2), _at(p, -0.2)))
		else:
			_put(DunesModels.shards(1.4, 4.0, i % 4), Transform3D(_turn(i, _rng.randf_range(1.2, 3.2)), _at(p)))
	for i in 7:
		_put(DunesModels.mesa(i % 3), Transform3D(_turn(i * 2.0, 1.4), _at(DunesMap.ARENA + Vector2(-105 + i * 35, -100 - 14 * (i % 2)), -4.0)))
	_prize(Color("ffc45a"), c + Vector3(0, 1.6, -1))

# ---------------------------------------------------------------- la gran bajada

## Alto de la arena a `x` del centro y `d` metros de la largada.
static func slope(x: float, d: float) -> float:
	var out := absf(x)
	return DunesMap.wave(d) + 0.25 * smoothstep(8.0, 14.0, out) + smoothstep(16.0, 60.0, out) * (12.0 * DunesMap.dune(x * 1.1 + 40.0, d * 0.8) + 7.0) + smoothstep(60.0, 130.0, out) * 9.0

func _slope() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 12
	var total := AdventureBase.FLY_LENGTH
	var d := -80.0
	while d < total + 380.0:
		var k := MeshKit.new()
		var nx := 40
		var nz := 30
		var hs := []
		for iz in nz + 3:
			var row := PackedFloat32Array()
			for ix in nx + 3:
				row.append(slope(_lane(ix - 1), d + (iz - 1) * 4.0))
			hs.append(row)
		k.color = Color.BLACK
		for iz in nz + 1:
			for ix in nx + 1:
				var wide := _lane(ix + 1) - _lane(ix - 1)
				k.vert(Vector3(_lane(ix), hs[iz + 1][ix + 1], -iz * 4.0), Vector3((hs[iz + 1][ix] - hs[iz + 1][ix + 2]) / wide, 1.0, (hs[iz + 2][ix + 1] - hs[iz][ix + 1]) / 8.0))
		for iz in nz:
			for ix in nx:
				var i := ix + iz * (nx + 1)
				k.tri(i, i + 1, i + nx + 1)
				k.tri(i + 1, i + nx + 2, i + nx + 1)
		_put(k.commit(_sand), Transform3D(Basis(), FLIGHT + Vector3(0, 0, -d)), self, 620.0)
		d += 120.0
	d = -60.0
	var i := 0
	while d < total + 340.0:
		var t := d / total
		for sg in [-1.0, 1.0]:
			var x: float = sg * r.randf_range(20.0, 52.0)
			var at := FLIGHT + Vector3(x, slope(x, d) - 0.4, -d)
			var yaw := r.randf() * TAU
			if t < 0.3:
				if i % 2 == 0:
					_put(DunesModels.palm(i % 4) if i % 4 == 0 else DunesModels.cactus(i % 3), Transform3D(_turn(yaw, r.randf_range(1.2, 1.7)), at), self, 260.0)
				else:
					_put(DunesModels.rock(2.0, 1.4, i % 3), Transform3D(_turn(yaw, r.randf_range(1.0, 2.6)), at), self, 260.0)
			elif t < 0.66:  # ruinas medio enterradas
				match i % 5:
					0: _put(DunesModels.statue(), Transform3D(_turn(-sg * 1.1, 1.6), at + Vector3(sg * 8.0, -1.5, 0)), self, 330.0)
					1, 2: _put(DunesModels.column(i % 2 == 0), Transform3D(Basis(Vector3(r.randf_range(-1, 1), 0, 1).normalized(), r.randf_range(-0.2, 0.2)) * _turn(yaw, 1.6), at), self, 280.0)
					3: _put(DunesModels.obelisk(), Transform3D(_turn(yaw, 1.6), at), self, 300.0)
					4: _put(DunesModels.palm(i % 4), Transform3D(_turn(yaw, 1.5), at), self, 260.0)
			else:
				_put(DunesModels.shards(1.4, 4.0, (i + int(sg)) & 3), Transform3D(_turn(yaw, r.randf_range(1.8, 4.6)), at), self, 280.0)
		if i % 9 == 0:
			for sg in [-1.0, 1.0]:
				_put(DunesModels.mesa(i % 3), Transform3D(_turn(r.randf() * TAU, r.randf_range(1.6, 2.6)), FLIGHT + Vector3(sg * r.randf_range(120, 170), DunesMap.wave(d) + 6.0, -d)), self, 620.0)
		d += 15.0
		i += 1
	for q in 8:  # portales para pasar por abajo
		var at := 380.0 + q * 660.0
		_put(DunesModels.gate(), Transform3D(Basis(Vector3.UP, -PI * 0.5).scaled(Vector3.ONE * 3.7), FLIGHT + Vector3(0, DunesMap.wave(at) - 1.0, -at)), self, 420.0)

## Columnas de la malla: juntas en el medio, separadas a los costados.
static func _lane(i: int) -> float:
	var u := (i - 20) / 20.0
	return u * 34.0 + signf(u) * pow(absf(u), 3.0) * 120.0

# ---------------------------------------------------------------- cada cuadro

## "dunes", "temple", "storm", "ride", "dusk" (final de la bajada) o "arena".
func mood(name: String, k: float) -> void:
	# niebla, densidad, volumen, sol, color del sol, ambiente, viento, cielo abajo, cielo arriba, noche
	var m: Array = {
		"dunes": [Color("d88a70"), 0.0026, 0.0012, 1.45, Color("ffc08c"), 0.40, 0.05, Vector3(0.95, 0.42, 0.26), Vector3(0.11, 0.10, 0.36), 0.35],
		"temple": [Color("b8708a"), 0.0030, 0.0050, 1.30, Color("ffc498"), 0.40, 0.0, Vector3(0.90, 0.38, 0.32), Vector3(0.10, 0.08, 0.34), 0.45],
		"storm": [Color("a8643c"), 0.0150, 0.0060, 0.75, Color("ffb078"), 0.42, 1.0, Vector3(0.62, 0.30, 0.15), Vector3(0.30, 0.15, 0.12), 0.0],
		"ride": [Color("d8886c"), 0.0020, 0.0, 1.40, Color("ffbc84"), 0.40, 0.35, Vector3(1.0, 0.44, 0.24), Vector3(0.10, 0.09, 0.36), 0.35],
		"dusk": [Color("6a4a90"), 0.0030, 0.0, 1.05, Color("ff9ab0"), 0.50, 0.4, Vector3(0.62, 0.22, 0.42), Vector3(0.03, 0.03, 0.16), 1.0],
		"arena": [Color("8a5490"), 0.0032, 0.0026, 1.35, Color("ffa890"), 0.46, 0.1, Vector3(0.72, 0.26, 0.38), Vector3(0.05, 0.04, 0.22), 0.8],
	}[name]
	env.fog_light_color = env.fog_light_color.lerp(m[0], k)
	env.fog_density = lerpf(env.fog_density, m[1], k)
	env.volumetric_fog_density = lerpf(env.volumetric_fog_density, m[2], k)
	sun.light_energy = lerpf(sun.light_energy, m[3], k)
	sun.light_color = sun.light_color.lerp(m[4], k)
	env.ambient_light_energy = lerpf(env.ambient_light_energy, m[5], k)
	env.fog_sky_affect = lerpf(env.fog_sky_affect, 0.85 if name == "storm" else 0.0, k)
	_blow = lerpf(_blow, m[6], k)
	gale = 1.0 + 1.1 * _blow
	_sand.set_shader_parameter("blow", _blow)
	for i in 3:
		var key: String = ["low", "high", "night"][i]
		_sky_mat.set_shader_parameter(key, lerp(_sky_mat.get_shader_parameter(key), m[7 + i], k))
	if name != _place:
		_place = name
		env.sdfgi_enabled = _ultra and not name in ["ride", "dusk", "storm"]

func set_quality(level: int) -> void:
	super.set_quality(level)
	env.sdfgi_energy = 2.1  # sol bajo: sin esto las sombras quedan muertas
	env.tonemap_exposure = 0.86 if _ultra else 0.74
	_sand.set_shader_parameter("lift", 1.12 if _ultra else 1.0)
