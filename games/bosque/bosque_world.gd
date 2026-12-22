## El bosque: suelo, árboles gigantes, hongos que brillan, pasto y la luz que protege.
## El corredor por donde viaja la luz es plano; los árboles altos van sólo del lado de atrás
## (z menor) para que nunca tapen a los personajes.
class_name BosqueWorld
extends Node3D

const TONES := [Color("38d6ff"), Color("ff5fd2"), Color("6dffa8"), Color("b07bff")]
const TILE := 24.0

var env := Environment.new()
var sun := DirectionalLight3D.new()
var lamp := SpotLight3D.new()
var route := PackedVector2Array()
var grass: Array = []
var _veil := MeshInstance3D.new()
var _mats: Array = []  # los que necesitan saber dónde está la luz
var _noise := FastNoiseLite.new()
var _rng := RandomNumberGenerator.new()

func build(p_route: PackedVector2Array) -> void:
	route = p_route
	_rng.seed = 12
	_noise.seed = 5
	_noise.frequency = 0.03
	_sky()
	_ground()
	_forest()
	_undergrowth()
	_lights()

## Distancia al recorrido (con signo: positiva del lado de la cámara).
func side_of(x: float, z: float) -> float:
	var best := 1e9
	var dz := 0.0
	var from := clampi(int(x) - 40, 0, route.size() - 1)
	for i in range(from, mini(from + 90, route.size()), 3):
		var d := Vector2(x, z).distance_squared_to(route[i])
		if d < best:
			best = d
			dz = z - route[i].y
	return sqrt(best) * (1.0 if dz >= 0.0 else -1.0)

func height(x: float, z: float, s: float) -> float:
	var d := absf(s)
	var hill := smoothstep(19.0, 44.0, d) * (6.0 + 5.0 * _noise.get_noise_2d(x, z))
	return hill * (1.0 if s < 0.0 else 0.35)

