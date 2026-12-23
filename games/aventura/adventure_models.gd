## Criaturas y objetos de la aventura, armados por código con MeshKit. Miran hacia +Z.
class_name AdventureModels
extends RefCounted

const DIR := "res://games/aventura/shaders/"
const NOTES := [Color("ff5f7e"), Color("ffb13d"), Color("fff06a"), Color("5fe08a"), Color("6fb4ff")]
const STONE := Color("7d86a3")

static func _once(key: String, make: Callable) -> Mesh:
	return RaceProps._once("aventura_" + key, make)

static func mat(coat := 0.0) -> ShaderMaterial:
	return BosqueModels.mat(coat)

## Material de todo lo que recupera el color cuando vuelve la magia.
static func living() -> ShaderMaterial:
	return RaceLook._once("aventura_living", func(): return AdventureLook.shader("living"))

# ---------------------------------------------------------------- dragón

static func _belly(c: Color) -> Color:
	return c.lerp(Color("fff1cf"), 0.62)

static func dragon_body(c: Color) -> Mesh:
	return _once("dragon" + c.to_html(), func():
		var k := MeshKit.new()
		k.paint(c, 0.45)
		k.smooth_tube([Vector3(0, 0.35, -4.6), Vector3(0, 0.15, -3.6), Vector3(0, 0.0, -2.4), Vector3(0, 0.05, -1.2), Vector3(0, 0.1, 0), Vector3(0, 0.25, 1.1), Vector3(0, 0.75, 2.0), Vector3(0, 1.3, 2.7)], [0.05, 0.2, 0.42, 0.78, 0.98, 0.82, 0.5, 0.42], 26)
		k.paint(_belly(c), 0.6).tube([Vector3(0, -0.2, -2.6), Vector3(0, -0.3, -1.2), Vector3(0, -0.32, 0), Vector3(0, -0.12, 1.1), Vector3(0, 0.45, 2.05), Vector3(0, 1.05, 2.72)], [0.2, 0.56, 0.7, 0.6, 0.36, 0.3], 12)
		# cabeza
		var h := Vector3(0, 1.62, 3.15)
		k.paint(c, 0.4).ball(h, Vector3(0.62, 0.55, 0.68), 16, 11)
		k.ball(h + Vector3(0, -0.12, 0.72), Vector3(0.42, 0.32, 0.5), 14, 9)
		k.paint(_belly(c), 0.6).ball(h + Vector3(0, -0.3, 0.55), Vector3(0.4, 0.2, 0.56), 12, 7)
		for sg in [-1.0, 1.0]:
			k.paint(Color.WHITE, 0.15).ball(h + Vector3(sg * 0.36, 0.2, 0.38), Vector3(0.22, 0.27, 0.2), 12, 9)
			k.paint(Color("20142c"), 0.05).ball(h + Vector3(sg * 0.42, 0.2, 0.53), Vector3(0.12, 0.17, 0.09), 10, 7)
			k.paint(Color.WHITE, 0.1, 0.0, 0.5).ball(h + Vector3(sg * 0.43, 0.29, 0.61), Vector3.ONE * 0.045, 6, 5)
			k.paint(c.darkened(0.5), 0.5).ball(h + Vector3(sg * 0.15, 0.03, 1.19), Vector3(0.05, 0.05, 0.05), 6, 5)
			k.paint(Color("fff0c8"), 0.3).tube([h + Vector3(sg * 0.3, 0.4, -0.15), h + Vector3(sg * 0.5, 0.85, -0.5), h + Vector3(sg * 0.48, 1.2, -1.0)], [0.15, 0.1, 0.0], 8)
			k.paint(c.lightened(0.25), 0.6).lathe_at(h + Vector3(sg * 0.55, 0.05, -0.2), Vector3(sg, 0.35, -0.5), [Vector2(0.2, 0), Vector2(0.14, 0.3), Vector2(0, 0.65)], 7)
			for z in [-1.0, 0.9]:  # patas recogidas
				k.paint(c.darkened(0.12), 0.5).tube([Vector3(sg * 0.6, -0.25, z), Vector3(sg * 0.85, -0.75, z + 0.1), Vector3(sg * 0.75, -1.05, z - 0.35)], [0.34, 0.24, 0.2], 9)
				for q in 3:
					k.paint(Color("fff0c8"), 0.3).lathe_at(Vector3(sg * (0.62 + q * 0.12), -1.1, z - 0.3), Vector3(0, -0.5, 1), [Vector2(0.06, 0), Vector2(0, 0.22)], 5)
		# cresta y punta de la cola
		k.paint(c.lerp(Color("ffd04a"), 0.65), 0.5, 0.0, 0.12)
		for q in [[1.45, 2.35, 0.36], [1.15, 1.55, 0.42], [0.95, -1.0, 0.44], [0.6, -1.8, 0.36], [0.42, -2.6, 0.3], [0.42, -3.4, 0.24]]:
			k.lathe_at(Vector3(0, q[0], q[1]), Vector3(0, 1, -0.55), [Vector2(q[2] * 0.42, -0.1), Vector2(q[2] * 0.3, q[2] * 0.6), Vector2(0, q[2] * 1.5)], 6)
		k.loft([[-5.5, 0.02, 0.33, 0.39, 2.0], [-5.0, 0.55, 0.32, 0.42, 2.0], [-4.5, 0.12, 0.28, 0.44, 2.0]], 12)
		k.paint(Color("6b3f26"), 0.6).loft([[-0.62, 0.42, 0.8, 1.12, 2.4], [0.0, 0.55, 0.9, 1.16, 2.6], [0.55, 0.42, 0.88, 1.2, 2.4]], 14)  # montura
		return k.commit(AdventureLook.scaly()))

