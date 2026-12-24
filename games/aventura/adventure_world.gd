## El paisaje del capítulo 1: valle, bosque, laguna, acantilado, la isla del guardián y el
## cielo por donde se vuela. Todo arranca dormido (gris) y recupera el color con `bloom`.
class_name AdventureWorld
extends Node3D

const TILE := 24.0
const DENSE := [0.15, 0.3, 0.5, 1.0]  # cuánto pasto según la calidad
const FLIGHT := Vector3(3000, 90, 0)  # el vuelo ocurre lejos del valle; se avanza hacia -Z

var env := Environment.new()
var sun := DirectionalLight3D.new()
var bloom := -30.0
var _mats: Array = []
var _lawns: Array = []
var _living := AdventureModels.living()
var _leaf := AdventureLook.leaf()
var _lake: ShaderMaterial
var _volume := MeshInstance3D.new()  # nubes con volumen (Ultra)
var _ultra := false
var moonlit := 1.0  # lo dormido es noche de luna; los otros capítulos tienen su propio sueño
var _level := 3
var breeze := Vector2(1.0, 0.28)  # hacia dónde sopla
var gale := 1.0
var _place := ""
var _eye := CameraAttributesPractical.new()
var _grass: Array = []
var _rng := RandomNumberGenerator.new()
var _gates: Array = []  # muros de espinas: Node3D
var _gate_open: Array = []
var _sky_mat: ShaderMaterial
var _storm := 0.0
var _clouds := MeshInstance3D.new()
var _crystal := MeshInstance3D.new()
var _crystal_at := Vector3.ZERO
var _crystal_tone := Color.WHITE
var _crystal_pool: Decal  # su luz en el piso
var _crystal_light: OmniLight3D

func build() -> void:
	_rng.seed = 21
	_mats = [_living, _leaf, AdventureLook.waterfall()]
	_sky()
	_ground(-72.0, 424.0, -96.0, 72.0, 2.0)
	_water()
	_arena()
	_solids()
	_nature()
	_undergrowth()
	_places()
	_flight()
	update(0.0, Vector3.ZERO, 20.0)

func _put(m: Mesh, t: Transform3D, parent: Node3D = self, far := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.transform = t
	mi.visibility_range_end = far
	parent.add_child(mi)
	return mi

func _at(p: Vector2, lift := 0.0) -> Vector3:
	return Vector3(p.x, ValleyMap.height(p.x, p.y) + lift, p.y)

static func _turn(yaw: float, s := 1.0) -> Basis:
	return Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s)

func _shade(file: String) -> ShaderMaterial:
	var m := AdventureLook.shader(file)
	_mats.append(m)
	if file == "grass":
		_lawns.append(m)
	return m

func _sky() -> void:
	var dir := Vector3(-0.42, 0.40, -0.55).normalized()
	_sky_mat = ShaderMaterial.new()
	_sky_mat.shader = load(RaceLook.DIR + "sky.gdshader")
	var look := {"noise_tex": RaceLook.noise(), "moon_dir": dir, "low": Vector3(0.58, 0.46, 0.62), "high": Vector3(0.05, 0.17, 0.52), "rim": Vector3(0.42, 0.24, 0.10),
		"night": 0.0, "aurora_power": 0.0, "sun": 1.0, "sun_tint": Vector3(1.0, 0.80, 0.52), "clouds": 0.85, "cloud_lit": Vector3(1.0, 0.86, 0.78), "cloud_dark": Vector3(0.52, 0.48, 0.68)}
	for q in look:
		_sky_mat.set_shader_parameter(q, look[q])
	var sky := Sky.new()
	sky.sky_material = _sky_mat
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.72
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.02
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.fog_enabled = true
	env.fog_light_color = Color("b9b4d6")
	env.fog_sun_scatter = 0.25
	env.fog_density = 0.0032
	env.fog_sky_affect = 0.0
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.006
	env.volumetric_fog_albedo = Color("a9c6ff")
	env.volumetric_fog_length = 90.0
	env.volumetric_fog_ambient_inject = 0.05
	env.ssao_enabled = true
	env.ssao_radius = 1.4
	env.ssao_intensity = 1.8
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.18
	env.adjustment_contrast = 1.12
	var we := WorldEnvironment.new()
	we.environment = env
	we.camera_attributes = _eye
	add_child(we)
	sun.light_color = Color("ffdcae")
	sun.light_energy = 1.5
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 110.0
	sun.light_volumetric_fog_energy = 1.4
	add_child(sun)
	sun.look_at_from_position(Vector3(-0.5, 0.72, 0.42), Vector3.ZERO)

# ---------------------------------------------------------------- terreno y agua

func _grid(x0: float, x1: float, z0: float, z1: float, step: float, h: Callable, tint: Callable, mat: Material) -> void:
	var nx := int((x1 - x0) / step)
	var nz := int((z1 - z0) / step)
	var hs := PackedFloat32Array()
	hs.resize((nx + 3) * (nz + 3))
	for iz in nz + 3:
		for ix in nx + 3:
			hs[ix + iz * (nx + 3)] = h.call(x0 + (ix - 1) * step, z0 + (iz - 1) * step)
	var k := MeshKit.new()
	for iz in nz + 1:
		for ix in nx + 1:
			var j := ix + 1 + (iz + 1) * (nx + 3)
			var y := hs[j]
			k.color = tint.call(x0 + ix * step, y, z0 + iz * step)
			k.vert(Vector3(x0 + ix * step, y, z0 + iz * step), Vector3(hs[j - 1] - hs[j + 1], 2.0 * step, hs[j - nx - 3] - hs[j + nx + 3]))
	for iz in nz:
		for ix in nx:
			var i := ix + iz * (nx + 1)
			k.idx.append_array([i, i + 1, i + nx + 1, i + 1, i + nx + 2, i + nx + 1])
	_put(k.commit(mat), Transform3D())

func _ground(x0: float, x1: float, z0: float, z1: float, step: float) -> void:
	var mat := _shade("ground")
	var x := x0
	while x < x1:
		_grid(x, minf(x + 62.0, x1), z0, z1, step, ValleyMap.height, func(px: float, y: float, pz: float) -> Color:
			var on := smoothstep(3.0, 0.9, absf(pz - ValleyMap.path_z(px))) * (1.0 if y > 0.3 else 0.0)
			return Color(on, 0, 0), mat)
		x += 62.0
	# lomas lejanas: lo que se ve en el horizonte
	_grid(-420, 900, -520, -90, 20.0, func(px: float, pz: float) -> float:
		var back := smoothstep(-90.0, -240.0, pz)
		return 14.0 + back * (46.0 + 70.0 * ValleyMap._n(px * 0.3, pz * 0.3)) - 10.0 * smoothstep(-110.0, -90.0, pz), func(_a: float, _b: float, _c: float) -> Color: return Color.BLACK, mat)