func _shader(file: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(BosqueModels.DIR + file + ".gdshader")
	m.set_shader_parameter("noise_tex", RaceLook.noise())
	return m

func _sky() -> void:
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("0a1030")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("5a78d8")
	env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.15
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_bloom = 0.03
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.fog_enabled = true
	env.fog_light_color = Color("16224f")
	env.fog_density = 0.008
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.014
	env.volumetric_fog_albedo = Color("8fa8e8")
	env.volumetric_fog_length = 70.0
	env.volumetric_fog_ambient_inject = 0.15
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 2.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.15
	env.adjustment_contrast = 1.05
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun.light_color = Color("8fb4ff")  # luna
	sun.light_energy = 0.55
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	sun.light_volumetric_fog_energy = 0.7
	sun.rotation = Vector3(-1.0, 0.7, 0)
	add_child(sun)

func _ground() -> void:
	var mat := _shader("moss")
	mat.set_shader_parameter("nrm_tex", RaceLook.normals())
	_mats.append(mat)
	const STEP := 2.0
	const X0 := -56.0
	const Z0 := -62.0
	var nx := int((route[-1].x + 56.0 - X0) / STEP)
	var nz := 54
	var k := MeshKit.new()
	for iz in nz + 1:
		for ix in nx + 1:
			var x := X0 + ix * STEP
			var z := Z0 + iz * STEP
			var s := side_of(x, z)
			k.color = Color(smoothstep(5.0, 1.0, absf(s)), 0, 0)
			k.vert(Vector3(x, height(x, z, s), z), Vector3.UP)
	for iz in nz + 1:
		for ix in nx + 1:
			var i := ix + iz * (nx + 1)
			var a := k.v[i - 1 if ix > 0 else i]
			var b := k.v[i + 1 if ix < nx else i]
			var c := k.v[i - nx - 1 if iz > 0 else i]
			var d := k.v[i + nx + 1 if iz < nz else i]
			k.n[i] = (d - c).cross(b - a).normalized()
	for iz in nz:
		for ix in nx:
			var i := ix + iz * (nx + 1)
			k.tri(i, i + 1, i + nx + 1)
			k.tri(i + 1, i + nx + 2, i + nx + 1)
	_put(k.commit(mat), Transform3D())

func _put(m: Mesh, t: Transform3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.transform = t
	add_child(mi)
	return mi

## Árbol viejo: tronco retorcido con raíces, copa en capas y hongos en el tronco.
static func tree(variant: int) -> Mesh:
	return BosqueModels._once("tree%d" % variant, func():
		var r := RandomNumberGenerator.new()
		r.seed = 70 + variant
		var k := MeshKit.new()
		var bark := Color("4a3a48").lerp(Color("5a4436"), r.randf())
		var lean := Vector3(r.randf_range(-1, 1), 0, r.randf_range(-0.6, 0.6))
		var trunk := []
		for i in 7:
			var t := i / 6.0
			trunk.append(Vector3(0, -0.6 + 11.0 * t, 0) + lean * t * t * 1.6 + Vector3(sin(t * 5.0 + variant), 0, cos(t * 4.0)) * 0.5 * t)
		k.paint(bark, 0.95).tube(trunk, [1.5, 1.05, 0.9, 0.82, 0.7, 0.5, 0.2], 11)
		for i in 7:
			var a := TAU * i / 7.0 + r.randf() * 0.5
			var d := Vector3(cos(a), 0, sin(a))
			k.tube([d * 0.7 + Vector3(0, 1.5, 0), d * 1.6 + Vector3(0, 0.45, 0), d * 2.6 + Vector3(0, 0.1, 0), d * r.randf_range(3.2, 4.2) + Vector3(0, -0.3, 0)], [0.5, 0.4, 0.25, 0.08], 7)
		var leaf: Color = [Color("1f5a5c"), Color("3a3f86"), Color("5a2f78"), Color("1f6a48")][variant]
		for i in 15:
			var a := i * 2.4
			var t := i / 14.0
			var rad := 3.6 * (1.0 - t * 0.75) if i > 0 else 0.0
			var c: Vector3 = trunk[6] + Vector3(cos(a) * rad, -2.6 + t * 5.2, sin(a) * rad)
			k.paint(leaf.lightened(0.25 * t + 0.08 * r.randf()), 0.95)
			k.ball(c, Vector3(2.3, 1.45, 2.3) * r.randf_range(0.8, 1.15), 11, 7)
			if i % 2 == 0:  # lianas con farolitos
				var len := r.randf_range(1.5, 3.5)
				k.paint(leaf.darkened(0.3), 0.9).tube([c + Vector3.DOWN * 1.0, c + Vector3.DOWN * (1.0 + len)], 0.03, 4)
				k.blink = Vector2(r.randf(), 0.5)
				k.paint(TONES[(variant + i) % 4], 0.3, 0.0, 0.9).ball(c + Vector3.DOWN * (1.1 + len), Vector3(0.16, 0.24, 0.16), 7, 5)
				k.blink = Vector2.ZERO
		for i in 5:
			var a := 1.0 + r.randf_range(-1.1, 1.1)
			var y := r.randf_range(1.8, 6.5)
			var p: Vector3 = trunk[int(y / 11.0 * 6.0)] + Vector3(cos(a), 0, sin(a)) * 0.95
			k.paint(TONES[(variant + 1) % 4], 0.4, 0.0, 0.35).lathe_at(Vector3(p.x, y, p.z), Vector3.UP, [Vector2(0.5, 0), Vector2(0.45, 0.12), Vector2(0, 0.24)], 9)
		return k.commit(BosqueModels.mat()))

static func mushroom(tone: int) -> Mesh:
	return BosqueModels._once("mush%d" % tone, func():
		var k := MeshKit.new()
		var c: Color = TONES[tone]
		for q in [[0.0, 0.0, 1.0], [0.75, 0.35, 0.5], [-0.6, 0.5, 0.38]]:
			k.xf = Transform3D(Basis(Vector3(0.3, 0, 1).normalized(), -q[0] * 0.2).scaled(Vector3.ONE * q[2]), Vector3(q[0], 0, q[1]))
			k.paint(Color("d8d2ee"), 0.7, 0.0, 0.06).lathe([Vector2(0.34, -0.2), Vector2(0.22, 0.4), Vector2(0.17, 1.3), Vector2(0.24, 1.9)], 11)
			k.paint(c.lerp(Color.WHITE, 0.4), 0.5, 0.0, 0.75).lathe([Vector2(0.2, 1.75), Vector2(1.06, 1.68)], 18)
			k.paint(c.darkened(0.25), 0.3, 0.0, 0.16).lathe([Vector2(1.08, 1.66), Vector2(1.12, 1.76), Vector2(0.92, 2.1), Vector2(0.5, 2.38), Vector2(0, 2.48)], 20)
			for i in 9:
				var a := i * 2.4
				var r := 0.25 + 0.075 * i
				k.paint(c.lerp(Color.WHITE, 0.6), 0.4, 0.0, 0.8).ball(Vector3(cos(a) * r, 2.46 - r * r * 0.68, sin(a) * r), Vector3(0.1, 0.05, 0.1), 7, 4)
		return k.commit(BosqueModels.mat(0.6)))

## Piedra con una runa que brilla.
static func rune(tone: int) -> Mesh:
	return BosqueModels._once("rune%d" % tone, func():
		var k := MeshKit.new()
		k.paint(Color("59607a"), 0.9).loft([[-0.35, 0.75, -0.3, 2.3, 3.0], [0.0, 0.95, -0.3, 2.7, 3.4], [0.35, 0.75, -0.3, 2.3, 3.0]], 14)
		k.paint(TONES[tone], 0.3, 0.0, 1.0)
		k.tube(RaceProps.arc(Vector3(0, 1.45, 0.36), Vector3.RIGHT, Vector3.UP, 0.42, 0, TAU, 18), 0.055, 5)
		k.tube([Vector3(0, 0.7, 0.36), Vector3(0, 2.2, 0.36)], 0.05, 5)
		k.tube([Vector3(-0.35, 1.1 + 0.1 * tone, 0.36), Vector3(0.35, 1.8 - 0.1 * tone, 0.36)], 0.05, 5)
		k.paint(Color("2f6b3c"), 1.0).ball(Vector3(0.2, 2.62, 0), Vector3(0.6, 0.14, 0.34), 10, 6)
		return k.commit(BosqueModels.mat()))

func _forest() -> void:
	var x := -46.0
	while x < route[-1].x + 48.0:  # tres filas de árboles atrás
		for row in 3:
			var px := x + _rng.randf_range(-2.5, 2.5) + row * 3.0
			var pz := _path_z(px) - 20.5 - row * 9.0 - _rng.randf_range(0, 4.0)
			_plant(tree(_rng.randi() % 4), px, pz, _rng.randf_range(0.85, 1.35))
		x += 8.5
	var i := 0
	x = -20.0
	while x < route[-1].x + 24.0:  # hongos gigantes y runas a los dos lados
		for sg in [-1.0, 1.0]:
			var px := x + _rng.randf_range(-2.0, 2.0)
			var pz: float = _path_z(px) + sg * _rng.randf_range(14.5, 17.0)
			var m := mushroom(i % 4) if i % 5 != 4 else rune(i % 4)
			_plant(m, px, pz, _rng.randf_range(0.9, 1.7) if sg < 0.0 else _rng.randf_range(0.6, 0.9))
			if i % 2 == 0:
				var l := OmniLight3D.new()
				l.light_color = TONES[i % 4]
				l.light_energy = 5.0
				l.omni_range = 9.0
				l.position = Vector3(px, 2.4, pz + 0.8)
				l.distance_fade_enabled = true
				l.distance_fade_begin = 42.0
				l.distance_fade_length = 12.0
				add_child(l)
			i += 1
		x += 7.5

func _path_z(x: float) -> float:
	return route[clampi(int(x), 0, route.size() - 1)].y

func _plant(m: Mesh, x: float, z: float, s: float) -> void:
	var b := Basis(Vector3.UP, _rng.randf_range(-0.6, 0.6)).scaled(Vector3.ONE * s)
	var mi := _put(m, Transform3D(b, Vector3(x, height(x, z, side_of(x, z)) - 0.1, z)))
	mi.visibility_range_end = 75.0

## Pasto, helechos, florcitas y hongos chicos, en parches para que se dibuje sólo lo cercano.
func _undergrowth() -> void:
	var mat := _shader("grass")
	_mats.append(mat)
	var kinds := []
	for q in 4:
		var k := MeshKit.new()
		var r := RandomNumberGenerator.new()
		r.seed = q
		for i in 7 if q < 3 else 5:
			var a := TAU * i / 7.0 + r.randf()
			var d := Vector3(cos(a), 0, sin(a))
			var s := Vector3(-d.z, 0, d.x) * (0.045 if q < 2 else 0.11)
			var tall := r.randf_range(0.35, 0.62)
			var bend := d * r.randf_range(0.12, 0.38)
			k.paint([Color("3f8f4a"), Color("2f7f6a"), Color("4f9a3c"), Color("5fae6a")][q])
			var o := k.vert(d * 0.05 - s, Vector3.UP, Vector2(0, 0))
			k.vert(d * 0.05 + s, Vector3.UP, Vector2(1, 0))
			k.vert(d * 0.05 + bend * 0.4 + s * 0.8 + Vector3.UP * tall * 0.6, Vector3.UP, Vector2(1, 0.6))
			k.vert(d * 0.05 + bend * 0.4 - s * 0.8 + Vector3.UP * tall * 0.6, Vector3.UP, Vector2(0, 0.6))
			k.vert(d * 0.05 + bend + Vector3.UP * tall, Vector3.UP, Vector2(0.5, 1))
			k.idx.append_array([o, o + 1, o + 2, o, o + 2, o + 3, o + 3, o + 2, o + 4])
			if q == 3:  # flor que brilla
				k.paint(TONES[i % 4], 0.5, 0.0, 0.9)
				var c := d * 0.05 + bend + Vector3.UP * tall
				var f := k.v.size()
				k.ball(c, Vector3(0.07, 0.05, 0.07), 6, 4)
				for j in range(f, k.v.size()):
					k.uv[j] = Vector2(0, 1)
		kinds.append(k.commit(mat))
	var tiles := {}
	for i in 26000:
		var px := _rng.randf_range(-32, route[-1].x + 32)
		var pz := _path_z(px) + _rng.randf_range(-27, 24)
		var s := side_of(px, pz)
		if absf(s) < 4.5 and _rng.randf() < 0.88 - absf(s) * 0.1:
			continue
		if _noise.get_noise_2d(px * 3.0, pz * 3.0) < -0.12:
			continue
		var kind := 3 if i % 19 == 0 else i % 3
		var key := Vector3i(int(floor(px / TILE)), int(floor(pz / TILE)), kind)
		if not tiles.has(key):
			tiles[key] = []
		var z := _rng.randf_range(0.7, 1.35)
		tiles[key].append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * z), Vector3(px, height(px, pz, s) - 0.02, pz)))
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
		mi.visibility_range_end = 60.0
		add_child(mi)
		grass.append(mm)