## Ala derecha (+X): se gira desde el hombro. La izquierda es la misma, espejada.
static func dragon_wing(c: Color) -> Mesh:
	return _once("wing" + c.to_html(), func():
		var k := MeshKit.new()
		var bones := [Vector3(1.7, 0.45, 1.0), Vector3(4.6, 0.35, 0.3), Vector3(4.0, 0.1, -1.3), Vector3(2.7, 0.02, -2.2), Vector3(1.2, 0.0, -2.3), Vector3(0.0, 0.0, -1.5)]
		k.paint(c.darkened(0.1), 0.45)
		k.tube([Vector3.ZERO, bones[0] * 0.55 + Vector3(0, 0.1, 0.1), bones[0], Vector3(3.2, 0.5, 0.85), bones[1]], [0.24, 0.2, 0.17, 0.12, 0.02], 8)
		for q in [2, 3, 4]:
			k.tube([bones[0], (bones[0] + bones[q]) * 0.5 + Vector3(0, 0.14, 0), bones[q]], [0.12, 0.08, 0.02], 6)
		var skin := c.lerp(Color("ffd98a"), 0.55)
		for up in [1.0, -1.0]:
			k.paint(skin if up > 0.0 else skin.darkened(0.15), 0.6, 0.0, 0.1)
			var rim := [Vector3(0, 0, 0.1)]
			for q in range(1, 6):
				if q > 1:  # borde festoneado entre dedos
					rim.append(((bones[q - 1] + bones[q]) * 0.5).lerp(bones[0], 0.16))
				rim.append(bones[q])
			for i in rim.size() - 1:  # gajos partidos en tramos: así el ala se curva
				var rs := []
				for q in 7:
					var ring := PackedVector3Array()
					for j in 5:
						ring.append(bones[0].lerp(rim[i].lerp(rim[i + 1], j / 4.0), q / 6.0) + Vector3(0, 0.02 * up, 0))
					rs.append(ring)
				var from := k.v.size()
				for ring in rs:
					for p in ring:
						k.vert(p, Vector3.UP * up)
				for q in 6:
					for j in 4:
						var o := from + q * 5 + j
						k.tri(o, o + 1, o + 5)
						k.tri(o + 1, o + 6, o + 5)
		return k.commit(AdventureLook.toy(3, 0.2)))

# ---------------------------------------------------------------- otras criaturas