func _water() -> void:
	var mat := _shade("lake")
	_lake = mat
	var level := func(_x: float, _z: float) -> float: return ValleyMap.WATER
	var deep := func(x: float, _y: float, z: float) -> Color: return Color(clampf(-ValleyMap.height(x, z) / 6.0, 0.0, 1.0), 0, 0)
	_grid(206, 312, -32, 28, 1.5, level, deep, mat)
	var open := func(x: float, _y: float, z: float) -> Color: return Color(clampf(-ValleyMap.height(x, z) / 6.0, 0.0, 1.0) if z < 70.0 and x < 430.0 else 1.0, 0, 0)
	_grid(-420, 412, 28, 72, 4.0, level, open, mat)
	_grid(-420, 900, 72, 520, 40.0, level, open, mat)
	_grid(412, 900, -440, 72, 24.0, level, open, mat)

# ---------------------------------------------------------------- piezas

static func boulder(r: float, h: float, seed_i: int) -> Mesh:
	return AdventureModels._once("boulder%.1f_%.1f_%d" % [r, h, seed_i], func():
		var k := MeshKit.new()
		var w := 1.0 + 0.08 * sin(seed_i * 2.0)
		k.paint(Color("8a8fa6"), 0.9).lathe([Vector2(r * 1.05, -1.0), Vector2(r * 1.0 * w, h * 0.35), Vector2(r * 0.98, h * 0.8), Vector2(r * 0.96, h - 0.12)], 20, Vector2(1.0, 0.96))
		for i in 9:  # lajas apiladas alrededor
			var a := TAU * i / 9.0 + seed_i * 0.7
			var tall := h * (0.42 + 0.16 * sin(i * 2.3 + seed_i))
			AdventureLook.rock(k, Vector3(cos(a) * r * 0.86, tall * 0.8 - 0.3, sin(a) * r * 0.86), Vector3(r * 0.42, tall, r * 0.36), Color("8a8fa6").darkened(0.05 * (i % 3)), 0.22, 14, 10)
		k.paint(Color("74b04a"), 0.95).lathe([Vector2(r * 1.02, h - 0.35), Vector2(r * 1.06, h - 0.1), Vector2(r * 0.95, h), Vector2(0, h + 0.02)], 22)
		for i in 7:
			var a := TAU * i / 7.0 + seed_i
			AdventureLook.rock(k, Vector3(cos(a) * r * 1.2, 0.1, sin(a) * r * 1.2), Vector3(0.7, 0.55, 0.6), Color("7c819a").lightened(0.05 * (i % 3)), 0.25, 12, 8)
			k.paint(Color("5f9c3f"), 0.95).tube([Vector3(cos(a) * r * 1.02, h - 0.1, sin(a) * r * 1.02), Vector3(cos(a) * r * 1.16, h - 0.5 - 0.2 * (i % 3), sin(a) * r * 1.16)], [0.2, 0.05], 6)
		var leaves := MeshKit.new()
		var rr := RandomNumberGenerator.new()
		rr.seed = seed_i
		for i in 15:  # matas que asoman por el borde
			var a := i * 2.4
			AdventureLook.tuft(leaves, Vector3(cos(a) * r * 1.0, h - 0.08, sin(a) * r * 0.97), Vector3.ONE * rr.randf_range(0.22, 0.42), Color("6fae44").lightened(0.12 * rr.randf()), rr, 6, Vector3(0, h - 1.0, 0), 0.4)
		return leaves.commit(AdventureLook.leaf(), k.commit(AdventureModels.living())))

static func bouncer() -> Mesh:
	return AdventureModels._once("bouncer", func():
		var k := MeshKit.new()
		k.paint(Color("f4e6d0"), 0.7).lathe([Vector2(0.6, -0.3), Vector2(0.42, 0.2), Vector2(0.5, 0.55)], 14)
		k.paint(Color("ff4f6d"), 0.35, 0.0, 0.18).lathe([Vector2(0.6, 0.42), Vector2(1.35, 0.4), Vector2(1.45, 0.52), Vector2(1.2, 0.78), Vector2(0.7, 0.95), Vector2(0, 1.0)], 26)
		k.paint(Color("fff3d8"), 0.5, 0.0, 0.35)
		for i in 9:
			var a := i * 2.4
			var r := 0.35 + 0.09 * i
			k.ball(Vector3(cos(a) * r, 1.0 - r * r * 0.27, sin(a) * r), Vector3(0.16, 0.06, 0.16), 8, 5)
		return k.commit(AdventureModels.living()))

## Árboles: 0-2 del prado (copa redonda, uno en flor), 3-5 gigantes del bosque.
static func tree(v: int) -> Mesh:
	return AdventureModels._once("tree%d" % v, func():
		var r := RandomNumberGenerator.new()
		r.seed = 40 + v
		var k := MeshKit.new()
		var big := v >= 3
		var tall := 19.0 if big else 5.2
		var fat := 1.15 if big else 0.42
		var trunk := []
		var fats := []
		for i in 8:
			var t := i / 7.0
			trunk.append(Vector3(sin(t * 4.0 + v) * 0.5 * t, -0.8 + (tall + 0.8) * t, cos(t * 3.0 + v) * 0.5 * t))
			fats.append(fat * (1.75 if i == 0 else 1.0) * lerpf(1.0, 0.42, t))
		k.paint(Color("6b4a3c") if not big else Color("5c4650"), 0.95).tube(trunk, fats, 18)
		if big:
			for i in 7:
				var a := TAU * i / 7.0 + r.randf() * 0.5
				var d := Vector3(cos(a), 0, sin(a))
				k.tube([d * 0.8 + Vector3(0, 1.8, 0), d * 1.6 + Vector3(0, 0.5, 0), d * r.randf_range(2.4, 3.2) + Vector3(0, -0.4, 0)], [0.5, 0.38, 0.08], 7)
			for i in 6:  # hongos que brillan en el tronco
				var a := r.randf_range(0.2, 2.9)
				var y := r.randf_range(1.2, 7.0)
				k.paint(BosqueWorld.TONES[(v + i) % 4], 0.4, 0.0, 0.6).lathe_at(Vector3(cos(a) * 1.0, y, sin(a) * 1.0), Vector3.UP, [Vector2(0.45, 0), Vector2(0.4, 0.12), Vector2(0, 0.22)], 9)
		var leaves := MeshKit.new()
		var leaf: Color = [Color("6fb53c"), Color("ff8fc4"), Color("b4c83c"), Color("2f8f5a"), Color("3aa07c"), Color("5a9a3c")][v]
		k.blink = Vector2(0, 1.0 if not big else 0.35)
		var puffs := 26 if big else 17
		var wide := 6.4 if big else 2.5
		var heart: Vector3 = trunk[7] + Vector3(0, -wide * 0.35, 0)
		for i in puffs:
			var a := i * 2.4
			var t := float(i) / (puffs - 1)
			var rad := wide * sqrt(t) * (1.0 - 0.35 * t) if i > 0 else 0.0
			var c: Vector3 = trunk[7] + Vector3(cos(a) * rad, (0.9 - 1.7 * t) * wide * 0.45 + r.randf_range(-0.3, 0.3), sin(a) * rad)
			var s := wide * r.randf_range(0.34, 0.5)
			AdventureLook.tuft(leaves, c, Vector3(s, s * 0.76, s), leaf.lightened(0.16 * (1.0 - t)).darkened(0.14 * r.randf()), r, 20 if big else 15, heart, 1.0 if not big else 0.4)
			if i % 3 == 0:  # rama que llega hasta la mata
				k.paint(Color("6b4a3c") if not big else Color("5c4650"), 0.95).tube([trunk[5], (trunk[5] as Vector3).lerp(c, 0.55) + Vector3(0, -0.2, 0), c], [fat * 0.34, fat * 0.2, fat * 0.06], 6)
		if big:
			for i in 7:
				var a := i * 0.9
				var p: Vector3 = trunk[7] + Vector3(cos(a) * wide * 0.7, -2.6, sin(a) * wide * 0.7)
				var len := r.randf_range(3.0, 7.0)
				k.paint(leaf.darkened(0.25), 0.9).tube([p, p + Vector3.DOWN * len], 0.05, 4)
				k.paint(Color("ffe08a"), 0.3, 0.0, 1.0).ball(p + Vector3.DOWN * len, Vector3(0.16, 0.22, 0.16), 7, 5)
		k.blink = Vector2.ZERO
		return leaves.commit(AdventureLook.leaf(), k.commit(AdventureModels.living())))