func _lights() -> void:
	lamp.light_color = Color("ffcf8a")
	lamp.light_energy = 9.0
	lamp.spot_range = 30.0
	lamp.spot_angle = 37.0
	lamp.spot_angle_attenuation = 0.6
	lamp.spot_attenuation = 0.4
	lamp.shadow_enabled = true
	lamp.light_volumetric_fog_energy = 1.6
	lamp.rotation.x = -PI * 0.5
	add_child(lamp)
	var c := CylinderMesh.new()
	c.top_radius = BosqueSim.LIGHT_R
	c.bottom_radius = BosqueSim.LIGHT_R
	c.height = 3.6
	c.radial_segments = 72
	c.rings = 1
	c.cap_top = false
	c.cap_bottom = false
	_veil.mesh = c
	_veil.material_override = _shader("veil")
	_veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_veil)

func follow(at: Vector2) -> void:
	lamp.position = Vector3(at.x, 17.0, at.y)
	_veil.position = Vector3(at.x, 1.8, at.y)
	for m in _mats:
		m.set_shader_parameter("light_at", at)

## 2 alta, 1 media, 0 baja.
func set_quality(level: int) -> void:
	env.volumetric_fog_enabled = level >= 1
	env.ssao_enabled = level >= 1
	sun.shadow_enabled = level >= 1
	for mm: MultiMesh in grass:
		mm.visible_instance_count = -1 if level == 2 else int(mm.instance_count * (0.6 if level == 1 else 0.3))