## Tortuga gigante con un jardín en el caparazón (unos 11 m de diámetro). Nada hacia +X.
static func turtle() -> Mesh:
	return _once("turtle", func():
		var k := MeshKit.new()
		k.paint(Color("6f7a5c"), 0.95).lathe([Vector2(5.6, -0.6), Vector2(5.9, 0.2), Vector2(5.5, 0.95), Vector2(4.6, 1.3), Vector2(0, 1.48)], 40)
		k.paint(Color("d9c48a"), 0.7).lathe([Vector2(0, -1.5), Vector2(3.8, -1.3), Vector2(5.6, -0.55)], 32)
		for ring in [[5.2, 14, 0.75], [3.6, 9, 1.25]]:  # placas
			for i in ring[1]:
				var a: float = TAU * (i + 0.5) / ring[1]
				k.paint(Color("7aa35a").lerp(Color("a7c46a"), fmod(i * 0.37, 1.0)), 0.95).ball(Vector3(cos(a) * ring[0], ring[2], sin(a) * ring[0]), Vector3(1.05, 0.36, 1.05), 16, 8)
		for i in 9:  # flores y arbustos en el borde
			var a := TAU * i / 9.0 + 0.3
			var p := Vector3(cos(a) * 4.75, 1.3, sin(a) * 4.75)
			k.paint(Color("3f9a55").lightened(0.1 * (i % 3)), 0.95).ball(p, Vector3(0.6, 0.42, 0.6), 10, 7)
			for q in 4:
				k.paint(NOTES[(i + q) % 5], 0.5, 0.0, 0.25).ball(p + Vector3(cos(q * 1.7) * 0.4, 0.34, sin(q * 1.7) * 0.4), Vector3(0.13, 0.1, 0.13), 7, 5)
		var skin := Color("7fc0a0")
		k.paint(skin, 0.5).tube([Vector3(5.0, -0.1, 0), Vector3(6.6, 0.3, 0), Vector3(7.7, 0.9, 0)], [1.0, 0.85, 0.75], 14)
		k.ball(Vector3(8.3, 1.25, 0), Vector3(1.25, 1.0, 1.1), 18, 12)
		k.paint(skin.lightened(0.4), 0.6).ball(Vector3(8.7, 0.85, 0), Vector3(1.0, 0.55, 0.95), 14, 8)
		for sg in [-1.0, 1.0]:
			k.paint(Color.WHITE, 0.15).ball(Vector3(8.75, 1.6, sg * 0.72), Vector3(0.32, 0.36, 0.28), 12, 9)
			k.paint(Color("20142c"), 0.05).ball(Vector3(8.92, 1.6, sg * 0.86), Vector3(0.2, 0.25, 0.17), 10, 7)
			k.paint(Color.WHITE, 0.1, 0.0, 0.5).ball(Vector3(9.05, 1.73, sg * 0.98), Vector3.ONE * 0.06, 6, 5)
			for x in [3.2, -3.4]:
				k.paint(skin.darkened(0.08), 0.5).loft([[sg * 4.4, 0.8, -0.75, -0.25, 2.0], [sg * 6.2, 1.2, -0.75, -0.4, 2.0], [sg * 7.8, 0.25, -0.75, -0.6, 2.0]], 12) if x > 0 else k.tube([Vector3(x, -0.4, sg * 4.0), Vector3(x - 1.2, -0.5, sg * 5.6)], [0.8, 0.3], 9)
		k.tube([Vector3(-5.4, -0.2, 0), Vector3(-7.0, -0.1, 0)], [0.6, 0.05], 9)
		return k.commit(AdventureLook.rocky()))