static func bush(v: int) -> Mesh:
	return AdventureModels._once("bush%d" % v, func():
		var r := RandomNumberGenerator.new()
		r.seed = 90 + v
		var k := MeshKit.new()
		var leaves := MeshKit.new()
		for i in 7:
			var a := i * 2.4
			var p := Vector3(cos(a) * 0.12 * i, 0.35 + 0.35 * r.randf(), sin(a) * 0.12 * i)
			AdventureLook.tuft(leaves, p, Vector3(0.6, 0.5, 0.6), [Color("4f9f3c"), Color("3f8f5f"), Color("8aa83a")][v].lightened(0.12 * r.randf()), r, 9, Vector3.ZERO, 0.6)
			for q in 4:
				var d := Vector3(r.randfn(), absf(r.randfn()) + 0.3, r.randfn()).normalized()
				k.paint([Color("ff7fb0"), Color("fff2f6"), Color("ffd04a")][v], 0.6, 0.0, 0.25).ball(p + d * 0.66, Vector3.ONE * 0.085, 6, 4)
		return leaves.commit(AdventureLook.leaf(), k.commit(AdventureModels.living())))

static func gem(v: int) -> Mesh:
	var tones: Array = BosqueWorld.TONES
	return CrystalKit.cluster(v, [tones[v % 4], tones[v % 4], tones[(v + 1) % 4]], 0.95, 3.0, 8)

## Isla flotante con cascada.
static func island(v: int) -> Mesh:
	return AdventureModels._once("island%d" % v, func():
		var r := RandomNumberGenerator.new()
		r.seed = 300 + v
		var k := MeshKit.new()
		var w := r.randf_range(9.0, 14.0)
		k.paint(Color("8a8698"), 0.95).lathe([Vector2(0, -w * 1.0), Vector2(w * 0.2, -w * 0.8), Vector2(w * 0.42, -w * 0.5), Vector2(w * 0.8, -w * 0.18), Vector2(w * 0.98, -0.4)], 20, Vector2(1.0, 0.8))
		for i in 15:  # colgajos de roca que se afinan hacia abajo
			var a := i * 2.4
			var t := sqrt((i + 0.5) / 15.0)
			var deep := w * lerpf(0.62, 0.20, t) * r.randf_range(0.85, 1.2)
			AdventureLook.rock(k, Vector3(cos(a) * w * 0.78 * t, -deep * 0.85 - 0.6, sin(a) * w * 0.62 * t), Vector3(w * 0.24, deep, w * 0.22), Color("9490a4").darkened(0.12 * r.randf()), 0.25, 12, 10, 0.8)
		var leaves := MeshKit.new()
		k.paint(Color("7cc04a"), 0.95).lathe([Vector2(w * 1.02, -0.7), Vector2(w * 1.05, -0.1), Vector2(w * 0.8, 0.35), Vector2(0, 0.7)], 26, Vector2(1.0, 0.8))
		for i in 7:
			var a := i * 2.4
			var p := Vector3(cos(a) * w * 0.6, 0.4, sin(a) * w * 0.48)
			var s := r.randf_range(1.6, 2.8)
			k.paint(Color("6b4a3c"), 0.95).tube([p, p + Vector3(0, s * 1.4, 0)], [0.3, 0.16], 6)
			var leaf: Color = [Color("6fbf3f"), Color("ff9ac9"), Color("ffc05a"), Color("4fae7c")][(v + i) % 4]
			for q in 5:
				AdventureLook.tuft(leaves, p + Vector3(cos(q * 1.6) * s * 0.45, s * (1.5 + 0.12 * q), sin(q * 1.6) * s * 0.45), Vector3(s * 0.62, s * 0.5, s * 0.62), leaf.lightened(0.05 * q), r, 9, p + Vector3(0, s, 0))
		var fall := MeshKit.new()
		for sheet in 2:  # dos telones: uno ancho y otro delante, más angosto
			var half := w * (0.17 - 0.06 * sheet)
			var from := fall.v.size()
			for i in 13:
				var t := i / 12.0
				var z := w * (0.78 + 0.05 * sheet) + 1.3 * sqrt(t)
				for sg in [-1.0, 1.0]:
					fall.vert(Vector3(sg * half * (1.0 + 0.35 * t), 0.45 - w * 2.1 * t * t - 0.5 * t, z), Vector3(0, 0.3, 1).normalized(), Vector2(0.5 + 0.5 * sg, t))
			for i in 12:
				var o := from + i * 2
				fall.idx.append_array([o, o + 1, o + 2, o + 1, o + 3, o + 2])
		return fall.commit(AdventureLook.waterfall(), leaves.commit(AdventureLook.leaf(), k.commit(AdventureModels.living()))))

func _solids() -> void:
	var i := 0
	for q in ValleyMap.solids():
		var at := _at(q[0])
		match q[3]:
			"rock": _put(boulder(q[1], q[2], i % 3), Transform3D(_turn(i), at))
			"bounce": _put(bouncer(), Transform3D(_turn(i), at))
			"trunk":
				_put(tree(3 + i % 3), Transform3D(_turn(i * 1.3, 0.9 + 0.12 * (i % 4)), at), self, 170.0)
		i += 1

