## Templo, cristales, plantas y criaturas de las Dunas de Cristal, por código. Miran hacia +Z.
class_name DunesModels
extends RefCounted

const STONE := Color("dba877")
const GOLD := Color("ffcf6a")
const TURQ := Color("3fe0d0")
const GLASS := [Color("5fe0e8"), Color("ff9ac0"), Color("ffc060"), Color("b08aff")]

static func _once(key: String, make: Callable) -> Mesh:
	return RaceProps._once("dunas_" + key, make)

static func _rng(s: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = s
	return r

# ---------------------------------------------------------------- naturaleza

## Cristales que salen de la arena.
static func shards(r0: float, h: float, v: int) -> Mesh:
	return _once("shards%.1f_%.1f_%d" % [r0, h, v], func():
		var r := _rng(v)
		var k := MeshKit.new()
		for i in 7:
			var a := i * 2.4
			var out := 0.0 if i == 0 else r0 * r.randf_range(0.4, 0.8)
			var tall := h if i == 0 else h * r.randf_range(0.35, 0.75)
			var w := r0 * (0.42 if i == 0 else r.randf_range(0.2, 0.34))
			var dir := Vector3(cos(a) * 0.45 * signf(out), 1, sin(a) * 0.45 * signf(out))
			k.paint((GLASS[(v + i / 3) % 4] as Color).darkened(0.05 * (i % 3)), 0.10, 0.12, 0.10).lathe_at(Vector3(cos(a) * out, -0.5, sin(a) * out), dir, [Vector2(w * 0.8, 0), Vector2(w, tall * 0.66), Vector2(w * 0.25, tall), Vector2(0, tall * 1.04)], 6)
		return k.commit(AdventureModels.living()))

## Roca de arenisca gastada por el viento, con la tapa plana para subirse.
static func rock(r0: float, h: float, v: int) -> Mesh:
	return _once("rock%.1f_%.1f_%d" % [r0, h, v], func():
		var k := MeshKit.new()
		var rs := []
		for q in [[1.05, -0.8], [1.08, 0.1], [0.94, 0.3], [1.0, 0.55], [0.93, 0.75], [1.0, 0.92], [0.86, 1.0], [0.0, 1.02]]:
			var ring := PackedVector3Array()
			for j in 22:
				var a := TAU * j / 22.0
				var w: float = r0 * q[0] * (1.0 + 0.09 * sin(a * 2.0 + v) + 0.05 * sin(a * 5.0 + v * 2.0))
				ring.append(Vector3(cos(a) * w, q[1] * h, sin(a) * w))
			rs.append(ring)
		k.paint(Color("d08a58"), 0.92).rings(rs)
		return k.commit(AdventureModels.living()))

## Meseta para el horizonte.
static func mesa(v: int) -> Mesh:
	return _once("mesa%d" % v, func():
		var r := _rng(20 + v)
		var k := MeshKit.new()
		for m in 3:
			var c := Vector3(r.randf_range(-13, 13) * minf(m, 1), 0, r.randf_range(-6, 6) * minf(m, 1))
			var h := 26.0 - m * 7.0 + r.randf_range(-3, 3)
			var w := 12.0 - m * 2.5
			var rs := []
			for q in [[1.7, -3.0], [1.35, 0.10], [1.12, 0.28], [1.0, 0.36], [1.02, 0.55], [0.92, 0.60], [0.95, 0.80], [0.88, 0.84], [0.90, 0.97], [0.80, 1.0], [0.0, 1.01]]:
				var ring := PackedVector3Array()
				for j in 34:
					var a := TAU * j / 34.0
					var rad: float = w * q[0] * (1.0 + 0.12 * sin(a * 3.0 + v + m) + 0.06 * sin(a * 8.0 + v * 2.0) + 0.03 * sin(a * 17.0))
					ring.append(c + Vector3(cos(a) * rad, q[1] * h if q[1] > 0.0 else q[1], sin(a) * rad))
				rs.append(ring)
			k.paint(Color("d07a50").lightened(0.05 * m), 0.92).rings(rs)
		return k.commit(AdventureModels.living()))

## Hoja de dos caras: tira que se afina, con peso para el viento.
static func _blade(k: MeshKit, path: Array, wide: float, sway: float) -> void:
	for face in [1.0, -1.0]:
		var o := k.v.size()
		for i in path.size():
			var t := i / float(path.size() - 1)
			var along: Vector3 = (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
			var side := along.cross(Vector3.UP).normalized() * wide * sin(PI * clampf(0.12 + t * 0.88, 0.0, 1.0))
			var nor: Variant = side.cross(along).normalized() * face
			for sg in [-1.0, 0.0, 1.0]:
				k.vert(path[i] + side * sg - Vector3(0, absf(sg) * wide * 0.35, 0), nor + side.normalized() * sg * 0.4 * face, Vector2(0, sway * t))
		for i in path.size() - 1:
			for j in 2:
				var a := o + i * 3 + j
				k.tri(a, a + 1, a + 3)
				k.tri(a + 1, a + 4, a + 3)

static func palm(v: int) -> Mesh:
	return _once("palm%d" % v, func():
		var r := _rng(v)
		var k := MeshKit.new()
		var h := 6.5 + v * 1.1
		var lean := Vector3(r.randf_range(-1.6, 1.6), 0, r.randf_range(-0.8, 0.8))
		var path := []
		var fat := []
		for i in 13:
			var t := i / 12.0
			path.append(Vector3(0, -0.4 + h * t, 0) + lean * t * t)
			fat.append(lerpf(0.36, 0.20, t) + (0.05 if i % 2 == 0 else 0.0))
		k.blink = Vector2(0, 0.2)
		k.paint(Color("a8744a"), 0.8).tube(path, fat, 10)
		var top: Vector3 = path[-1]
		for i in 13:  # hojas arqueadas con sus tiritas
			var a := i * 2.4
			var d := Vector3(cos(a), 0, sin(a))
			var up := 1.5 if i > 8 else 0.7
			var long := r.randf_range(2.9, 3.6)
			var stem := []
			for j in 7:
				var t := j / 6.0
				stem.append(top + d * long * t + Vector3(0, up * sin(t * 2.0) - 2.1 * t * t, 0))
			k.paint(Color("4f9a48").lerp(Color("9ac05a"), r.randf()), 0.6)
			_blade(k, stem, 0.16, 0.5)
			for j in range(1, 7):
				for sg in [-1.0, 1.0]:
					var side: Variant = d.cross(Vector3.UP) * sg
					for q in 2:
						var at: Vector3 = stem[j - 1].lerp(stem[j], q * 0.5)
						_blade(k, [at, at + side * 0.45 + d * 0.25 - Vector3(0, 0.08, 0), at + side * 0.8 + d * 0.55 - Vector3(0, 0.42, 0)], 0.085, 0.6)
		k.blink = Vector2.ZERO
		for i in 5:
			k.paint(Color("c86a2a"), 0.5).ball(top + Vector3(cos(i * 1.26) * 0.3, -0.25, sin(i * 1.26) * 0.3), Vector3.ONE * 0.19, 10, 7)
		return k.commit(AdventureModels.living()))

static func cactus(v: int) -> Mesh:
	return _once("cactus%d" % v, func():
		var k := MeshKit.new()
		var h := 2.6 + v * 0.6
		var arms := [[Vector3(0, -0.3, 0), Vector3(0, h * 0.5, 0), Vector3(0, h, 0), 0.42]]
		for i in 1 + v % 3:
			var sg := -1.0 if i % 2 == 0 else 1.0
			var y := h * (0.35 + 0.16 * i)
			arms.append([Vector3(sg * 0.2, y, 0), Vector3(sg * 1.0, y + 0.15, 0.1), Vector3(sg * 1.05, y + 1.2, 0.1), 0.27])
		for q in arms:
			var path := []
			for j in 9:
				var t := j / 8.0
				path.append((q[0] as Vector3).lerp(q[1], t).lerp((q[1] as Vector3).lerp(q[2], t), t))
			var rs := []
			for j in 11:  # gajos a lo largo
				var t := minf(1.0, j / 8.0)
				var at: Vector3 = path[mini(j, 8)] + (Vector3.UP * q[3] * [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.6, 0.85][j])
				var w: float = q[3] * [1, 1, 1, 1, 1, 1, 1, 1, 1, 0.72, 0.0][j]
				var dir: Vector3 = (path[mini(j + 1, 8)] - path[maxi(mini(j, 8) - 1, 0)]).normalized()
				var side := dir.cross(Vector3.BACK).normalized()
				var ring := PackedVector3Array()
				for a_i in 32:
					var a := TAU * a_i / 32.0
					ring.append(at + (side * cos(a) + side.cross(dir) * sin(a)) * w * (1.0 - 0.16 * absf(sin(a * 4.0))) * (1.0 + 0.0 * t))
				rs.append(ring)
			k.paint(Color("4fa078"), 0.6).rings(rs)
			for f in 3:
				k.paint([Color("ff6fa8"), Color("ffd05a")][v % 2], 0.4, 0.0, 0.15).ball(q[2] + Vector3(cos(f * 2.1) * 0.16, q[3] * 0.9, sin(f * 2.1) * 0.16), Vector3.ONE * 0.12, 8, 6)
		return k.commit(AdventureModels.living()))

# ---------------------------------------------------------------- templo

static func column(broken := false) -> Mesh:
	return _once("column%s" % broken, func():
		var k := MeshKit.new()
		var h := 4.6 if broken else 8.6
		k.paint(STONE.darkened(0.08), 0.92).box(Vector3(0, 0.1, 0), Vector3(3.0, 0.8, 3.0))
		k.paint(STONE, 0.92).lathe([Vector2(1.35, 0.5), Vector2(1.4, 0.8), Vector2(1.1, 1.05)], 24)
		var rs := []
		for q in 7:  # haz de juncos
			var ring := PackedVector3Array()
			for j in 48:
				var a := TAU * j / 48.0
				ring.append(Vector3(cos(a), 0, sin(a)) * (1.08 - 0.018 * q) * (0.90 + 0.10 * absf(cos(a * 6.0))) + Vector3(0, 1.0 + (h - 1.0) * q / 6.0 + (0.6 * sin(a * 2.0) if broken and q == 6 else 0.0), 0))
			rs.append(ring)
		k.rings(rs)
		if broken:
			k.lathe([Vector2(0.9, h - 0.3), Vector2(0, h - 0.1)], 16)
		else:
			for y in [2.6, 6.9]:
				k.paint(GOLD, 0.3, 0.8, 0.05).lathe([Vector2(1.12, y - 0.2), Vector2(1.2, y), Vector2(1.12, y + 0.2)], 24)
			k.paint(TURQ, 0.3, 0.1, 0.12).lathe([Vector2(1.12, 6.2), Vector2(1.16, 6.4), Vector2(1.12, 6.6)], 24)
			k.paint(STONE, 0.92).lathe([Vector2(1.0, h - 0.2), Vector2(1.15, h + 0.2), Vector2(1.7, h + 1.1), Vector2(1.75, h + 1.25), Vector2(0, h + 1.26)], 28)
			for i in 12:  # pétalos del capitel
				var a := TAU * i / 12.0
				var d := Vector3(cos(a), 0, sin(a))
				k.paint(TURQ if i % 2 == 0 else GOLD, 0.4, 0.3, 0.08).tube([d * 1.05 + Vector3(0, h, 0), d * 1.3 + Vector3(0, h + 0.55, 0), d * 1.72 + Vector3(0, h + 1.05, 0)], [0.05, 0.13, 0.04], 6)
			k.paint(STONE.darkened(0.06), 0.92).box(Vector3(0, h + 1.55, 0), Vector3(2.6, 0.7, 2.6))
		return k.commit(AdventureModels.living()))

## Obelisco que corta el viento.
static func obelisk() -> Mesh:
	return _once("obelisk", func():
		var k := MeshKit.new()
		k.paint(STONE.darkened(0.1), 0.92).box(Vector3(0, 0.2, 0), Vector3(3.4, 1.2, 4.4))
		k.box(Vector3(0, 1.0, 0), Vector3(2.8, 0.6, 3.7))
		for f in 4:  # caras inclinadas
			var a := f * PI * 0.5
			var d := Vector3(cos(a), 0, sin(a))
			var s := Vector3(-d.z, 0, d.x)
			var low := Vector2(1.15, 1.6) if f % 2 == 0 else Vector2(1.6, 1.15)
			k.paint(STONE, 0.92)
			k.quad(d * low.x - s * low.y + Vector3(0, 1.2, 0), d * low.x + s * low.y + Vector3(0, 1.2, 0), d * low.x * 0.66 + s * low.y * 0.66 + Vector3(0, 7.4, 0), d * low.x * 0.66 - s * low.y * 0.66 + Vector3(0, 7.4, 0), d + Vector3(0, 0.06, 0))
			k.paint(GOLD, 0.25, 0.85, 0.10)
			k.quad(d * low.x * 0.68 - s * low.y * 0.68 + Vector3(0, 7.38, 0), d * low.x * 0.68 + s * low.y * 0.68 + Vector3(0, 7.38, 0), Vector3(0, 8.9, 0), Vector3(0, 8.9, 0), d + Vector3(0, 0.6, 0))
			for i in 4:  # signos: sol, onda, ojo, estrella
				var at := d * (low.x * (1.0 - 0.055 * (i + 1) * 1.1) + 0.02) + Vector3(0, 2.3 + i * 1.25, 0)
				k.paint(TURQ, 0.3, 0.0, 0.45)
				match i:
					0: k.tube(RaceProps.arc(at, s, Vector3.UP, 0.34, 0, TAU, 14), 0.06, 5)
					1: k.tube([at - s * 0.45, at - s * 0.2 + Vector3(0, 0.2, 0), at + s * 0.1 - Vector3(0, 0.1, 0), at + s * 0.45 + Vector3(0, 0.12, 0)], 0.06, 5)
					2:
						k.tube([at - s * 0.42, at + Vector3(0, 0.22, 0), at + s * 0.42, at - Vector3(0, 0.22, 0), at - s * 0.42], 0.05, 5)
						k.ball(at, Vector3.ONE * 0.1, 7, 5)
					3:
						for j in 3:
							var b := j * PI / 3.0
							k.tube([at - (s * cos(b) + Vector3.UP * sin(b)) * 0.32, at + (s * cos(b) + Vector3.UP * sin(b)) * 0.32], 0.045, 5)
		return k.commit(AdventureModels.living()))

## Portal del templo (cruza en Z).
static func gate() -> Mesh:
	return _once("gate", func():
		var k := MeshKit.new()
		for sg in [-1.0, 1.0]:
			for i in 6:  # torres que se angostan
				var w := 3.4 - i * 0.22
				k.paint(STONE.darkened(0.03 * (i % 2)), 0.92).box(Vector3(0, 0.6 + i * 1.35, sg * 6.4), Vector3(w, 1.34, w + 0.6))
			k.box(Vector3(0, 8.9, sg * 6.4), Vector3(3.0, 0.5, 3.4))
			k.paint(GOLD, 0.25, 0.85, 0.1).box(Vector3(0, 9.3, sg * 6.4), Vector3(2.5, 0.3, 2.9))
			for i in 3:
				k.paint(TURQ, 0.3, 0.0, 0.5).tube(RaceProps.arc(Vector3(1.55 - 0.13 * i, 2.2 + i * 2.0, sg * 6.4), Vector3.BACK, Vector3.UP, 0.62 - 0.1 * i, 0, TAU, 18), 0.09, 6)
		k.paint(STONE, 0.92).box(Vector3(0, 7.5, 0), Vector3(2.2, 1.3, 9.6))
		k.paint(GOLD, 0.25, 0.85, 0.12).tube(RaceProps.arc(Vector3(1.1, 9.5, 0), Vector3.BACK, Vector3.UP, 1.3, 0, TAU, 26), 0.22, 8)
		k.paint(Color("ffe9a0"), 0.2, 0.0, 0.75).ball(Vector3(1.0, 9.5, 0), Vector3(0.35, 0.95, 0.95), 18, 12)
		for i in 7:
			var a := lerpf(-0.2, PI + 0.2, i / 6.0)
			k.paint(GOLD, 0.25, 0.85, 0.12).tube([Vector3(1.0, 9.5, 0) + Vector3(0, sin(a), cos(a)) * 1.6, Vector3(1.0, 9.5, 0) + Vector3(0, sin(a), cos(a)) * 2.4], [0.16, 0.03], 6)
		return k.commit(AdventureModels.living()))

## Muro del fondo del templo, con nichos y friso.
static func rampart() -> Mesh:
	return _once("rampart", func():
		var k := MeshKit.new()
		for i in 4:
			for j in 5:
				k.paint(STONE.darkened(0.04 * ((i * 3 + j * 2) % 4)), 0.92).box(Vector3(-4.8 + j * 2.4 + (0.6 if i % 2 == 0 else 0.0), 0.8 + i * 1.7, 0), Vector3(2.36, 1.66, 2.2 - i * 0.16))
		k.paint(STONE, 0.92).box(Vector3(0, 7.3, 0), Vector3(12.2, 0.6, 2.4))
		k.paint(GOLD, 0.3, 0.8, 0.06).box(Vector3(0, 6.86, 1.0), Vector3(12.0, 0.2, 0.3))
		for i in 6:
			k.paint(TURQ, 0.3, 0.0, 0.3).tube(RaceProps.arc(Vector3(-5.0 + i * 2.0, 6.0, 1.02), Vector3.RIGHT, Vector3.UP, 0.42, 0, PI, 10), 0.08, 5)
		for i in 5:
			k.paint(STONE.darkened(0.05), 0.92).box(Vector3(-4.8 + i * 2.4, 8.1, 0), Vector3(1.3, 1.1, 1.6))
		return k.commit(AdventureModels.living()))

## Gran felino de piedra que mira el camino: original, con sol en la frente.
static func statue() -> Mesh:
	return _once("statue", func():
		var k := MeshKit.new()
		k.paint(STONE.darkened(0.12), 0.92).box(Vector3(0, -0.3, -0.5), Vector3(7.5, 2.4, 12.0))
		k.paint(STONE, 0.92).loft([[-6.0, 1.4, 1.0, 3.0, 2.2], [-4.6, 2.5, 0.9, 4.8, 2.4], [-1.5, 2.4, 0.9, 5.0, 2.4], [1.2, 2.2, 0.9, 6.2, 2.3], [2.2, 1.5, 1.2, 6.6, 2.1]], 28)
		for sg in [-1.0, 1.0]:
			k.loft([[-0.5, 0.7, 0.9, 2.4, 2.6], [3.6, 0.75, 0.9, 2.3, 2.6], [5.2, 0.8, 0.9, 2.1, 2.6], [5.6, 0.55, 0.9, 1.7, 2.4]], 16)
			k.xf = Transform3D(Basis(), Vector3(sg * 1.45, 0, 0))
			k.loft([[-0.5, 0.7, 0.9, 2.4, 2.6], [3.6, 0.75, 0.9, 2.3, 2.6], [5.2, 0.8, 0.9, 2.1, 2.6], [5.6, 0.55, 0.9, 1.7, 2.4]], 16)
			k.xf = Transform3D.IDENTITY
			k.lathe_at(Vector3(sg * 1.05, 9.3, 2.0), Vector3(sg * 0.35, 1, -0.05), [Vector2(0.75, 0), Vector2(0.62, 0.8), Vector2(0.0, 2.3)], 12)
			k.paint(Color("ffe08a"), 0.2, 0.0, 0.7).ball(Vector3(sg * 0.72, 8.35, 3.72), Vector3(0.34, 0.2, 0.16), 12, 8)
			k.paint(STONE, 0.92)
		k.ball(Vector3(0, 8.1, 2.3), Vector3(1.85, 1.65, 1.7), 24, 16)
		k.ball(Vector3(0, 7.55, 3.7), Vector3(0.85, 0.6, 0.75), 16, 10)
		k.paint(Color("6a4a3a"), 0.8).ball(Vector3(0, 7.85, 4.4), Vector3(0.24, 0.16, 0.12), 10, 7)
		for i in 4:  # collar
			k.paint([TURQ, GOLD][i % 2], 0.3, 0.5, 0.1).tube(RaceProps.arc(Vector3(0, 6.35 - i * 0.28, 1.5 + i * 0.15), Vector3.RIGHT, Vector3(0, -0.25, 1), 1.75 + i * 0.16, -0.2, PI + 0.2, 20), 0.14, 6)
		k.paint(GOLD, 0.2, 0.8, 0.3).lathe_at(Vector3(0, 9.0, 3.75), Vector3(0, 0.35, 1), [Vector2(0.5, 0), Vector2(0.45, 0.12), Vector2(0, 0.16)], 16)
		return k.commit(AdventureModels.living()))

## Pilar de espejo: la base. El disco (`mirror_face`) gira aparte.
static func mirror_base() -> Mesh:
	return _once("mirror_base", func():
		var k := MeshKit.new()
		k.paint(STONE, 0.92).lathe([Vector2(1.05, -0.2), Vector2(1.05, 0.25), Vector2(0.8, 0.35), Vector2(0.55, 0.6), Vector2(0.0, 0.62)], 20)
		k.paint(GOLD, 0.25, 0.85, 0.08).lathe([Vector2(0.6, 0.55), Vector2(0.65, 0.65), Vector2(0.4, 0.75), Vector2(0, 0.76)], 20)
		for i in 8:
			var a := TAU * i / 8.0
			k.paint(TURQ, 0.3, 0.0, 0.5).ball(Vector3(cos(a) * 0.93, 0.27, sin(a) * 0.93), Vector3(0.09, 0.06, 0.09), 7, 5)
		return k.commit(AdventureModels.living()))

static func mirror_face() -> Mesh:
	return _once("mirror_face", func():
		var k := MeshKit.new()
		k.paint(GOLD, 0.22, 0.9, 0.05)
		k.tube(RaceProps.arc(Vector3(0, 1.9, 0), Vector3.RIGHT, Vector3.UP, 1.12, 0, TAU, 36), 0.13, 8)
		for i in 12:
			var a := TAU * i / 12.0
			var d := Vector3(cos(a), sin(a), 0)
			k.lathe_at(Vector3(0, 1.9, 0) + d * 1.18, d, [Vector2(0.11, 0), Vector2(0, 0.36 if i % 2 == 0 else 0.22)], 6)
		k.tube([Vector3(0, 0.6, 0), Vector3(0, 0.95, 0)], 0.16, 8)
		k.paint(Color("bfe6f4"), 0.10, 0.35, 0.22)
		for sg in [-1.0, 1.0]:  # lustrado de los dos lados
			var o := k.vert(Vector3(0, 1.9, sg * 0.05), Vector3(0, 0, sg))
			for i in 33:
				var a := TAU * i / 32.0
				k.vert(Vector3(cos(a) * 1.06, 1.9 + sin(a) * 1.06, sg * 0.02), Vector3(cos(a) * 0.12, sin(a) * 0.12, sg))
			for i in 32:
				k.tri(o, o + 1 + i, o + 2 + i)
		return k.commit(AdventureModels.mat(1.0)))

## De acá sale la luz (lente con sol) o acá tiene que llegar (flor de cristal).
static func source(lens: bool, lit := true) -> Mesh:
	return _once("source%s%s" % [lens, lit], func():
		var k := MeshKit.new()
		k.paint(STONE.darkened(0.05), 0.92).lathe([Vector2(1.15, -0.2), Vector2(1.15, 0.4), Vector2(0.8, 0.55), Vector2(0.7, 1.0), Vector2(0.9, 1.08), Vector2(0.92, 1.2), Vector2(0, 1.22)], 8)
		if lens:
			k.paint(GOLD, 0.25, 0.85, 0.15)
			for i in 3:
				var a := i * PI / 3.0
				k.tube(RaceProps.arc(Vector3(0, 1.95, 0), Vector3(cos(a), 0, sin(a)), Vector3.UP, 0.78, 0, TAU, 28), 0.07, 6)
			k.paint(Color("fff0b0"), 0.1, 0.0, 0.9).ball(Vector3(0, 1.95, 0), Vector3.ONE * 0.5, 18, 12)
		else:
			for i in 7:
				var a := TAU * i / 7.0
				var d := Vector3(cos(a), 0, sin(a))
				k.paint(Color("ffd070") if lit else Color("7a86a8"), 0.1, 0.12, 0.55 if lit else 0.04).lathe_at(Vector3(0, 1.1, 0) + d * 0.2, (d * (0.8 if lit else 0.25) + Vector3.UP).normalized(), [Vector2(0.10, 0), Vector2(0.24, 0.75), Vector2(0, 1.45)], 6)
			k.paint(Color("fff4c8") if lit else Color("98a4c0"), 0.1, 0.0, 0.8 if lit else 0.05).ball(Vector3(0, 1.6, 0), Vector3.ONE * 0.3, 12, 8)
		return k.commit(AdventureModels.mat(1.0)))

static func block() -> Mesh:
	return _once("block", func():
		var k := MeshKit.new()
		k.paint(STONE, 0.92).lathe([Vector2(2.0, -0.2), Vector2(2.0, 0.3), Vector2(1.85, 0.42), Vector2(1.85, 1.1), Vector2(1.95, 1.18), Vector2(1.93, 1.29), Vector2(0, 1.3)], 8)
		k.paint(GOLD, 0.3, 0.8, 0.06).lathe([Vector2(1.87, 0.68), Vector2(1.92, 0.76), Vector2(1.87, 0.84)], 8)
		return k.commit(AdventureModels.living()))

static func plate(lit: bool, stay := false) -> Mesh:
	return _once("plate%s%s" % [lit, stay], func():
		var k := MeshKit.new()
		var on := Color("b878ff") if stay else Color("ffb84a")
		k.paint(GOLD, 0.28, 0.85, 0.08).lathe([Vector2(1.62, -0.1), Vector2(1.62, 0.12), Vector2(1.5, 0.18), Vector2(1.38, 0.12)], 32)
		k.paint(on if lit else on.darkened(0.55), 0.3, 0.0, 0.5 if lit else 0.10).lathe([Vector2(1.44, 0.12), Vector2(0.5, 0.13), Vector2(0, 0.13)], 32)
		k.paint(Color("fff6d0") if lit else on.lightened(0.2), 0.25, 0.0, 0.8 if lit else 0.3)
		if stay:  # dos huellas: acá hay que quedarse
			for sg in [-1.0, 1.0]:
				k.ball(Vector3(sg * 0.38, 0.14, -0.12), Vector3(0.24, 0.05, 0.42), 12, 6)
				k.ball(Vector3(sg * 0.38, 0.14, 0.5), Vector3(0.18, 0.05, 0.2), 10, 6)
		else:
			k.tube(RaceProps.arc(Vector3(0, 0.15, 0), Vector3.RIGHT, Vector3.BACK, 0.42, 0, TAU, 20), 0.06, 5)
			for i in 8:
				var a := TAU * i / 8.0
				k.tube([Vector3(cos(a) * 0.62, 0.15, sin(a) * 0.62), Vector3(cos(a) * 1.15, 0.15, sin(a) * 1.15)], [0.08, 0.03], 5)
		return k.commit(AdventureModels.mat()))

## Anillo con dos pisadas violetas: el espejo pesado, que se gira de a dos.
static func duo() -> Mesh:
	return _once("duo", func():
		var k := MeshKit.new()
		k.paint(Color("b878ff"), 0.3, 0.0, 0.55).tube(RaceProps.arc(Vector3(0, 0.1, 0), Vector3.RIGHT, Vector3.BACK, 1.75, 0, TAU, 36), 0.09, 6)
		for sd in [-1.0, 1.0]:
			for sg in [-1.0, 1.0]:
				k.ball(Vector3(sd * 2.3 + sg * 0.22, 0.1, 0.0), Vector3(0.15, 0.05, 0.3), 10, 6)
				k.ball(Vector3(sd * 2.3 + sg * 0.22, 0.1, 0.42), Vector3(0.12, 0.05, 0.13), 8, 5)
		return k.commit(AdventureModels.mat()))

## Pañuelo para el desierto.
static func scarf(c: Color) -> Mesh:
	return _once("scarf" + c.to_html(), func():
		var k := MeshKit.new()
		var t := c.lerp(Color("ffe2b0"), 0.45)
		k.paint(t, 0.8).tube(RaceProps.arc(Vector3(0, 0.86, 0.02), Vector3.RIGHT, Vector3.BACK, 0.47, 0, TAU, 22), 0.13, 8)
		k.tube([Vector3(0.25, 0.86, -0.42), Vector3(0.4, 0.78, -0.75), Vector3(0.36, 0.62, -1.1)], [0.13, 0.12, 0.05], 7)
		return k.commit(AdventureModels.mat()))

# ---------------------------------------------------------------- objetos

static func dial() -> Mesh:
	return _once("dial", func():
		var k := MeshKit.new()
		k.paint(STONE, 0.92).lathe([Vector2(5.0, -0.8), Vector2(5.0, 0.15), Vector2(4.7, 0.25), Vector2(4.6, 0.25), Vector2(0, 0.28)], 48)
		k.paint(GOLD, 0.28, 0.85, 0.06)
		for r0 in [4.45, 2.1]:
			k.tube(RaceProps.arc(Vector3(0, 0.3, 0), Vector3.RIGHT, Vector3.BACK, r0, 0, TAU, 48), 0.09, 6)
		for i in 8:
			var a := TAU * i / 8.0 + PI / 8.0
			k.tube([Vector3(cos(a) * 2.1, 0.3, sin(a) * 2.1), Vector3(cos(a) * 4.45, 0.3, sin(a) * 4.45)], 0.05, 5)
		k.lathe_at(Vector3(0, 0.2, 0), Vector3(0.0, 1, -0.35), [Vector2(0.55, 0), Vector2(0.4, 0.5), Vector2(0.16, 3.4), Vector2(0, 4.2)], 6)  # aguja
		return k.commit(AdventureModels.living()))

## Gajo del reloj de sol.
static func piece() -> Mesh:
	return _once("piece", func():
		var k := MeshKit.new()
		k.paint(Color("ffc850"), 0.22, 0.85, 0.22)
		var rs := []
		for q in [[2.2, 0.0], [2.2, 0.22], [4.3, 0.22], [4.3, 0.0], [2.2, 0.0]]:
			var ring := PackedVector3Array()
			for j in 9:
				var a := lerpf(-0.34, 0.34, j / 8.0)
				ring.append(Vector3(sin(a) * q[0], q[1], cos(a) * q[0] - 3.2))
			rs.append(ring)
		k.rings(rs, false)
		ReefModels._fix(k)
		k.paint(TURQ, 0.2, 0.0, 0.6).ball(Vector3(0, 0.24, 0.1), Vector3(0.42, 0.16, 0.42), 14, 8)
		for sg in [-1.0, 1.0]:
			k.ball(Vector3(sg * 0.62, 0.22, 0.55), Vector3(0.15, 0.08, 0.15), 8, 6)
		return k.commit(AdventureModels.mat(1.0)))

## Montículo con algo dorado asomando.
static func mound() -> Mesh:
	return _once("mound", func():
		var k := MeshKit.new()
		k.paint(Color("e0a468"), 0.95).lathe([Vector2(1.7, -0.25), Vector2(1.2, 0.18), Vector2(0.6, 0.42), Vector2(0, 0.5)], 20)
		k.paint(GOLD, 0.2, 0.9, 0.35).lathe_at(Vector3(0.1, 0.3, 0.1), Vector3(0.3, 1, 0.1), [Vector2(0.2, 0), Vector2(0.24, 0.3), Vector2(0, 0.55)], 6)
		return k.commit(AdventureModels.living()))

static func vent() -> Mesh:
	return _once("vent", func():
		var k := MeshKit.new()
		for i in 9:
			var a := TAU * i / 9.0
			k.paint(Color("d08a58").darkened(0.05 * (i % 3)), 0.92).ball(Vector3(cos(a) * 1.35, 0.1, sin(a) * 1.35), Vector3(0.5, 0.42 + 0.1 * (i % 2), 0.5), 10, 7)
		k.paint(Color("ffb060"), 0.4, 0.0, 0.5).tube(RaceProps.arc(Vector3(0, 0.12, 0), Vector3.RIGHT, Vector3.BACK, 1.0, 0, TAU, 24), 0.09, 6)
		return k.commit(AdventureModels.living()))

static func kite(v: int) -> Mesh:
	return _once("kite%d" % v, func():
		var k := MeshKit.new()
		var a: Color = [Color("ff5f7a"), Color("4fb0ff"), Color("ffb03f"), Color("9a7aff")][v % 4]
		var b: Color = [Color("ffd86a"), Color("fff0d0"), Color("5fe0b0"), Color("ff9ad0")][v % 4]
		var pts := [Vector3(0, 1.25, 0), Vector3(0.95, 0.25, 0), Vector3(0, -1.45, 0), Vector3(-0.95, 0.25, 0)]
		var mid := Vector3(0, 0.25, 0.22)
		for i in 4:
			k.paint(a if i % 2 == 0 else b, 0.6, 0.0, 0.16)
			for sg in [1.0, -1.0]:
				var o := k.vert(mid + Vector3(0, 0, 0.01 * sg), Vector3(0, 0, sg))
				k.vert(pts[i], Vector3(0, 0, sg))
				k.vert(pts[(i + 1) % 4], Vector3(0, 0, sg))
				k.tri(o, o + 1, o + 2)
			k.paint(Color("fff0d0"), 0.6).tube([pts[i], pts[(i + 1) % 4]], 0.035, 5)
		k.blink = Vector2(0, 0.0)
		var tail := []
		for i in 12:
			tail.append(Vector3(0.28 * sin(i * 0.9), -1.45 - i * 0.24, 0.1 * cos(i * 0.9)))
		k.paint(b, 0.6).tube(tail, 0.03, 4)
		for i in range(2, 12, 3):
			for sg in [-1.0, 1.0]:
				k.paint(a if i % 2 == 0 else b, 0.6, 0.0, 0.15).lathe_at(tail[i], Vector3(sg, 0.2, 0), [Vector2(0.02, 0), Vector2(0.15, 0.3), Vector2(0, 0.32)], 6)
		return k.commit(AdventureModels.mat()))

## Escarabajo de vidrio.
static func bug() -> Mesh:
	return _once("bug", func():
		var k := MeshKit.new()
		var c := Color("3f8fe0")
		k.paint(c, 0.06, 0.45, 0.05).ball(Vector3(0, 0.62, -0.15), Vector3(0.72, 0.55, 0.85), 22, 14)
		k.paint(Color("ffd070"), 0.2, 0.8, 0.1).tube(RaceProps.arc(Vector3(0, 0.62, -0.15), Vector3.BACK, Vector3.UP, 0.60, -0.4, PI + 0.4, 18), 0.04, 5)
		k.paint(c.darkened(0.25), 0.1, 0.4).ball(Vector3(0, 0.5, 0.72), Vector3(0.45, 0.35, 0.35), 16, 10)
		k.paint(GOLD, 0.2, 0.8, 0.1).lathe_at(Vector3(0, 0.6, 1.0), Vector3(0, 0.75, 0.6), [Vector2(0.10, 0), Vector2(0.07, 0.3), Vector2(0, 0.6)], 7)
		for sg in [-1.0, 1.0]:
			k.paint(Color.WHITE, 0.2).ball(Vector3(sg * 0.26, 0.68, 0.92), Vector3.ONE * 0.14, 10, 7)
			k.paint(Color("201828"), 0.1).ball(Vector3(sg * 0.27, 0.69, 1.03), Vector3.ONE * 0.075, 8, 6)
			for i in 3:
				var z := 0.4 - i * 0.45
				k.paint(Color("2a3a6a"), 0.25, 0.3).tube([Vector3(sg * 0.5, 0.45, z), Vector3(sg * 0.95, 0.52, z + 0.1), Vector3(sg * 1.1, 0.0, z + 0.15)], [0.09, 0.075, 0.04], 6)
		return k.commit(AdventureModels.mat(1.0)))

## Tabla para la gran bajada.
static func board(c: Color) -> Mesh:
	return _once("board" + c.to_html(), func():
		var k := MeshKit.new()
		var rs := []
		for q in [[-2.0, 0.02, 0.45], [-1.85, 0.42, 0.28], [-1.3, 0.62, 0.05], [0.0, 0.66, 0.0], [1.3, 0.60, 0.05], [1.95, 0.40, 0.35], [2.15, 0.02, 0.55]]:
			var ring := PackedVector3Array()
			for j in 16:
				var a := TAU * j / 16.0
				ring.append(Vector3(cos(a) * q[1], q[2] + sin(a) * 0.075, q[0]))
			rs.append(ring)
		k.paint(c, 0.22, 0.1).rings(rs)
		k.paint(c.lightened(0.6), 0.25, 0.0, 0.2).tube([Vector3(0, 0.10, -1.4), Vector3(0, 0.085, 0), Vector3(0, 0.12, 1.4)], [0.05, 0.12, 0.05], 6)
		k.paint(GOLD, 0.25, 0.85, 0.05)
		for z in [-0.45, 0.45]:
			k.tube(RaceProps.arc(Vector3(0, 0.05, z), Vector3.RIGHT, Vector3.UP, 0.34, 0.1, PI - 0.1, 10), 0.07, 6)
		return k.commit(AdventureModels.mat(1.0)))

static func ramp() -> Mesh:
	return _once("ramp", func():
		var k := MeshKit.new()
		k.paint(STONE, 0.6)
		var prev := Vector3(0, 0, 9.0)
		for i in range(1, 9):  # curva que sube hacia -Z
			var t := i / 8.0
			var at := Vector3(0, 2.6 * t * t, 9.0 - 9.0 * t)
			var x := Vector3(3.6, 0, 0)
			k.paint(STONE if i % 2 == 0 else STONE.darkened(0.12), 0.6)
			k.quad(prev - x, prev + x, at + x, at - x, Vector3(0, 1, 0.4 * t))
			for sg in [-1.0, 1.0]:
				k.quad(Vector3(sg * 3.6, -1.0, prev.z), prev + x * sg, at + x * sg, Vector3(sg * 3.6, -1.0, at.z), Vector3(sg, 0, 0))
			prev = at
		k.quad(Vector3(-3.6, -1, 0), Vector3(3.6, -1, 0), Vector3(3.6, 2.6, 0), Vector3(-3.6, 2.6, 0), Vector3(0, 0, -1))
		for i in 3:  # flechas
			var z := 6.6 - i * 2.4
			var y := 2.6 * pow(1.0 - z / 9.0, 2.0) + 0.12
			k.paint(TURQ, 0.3, 0.0, 0.7).tube([Vector3(-1.6, y, z + 0.9), Vector3(0, y + 0.12, z - 0.4), Vector3(1.6, y, z + 0.9)], 0.16, 6)
		for sg in [-1.0, 1.0]:
			k.paint(GOLD, 0.25, 0.85, 0.15).tube([Vector3(sg * 3.6, 0.1, 9.0), Vector3(sg * 3.6, 0.8, 4.2), Vector3(sg * 3.6, 2.7, 0)], 0.14, 6)
		return k.commit(AdventureModels.mat()))

static func hoop() -> Mesh:
	return _once("hoop", func():
		var k := MeshKit.new()
		k.paint(GOLD, 0.2, 0.85, 0.3).tube(RaceProps.arc(Vector3.ZERO, Vector3.RIGHT, Vector3.UP, 3.3, 0, TAU, 48), 0.17, 8)
		for i in 12:
			var a := TAU * i / 12.0
			var d := Vector3(cos(a), sin(a), 0)
			k.paint(TURQ if i % 2 == 0 else Color("ffe9a0"), 0.1, 0.0, 0.7).lathe_at(d * 3.35, d, [Vector2(0.2, 0), Vector2(0.24, 0.15), Vector2(0, 0.75)], 6)
		return k.commit(AdventureModels.mat()))

## Remolino de arena: espirales que giran.
static func whirl() -> Mesh:
	return _once("whirl", func():
		var k := MeshKit.new()
		for s in 5:
			var path := []
			var fat := []
			for i in 22:
				var t := i / 21.0
				var a := t * 9.0 + s * TAU / 5.0
				var r0 := 0.5 + 3.2 * t * t
				path.append(Vector3(cos(a) * r0, t * 11.0, sin(a) * r0))
				fat.append(0.10 + 0.42 * sin(PI * t))
			k.paint(Color("e8b078").lightened(0.06 * s), 0.9, 0.0, 0.12).tube(path, fat, 6)
		return k.commit(AdventureModels.mat()))

## Barrera de vidrio que cierra cada misión.
static func barrier() -> Mesh:
	return _once("barrier", func():
		var k := MeshKit.new()
		var r := _rng(12)
		for i in 11:
			var z := -4.6 + i * 0.92
			var tall := r.randf_range(2.8, 5.6)
			k.paint((GLASS[i % 4] as Color).lerp(Color("7a5aff"), 0.35), 0.08, 0.14, 0.14).lathe_at(Vector3(r.randf_range(-0.5, 0.5), -0.4, z), Vector3(r.randf_range(-0.3, 0.3), 1, r.randf_range(-0.35, 0.35)), [Vector2(0.42, 0), Vector2(0.55, tall * 0.6), Vector2(0, tall)], 6)
		return k.commit(AdventureModels.living()))

# ---------------------------------------------------------------- el escorpión

const SHELL := Color("1fa8c0")

static func scorpion() -> Mesh:
	return _once("scorpion", func():
		var k := MeshKit.new()
		k.paint(SHELL, 0.07, 0.25, 0.05).loft([[-4.6, 0.9, 1.6, 2.7, 2.0], [-3.6, 2.0, 1.1, 3.5, 2.2], [-1.5, 2.8, 0.8, 4.3, 2.3], [0.8, 2.9, 0.8, 4.3, 2.3], [2.6, 2.3, 0.9, 3.8, 2.2], [3.6, 1.2, 1.4, 3.0, 2.0], [3.9, 0.1, 2.0, 2.3, 2.0]], 36)
		for i in 5:  # placas del lomo
			var z := -3.4 + i * 1.35
			var w: float = [2.1, 2.6, 2.95, 2.95, 2.5][i]
			k.paint(SHELL.lerp(Color("ff8ad0"), i / 6.0).lightened(0.1), 0.06, 0.3, 0.08).tube(RaceProps.arc(Vector3(0, 2.3, z), Vector3.RIGHT, Vector3.UP, 1.0, -0.15, PI + 0.15, 22).map(func(p): return Vector3(p.x * w, 2.3 + (p.y - 2.3) * 2.15, p.z)), 0.24, 8)
			k.paint(GOLD, 0.2, 0.85, 0.2).lathe_at(Vector3(0, 4.45, z), Vector3(0, 1, -0.4), [Vector2(0.3, 0), Vector2(0, 0.95)], 6)
		for sg in [-1.0, 1.0]:
			for i in 4:  # patas
				var z := 1.7 - i * 1.35
				k.paint(SHELL.darkened(0.2), 0.10, 0.3, 0.03).tube([Vector3(sg * 2.2, 1.9, z), Vector3(sg * 4.0, 3.5 - 0.2 * i, z - 0.3 * i + 0.5), Vector3(sg * 5.4, 1.5, z - 0.5 * i + 0.7), Vector3(sg * 6.0, 0.0, z - 0.6 * i + 0.8)], [0.42, 0.34, 0.24, 0.06], 8)
				k.paint(GOLD, 0.2, 0.85, 0.1).ball(Vector3(sg * 4.0, 3.5 - 0.2 * i, z - 0.3 * i + 0.5), Vector3.ONE * 0.38, 10, 7)
			k.paint(Color("fff2a8"), 0.1, 0.0, 0.85).ball(Vector3(sg * 0.85, 3.0, 3.35), Vector3(0.46, 0.52, 0.3), 16, 11)
			k.paint(Color("201038"), 0.1).ball(Vector3(sg * 0.80, 2.98, 3.62), Vector3(0.17, 0.30, 0.10), 10, 8)
			k.paint(SHELL.darkened(0.35), 0.1, 0.3).tube([Vector3(sg * 0.3, 3.75, 3.45), Vector3(sg * 0.95, 3.75, 3.7), Vector3(sg * 1.5, 4.05, 3.3)], [0.10, 0.2, 0.06], 7)  # ceño
			k.paint(Color("ffd8f0"), 0.1, 0.2, 0.1).lathe_at(Vector3(sg * 0.45, 1.75, 3.7), Vector3(-sg * 0.25, -0.8, 0.5), [Vector2(0.22, 0), Vector2(0, 0.8)], 7)
		return k.commit(AdventureModels.mat(1.0)))

## Pinza: se dibuja en la punta del brazo, abre hacia +Z.
static func claw() -> Mesh:
	return _once("claw", func():
		var k := MeshKit.new()
		k.paint(SHELL.lightened(0.08), 0.06, 0.3, 0.06).ball(Vector3(0, 0, 0.6), Vector3(1.05, 0.8, 1.4), 20, 13)
		for sg in [-1.0, 1.0]:
			k.paint(SHELL.lerp(Color("ff8ad0"), 0.35), 0.06, 0.3, 0.08).tube([Vector3(sg * 0.55, 0, 1.4), Vector3(sg * 1.25, 0, 2.5), Vector3(sg * 0.95, 0, 3.6), Vector3(sg * 0.2, 0, 4.2)], [0.55, 0.5, 0.34, 0.04], 10)
			for i in 3:
				k.paint(GOLD, 0.2, 0.85, 0.15).lathe_at(Vector3(sg * (0.85 - 0.1 * i), 0, 2.1 + i * 0.6), Vector3(-sg, 0, 0.2), [Vector2(0.16, 0), Vector2(0, 0.4)], 6)
		return k.commit(AdventureModels.mat(1.0)))

static func tail_link(t: float) -> Mesh:
	return _once("tail%.2f" % t, func():
		var k := MeshKit.new()
		var r0 := lerpf(1.05, 0.62, t)
		k.paint(SHELL.lerp(Color("ff8ad0"), t * 0.8), 0.06, 0.3, 0.06).ball(Vector3.ZERO, Vector3(r0, r0 * 0.95, r0 * 1.1), 18, 12)
		k.paint(GOLD, 0.2, 0.85, 0.12).tube(RaceProps.arc(Vector3.ZERO, Vector3.RIGHT, Vector3.UP, r0 * 0.99, 0, TAU, 22), 0.09, 6)
		return k.commit(AdventureModels.mat(1.0)))

static func stinger() -> Mesh:
	return _once("stinger", func():
		var k := MeshKit.new()
		k.paint(Color("ff7ad0"), 0.05, 0.2, 0.35).ball(Vector3.ZERO, Vector3(1.05, 1.05, 1.15), 20, 14)
		k.paint(Color("ffd0f0"), 0.05, 0.1, 0.75).lathe_at(Vector3(0, -0.1, 0.8), Vector3(0, -0.45, 1), [Vector2(0.5, 0), Vector2(0.3, 0.8), Vector2(0, 2.0)], 10)
		k.paint(GOLD, 0.2, 0.85, 0.2).tube(RaceProps.arc(Vector3(0, 0, 0.62), Vector3.RIGHT, Vector3.UP, 0.88, 0, TAU, 20), 0.12, 6)
		return k.commit(AdventureModels.mat(1.0)))