static func jelly(tone: int) -> Mesh:
	return _once("jelly%d" % tone, func():
		var k := MeshKit.new()
		var c: Color = [Color("ff8ad8"), Color("8ab8ff"), Color("9affd8")][tone]
		k.paint(c, 0.2, 0.0, 0.55).lathe([Vector2(0.55, -0.1), Vector2(0.85, 0.0), Vector2(0.8, 0.35), Vector2(0.45, 0.7), Vector2(0, 0.8)], 18)
		k.paint(c.lightened(0.5), 0.2, 0.0, 0.9).ball(Vector3(0, 0.25, 0), Vector3(0.35, 0.3, 0.35), 10, 7)
		for i in 7:
			var a := TAU * i / 7.0
			var d := Vector3(cos(a), 0, sin(a))
			k.paint(c, 0.3, 0.0, 0.5).smooth_tube([d * 0.55, d * 0.7 + Vector3(0, -0.6, 0), d * 0.45 + Vector3(0, -1.2, 0), d * 0.65 + Vector3(0, -1.9, 0)], [0.07, 0.06, 0.045, 0.0], 5, 3)
		return k.commit(AdventureLook.toy(7)))

## Sombra traviesa: una gota de noche con ojos.
static func shadow() -> Mesh:
	return _once("shadow", func():
		var k := MeshKit.new()
		k.paint(Color("2a1f48"), 0.5).lathe([Vector2(0.75, 0.0), Vector2(0.95, 0.35), Vector2(0.85, 0.95), Vector2(0.5, 1.45), Vector2(0.18, 1.85), Vector2(0, 2.2)], 18)
		for i in 7:
			var a := TAU * i / 7.0
			k.paint(Color("3b2a66"), 0.6).ball(Vector3(cos(a) * 0.72, 0.1, sin(a) * 0.72), Vector3(0.32, 0.26, 0.32), 8, 6)
		for sg in [-1.0, 1.0]:
			k.paint(Color("ffe08a"), 0.2, 0.0, 1.0).ball(Vector3(sg * 0.3, 1.0, 0.75), Vector3(0.17, 0.24, 0.1), 10, 7)
			k.paint(Color("2a1f48"), 0.2).ball(Vector3(sg * 0.27, 0.98, 0.85), Vector3(0.06, 0.1, 0.04), 7, 5)
		return k.commit(AdventureModels.mat()))

## Nube de tormenta con cara enojada (en el vuelo).
static func storm() -> Mesh:
	return _once("storm", func():
		var k := MeshKit.new()
		for q in [[0, 0, 0, 1.3], [-1.1, -0.1, 0, 0.9], [1.1, -0.05, 0.1, 0.95], [-0.5, 0.7, -0.1, 0.9], [0.6, 0.65, 0, 0.8]]:
			k.paint(Color("4a4376").lightened(0.08 * q[3]), 0.95).ball(Vector3(q[0], q[1], q[2]), Vector3(q[3], q[3] * 0.8, q[3]), 14, 9)
		for sg in [-1.0, 1.0]:
			k.paint(Color("ffd23f"), 0.2, 0.0, 1.0).ball(Vector3(sg * 0.45, 0.1, 1.2), Vector3(0.22, 0.26, 0.12), 10, 7)
			k.paint(Color("221a40"), 0.8).tube([Vector3(sg * 0.8, 0.62, 1.12), Vector3(sg * 0.2, 0.32, 1.32)], 0.09, 6)
		k.paint(Color("ffe45c"), 0.2, 0.0, 1.0).tube([Vector3(0, -0.8, 0.3), Vector3(0.3, -1.3, 0.3), Vector3(-0.05, -1.4, 0.3), Vector3(0.2, -2.1, 0.3)], [0.12, 0.13, 0.11, 0.0], 5)
		return k.commit(AdventureModels.mat()))

static func butterfly_wing(c: Color) -> Mesh:
	return _once("bfly" + c.to_html(), func():
		var k := MeshKit.new()
		k.paint(c, 0.5, 0.0, 0.45)
		k.loft([[-0.05, 0.02, -0.01, 0.01, 2.0], [0.0, 0.02, -0.01, 0.01, 2.0]], 6)
		for q in [[Vector3(0.28, 0, 0.12), 0.27], [Vector3(0.22, 0, -0.18), 0.19]]:
			k.ball(q[0], Vector3(q[1], 0.012, q[1] * 0.85), 10, 4)
		return k.commit(AdventureModels.mat()))

# ---------------------------------------------------------------- el guardián

static func _rock(k: MeshKit, c: Vector3, r: Vector3, tone := 0.0) -> void:
	AdventureLook.rock(k, c, r, STONE.lightened(tone), 0.17, 34, 24)