func _nature() -> void:
	for i in 230:  # árboles y arbustos fuera del camino
		var p := Vector2(_rng.randf_range(-60, 402), _rng.randf_range(-62, 25))
		var edge := p.y < -26.5
		if ValleyMap.height(p.x, p.y) < 0.9 or absf(p.y - ValleyMap.path_z(p.x)) < 5.5 or _busy(p, 5.5) or (p.x > 84 and p.x < 204 and p.y > -24):
			continue
		if not edge and i % 3 == 0 and p.y < 12.0:
			_put(tree(_rng.randi() % 3), Transform3D(_turn(_rng.randf() * TAU, _rng.randf_range(0.8, 1.2)), _at(p, -0.1)), self, 190.0)
		elif edge:
			_put(tree(_rng.randi() % 3 if p.x < 80.0 or p.x > 205.0 else 3 + _rng.randi() % 3), Transform3D(_turn(_rng.randf() * TAU, _rng.randf_range(0.9, 1.5)), _at(p, -0.2)), self, 260.0)
		else:
			_put(bush(_rng.randi() % 3), Transform3D(_turn(_rng.randf() * TAU, _rng.randf_range(0.7, 1.3)), _at(p, -0.1)), self, 110.0)
	for i in 34:  # hongos y cristales que alumbran el bosque
		var p := Vector2(_rng.randf_range(88, 196), _rng.randf_range(-26, 22))
		if _busy(p, 4.0) or absf(p.y - ValleyMap.path_z(p.x)) < 4.5:
			continue
		if i % 3 == 0:
			_put(gem(i % 4), Transform3D(_turn(i, 0.7), _at(p)), self, 120.0)
			CrystalKit.pool(self, _at(p), 2.4, BosqueWorld.TONES[i % 4], 0.7)
		else:
			_put(BosqueWorld.mushroom(i % 4), Transform3D(_turn(i, _rng.randf_range(0.6, 1.3)), _at(p, -0.1)), self, 120.0)
		if i % 3 != 2:
			_glow(_at(p, 1.8), BosqueWorld.TONES[i % 4], 3.2, 8.0)
	for i in 26:  # plantas y cristales del fondo de la laguna
		var p := ValleyMap.LAKE + Vector2.from_angle(_rng.randf() * TAU) * Vector2(34, 17) * sqrt(_rng.randf())
		if i % 2 == 0:
			_put(gem(i % 4), Transform3D(_turn(i, _rng.randf_range(0.5, 1.0)), _at(p)), self, 120.0)
			if i % 4 == 0:
				_glow(_at(p, 1.5), BosqueWorld.TONES[i % 4], 3.0, 8.0)
				CrystalKit.pool(self, _at(p), 2.6, BosqueWorld.TONES[i % 4], 0.7)
		else:
			_put(weed(), Transform3D(_turn(i, _rng.randf_range(0.8, 1.4)), _at(p)), self, 100.0)
	for i in 22:  # camalotes
		var a := i * 2.4
		var p := ValleyMap.LAKE + Vector2(cos(a) * 41.0, sin(a) * 20.5) * _rng.randf_range(0.82, 0.97)
		if absf(p.y - 5.0) > 7.0:
			_put(lily(i % 3), Transform3D(_turn(a, _rng.randf_range(0.7, 1.4)), Vector3(p.x, 0.05, p.y)), self, 110.0)
	for i in 9:  # islas flotantes a lo lejos
		_put(island(i % 4), Transform3D(_turn(i * 1.7, _rng.randf_range(1.0, 2.2)), Vector3(-30 + i * 58, _rng.randf_range(52, 84), _rng.randf_range(-190, -120))))

func _busy(p: Vector2, r: float) -> bool:
	for q in ValleyMap.near(p.x):
		if p.distance_to(q[0]) < r:
			return true
	for q in ValleyMap.LIGHTS + ValleyMap.LANTERNS + ValleyMap.FRUITS + [ValleyMap.FIRE, ValleyMap.START, ValleyMap.NEST, ValleyMap.DOCK, ValleyMap.LANDING]:
		if p.distance_to(q) < r:
			return true
	return absf(p.x - ValleyMap.GATES[0]) < 4.0 or absf(p.x - ValleyMap.GATES[1]) < 4.0 or absf(p.x - ValleyMap.GATES[2]) < 4.0 or p.distance_to(Vector2(177, -7)) < 15.0 or p.distance_to(ValleyMap.NEST) < 14.0

func _glow(at: Vector3, c: Color, energy: float, r: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = energy
	l.omni_range = r
	l.position = at
	l.distance_fade_enabled = true
	l.distance_fade_begin = 60.0
	l.distance_fade_length = 20.0
	add_child(l)
	return l

static func weed() -> Mesh:
	return AdventureModels._once("weed", func():
		var k := MeshKit.new()
		for i in 7:
			var a := i * 0.9
			var p := Vector3(cos(a) * 0.5, -0.2, sin(a) * 0.5)
			k.blink = Vector2(0, 1.6)
			k.paint([Color("3fae7a"), Color("c65fae"), Color("6fbf5a")][i % 3], 0.7, 0.0, 0.12).tube([p, p + Vector3(0.2, 1.0, 0), p + Vector3(-0.15, 2.0, 0.1), p + Vector3(0.1, 2.9, 0)], [0.09, 0.12, 0.1, 0.0], 5)
		return k.commit(AdventureModels.living()))

static func lily(v: int) -> Mesh:
	return AdventureModels._once("lily%d" % v, func():
		var k := MeshKit.new()
		k.paint(Color("3f9a4c"), 0.5).lathe([Vector2(1.0, -0.03), Vector2(1.05, 0.06), Vector2(0.95, 0.03), Vector2(0, 0.02)], 22)
		if v != 1:
			for ring in 2:
				for i in 7:
					var a := TAU * i / 7.0 + ring * 0.4
					k.paint([Color("ff9ad0"), Color.WHITE, Color("fff0a8")][v].lightened(0.2 * ring), 0.5, 0.0, 0.25).lathe_at(Vector3(0, 0.08, 0), Vector3(cos(a), 0.7 + ring, sin(a)), [Vector2(0.08, 0), Vector2(0.14, 0.26), Vector2(0, 0.52)], 6)
		return k.commit(AdventureModels.living()))

func _undergrowth() -> void:
	var mat := _shade("grass")
	var kinds := []
	for q in 5:
		var k := MeshKit.new()
		var r := RandomNumberGenerator.new()
		r.seed = q
		var many := 13 if q < 3 else 7
		for i in many:
			var a := TAU * i / many + r.randf()
			var d := Vector3(cos(a), 0, sin(a))
			var root := d * (0.05 + 0.30 * sqrt(r.randf()))
			var s := Vector3(-d.z, 0, d.x) * 0.030
			var tall := r.randf_range(0.26, 0.60) * (1.0 if q < 3 else 1.25)
			var bend := d * r.randf_range(0.1, 0.32)
			k.paint([Color("7fbf4a"), Color("5fae4a"), Color("a0c850"), Color("6fb050"), Color("6fb050")][q])
			var o := k.vert(root - s, Vector3.UP, Vector2(0, 0))
			k.vert(root + s, Vector3.UP, Vector2(1, 0))
			k.vert(root + bend * 0.4 + s * 0.8 + Vector3.UP * tall * 0.6, Vector3.UP, Vector2(1, 0.6))
			k.vert(root + bend * 0.4 - s * 0.8 + Vector3.UP * tall * 0.6, Vector3.UP, Vector2(0, 0.6))
			k.vert(root + bend + Vector3.UP * tall, Vector3.UP, Vector2(0.5, 1))
			k.idx.append_array([o, o + 1, o + 2, o, o + 2, o + 3, o + 3, o + 2, o + 4])
			if q >= 3 and i % 2 == 0:
				k.paint([Color("ff6fae"), Color("ff9a5a"), Color("ffd04a")][i % 3] if q == 3 else [Color("8a6fff"), Color("4fb4ff"), Color("f4e6ff")][i % 3], 0.5, 0.0, 0.3)
				var f := k.v.size()
				var top := root + bend + Vector3.UP * (tall + 0.01)
				var tint := k.color
				for petal in 5:  # pétalos apenas caídos y un botón claro
					var b := TAU * petal / 5.0 + i
					var out := Vector3(cos(b), 0, sin(b))
					var side := Vector3(-out.z, 0, out.x) * 0.045
					k.color = tint.darkened(0.12 * (petal % 2))
					var p0 := k.vert(top, Vector3.UP)
					k.vert(top + out * 0.075 + side + Vector3.UP * 0.02, Vector3.UP)
					k.vert(top + out * 0.135 - Vector3.UP * 0.015, Vector3.UP)
					k.vert(top + out * 0.075 - side + Vector3.UP * 0.02, Vector3.UP)
					k.idx.append_array([p0, p0 + 1, p0 + 2, p0, p0 + 2, p0 + 3])
				k.color = Color("ffe9a0")
				k.ball(top + Vector3.UP * 0.015, Vector3(0.032, 0.025, 0.032), 5, 3)
				for j in range(f, k.v.size()):
					k.uv[j] = Vector2(0, 1)
		kinds.append(k.commit(mat))
	var tiles := {}
	for i in 125000:
		var px := _rng.randf_range(-40, 403)
		var pz := _rng.randf_range(-30, 27)
		if absf(pz - ValleyMap.path_z(px)) < 1.6 + _rng.randf() * 1.4:
			continue
		var y := ValleyMap.height(px, pz)
		if y < 0.75 or ValleyMap._n(px * 3.0, pz * 3.0) < -0.32:
			continue
		var kind := (3 + int(ValleyMap._n(px * 1.5, pz * 1.5) > 0.0)) if i % 11 == 0 else i % 3
		var key := Vector3i(int(floor(px / TILE)), int(floor(pz / TILE)), kind)
		if not tiles.has(key):
			tiles[key] = []
		tiles[key].append(Transform3D(_turn(_rng.randf() * TAU, _rng.randf_range(0.8, 1.5)), Vector3(px, y - 0.02, pz)))
	_scatter(kinds, tiles, 85.0)

## Matas repetidas: tiles[Vector3i(x, z, tipo)] = lista de Transform3D.
func _scatter(kinds: Array, tiles: Dictionary, far: float) -> void:
	for key in tiles:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = kinds[key.z]
		mm.instance_count = tiles[key].size()
		var center := Vector3((key.x + 0.5) * TILE, 0, (key.y + 0.5) * TILE)
		for i in tiles[key].size():
			var t: Transform3D = tiles[key][i]
			t.origin -= center
			mm.set_instance_transform(i, t)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.position = center
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = far
		add_child(mi)
		_grass.append([mm, center])

# ---------------------------------------------------------------- lugares

static func thorns() -> Mesh:
	return AdventureModels._once("thorns", func():
		var r := RandomNumberGenerator.new()
		r.seed = 8
		var k := MeshKit.new()
		for i in 15:  # ramas que se cruzan de lado a lado
			var z0 := -5.4 + i * 0.77
			var path := []
			var fat := []
			for j in 9:
				var t := j / 8.0
				path.append(Vector3(sin(t * 6.0 + i) * 0.8, sin(t * PI) * r.randf_range(3.2, 5.2) - 0.4, z0 + (t - 0.5) * 5.0 * (1.0 if i % 2 == 0 else -1.0)))
				fat.append(0.16 + 0.24 * sin(t * PI))
			k.paint(Color("1c2150").lightened(0.07 * (i % 3)), 0.7).tube(path, fat, 7)
			for j in range(1, 8):
				for q in 2:
					k.paint(Color("7a5cc8"), 0.35, 0.0, 0.25).lathe_at(path[j], Vector3(r.randfn(), r.randfn(), r.randfn()), [Vector2(0.11, 0), Vector2(0, r.randf_range(0.5, 1.0))], 5)
		return k.commit(AdventureModels.mat()))

static func arch() -> Mesh:
	return AdventureModels._once("arch", func():
		var k := MeshKit.new()
		for sg in [-1.0, 1.0]:
			for i in 5:
				k.paint(Color("9298b0").darkened(0.05 * (i % 2)), 0.9).box(Vector3(0, 0.5 + i * 1.15, sg * (5.2 - 0.06 * i)), Vector3(1.7 - 0.08 * i, 1.1, 1.7 - 0.08 * i))
			k.paint(Color("8dfff0"), 0.2, 0.0, 0.8).ball(Vector3(0, 3.2, sg * 4.35), Vector3(0.3, 0.45, 0.12), 8, 6)
		for i in 9:
			var a := PI * i / 8.0
			k.paint(Color("9aa0b8").darkened(0.05 * (i % 2)), 0.9)
			k.xf = Transform3D(Basis(Vector3.RIGHT, a - PI * 0.5), Vector3(0, 6.0 + sin(a) * 2.6, -cos(a) * 5.0))
			k.box(Vector3.ZERO, Vector3(1.6, 1.2, 1.9))
		k.xf = Transform3D.IDENTITY
		k.paint(Color("74b04a"), 0.95)
		for i in 12:
			var a := PI * (i + 0.5) / 12.0
			k.ball(Vector3(0, 6.6 + sin(a) * 2.6, -cos(a) * 5.0), Vector3(0.9, 0.3, 0.8), 9, 6)
		return k.commit(AdventureModels.living()))

func _places() -> void:
	for g in ValleyMap.GATES:
		var z := ValleyMap.path_z(g)
		_put(arch(), Transform3D(Basis(), Vector3(g, ValleyMap.height(g, z) - 0.2, z)))
		var wall := Node3D.new()
		add_child(wall)
		_gates.append(wall)
		_gate_open.append(0.0)
		var a := -ValleyMap.HALF - 4.0
		while a < ValleyMap.HALF + 5.0:  # el muro cruza todo el valle
			_put(thorns(), Transform3D(_turn(0.0, 1.0), Vector3(g + sin(a) * 0.6, maxf(ValleyMap.height(g, a), -0.5) - 0.3, a)), wall)
			a += 8.5
	# fogata
	var k := MeshKit.new()
	for i in 9:
		var a := TAU * i / 9.0
		k.paint(Color("8a8fa6").darkened(0.1 * (i % 2)), 0.9).ball(Vector3(cos(a) * 1.35, 0.15, sin(a) * 1.35), Vector3(0.4, 0.32, 0.36), 9, 6)
	for i in 5:
		var a := TAU * i / 5.0
		k.paint(Color("6b4a38"), 0.9).tube([Vector3(cos(a) * 0.95, 0.1, sin(a) * 0.95), Vector3(-cos(a) * 0.15, 0.95, -sin(a) * 0.15)], 0.15, 7)
	_put(k.commit(AdventureModels.mat()), Transform3D(Basis(), _at(ValleyMap.FIRE)))
	_glow(_at(ValleyMap.FIRE, 1.6), Color("ff9a3c"), 7.0, 15.0)
	# el árbol de la canción
	_put(song_tree(), Transform3D(Basis(), _at(ValleyMap.TREE, -0.2)))
	# muelle
	k = MeshKit.new()
	for i in 9:
		k.paint(Color("8a6244").lightened(0.05 * (i % 3)), 0.8).box(Vector3(i * 0.62, 0.0, 0), Vector3(0.52, 0.12, 2.6))
	for x in [0.0, 5.0]:
		for z in [-1.25, 1.25]:
			k.paint(Color("6b4a34"), 0.9).tube([Vector3(x, -3.0, z), Vector3(x, 0.7, z)], 0.13, 7)
	_put(k.commit(AdventureModels.living()), Transform3D(Basis(), Vector3(210.5, 0.75, 4)))
	# nido de los dragones
	k = MeshKit.new()
	for i in 46:
		var a := i * 2.4
		var r := 5.4 + 0.5 * sin(i * 1.7)
		k.paint([Color("9a7048"), Color("7a5538"), Color("b08a58")][i % 3], 0.9).tube([Vector3(cos(a) * r, 0.15 + 0.018 * i, sin(a) * r), Vector3(cos(a + 0.45) * (r + 0.3), 0.5 + 0.018 * i, sin(a + 0.45) * (r + 0.3)), Vector3(cos(a + 0.9) * r, 0.25 + 0.018 * i, sin(a + 0.9) * r)], [0.12, 0.17, 0.08], 6)
	_put(k.commit(AdventureModels.living()), Transform3D(Basis(), _at(ValleyMap.NEST)))

static func song_tree() -> Mesh:
	return AdventureModels._once("songtree", func():
		var k := MeshKit.new()
		var leaves := MeshKit.new()
		var r := RandomNumberGenerator.new()
		r.seed = 17
		k.paint(Color("7a6478"), 0.95).tube([Vector3(0, -1, 0), Vector3(0.3, 2, 0), Vector3(-0.2, 5, 0.3), Vector3(0.3, 8, 0)], [2.6, 1.8, 1.5, 1.1], 26)
		for i in 8:
			var a := TAU * i / 8.0
			var d := Vector3(cos(a), 0, sin(a))
			k.tube([d * 1.6 + Vector3(0, 1.6, 0), d * 2.8 + Vector3(0, 0.6, 0), d * 4.6 + Vector3(0, -0.3, 0)], [0.8, 0.5, 0.1], 8)
			k.tube([Vector3(0, 7, 0), d * 3.0 + Vector3(0, 9.2, 0), d * 5.6 + Vector3(0, 10.0 + (i % 3), 0)], [0.8, 0.45, 0.15], 8)
		for sg in [-1.0, 1.0]:  # cara dormida
			k.paint(Color("3a2a40"), 0.8).tube([Vector3(sg * 1.05, 4.2, 1.72), Vector3(sg * 0.7, 3.95, 1.95), Vector3(sg * 0.35, 4.15, 1.9)], 0.09, 6)
		k.tube([Vector3(-0.45, 3.0, 1.9), Vector3(0, 2.75, 2.08), Vector3(0.45, 3.0, 1.95)], 0.1, 6)
		k.paint(Color("8d7488"), 0.95).ball(Vector3(0, 3.6, 1.95), Vector3(0.3, 0.42, 0.35), 10, 7)
		k.blink = Vector2(0, 0.6)
		for i in 44:
			var a := i * 2.4
			var t := i / 43.0
			var c := Vector3(cos(a) * 7.4 * sqrt(t), 13.4 - 4.6 * t + sin(i * 1.3) * 0.5, sin(a) * 6.2 * sqrt(t))
			AdventureLook.tuft(leaves, c, Vector3(1.9, 1.4, 1.9), [Color("ff86c2"), Color("ffa6d6"), Color("ee68ac")][i % 3], r, 20, Vector3(0, 7.5, 0), 0.5)
		k.blink = Vector2.ZERO
		return leaves.commit(AdventureLook.leaf(), k.commit(AdventureModels.living())))

func _arena() -> void:
	var c := Vector3(ValleyMap.ARENA.x, 30.0, ValleyMap.ARENA.y)
	var r := ValleyMap.ARENA_R
	var k := MeshKit.new()
	k.paint(Color("8a7f92"), 0.95).lathe([Vector2(0, -34), Vector2(4, -26), Vector2(9, -15), Vector2(r * 0.9, -5), Vector2(r + 1.6, -1.2), Vector2(r + 1.4, -0.1)], 26)
	for i in 20:
		var a := i * 2.4
		AdventureLook.rock(k, Vector3(cos(a) * 13.0, -7.0 - (i % 5) * 2.4, sin(a) * 13.0), Vector3(5, 7, 5), Color("9490a4").darkened(0.12 * (i % 3)), 0.25, 14, 12, 0.8)
	k.paint(Color("6fae48"), 0.95).lathe([Vector2(r + 1.7, -0.9), Vector2(r + 1.8, -0.2), Vector2(r + 0.8, 0.02), Vector2(r - 2.0, 0.03)], 48)
	k.paint(Color("4c4a62"), 0.85).lathe([Vector2(r - 1.9, 0.0), Vector2(r - 2.2, 0.02), Vector2(0, 0.02)], 48)
	_paving(k, r - 2.0)
	for q in [[r - 2.6, 0.09], [11.5, 0.09], [6.0, 0.09]]:  # anillos de runas
		k.paint(Color("8dfff0"), 0.3, 0.0, 0.5).tube(RaceProps.arc(Vector3(0, 0.03, 0), Vector3.RIGHT, Vector3.BACK, q[0], 0, TAU, 60), q[1], 5)
	for i in 14:
		var a := TAU * i / 14.0
		k.tube([Vector3(cos(a) * 6.3, 0.05, sin(a) * 6.3), Vector3(cos(a + 0.12) * 11.2, 0.05, sin(a + 0.12) * 11.2)], 0.06, 4)
		if sin(a) < 0.35:  # columnas rotas, sólo atrás
			var h := 3.0 + 2.4 * absf(sin(i * 1.9))
			k.paint(Color("9aa0b8"), 0.9).lathe_at(Vector3(cos(a) * (r + 0.2), 0, sin(a) * (r + 0.2)), Vector3(0.04 * sin(i), 1, 0), [Vector2(0.95, 0), Vector2(0.95, 0.4), Vector2(0.7, 0.5), Vector2(0.64, h), Vector2(0.9, h + 0.1), Vector2(0.9, h + 0.45), Vector2(0, h + 0.5)], 12)
			k.paint(Color("8dfff0"), 0.3, 0.0, 0.5)
	_put(k.commit(AdventureModels.living()), Transform3D(Basis(), c))
	for i in 11:
		var a := TAU * i / 11.0
		_put(island(i % 4), Transform3D(_turn(i, _rng.randf_range(0.7, 1.9)), c + Vector3(cos(a) * 95.0, _rng.randf_range(-26, 22), sin(a) * 95.0 - 30.0)))
	_prize(Color("7dffd8"), c + Vector3(0, 1.4, -2))

## Baldosas en ronda, cada una con su tono, su borde gastado y una altura apenas distinta.
func _paving(k: MeshKit, r: float) -> void:
	var edges := [0.0, 1.5, 3.7, 5.85, 6.2, 8.8, 11.3, 11.7, 14.2, r - 0.75, r]
	for i in edges.size() - 1:
		var a0: float = edges[i]
		var a1: float = edges[i + 1]
		var thin := a1 - a0 < 1.0  # guarda clara entre las rondas
		var many := maxi(6, int(TAU * a1 / (2.6 if not thin else 1.6)))
		for j in many:
			var tone := _rng.randf()
			var c := Color("7f86a8").lerp(Color("aaa4b8"), tone) if not thin else Color("c9b48a").darkened(0.18 * tone)
			var y := 0.045 + 0.012 * _rng.randf()
			var from := TAU * (j + 0.5 * (i % 2)) / many
			var wide := TAU / many
			var steps := 4
			k.paint(c, 0.62 + 0.18 * tone)
			for s in steps:
				var t0 := from + wide * s / steps + (0.035 / maxf(a0, 0.6) if s == 0 else 0.0)
				var t1 := from + wide * (s + 1) / steps - (0.035 / maxf(a0, 0.6) if s == steps - 1 else 0.0)
				var o := k.vert(Vector3(cos(t0) * (a0 + 0.05), y, sin(t0) * (a0 + 0.05)), Vector3.UP)
				k.vert(Vector3(cos(t1) * (a0 + 0.05), y, sin(t1) * (a0 + 0.05)), Vector3.UP)
				k.vert(Vector3(cos(t1) * (a1 - 0.05), y, sin(t1) * (a1 - 0.05)), Vector3.UP)
				k.vert(Vector3(cos(t0) * (a1 - 0.05), y, sin(t0) * (a1 - 0.05)), Vector3.UP)
				k.idx.append_array([o, o + 2, o + 1, o, o + 3, o + 2])

## El cristal que se recupera al ganar el capítulo.
func _prize(c: Color, at: Vector3) -> void:
	_crystal_at = at
	_crystal.mesh = AdventureModels.crystal(c)
	_crystal.position = at
	_crystal.scale = Vector3.ONE * 2.2
	_crystal.visible = false
	add_child(_crystal)
	CrystalKit.attach(self)
	_crystal_tone = c
	_crystal_pool = CrystalKit.pool(self, at - Vector3(0, 1.2, 0), 5.5, c, 0.0)
	_crystal_light = _glow(at + Vector3(0, 2.4, 1.4), c, 0.0, 15.0)
	for q in [_crystal_pool, _crystal_light]:
		q.visible = false

func show_crystal(t: float) -> void:
	_crystal.visible = t > 0.0
	_crystal.rotation.y = t * 1.4
	_crystal.position.y = _crystal_at.y + 2.2 * smoothstep(0.0, 3.0, t) + 0.18 * sin(t * 1.6)
	if _crystal_pool == null:
		return
	_crystal_pool.visible = t > 0.0
	_crystal_light.visible = t > 0.0
	if t <= 0.0:
		return
	CrystalKit.tune(self)
	# nace apagado, se enciende de la raíz a la punta y larga una ola que prende los del paisaje
	var full := smoothstep(0.3, 2.4, t)
	var pop := exp(-pow((t - 2.4) * 2.2, 2.0))
	_crystal.scale = Vector3.ONE * 2.2 * (smoothstep(-0.2, 0.7, t) * (1.0 + 0.10 * exp(-t * 1.5) * sin(t * 9.0)) + 0.10 * pop)
	CrystalKit.react(_crystal, 0.35 * full, full, pop * 1.2)
	_crystal_pool.emission_energy = 1.3 * full + pop * 1.5
	_crystal_light.light_energy = 6.0 * full + pop * 8.0
	CrystalKit.ripple(_crystal_at, (t - 2.3) * 20.0 if t > 2.3 and t < 7.0 else -1.0, _crystal_tone)

# ---------------------------------------------------------------- el cielo del vuelo

## z del mundo para una distancia recorrida.
static func fly_z(d: float) -> float:
	return FLIGHT.z - d

func _flight() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var total := AdventureSim.FLY_LENGTH
	var d := -120.0
	while d < total + 700.0:  # islas a los costados y abajo; cambian según el tramo
		var t := d / total
		for sg in [-1.0, 1.0]:
			var x: float = sg * r.randf_range(38, 130)
			var y := r.randf_range(-34, 26)
			var s := r.randf_range(0.8, 2.6)
			if t > 0.31 and t < 0.68:  # cañón de cristal
				_put(spire(r.randi() % 4), Transform3D(_turn(r.randf() * TAU, r.randf_range(1.2, 2.4)), FLIGHT + Vector3(sg * r.randf_range(40, 66), -46, -d)), self, 650.0)
				_put(spire(r.randi() % 4), Transform3D(_turn(r.randf() * TAU, r.randf_range(2.0, 3.6)), FLIGHT + Vector3(sg * r.randf_range(70, 150), -60, -d - 20)), self, 650.0)
			elif t < 0.72 or t > 0.95:
				_put(island(r.randi() % 4), Transform3D(_turn(r.randf() * TAU, s), FLIGHT + Vector3(x, y, -d)), self, 650.0)
		d += 46.0 if d / total > 0.31 and d / total < 0.68 else 74.0
	var mat := _shade("cloudsea")
	var p := PlaneMesh.new()
	p.size = Vector2(1500, 1500)
	p.subdivide_width = 90
	p.subdivide_depth = 90
	_clouds.mesh = p
	_clouds.material_override = mat
	_clouds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_clouds.visible = false
	add_child(_clouds)
	var roof := PlaneMesh.new()
	roof.size = Vector2(9000, 9000)
	_volume.mesh = roof
	_volume.material_override = AdventureLook.shader("cloudvol", {"puff_tex": AdventureLook.puffs(), "sun_dir": sun.global_basis.z if sun.is_inside_tree() else Vector3(-0.5, 0.72, 0.42).normalized()})
	_volume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_volume.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_volume.visible = false
	add_child(_volume)

static func spire(v: int) -> Mesh:
	var tones := [Color("7fa8ff"), Color("d08aff"), Color("7fe8ff"), Color("ff9ad8")]
	return CrystalKit.cluster(10 + v, [tones[v % 4], tones[(v + 1) % 4], tones[v % 4]], 11.5, 44.0, 7)

# ---------------------------------------------------------------- cada cuadro

## bloom_to: hasta dónde (x) volvió el color. focus: distancia de la cámara al grupo.
func update(dt: float, cam: Vector3, focus: float) -> void:
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("bloom_x", bloom)
		m.set_shader_parameter("moonlit", moonlit)
		m.set_shader_parameter("breeze", breeze)
		m.set_shader_parameter("gale", gale)
	CrystalKit.tune(self)
	_thin_grass(cam)
	_living.set_shader_parameter("focus_depth", focus)
	_leaf.set_shader_parameter("focus_depth", focus)
	for i in _gates.size():
		var g: Node3D = _gates[i]
		if _gate_open[i] > 0.0 and g.visible:
			_gate_open[i] += dt * 0.45
			g.scale = Vector3(1, maxf(0.01, 1.0 - smoothstep(1.0, 2.0, _gate_open[i])), 1)
			g.visible = _gate_open[i] < 2.0
	if _volume.visible:
		_volume.position = Vector3(FLIGHT.x, FLIGHT.y - 18.0, cam.z) if cam.x > 2500.0 else Vector3(ValleyMap.ARENA.x, 8.0, 0.0)
	if _clouds.visible:
		_clouds.position = Vector3(FLIGHT.x, FLIGHT.y - 46.0, cam.z - 500.0) if cam.x > 2500.0 else Vector3(ValleyMap.ARENA.x, -24.0, -400.0)

## El pasto se aparta donde hay alguien y vuelve solo.
func trample(heroes: Array) -> void:
	var feet := PackedVector4Array()
	for i in 8:
		feet.append(Vector4(heroes[i].p.x, heroes[i].p.z, heroes[i].p.y, 1.0) if i < heroes.size() and heroes[i].bubble <= 0.0 else Vector4.ZERO)
	for m: ShaderMaterial in _lawns:
		m.set_shader_parameter("feet", feet)

## Lejos hacen falta menos matas: no se nota y alcanza para que cerca sea tupido.
func _thin_grass(cam: Vector3) -> void:
	for q in _grass:
		var d := Vector2(q[1].x - cam.x, q[1].z - cam.z).length()
		var n := int(q[0].instance_count * DENSE[_level] * lerpf(1.0, 0.35, smoothstep(34.0, 72.0, d)))
		if q[0].visible_instance_count != n:
			q[0].visible_instance_count = n

func open_gate(i: int, now := false) -> void:
	_gate_open[i] = 2.0 if now else maxf(_gate_open[i], 1.0)
	if now:
		_gates[i].visible = false

## Ambiente de cada lugar: "valley", "forest", "sky", "storm" o "arena". k = 0..1, mezcla suave.
func mood(name: String, k: float) -> void:
	var m: Array = {
		"valley": [Color("8fa4d8"), 0.0016, 0.0014, 2.0, Color("ffd09a"), 0.42],
		"forest": [Color("2f6a8a"), 0.0042, 0.0070, 1.9, Color("ffd9a0"), 0.55],
		"sky": [Color("a99cd8"), 0.0010, 0.0, 1.75, Color("ffc98c"), 0.38],
		"storm": [Color("5a5480"), 0.0042, 0.0, 0.55, Color("a8a0ff"), 0.62],
		"arena": [Color("9c94d0"), 0.0014, 0.0012, 1.75, Color("ffc98c"), 0.38],
	}[name]
	env.fog_light_color = env.fog_light_color.lerp(m[0], k)
	env.fog_density = lerpf(env.fog_density, m[1], k)
	env.volumetric_fog_density = lerpf(env.volumetric_fog_density, m[2], k)
	sun.light_energy = lerpf(sun.light_energy, m[3], k)
	sun.light_color = sun.light_color.lerp(m[4], k)
	env.ambient_light_energy = lerpf(env.ambient_light_energy, m[5], k)
	var high := name in ["sky", "storm", "arena"]
	_clouds.visible = high and not _ultra
	_volume.visible = high and _ultra
	if name != _place:
		_place = name
		env.sdfgi_enabled = _ultra and not high  # en el vuelo no hay suelo cerca donde rebote la luz
	env.background_energy_multiplier = lerpf(env.background_energy_multiplier, 0.4 if name == "storm" else 1.0, k)
	_storm = lerpf(_storm, 1.0 if name == "storm" else 0.0, k)
	_clouds.material_override.set_shader_parameter("dark", _storm)
	_volume.material_override.set_shader_parameter("dark", _storm)

## 3 ultra, 2 alta, 1 media, 0 baja. Ultra suma luz que rebota, reflejos en el agua, nubes con
## volumen y fondo desenfocado.
func set_quality(level: int) -> void:
	_ultra = level >= 3
	CrystalKit.set_quality(level)
	_place = ""  # `mood` reparte de nuevo lo que depende del lugar
	env.sdfgi_enabled = false
	env.sdfgi_cascades = 4
	env.sdfgi_min_cell_size = 0.25
	env.sdfgi_use_occlusion = true
	env.sdfgi_bounce_feedback = 0.45
	env.sdfgi_energy = 1.25
	env.volumetric_fog_enabled = level >= 2
	env.ssao_enabled = level >= 1
	env.ssil_enabled = _ultra
	env.ssil_intensity = 0.8
	_lake.set_shader_parameter("ultra", 1.0 if _ultra else 0.0)
	_eye.dof_blur_far_enabled = _ultra
	sun.shadow_enabled = level >= 1
	_level = level

## Qué tan lejos queda nítido: el grupo siempre, el horizonte apenas suave.
func set_focus(distance: float) -> void:
	_eye.dof_blur_far_distance = distance + 26.0
	_eye.dof_blur_far_transition = 60.0
	_eye.dof_blur_amount = 0.06