static func guardian() -> Mesh:
	return _once("guardian", func():
		var k := MeshKit.new()
		var leaves := MeshKit.new()
		var r := RandomNumberGenerator.new()
		r.seed = 3
		_rock(k, Vector3(0, 3.0, -0.2), Vector3(5.4, 4.8, 3.2))
		_rock(k, Vector3(0, 7.2, 0.1), Vector3(5.0, 2.4, 2.9), 0.05)
		_rock(k, Vector3(0, 10.7, 0.8), Vector3(3.0, 2.7, 2.6), 0.10)
		for sg in [-1.0, 1.0]:  # hombreras, rodillas, orejas de piedra y lajas del pecho
			_rock(k, Vector3(sg * 5.6, 7.7, 0.1), Vector3(2.4, 2.1, 2.5), 0.08)
			_rock(k, Vector3(sg * 3.6, 0.9, 1.6), Vector3(2.1, 1.7, 1.9), 0.02)
			_rock(k, Vector3(sg * 3.1, 11.4, 0.3), Vector3(0.7, 1.5, 0.9), 0.02)
			_rock(k, Vector3(sg * 2.3, 6.6, 2.4), Vector3(2.0, 1.3, 0.9), 0.14)
			_rock(k, Vector3(sg * 2.0, 3.9, 2.7), Vector3(1.7, 1.0, 0.6), 0.10)
		k.paint(Color("4d9a5b"), 1.0)  # musgo y arbolitos en los hombros
		for q in [[-4.8, 9.3, 0.2, 1.9], [4.7, 9.35, 0, 2.0], [0.2, 13.0, 0.4, 2.3], [-1.9, 12.7, 0.9, 1.1]]:
			k.ball(Vector3(q[0], q[1], q[2]), Vector3(q[3], 0.5, q[3] * 0.8), 14, 8)
		for q in [[-5.4, 9.5], [5.5, 9.5], [4.2, 9.6]]:
			k.paint(Color("6b4a38"), 0.9).tube([Vector3(q[0], q[1], 0), Vector3(q[0] + 0.1, q[1] + 1.3, 0)], [0.16, 0.09], 6)
			for z in 4:
				AdventureLook.tuft(leaves, Vector3(q[0] + 0.1 + cos(z * 1.6) * 0.45, q[1] + 1.8 + 0.2 * (z % 2), sin(z * 1.6) * 0.45), Vector3.ONE * 0.75, Color("ff9ac6"), r, 9)
		k.paint(STONE.darkened(0.3), 0.9).box(Vector3(0, 11.75, 3.25), Vector3(4.2, 0.65, 0.9))  # ceja
		for sg in [-1.0, 1.0]:
			k.paint(Color("8dfff0"), 0.2, 0.0, 1.0).ball(Vector3(sg * 1.1, 11.0, 3.30), Vector3(0.62, 0.40, 0.25), 12, 8)
			k.paint(Color("8dfff0"), 0.2, 0.0, 0.7).tube([Vector3(sg * 0.5, 6.2, 3.25), Vector3(sg * 1.8, 5.3, 3.35), Vector3(sg * 1.3, 3.6, 3.35), Vector3(sg * 2.6, 2.4, 3.3)], 0.12, 5)
		k.paint(STONE.darkened(0.45), 0.9).box(Vector3(0, 9.5, 3.2), Vector3(2.2, 0.35, 0.5))
		return leaves.commit(AdventureLook.leaf(), k.commit(AdventureLook.rocky())))

static func fist() -> Mesh:
	return _once("fist", func():
		var k := MeshKit.new()
		_rock(k, Vector3(0, 0, 0), Vector3(2.3, 1.7, 2.1), 0.05)
		for i in 4:
			k.paint(STONE.lightened(0.12), 0.9).ball(Vector3(-1.65 + i * 1.1, -0.35, 2.0), Vector3(0.62, 0.9, 0.7), 10, 7)
		k.paint(Color("4d9a5b"), 1.0).ball(Vector3(0, 1.6, -0.6), Vector3(1.8, 0.3, 1.2), 12, 7)
		return k.commit(AdventureLook.rocky()))

static func crystal(c: Color) -> Mesh:
	return _once("crystal" + c.to_html(), func():
		var k := MeshKit.new()
		for q in [[Vector3.UP, 1.9, 0.42], [Vector3(0.7, 1, 0.2), 1.3, 0.28], [Vector3(-0.6, 1, 0.35), 1.2, 0.27], [Vector3(0.1, 1, -0.8), 1.1, 0.25]]:
			k.paint(c, 0.06, 0.1, 0.55).lathe_at(Vector3(0, -0.2, 0), q[0], [Vector2(q[2] * 0.7, 0), Vector2(q[2], q[1] * 0.62), Vector2(0, q[1])], 6)
		return k.commit(AdventureModels.mat(1.0)))

# ---------------------------------------------------------------- objetos

## Frutas de los dragones: roja redonda, azul alargada y amarilla achatada (se distinguen también por la forma).
static func fruit(kind := 0) -> Mesh:
	return _once("fruit%d" % kind, func():
		var k := MeshKit.new()
		var fat: Vector3 = [Vector3.ONE, Vector3(0.78, 1.25, 0.78), Vector3(1.3, 0.72, 1.3)][kind]
		k.xf = Transform3D(Basis.from_scale(fat), Vector3(0, 0.5 - 0.5 * fat.y, 0))
		k.paint([Color("ff3a30"), Color("2f7bff"), Color("ffd21f")][kind], 0.25, 0.0, 0.25).ball(Vector3(0, 0.5, 0), Vector3(0.55, 0.6, 0.55), 18, 12)
		k.paint([Color("ffb0a0"), Color("b8e4ff"), Color("fff6b0")][kind], 0.3, 0.0, 0.35)
		for i in 14:
			var a := i * 2.4
			var t := -0.75 + i * 0.11
			var r := sqrt(1.0 - t * t)
			k.lathe_at(Vector3(cos(a) * r * 0.54, 0.5 + t * 0.58, sin(a) * r * 0.54), Vector3(cos(a) * r, t, sin(a) * r), [Vector2(0.09, 0), Vector2(0, 0.16)], 5)
		k.paint(Color("4caf50"), 0.7)
		for i in 5:
			k.lathe_at(Vector3(0, 1.05, 0), Vector3(cos(i * 1.257), 1.1, sin(i * 1.257)), [Vector2(0.1, 0), Vector2(0.07, 0.25), Vector2(0, 0.5)], 6)
		return k.commit(AdventureModels.mat(0.7)))

static func pearl() -> Mesh:
	return _once("pearl", func():
		var k := MeshKit.new()
		k.paint(Color("e8a0c8"), 0.35, 0.1)
		for sg in [-1.0, 1.0]:  # valva de abajo y de arriba
			k.xf = Transform3D(Basis(Vector3.RIGHT, 0.0 if sg < 0 else -0.95), Vector3(0, 0, -0.5))
			for i in 7:
				var a := lerpf(-1.0, 1.0, i / 6.0)
				k.tube([Vector3(0, 0, 0), Vector3(sin(a) * 0.6, sg * 0.14, 0.45 * cos(a)), Vector3(sin(a) * 1.0, 0.0, 0.95 * cos(a))], [0.1, 0.18, 0.09], 7)
		k.xf = Transform3D.IDENTITY
		k.paint(Color("fff6ff"), 0.08, 0.2, 0.75).ball(Vector3(0, 0.25, 0.05), Vector3.ONE * 0.34, 16, 11)
		return k.commit(AdventureModels.mat(1.0)))

static func lantern(lit: bool) -> Mesh:
	return _once("lantern%s" % lit, func():
		var k := MeshKit.new()
		k.paint(Color("6a7088"), 0.9).lathe([Vector2(0.75, -0.2), Vector2(0.7, 0.25), Vector2(0.45, 0.35), Vector2(0.24, 0.6), Vector2(0.2, 1.7), Vector2(0.55, 1.85), Vector2(0.55, 2.0)], 8)
		for i in 4:
			var a := TAU * i / 4.0 + PI / 4
			k.paint(Color("4a4f66"), 0.8).tube([Vector3(cos(a) * 0.45, 2.0, sin(a) * 0.45), Vector3(cos(a) * 0.45, 2.75, sin(a) * 0.45)], 0.06, 6)
		k.paint(Color("545b78"), 0.9).lathe([Vector2(0.95, 2.72), Vector2(0.9, 2.85), Vector2(0.35, 3.2), Vector2(0.12, 3.5), Vector2(0, 3.55)], 8)
		if lit:
			k.paint(Color("ffb347"), 0.3, 0.0, 1.0).ball(Vector3(0, 2.35, 0), Vector3(0.3, 0.36, 0.3), 12, 9)
		else:
			k.paint(Color("3a3f55"), 0.6).ball(Vector3(0, 2.2, 0), Vector3(0.18, 0.12, 0.18), 9, 6)
		return k.commit(AdventureModels.mat(0.3)))

## Hoja que se abre sobre la cabeza para planear.
static func glider(c: Color) -> Mesh:
	return _once("glider" + c.to_html(), func():
		var k := MeshKit.new()
		k.paint(c.lerp(Color("8dff9a"), 0.35), 0.6, 0.0, 0.12)
		k.loft([[-0.75, 0.05, 0.3, 0.34, 2.0], [-0.4, 0.85, 0.28, 0.5, 2.0], [0.1, 1.15, 0.32, 0.6, 2.0], [0.6, 0.6, 0.3, 0.46, 2.0], [1.15, 0.02, 0.18, 0.2, 2.0]], 20)
		k.paint(Color("eaffd0"), 0.6).tube([Vector3(0, 0.45, -0.8), Vector3(0, 0.63, 0.1), Vector3(0, 0.2, 1.15)], 0.035, 5)
		k.tube([Vector3(0, 0.4, 0), Vector3(0, -0.5, 0.1)], 0.045, 6)
		return k.commit(AdventureModels.mat()))

static func wand(c: Color) -> Mesh:
	return _once("wand" + c.to_html(), func():
		var k := MeshKit.new()
		k.paint(Color("7a5230"), 0.7).tube([Vector3(0, -0.25, 0), Vector3(0.03, 0.2, 0.05), Vector3(0, 0.6, 0.12)], [0.05, 0.05, 0.035], 7)
		k.paint(c.lightened(0.35), 0.2, 0.0, 1.0).ball(Vector3(0, 0.7, 0.14), Vector3.ONE * 0.13, 10, 7)
		return k.commit(AdventureModels.mat()))

static func star() -> Mesh:
	return _once("star", func():
		var k := MeshKit.new()
		k.paint(Color("ffd94a"), 0.15, 0.6, 0.55)
		for sg in [1.0, -1.0]:
			var o := k.vert(Vector3(0, 0, 0.16 * sg), Vector3(0, 0, sg))
			for i in 10:
				var a := TAU * i / 10.0 + PI * 0.5
				var r := 0.55 if i % 2 == 0 else 0.25
				k.vert(Vector3(cos(a) * r, sin(a) * r, 0), Vector3(cos(a) * 0.4, sin(a) * 0.4, sg))
			for i in 10:
				k.tri(o, o + 1 + i, o + 1 + (i + 1) % 10)
		return k.commit(AdventureModels.mat(0.6)))

static func hoop() -> Mesh:
	return _once("hoop", func():
		var k := MeshKit.new()
		k.paint(Color("ffd94a"), 0.2, 0.7, 0.45).tube(RaceProps.arc(Vector3.ZERO, Vector3.RIGHT, Vector3.UP, 3.3, 0, TAU, 40), 0.2, 9)
		k.paint(Color("fff6c8"), 0.2, 0.0, 1.0)
		for i in 10:
			k.ball(Vector3(cos(i * TAU / 10) * 3.3, sin(i * TAU / 10) * 3.3, 0), Vector3.ONE * 0.3, 8, 6)
		return k.commit(AdventureModels.mat(0.5)))
