## Criaturas, corales y ruinas del Arrecife de Luna, armados por código. Miran hacia +Z.
class_name ReefModels
extends RefCounted

const TONES := [Color("ff6f8f"), Color("ff9a4a"), Color("ffd04a"), Color("b06fff"), Color("3fd0c0"), Color("ff5fc0")]
const MARBLE := Color("c9d3dc")

static func _once(key: String, make: Callable) -> Mesh:
	return RaceProps._once("arrecife_" + key, make)

static func _rng(s: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = s
	return r

# ---------------------------------------------------------------- corales y plantas

static func _branch(k: MeshKit, r: RandomNumberGenerator, from: Vector3, dir: Vector3, long: float, fat: float, depth: int, tip: Color, base: Color) -> void:
	var mid := from + dir * long * 0.5 + Vector3(r.randfn(), 0, r.randfn()) * long * 0.05
	var to := from + dir * long
	k.paint(base.lerp(tip, 1.0 - depth / 3.0), 0.72, 0.0, 0.0 if depth > 0 else 0.12)
	k.tube([from, mid, to], [fat, fat * 0.85, fat * 0.72], 6)
	if depth == 0:
		k.paint(tip.lightened(0.45), 0.6, 0.0, 0.35).ball(to, Vector3.ONE * fat * 0.85, 6, 4)
		return
	for i in 2 + r.randi() % 2:
		var turn := Vector3(r.randf_range(-1, 1), r.randf_range(0.1, 0.7), r.randf_range(-1, 1))
		_branch(k, r, to, (dir * 0.75 + turn * 0.8).normalized(), long * 0.76, fat * 0.74, depth - 1, tip, base)

## Cuerno de ciervo: ramas que se abren.
static func staghorn(v: int) -> Mesh:
	return _once("staghorn%d" % v, func():
		var r := _rng(v)
		var k := MeshKit.new()
		var c: Color = TONES[v % 6]
		for i in 5:
			var a := TAU * i / 5.0 + r.randf()
			_branch(k, r, Vector3(cos(a) * 0.15, -0.2, sin(a) * 0.15), Vector3(cos(a) * 0.6, 1.0, sin(a) * 0.6).normalized(), 0.75, 0.16, 3, c, c.darkened(0.35))
		return k.commit(AdventureModels.living()))

## Cerebro: media esfera con surcos.
static func brain(v: int) -> Mesh:
	return _once("brain%d" % v, func():
		var k := MeshKit.new()
		var c: Color = [Color("d8b06a"), Color("8fc08a"), Color("d88aa8")][v % 3]
		var f := FastNoiseLite.new()
		f.seed = v
		f.frequency = 0.9
		f.fractal_type = FastNoiseLite.FRACTAL_NONE
		var segs := 60
		var stacks := 30
		var rs := []
		for i in stacks + 1:
			var t := PI * 0.62 * (1.0 - float(i) / stacks)
			var ring := PackedVector3Array()
			for j in segs:
				var a := TAU * j / segs
				var d := Vector3(cos(a) * sin(t), cos(t), sin(a) * sin(t))
				var g := absf(f.get_noise_3dv(d * 5.0))
				ring.append(d * Vector3(1.25, 1.0, 1.25) * (1.0 - 0.10 * smoothstep(0.22, 0.0, g)))
			rs.append(ring)
		k.paint(c, 0.8).rings(rs)
		for i in k.v.size():  # los surcos quedan más oscuros
			var g := absf(f.get_noise_3dv(k.v[i] / Vector3(1.25, 1.0, 1.25) * 5.0))
			var q := c.darkened(0.55).lerp(c.lightened(0.15), smoothstep(0.02, 0.22, g))
			k.c[i] = Color(q.r, q.g, q.b, 0.05)
			if k.v[i].y > 0.25 and k.n[i].y < 0.0:
				k.n[i] = -k.n[i]
		_fix(k)
		return k.commit(AdventureModels.living()))

## Tubos de esponja: ramillete de chimeneas con el borde claro.
static func tubes(v: int) -> Mesh:
	return _once("tubes%d" % v, func():
		var r := _rng(20 + v)
		var k := MeshKit.new()
		var c: Color = TONES[(v + 3) % 6]
		for i in 9:
			var a := i * 2.4
			var q := 0.16 * sqrt(i) * 1.6
			var tall := r.randf_range(0.9, 2.1) * (1.0 - 0.04 * i)
			var fat := r.randf_range(0.17, 0.27)
			var up := Vector3(cos(a) * 0.22, 1, sin(a) * 0.22)
			k.paint(c.darkened(0.1 * r.randf()), 0.78).lathe_at(Vector3(cos(a) * q, -0.2, sin(a) * q), up, [Vector2(fat * 0.8, 0), Vector2(fat * 0.9, tall * 0.5), Vector2(fat * 1.15, tall * 0.96)], 14)
			k.paint(c.lightened(0.45), 0.6, 0.0, 0.25).lathe_at(Vector3(cos(a) * q, -0.2, sin(a) * q), up, [Vector2(fat * 1.15, tall * 0.96), Vector2(fat * 1.1, tall * 1.02), Vector2(fat * 0.85, tall)], 14)
			k.paint(c.darkened(0.65), 0.9).lathe_at(Vector3(cos(a) * q, -0.2, sin(a) * q), up, [Vector2(fat * 0.95, tall * 0.93), Vector2(fat * 0.5, tall * 0.95), Vector2(0, tall * 0.96)], 14)
		return k.commit(AdventureModels.living()))

## Abanico de mar: red de nervaduras en un plano.
static func fan(v: int) -> Mesh:
	return _once("fan%d" % v, func():
		var r := _rng(40 + v)
		var k := MeshKit.new()
		k.blink = Vector2(0, 1.1)
		var c: Color = [Color("b04fe0"), Color("ff5f7a"), Color("ffb03f")][v % 3]
		for i in 23:
			var a := lerpf(-1.25, 1.25, i / 22.0)
			var long := 2.3 * (0.8 + 0.2 * cos(a * 1.4)) * r.randf_range(0.88, 1.05)
			var path := []
			for j in 7:
				var t := j / 6.0
				path.append(Vector3(sin(a * (0.45 + 0.55 * t)) * long * t, -0.1 + cos(a * (0.45 + 0.55 * t)) * long * t, 0.10 * sin(i * 1.7 + t * 5.0) * t + 0.35 * t * t))
			k.paint(c.lerp(c.lightened(0.4), absf(a) * 0.4), 0.7, 0.0, 0.10).tube(path, [0.075, 0.055, 0.045, 0.038, 0.032, 0.028, 0.012], 5)
		for ring in 11:  # arcos que cruzan las nervaduras
			var q := 0.45 + ring * 0.17
			var path := []
			for j in 25:
				var a := lerpf(-1.15, 1.15, j / 24.0)
				path.append(Vector3(sin(a) * q, -0.1 + cos(a) * q, 0.35 * (q / 2.3) * (q / 2.3)))
			k.paint(c.lightened(0.18), 0.7, 0.0, 0.10).tube(path, 0.022, 4)
		return k.commit(AdventureModels.living()))

## Mesa: platos apilados.
static func table(v: int) -> Mesh:
	return _once("table%d" % v, func():
		var r := _rng(60 + v)
		var k := MeshKit.new()
		var c: Color = [Color("6fb0c8"), Color("c8906f"), Color("9a8fe0")][v % 3]
		k.paint(c.darkened(0.4), 0.85).tube([Vector3(0, -0.3, 0), Vector3(0.05, 0.6, 0), Vector3(0, 1.5, 0)], [0.42, 0.24, 0.3], 10)
		for i in 3:
			var w := 1.7 - 0.38 * i
			var y := 0.65 + 0.45 * i
			var rs := []
			for q in [[0.1, -0.12], [w * 0.7, -0.05], [w, 0.12], [w * 1.03, 0.19], [w * 0.96, 0.21], [w * 0.5, 0.25], [0.02, 0.27]]:
				var ring := PackedVector3Array()
				for j in 40:
					var a := TAU * j / 40.0
					var wob := 1.0 + (0.07 * sin(a * 7.0 + i) + 0.05 * sin(a * 13.0 + v)) * smoothstep(0.3, 1.0, q[0] / w)
					ring.append(Vector3(cos(a) * q[0] * wob + 0.3 * sin(i * 2.0), y + q[1], sin(a) * q[0] * wob))
				rs.append(ring)
			k.paint(c.lightened(0.1 * i), 0.75, 0.0, 0.03).rings(rs)
			for j in 22:
				var a := j * 2.4
				var d := w * 0.9 * sqrt((j + 0.5) / 22.0)
				k.paint(c.lightened(0.5), 0.6, 0.0, 0.2).ball(Vector3(cos(a) * d + 0.3 * sin(i * 2.0), y + 0.25, sin(a) * d), Vector3.ONE * r.randf_range(0.04, 0.08), 6, 4)
		return k.commit(AdventureModels.living()))

## Anémona: tentáculos que se mecen con la punta clara.
static func anemone(v: int, big := false) -> Mesh:
	return _once("anemone%d%s" % [v, big], func():
		var r := _rng(80 + v)
		var k := MeshKit.new()
		var c: Color = [Color("ff8fb8"), Color("8fe0a0"), Color("c0a0ff")][v % 3]
		k.paint(Color("c86a8a"), 0.7).lathe([Vector2(0.75, -0.3), Vector2(0.6, 0.15), Vector2(0.85, 0.55), Vector2(0.4, 0.6), Vector2(0, 0.55)], 20)
		for i in 90 if big else 42:
			var a := i * 2.4
			var q := sqrt((i + 0.5) / (90.0 if big else 42.0))
			var d := Vector3(cos(a) * q, 0, sin(a) * q)
			var long := r.randf_range(0.7, 1.05)
			k.blink = Vector2(0, 2.0)
			k.paint(c.darkened(0.25), 0.5, 0.0, 0.05).tube([d * 0.7 + Vector3(0, 0.5, 0), d * 1.0 + Vector3(0, 0.5 + long * 0.5, 0), d * 1.35 + Vector3(sin(i) * 0.1, 0.45 + long * (1.0 - 0.45 * q), cos(i) * 0.1)], [0.075, 0.065, 0.05], 6)
			k.paint(c.lightened(0.4), 0.35, 0.0, 0.5).ball(d * 1.35 + Vector3(sin(i) * 0.1, 0.45 + long * (1.0 - 0.45 * q), cos(i) * 0.1), Vector3.ONE * 0.085, 7, 5)
		return k.commit(AdventureModels.living()))

## Alga gigante: cinta con hojas a los costados.
static func kelp(v: int) -> Mesh:
	return _once("kelp%d" % v, func():
		var r := _rng(100 + v)
		var k := MeshKit.new()
		for s in 3:
			var x := r.randf_range(-0.7, 0.7)
			var z := r.randf_range(-0.7, 0.7)
			var tall := r.randf_range(9.0, 15.0)
			var path := []
			for j in 12:
				var t := j / 11.0
				path.append(Vector3(x + sin(t * 5.0 + s) * 0.35, -0.3 + tall * t, z + cos(t * 4.0 + s) * 0.35))
			k.blink = Vector2(0, 1.3)
			k.paint(Color("6f8a2f"), 0.6).tube(path, 0.07, 6)
			for j in range(1, 46):
				var t := j / 46.0
				var p := Vector3(x + sin(t * 5.0 + s) * 0.35, -0.3 + tall * t, z + cos(t * 4.0 + s) * 0.35)
				var a := j * 2.4
				var d := Vector3(cos(a), 0.35, sin(a))
				var side := Vector3(-d.z, 0, d.x) * 0.15
				var long := r.randf_range(0.8, 1.4)
				k.paint(Color("8fae3a").lerp(Color("4f8a3a"), r.randf()), 0.45, 0.0, 0.03)
				for up in [1.0, -1.0]:
					var nor: Variant = (Vector3.UP + d * 0.4) * up
					var o := k.vert(p, nor)
					k.vert(p + d * long * 0.4 + side, nor)
					k.vert(p + d * long * 0.4 - side, nor)
					k.vert(p + d * long * 0.8 + side * 0.8 + Vector3(0, -0.12, 0), nor)
					k.vert(p + d * long * 0.8 - side * 0.8 + Vector3(0, -0.12, 0), nor)
					k.vert(p + d * long * 1.05 + Vector3(0, -0.32, 0), nor)
					for q in [[0, 1, 2], [1, 3, 2], [2, 3, 4], [3, 5, 4]]:
						k.tri(o + q[0], o + q[1], o + q[2])
				if j % 4 == 0:
					k.paint(Color("c8c04a"), 0.35, 0.0, 0.1).ball(p + d * 0.12, Vector3.ONE * 0.1, 7, 5)
		return k.commit(AdventureModels.living()))

## Torre de roca vestida de coral. r, h: lo que ocupa de verdad (ReefMap.solids).
static func stack(r0: float, h: float, v: int) -> Mesh:
	return _once("stack%.1f_%.1f_%d" % [r0, h, v], func():
		var r := _rng(v)
		var k := MeshKit.new()
		var y := -0.6
		var i := 0
		while y < h:
			var t := clampf(y / h, 0.0, 1.0)
			var w := r0 * lerpf(1.15, 0.78, t) * r.randf_range(0.88, 1.06)
			AdventureLook.rock(k, Vector3(r.randf_range(-0.2, 0.2), y + 0.7, r.randf_range(-0.2, 0.2)), Vector3(w, 1.25, w), Color("8a8296").darkened(0.12 * r.randf()), 0.26, 22, 14, 0.75)
			y += 1.35
			i += 1
		for q in 34:  # costra de colores: discos, bolitas y tubitos
			var a := q * 2.4
			var t := (q + 0.5) / 34.0
			var d := Vector3(cos(a), 0, sin(a))
			var p := d * r0 * lerpf(1.08, 0.72, t) + Vector3(0, h * t, 0)
			var c: Color = TONES[(q + v) % 6]
			match q % 4:
				0: k.paint(c, 0.75, 0.0, 0.08).lathe_at(p, d + Vector3(0, 1.4, 0), [Vector2(0.05, -0.05), Vector2(0.55, 0.05), Vector2(0.62, 0.13), Vector2(0.5, 0.16), Vector2(0, 0.2)], 16)
				1:
					for j in 7:
						k.paint(c.lightened(0.05 * j), 0.7, 0.0, 0.1).ball(p + Vector3(r.randfn(), r.randfn(), r.randfn()) * 0.18, Vector3.ONE * r.randf_range(0.12, 0.24), 9, 6)
				2: _branch(k, r, p - d * 0.1, (d + Vector3(0, 0.8, 0)).normalized(), 0.38, 0.085, 2, c, c.darkened(0.3))
				3:
					for j in 4:
						k.paint(c, 0.7).lathe_at(p + Vector3(r.randfn(), r.randfn(), r.randfn()) * 0.14, d + Vector3(0, 0.7, 0), [Vector2(0.08, 0), Vector2(0.11, 0.42), Vector2(0.07, 0.40), Vector2(0, 0.3)], 9)
		return k.commit(AdventureModels.living()))

## Coral farol: dormido es una rama gris; despierto, una flor de luz.
static func coral_lamp(v: int, lit: bool) -> Mesh:
	return _once("lamp%d%s" % [v, lit], func():
		var r := _rng(v)
		var k := MeshKit.new()
		var c: Color = TONES[v % 6] if lit else Color("66708c")
		k.paint(c.darkened(0.3), 0.7).lathe([Vector2(0.3, -0.5), Vector2(0.2, -0.2), Vector2(0.42, 0.05)], 12)
		for ring in 2:
			for i in 9:
				var a := TAU * (i + ring * 0.5) / 9.0
				var d := Vector3(cos(a), 0, sin(a))
				var out := (0.95 if ring == 0 else 0.6) if lit else 0.35
				k.paint(c.lightened(0.15 * ring), 0.5, 0.0, 0.45 if lit else 0.0).tube([d * 0.2, d * out * 0.7 + Vector3(0, 0.35 + 0.2 * ring, 0), d * out + Vector3(0, (0.55 if lit else 0.9) + 0.3 * ring, 0)], [0.13, 0.12, 0.05], 8)
				if lit:
					k.paint(Color("fff6d8"), 0.3, 0.0, 1.0).ball(d * out + Vector3(0, 0.6 + 0.3 * ring, 0), Vector3.ONE * 0.1, 8, 6)
		k.paint(Color("fff0b0") if lit else Color("4a5270"), 0.2, 0.0, 1.0 if lit else 0.05).ball(Vector3(0, 0.32, 0), Vector3(0.26, 0.3, 0.26), 14, 10)
		return k.commit(AdventureModels.mat(0.4)))

static func black_coral() -> Mesh:
	return _once("black", func():
		var r := _rng(8)
		var k := MeshKit.new()
		for i in 13:
			var z := -4.8 + i * 0.8
			_branch(k, r, Vector3(r.randf_range(-0.5, 0.5), -0.5, z), Vector3(r.randf_range(-0.2, 0.2), 1.0, r.randf_range(-0.4, 0.4)).normalized(), 2.5, 0.26, 3, Color("8a5fc0"), Color("2c2440"))
		return k.commit(AdventureModels.mat(0.3)))

# ---------------------------------------------------------------- la ciudad hundida

static func stump() -> Mesh:
	return _once("stump", func():
		var k := MeshKit.new()
		k.paint(MARBLE, 0.8).lathe([Vector2(1.55, 0), Vector2(1.55, 0.45), Vector2(1.2, 0.6), Vector2(1.08, 0.9), Vector2(1.04, 2.2), Vector2(0.9, 2.6), Vector2(0.45, 2.45), Vector2(0, 2.7)], 20)
		for i in 6:  # corales que le crecieron encima
			var a := i * 1.05
			var d := Vector3(cos(a), 0, sin(a))
			k.paint(TONES[i % 6], 0.7).tube([d * 0.5 + Vector3(0, 2.4, 0), d * 0.8 + Vector3(0, 2.9, 0), d * 1.0 + Vector3(0, 3.2 + 0.15 * (i % 3), 0)], [0.14, 0.11, 0.07], 6)
		return k.commit(AdventureModels.living()))

static func pillar(broken: bool) -> Mesh:
	return _once("pillar%s" % broken, func():
		var k := MeshKit.new()
		var h := 5.6 if broken else 8.6
		k.paint(MARBLE, 0.9).box(Vector3(0, 0.0, 0), Vector3(2.9, 0.7, 2.9))
		k.paint(MARBLE.lightened(0.05), 0.9).lathe([Vector2(1.3, 0.35), Vector2(1.35, 0.6), Vector2(1.12, 0.8)], 24)
		var rs := []
		for q in 9:  # fuste acanalado
			var ring := PackedVector3Array()
			for j in 48:
				var a := TAU * j / 48.0
				ring.append(Vector3(cos(a), 0, sin(a)) * (1.0 - 0.012 * q) * (1.0 - 0.07 * absf(sin(a * 8.0))) + Vector3(0, 0.8 + (h - 0.8) * q / 8.0 + (0.5 * sin(a * 2.0) if broken and q == 8 else 0.0), 0))
			rs.append(ring)
		k.paint(MARBLE, 0.9).rings(rs)
		if not broken:
			k.lathe([Vector2(1.0, h), Vector2(1.35, h + 0.35), Vector2(1.4, h + 0.5)], 24)
			k.box(Vector3(0, h + 0.75, 0), Vector3(3.0, 0.5, 3.0))
			k.paint(Color("ffd98a"), 0.3, 0.7, 0.1).lathe([Vector2(1.13, h - 0.3), Vector2(1.2, h - 0.18), Vector2(1.13, h - 0.06)], 24)
		for i in 9:  # corales que la fueron cubriendo
			var a := i * 2.4
			var p := Vector3(cos(a) * 1.0, 0.8 + i * h * 0.085, sin(a) * 1.0)
			_branch(k, _rng(i), p, Vector3(cos(a), 0.7, sin(a)).normalized(), 0.32, 0.075, 2, TONES[i % 6], TONES[i % 6].darkened(0.3))
		return k.commit(AdventureModels.living()))

## Puerta de la ciudad / arco de la avenida (cruza en Z).
static func gate() -> Mesh:
	return _once("gate", func():
		var k := MeshKit.new()
		for sg in [-1.0, 1.0]:
			k.paint(MARBLE, 0.9).box(Vector3(0, 3.2, sg * 5.6), Vector3(2.0, 6.6, 1.9))
			k.box(Vector3(0, 6.7, sg * 5.6), Vector3(2.5, 0.5, 2.5))
			k.paint(Color("ffd98a"), 0.3, 0.7, 0.12).lathe_at(Vector3(1.03, 4.4, sg * 5.6), Vector3.RIGHT, [Vector2(0.62, 0), Vector2(0.55, 0.1), Vector2(0, 0.14)], 20)
			k.paint(Color("8dfff0"), 0.2, 0.0, 0.8).ball(Vector3(1.15, 4.4, sg * 5.6), Vector3(0.12, 0.3, 0.3), 12, 8)
		for i in 13:
			var a := PI * (i + 0.5) / 13.0
			k.paint(MARBLE.darkened(0.05 * (i % 2)), 0.9)
			k.xf = Transform3D(Basis(Vector3.RIGHT, a - PI * 0.5), Vector3(0, 6.8 + sin(a) * 3.0, -cos(a) * 5.6))
			k.box(Vector3.ZERO, Vector3(1.9, 1.3, 1.65))
		k.xf = Transform3D.IDENTITY
		k.paint(Color("ffd98a"), 0.3, 0.7, 0.15)
		for i in 9:  # concha dorada en la clave
			var a := lerpf(-1.1, 1.1, i / 8.0)
			k.tube([Vector3(1.15, 9.2, 0), Vector3(1.25, 9.2 + cos(a) * 0.8, sin(a) * 0.8), Vector3(1.1, 9.2 + cos(a) * 1.4, sin(a) * 1.4)], [0.12, 0.2, 0.1], 7)
		for i in 10:
			var a := PI * (i + 0.5) / 10.0
			_branch(k, _rng(i), Vector3(0.6 * sin(i * 2.0), 7.5 + sin(a) * 3.0, -cos(a) * 5.9), Vector3(0.3 * sin(i), 1.0, -cos(a)).normalized(), 0.4, 0.09, 2, TONES[i % 6], TONES[i % 6].darkened(0.3))
		return k.commit(AdventureModels.living()))

## Casa con cúpula, para el fondo de la ciudad.
static func dome(v: int) -> Mesh:
	return _once("dome%d" % v, func():
		var k := MeshKit.new()
		var w := 5.0 + v
		k.paint(MARBLE.darkened(0.08), 0.9).lathe([Vector2(w + 0.6, -1.0), Vector2(w + 0.6, 0.6), Vector2(w, 0.7), Vector2(w, 5.4), Vector2(w + 0.5, 5.6), Vector2(w + 0.5, 6.1), Vector2(w * 0.96, 6.2)], 40)
		var top := []
		for i in 9:
			var a := PI * 0.5 * i / 8.0
			top.append(Vector2(cos(a) * w * 0.95, 6.2 + sin(a) * w * 0.8))
		k.paint(Color("5fb8b0").darkened(0.1 * v), 0.6, 0.3).lathe(top, 40)
		for i in 12:
			var a := TAU * i / 12.0
			var path := []
			for j in 8:
				var b := PI * 0.5 * j / 7.0
				path.append(Vector3(cos(a) * cos(b) * w * 0.97, 6.2 + sin(b) * w * 0.82, sin(a) * cos(b) * w * 0.97))
			k.paint(Color("ffd98a"), 0.3, 0.7, 0.05).tube(path, 0.12, 6)
			var d := Vector3(cos(a), 0, sin(a))  # ventanas con luz
			k.paint(Color("ffe9a8"), 0.3, 0.0, 0.7).tube([d * (w + 0.02) + Vector3(0, 1.8, 0), d * (w + 0.02) + Vector3(0, 3.8, 0)], 0.42, 9)
			k.paint(MARBLE, 0.9).tube([d.rotated(Vector3.UP, 0.26) * (w + 0.15) + Vector3(0, 0.6, 0), d.rotated(Vector3.UP, 0.26) * (w + 0.15) + Vector3(0, 5.5, 0)], 0.34, 10)
		k.paint(Color("ffd98a"), 0.3, 0.7, 0.2).lathe([Vector2(0.4, 6.1 + w * 0.8), Vector2(0.55, 6.6 + w * 0.8), Vector2(0.2, 7.0 + w * 0.8), Vector2(0, 8.4 + w * 0.8)], 12)
		return k.commit(AdventureModels.living()))

## Rueda de la ciudad: gira alrededor de Y. Las flechas dicen para dónde nadar.
static func wheel(sister := false) -> Mesh:
	return _once("wheel%s" % sister, func():
		var k := MeshKit.new()
		var gold := Color("e0b45a")
		k.paint(gold, 0.35, 0.6).tube(RaceProps.arc(Vector3(0, 1.5, 0), Vector3.RIGHT, Vector3.BACK, 3.0, 0, TAU, 56), 0.24, 12)
		k.tube(RaceProps.arc(Vector3(0, 1.5, 0), Vector3.RIGHT, Vector3.BACK, 1.2, 0, TAU, 32), 0.18, 10)
		k.lathe([Vector2(0.75, 0.9), Vector2(0.85, 1.4), Vector2(0.6, 1.9), Vector2(0.3, 2.3), Vector2(0, 2.4)], 20)
		for i in 8:
			var d := Vector3(cos(TAU * i / 8.0), 0, sin(TAU * i / 8.0))
			k.paint(gold.darkened(0.1), 0.4, 0.6).tube([d * 0.6 + Vector3(0, 1.5, 0), d * 3.9 + Vector3(0, 1.5, 0)], [0.2, 0.13], 9)
			k.paint(Color("8a5a3a"), 0.7).ball(d * 4.0 + Vector3(0, 1.5, 0), Vector3.ONE * 0.3, 12, 8)
			var s := Vector3(-d.z, 0, d.x)  # flecha en el sentido del giro
			var p := d.rotated(Vector3.UP, -0.39) * 2.1 + Vector3(0, 1.62, 0)
			s = s.rotated(Vector3.UP, -0.39)
			k.paint(Color("9a3cff") if sister else Color("8dfff0"), 0.2, 0.0, 0.7 if sister else 0.9).lathe_at(p - s * 0.1, s, [Vector2(0.34, 0), Vector2(0, 0.8)], 4)
		if sister:
			k.paint(Color("9a3cff"), 0.3, 0.0, 0.7).tube(RaceProps.arc(Vector3(0, 1.78, 0), Vector3.RIGHT, Vector3.BACK, 3.0, 0, TAU, 56), 0.13, 8)
		return k.commit(AdventureModels.mat(0.8)))

static func wheel_base() -> Mesh:
	return _once("wheelbase", func():
		var k := MeshKit.new()
		k.paint(MARBLE, 0.9).lathe([Vector2(6.0, -0.6), Vector2(6.0, 0.10), Vector2(5.7, 0.16), Vector2(2.2, 0.17), Vector2(2.0, 0.5), Vector2(1.0, 0.6), Vector2(0.9, 1.1), Vector2(0, 1.12)], 48)
		for i in 24:
			var a := TAU * i / 24.0
			k.paint(Color("8dfff0"), 0.3, 0.0, 0.5).ball(Vector3(cos(a) * 5.3, 0.17, sin(a) * 5.3), Vector3(0.14, 0.05, 0.14), 8, 5)
		return k.commit(AdventureModels.living()))

# ---------------------------------------------------------------- almejas

## Una valva; la de arriba es la misma dada vuelta. Bisagra en el origen, abre hacia +Z.
static func shell(top: bool, tone := Color("b08fd0"), glow := 0.0) -> Mesh:
	return _once("shell%s%s" % [top, tone.to_html()], func():
		var k := MeshKit.new()
		var up := 1.0 if top else -1.0
		for side in [[1.0, tone, 0.75], [0.86, Color("ffd8e6"), 0.25]]:  # afuera y nácar adentro
			var rs := []
			for i in 11:
				var t := i / 10.0
				var ring := PackedVector3Array()
				for j in 45:
					var a := lerpf(-1.35, 1.35, j / 44.0)
					var rib := 1.0 + 0.07 * cos(j * TAU / 5.0) * t
					var long := 2.1 * t * rib * (1.0 - 0.12 * a * a)
					ring.append(Vector3(sin(a) * long * 0.95, up * side[0] * (0.62 * sin(t * PI * 0.86) * rib + 0.05), cos(a) * long))
				rs.append(ring)
			k.paint(side[1], side[2], 0.0, 0.04)
			var from := k.v.size()
			k.rings(rs, false)
			for q in range(from, k.v.size()):  # la de adentro mira hacia adentro
				if (k.n[q].y * up > 0.0) != (side[0] > 0.9):
					k.n[q] = -k.n[q]
				if side[0] > 0.9:
					var band := 0.5 + 0.5 * sin(k.v[q].length() * 9.0)
					var c: Color = (side[1] as Color).lerp(tone.darkened(0.55), band * 0.5)
					k.c[q] = Color(c.r, c.g, c.b, glow)
			_fix(k)
		return k.commit(AdventureModels.mat(0.6)))

## Rehace el sentido de los triángulos según las normales (después de darlas vuelta).
static func _fix(k: MeshKit) -> void:
	for i in range(0, k.idx.size(), 3):
		var a := k.idx[i]
		var b := k.idx[i + 1]
		var d := k.idx[i + 2]
		if (k.v[b] - k.v[a]).cross(k.v[d] - k.v[a]).dot(k.n[a] + k.n[b] + k.n[d]) > 0.0:
			k.idx[i + 1] = d
			k.idx[i + 2] = b

static func tongue() -> Mesh:
	return _once("tongue", func():
		var k := MeshKit.new()
		k.paint(Color("ff8fb0"), 0.35, 0.0, 0.1).ball(Vector3(0, 0.0, 1.0), Vector3(1.2, 0.24, 0.85), 20, 9)
		for sg in [-1.0, 1.0]:  # ojitos dormilones
			k.paint(Color("ffc0d0"), 0.4).ball(Vector3(sg * 0.42, 0.42, 1.25), Vector3(0.2, 0.26, 0.2), 12, 8)
			k.paint(Color.WHITE, 0.12).ball(Vector3(sg * 0.42, 0.48, 1.36), Vector3(0.14, 0.16, 0.12), 12, 8)
			k.paint(Color("20142c"), 0.05).ball(Vector3(sg * 0.42, 0.47, 1.45), Vector3(0.07, 0.09, 0.05), 8, 6)
		return k.commit(AdventureModels.mat(0.5)))

static func light_orb() -> Mesh:
	return _once("orb", func():
		var k := MeshKit.new()
		k.paint(Color("fff2c0"), 0.2, 0.0, 1.0).ball(Vector3.ZERO, Vector3.ONE * 0.36, 16, 11)
		for i in 3:
			var x := Vector3.RIGHT.rotated(Vector3(0.3, 1, 0.2 * i).normalized(), i * 1.05)
			k.paint(Color("ffd98a"), 0.3, 0.5, 0.6).tube(RaceProps.arc(Vector3.ZERO, x, Vector3.UP, 0.62, 0, TAU, 28), 0.035, 6)
		return k.commit(AdventureModels.mat(0.5)))

# ---------------------------------------------------------------- peces y criaturas

static func fish(v: int) -> Mesh:
	return _once("fish%d" % v, func():
		var k := MeshKit.new()
		var c: Color = [Color("ffb02f"), Color("ff6f9f"), Color("5fc8ff"), Color("a0f06f")][v % 4]
		var d: Color = [Color("ffffff"), Color("ffe08a"), Color("22409a"), Color("fff6d0")][v % 4]
		k.paint(c, 0.3, 0.0, 0.18).loft([[-0.55, 0.03, -0.06, 0.06, 2.0], [-0.35, 0.09, -0.17, 0.18, 2.0], [-0.05, 0.16, -0.30, 0.32, 2.0], [0.25, 0.16, -0.27, 0.27, 2.0], [0.48, 0.09, -0.13, 0.13, 2.0], [0.56, 0.0, 0.0, 0.0, 2.0]], 18)
		k.paint(d, 0.3, 0.0, 0.2)
		for z in [-0.22, 0.14]:
			k.loft([[z - 0.06, 0.155, -0.30, 0.315, 2.0], [z + 0.06, 0.168, -0.31, 0.325, 2.0]], 18)
		k.paint(c.lightened(0.25), 0.4, 0.0, 0.25)
		for q in [[Vector3(0, 0.0, -0.5), Vector3(0, 0.34, -1.0)], [Vector3(0, 0.0, -0.5), Vector3(0, -0.34, -1.0)], [Vector3(0, 0.25, 0.1), Vector3(0, 0.55, -0.25)], [Vector3(0, -0.22, 0.05), Vector3(0, -0.46, -0.22)]]:
			k.loft([[q[0].z, 0.03, q[0].y - 0.09, q[0].y + 0.09, 2.0], [(q[0].z + q[1].z) * 0.5, 0.025, (q[0].y + q[1].y) * 0.5 - 0.13, (q[0].y + q[1].y) * 0.5 + 0.13, 2.0], [q[1].z, 0.01, q[1].y - 0.05, q[1].y + 0.05, 2.0]], 10)
		for sg in [-1.0, 1.0]:
			k.paint(Color.WHITE, 0.1).ball(Vector3(sg * 0.13, 0.08, 0.34), Vector3(0.05, 0.085, 0.085), 10, 7)
			k.paint(Color("101020"), 0.05).ball(Vector3(sg * 0.165, 0.08, 0.36), Vector3(0.03, 0.05, 0.05), 8, 6)
		return k.commit(AdventureLook.toy(4, 0.8)))

## Anguila eléctrica, por tramos: la cabeza y un eslabón que se repite.
static func eel_head() -> Mesh:
	return _once("eelhead", func():
		var k := MeshKit.new()
		var c := Color("3a4fa8")
		k.paint(c, 0.3).loft([[-0.5, 0.36, -0.36, 0.40, 2.0], [0.0, 0.44, -0.36, 0.46, 2.0], [0.5, 0.36, -0.28, 0.32, 2.2], [0.85, 0.18, -0.16, 0.14, 2.2], [0.92, 0.0, -0.01, -0.01, 2.0]], 20)
		k.paint(Color("ffe45c"), 0.2, 0.0, 1.0)
		for sg in [-1.0, 1.0]:
			k.ball(Vector3(sg * 0.30, 0.22, 0.42), Vector3(0.11, 0.14, 0.11), 10, 7)
			k.tube([Vector3(sg * 0.42, 0.0, -0.45), Vector3(sg * 0.44, 0.05, 0.0), Vector3(sg * 0.36, -0.02, 0.4)], 0.04, 6)
			k.paint(Color("20142c"), 0.4).tube([Vector3(sg * 0.42, 0.44, 0.3), Vector3(sg * 0.2, 0.34, 0.56)], 0.045, 5)
			k.paint(Color("ffe45c"), 0.2, 0.0, 1.0)
		k.paint(Color.WHITE, 0.3)
		for i in 6:
			k.lathe_at(Vector3(-0.2 + i * 0.08, -0.10, 0.82 - 0.03 * absf(i - 2.5)), Vector3(0, -1, 0.3), [Vector2(0.03, 0), Vector2(0, 0.12)], 5)
		return k.commit(AdventureModels.mat(0.9)))

static func eel_link(t: float) -> Mesh:
	return _once("eellink%.2f" % t, func():
		var k := MeshKit.new()
		var w := lerpf(0.36, 0.08, t * t)
		k.paint(Color("3a4fa8").lerp(Color("5f3fa0"), t), 0.3).loft([[-0.42, w * 0.9, -w, w * 1.05, 2.0], [0.0, w, -w, w * 1.1, 2.0], [0.42, w * 0.98, -w, w * 1.05, 2.0]], 16)
		k.paint(Color("7f6fe0"), 0.35, 0.0, 0.15).loft([[-0.4, 0.03, w * 0.9, w * 1.9, 2.0], [0.0, 0.04, w * 0.9, w * 2.2, 2.0], [0.4, 0.03, w * 0.9, w * 1.9, 2.0]], 8)
		k.paint(Color("ffe45c"), 0.2, 0.0, 1.0)
		for sg in [-1.0, 1.0]:
			k.tube([Vector3(sg * w * 1.0, 0, -0.42), Vector3(sg * w * 1.03, 0.04, 0.42)], 0.035, 5)
		return k.commit(AdventureModels.mat(0.9)))

## Medusa farol: campana grande con luz adentro.
static func lamp_jelly() -> Mesh:
	return _once("lampjelly", func():
		var k := MeshKit.new()
		var c := Color("8fd8ff")
		var prof := []
		for i in 13:
			var a := PI * 0.5 * i / 12.0
			prof.append(Vector2(cos(a) * 1.9, sin(a) * 1.7))
		k.paint(c, 0.15, 0.0, 0.42).lathe(prof, 36)
		k.paint(c.lightened(0.4), 0.2, 0.0, 0.7)
		for i in 18:  # borde ondulado y costillas de luz
			var a := TAU * i / 18.0
			k.ball(Vector3(cos(a) * 1.85, -0.05, sin(a) * 1.85), Vector3(0.34, 0.24, 0.34), 10, 7)
			if i % 2 == 0:
				var path := []
				for j in 8:
					var b := PI * 0.5 * j / 7.0
					path.append(Vector3(cos(a) * cos(b) * 1.93, sin(b) * 1.73, sin(a) * cos(b) * 1.93))
				k.tube(path, 0.05, 5)
		k.paint(Color("fff4c0"), 0.2, 0.0, 1.0).ball(Vector3(0, 0.35, 0), Vector3(0.75, 0.6, 0.75), 18, 12)
		for i in 16:
			var a := TAU * i / 16.0
			var d := Vector3(cos(a), 0, sin(a))
			var long := 2.6 + 0.9 * sin(i * 1.9)
			k.paint(c.lerp(Color("ffb0f0"), 0.4 * (i % 2)), 0.3, 0.0, 0.5).smooth_tube([d * 1.6, d * 1.75 + Vector3(0, -long * 0.33, 0), d * 1.4 + Vector3(0, -long * 0.66, 0), d * 1.6 + Vector3(0, -long, 0)], [0.09, 0.075, 0.05, 0.0], 6)
		for sg in [-1.0, 1.0]:  # carita
			k.paint(Color("1c2a50"), 0.1).ball(Vector3(sg * 0.5, 0.62, 1.66), Vector3(0.13, 0.19, 0.09), 10, 7)
			k.paint(Color.WHITE, 0.1, 0.0, 0.8).ball(Vector3(sg * 0.5 + 0.04, 0.70, 1.74), Vector3.ONE * 0.05, 6, 5)
		k.paint(Color("1c2a50"), 0.2).tube([Vector3(-0.2, 0.40, 1.83), Vector3(0, 0.33, 1.86), Vector3(0.2, 0.40, 1.83)], 0.04, 5)
		return k.commit(AdventureLook.toy(8, 1.0)))

static func eyes() -> Mesh:
	return _once("eyes", func():
		var k := MeshKit.new()
		for sg in [-1.0, 1.0]:
			k.paint(Color("ff9a5a"), 0.2, 0.0, 1.0).ball(Vector3(sg * 0.34, 0, 0), Vector3(0.20, 0.26, 0.1), 12, 8)
			k.paint(Color("0a0614"), 0.2).ball(Vector3(sg * 0.32, -0.02, 0.07), Vector3(0.06, 0.16, 0.05), 8, 6)
		return k.commit(AdventureModels.mat()))

# ---------------------------------------------------------------- la manta

static func manta_body(c: Color) -> Mesh:
	return _once("manta" + c.to_html(), func():
		var k := MeshKit.new()
		var dark := c.darkened(0.25)
		k.paint(dark, 0.4).loft([[-2.4, 0.10, -0.06, 0.12, 2.0], [-1.6, 0.6, -0.16, 0.34, 2.0], [-0.4, 1.0, -0.26, 0.56, 2.2], [0.9, 1.05, -0.28, 0.58, 2.4], [1.8, 0.85, -0.22, 0.42, 2.6], [2.15, 0.62, -0.12, 0.24, 2.6]], 30)
		k.paint(Color("eef4ff"), 0.5).loft([[-1.8, 0.4, -0.22, 0.05, 2.0], [-0.4, 0.85, -0.34, 0.05, 2.2], [0.9, 0.9, -0.36, 0.05, 2.4], [2.0, 0.6, -0.2, 0.05, 2.4]], 22)
		k.paint(dark, 0.4).smooth_tube([Vector3(0, 0.05, -2.2), Vector3(0, 0.10, -3.6), Vector3(0, 0.0, -5.2), Vector3(0, 0.15, -6.6)], [0.13, 0.08, 0.05, 0.0], 8)
		for sg in [-1.0, 1.0]:
			k.paint(dark, 0.4).tube([Vector3(sg * 0.68, 0.05, 1.9), Vector3(sg * 0.82, 0.0, 2.5), Vector3(sg * 0.62, -0.1, 3.05)], [0.24, 0.2, 0.05], 10)
			k.paint(Color.WHITE, 0.12).ball(Vector3(sg * 0.90, 0.22, 1.70), Vector3(0.14, 0.19, 0.19), 12, 8)
			k.paint(Color("14102a"), 0.05).ball(Vector3(sg * 0.99, 0.22, 1.76), Vector3(0.08, 0.12, 0.12), 10, 7)
			for i in 5:  # dibujos de luz en el lomo
				k.paint(c.lightened(0.5), 0.3, 0.0, 0.8).ball(Vector3(sg * (0.42 + 0.07 * i), 0.50 - 0.05 * i - 0.03 * absf(i - 2.0), 1.2 - i * 0.55), Vector3(0.11 - 0.01 * i, 0.04, 0.16), 10, 6)
		k.paint(Color("7a4a2c"), 0.6).loft([[-0.75, 0.5, 0.45, 0.72, 2.6], [0.0, 0.6, 0.5, 0.74, 2.8], [0.6, 0.5, 0.48, 0.78, 2.6]], 14)
		return k.commit(AdventureLook.toy(5, 0.7)))

## Aleta derecha (+X), de las dos caras.
static func manta_wing(c: Color) -> Mesh:
	return _once("mantawing" + c.to_html(), func():
		var k := MeshKit.new()
		for up in [1.0, -1.0]:
			var rs := []
			for i in 13:
				var t := i / 12.0
				var ring := PackedVector3Array()
				for j in 11:
					var s := j / 10.0
					var front := 1.5 * (1.0 - t) + 0.15 * t - 0.9 * t * t
					var back := -1.55 * (1.0 - t) - 1.15 * t
					var z := lerpf(front, back, s)
					ring.append(Vector3(4.2 * t, up * 0.20 * sin(PI * s) * (1.0 - t) + 0.25 * t * t + 0.05, z))
				rs.append(ring)
			var from := k.v.size()
			k.paint(c.darkened(0.25) if up > 0.0 else Color("eef4ff"), 0.4).rings(rs, false)
			for q in range(from, k.v.size()):
				if k.n[q].y * up < 0.0:
					k.n[q] = -k.n[q]
				if up > 0.0:  # borde y puntas con luz
					var t := k.v[q].x / 4.2
					var g := c.darkened(0.25).lerp(c.lightened(0.35), smoothstep(0.35, 1.0, t))
					k.c[q] = Color(g.r, g.g, g.b, 0.22 * smoothstep(0.7, 1.0, t))
		_fix(k)
		for i in 6:
			k.paint(c.lightened(0.5), 0.3, 0.0, 0.8).ball(Vector3(0.8 + i * 0.48, 0.26 - 0.02 * i + 0.012 * i * i, 0.55 - 0.17 * i), Vector3(0.16 - 0.012 * i, 0.03, 0.10), 10, 5)
		return k.commit(AdventureLook.toy(6, 0.7)))

## Pez globo enojado (en el viaje en manta).
static func puffer() -> Mesh:
	return _once("puffer", func():
		var k := MeshKit.new()
		var c := Color("e08a3a")
		k.paint(c, 0.5).ball(Vector3.ZERO, Vector3(1.5, 1.4, 1.5), 28, 20)
		k.paint(Color("fff2d8"), 0.6).ball(Vector3(0, -0.22, 0.1), Vector3(1.4, 1.24, 1.44), 24, 16)
		for i in 70:
			var y := 1.0 - 2.0 * (i + 0.5) / 70.0
			var a := i * 2.4
			var q := sqrt(1.0 - y * y)
			var d := Vector3(cos(a) * q, y, sin(a) * q)
			if d.z < 0.72:
				k.paint(Color("7a3a5a"), 0.4).lathe_at(d * 1.4, d, [Vector2(0.09, 0), Vector2(0, 0.55)], 6)
		for sg in [-1.0, 1.0]:
			k.paint(Color.WHITE, 0.1).ball(Vector3(sg * 0.55, 0.42, 1.22), Vector3(0.34, 0.36, 0.22), 14, 10)
			k.paint(Color("20142c"), 0.05).ball(Vector3(sg * 0.50, 0.40, 1.42), Vector3(0.14, 0.17, 0.08), 10, 7)
			k.paint(Color("5a2a3a"), 0.6).tube([Vector3(sg * 0.98, 0.95, 1.12), Vector3(sg * 0.25, 0.72, 1.42)], 0.09, 7)
			k.paint(c.lightened(0.2), 0.5, 0.0, 0.1).loft([[-0.5, 0.05, -0.05, 0.1, 2.0], [-0.1, 0.35, -0.08, 0.1, 2.0], [0.2, 0.1, -0.05, 0.05, 2.0]], 8)
		k.paint(Color("c84a5a"), 0.4).tube(RaceProps.arc(Vector3(0, -0.22, 1.50), Vector3.RIGHT, Vector3.UP, 0.22, 0, TAU, 18), 0.09, 7)
		k.paint(c, 0.5).loft([[-2.2, 0.05, -0.5, 0.5, 2.0], [-1.8, 0.09, -0.25, 0.25, 2.0], [-1.3, 0.3, -0.3, 0.3, 2.0]], 12)
		return k.commit(AdventureModels.mat(0.5)))

## Aro de perlas y conchas.
static func hoop() -> Mesh:
	return _once("hoop", func():
		var k := MeshKit.new()
		k.paint(Color("ffc8a0"), 0.3, 0.3, 0.35).tube(RaceProps.arc(Vector3.ZERO, Vector3.RIGHT, Vector3.UP, 3.3, 0, TAU, 44), 0.17, 9)
		for i in 14:
			var a := TAU * i / 14.0
			k.paint(Color("fff4ff"), 0.08, 0.2, 0.9 if i % 2 == 0 else 0.6).ball(Vector3(cos(a) * 3.3, sin(a) * 3.3, 0), Vector3.ONE * (0.34 if i % 2 == 0 else 0.22), 12, 8)
		return k.commit(AdventureModels.mat(0.9)))

# ---------------------------------------------------------------- el pulpo de coral

const OCTO := Color("b8405f")

static func octopus() -> Mesh:
	return _once("octopus", func():
		var r := _rng(5)
		var k := MeshKit.new()
		# cabeza: manto grande echado hacia atrás
		var rs := []
		var f := FastNoiseLite.new()
		f.frequency = 0.16
		for i in 31:
			var t := PI * i / 30.0
			var ring := PackedVector3Array()
			for j in 48:
				var a := TAU * j / 48.0
				var d := Vector3(cos(a) * sin(t), -cos(t), sin(a) * sin(t))
				var w := lerpf(0.78, 1.06, smoothstep(-0.8, 0.5, d.y))
				var p := Vector3(d.x * 5.2 * w, 7.2 + d.y * 6.2, d.z * 4.7 * w - 0.9 - 1.6 * smoothstep(0.0, 1.0, d.y))
				ring.append(p + d * f.get_noise_3dv(p * 2.0) * 0.7)
			rs.append(ring)
		k.paint(OCTO, 0.9).rings(rs)
		for i in k.v.size():
			var p := k.v[i]
			var spot := smoothstep(0.15, 0.35, f.get_noise_3dv(p * 6.0 + Vector3(40, 0, 0)))
			var c := OCTO.lerp(Color("ff9a5a"), spot * 0.75).lerp(Color("5f2a68"), smoothstep(9.0, 2.0, p.y) * 0.6)
			k.c[i] = Color(c.r, c.g, c.b, 0.06 * spot)
			k.uv2[i] = Vector2(0.62, 0)
		# corona de coral
		for i in 13:
			var a := lerpf(-2.7, 2.7, i / 12.0) - PI * 0.5
			var d := Vector3(cos(a), 0, sin(a))
			_branch(k, r, d * 3.2 + Vector3(0, 11.9, -2.2), (d * 0.55 + Vector3.UP).normalized(), 1.35, 0.27, 3 if i % 2 == 0 else 2, TONES[i % 6], TONES[i % 6].darkened(0.35))
		for i in 40:  # ventosas, percebes y pecas
			var a := i * 2.4
			var t := (i + 0.5) / 40.0
			var d := Vector3(cos(a), 0, sin(a))
			if d.z > 0.45 and t < 0.75:
				continue
			k.paint(TONES[i % 6].lightened(0.2), 0.7, 0.0, 0.12).lathe_at(d * Vector3(5.1, 0, 4.6) * lerpf(0.86, 0.95, sin(t * PI)) + Vector3(0, 3.6 + 8.0 * t, -0.9 - 1.2 * t), d + Vector3(0, 0.3, 0), [Vector2(0.5, -0.2), Vector2(0.42, 0.24), Vector2(0.22, 0.3), Vector2(0, 0.12)], 11)
		for sg in [-1.0, 1.0]:  # ojos dorados con párpado
			k.paint(OCTO.darkened(0.25), 0.6).ball(Vector3(sg * 2.55, 7.4, 3.35), Vector3(1.5, 1.45, 1.1), 24, 16)
			k.paint(Color("ffd64a"), 0.12, 0.0, 0.75).ball(Vector3(sg * 2.6, 7.35, 3.75), Vector3(1.12, 1.05, 0.95), 24, 16)
			k.paint(Color("170a20"), 0.05).ball(Vector3(sg * 2.55, 7.3, 4.55), Vector3(0.74, 0.26, 0.22), 16, 10)
			k.paint(OCTO.darkened(0.35), 0.6).tube([Vector3(sg * 4.0, 8.35, 3.35), Vector3(sg * 2.7, 8.55, 4.35), Vector3(sg * 1.25, 7.75, 4.25)], [0.3, 0.46, 0.28], 10)
		# tentáculos que quedan quietos, enroscados en el piso
		for i in 6:
			var sg := -1.0 if i % 2 == 0 else 1.0
			var a := (0.35 + (i / 2) * 0.62) * sg
			arm(k, [Vector3(sin(a) * 3.0, 2.4, 0.4), Vector3(sin(a) * 6.5, 1.0, 1.6 - (i / 2) * 1.3), Vector3(sin(a) * 10.0 + sg * 1.0, 0.9, 0.6 - (i / 2) * 2.0), Vector3(sin(a) * 12.0 + sg * 2.4, 1.6, -1.4 - (i / 2) * 1.6), Vector3(sin(a) * 11.5 + sg * 2.6, 3.4, -2.2 - (i / 2) * 1.4), Vector3(sin(a) * 10.4 + sg * 2.0, 3.0, -1.4 - (i / 2) * 1.2)], 1.5)
		return k.commit(AdventureModels.mat(0.55)))

## Tentáculo por un camino, con ventosas debajo.
static func arm(k: MeshKit, path: Array, fat: float) -> void:
	var curve := []
	var fats := []
	var n := 26
	for i in n:
		var t := i / float(n - 1) * (path.size() - 1)
		var j := mini(int(t), path.size() - 2)
		var a: Vector3 = path[maxi(j - 1, 0)]
		var b: Vector3 = path[j]
		var c: Vector3 = path[j + 1]
		var d: Vector3 = path[mini(j + 2, path.size() - 1)]
		curve.append(b.cubic_interpolate(c, a, d, t - j))
		fats.append(lerpf(fat, fat * 0.12, pow(i / float(n - 1), 0.8)))
	k.paint(OCTO, 0.6).tube(curve, fats, 16)
	for i in range(1, n - 2):
		var dir: Vector3 = (curve[i + 1] - curve[i - 1]).normalized()
		var side := dir.cross(Vector3.UP).normalized()
		if side == Vector3.ZERO:
			continue
		var down := -side.cross(dir).normalized()
		var f: float = fats[i]
		for sg in [-1.0, 1.0]:
			var q: Variant = (down * 0.85 + side * sg * 0.55).normalized()
			k.paint(Color("ffc8b0"), 0.5, 0.0, 0.08).lathe_at(curve[i] + q * f * 0.92, q, [Vector2(f * 0.36, 0), Vector2(f * 0.30, f * 0.18), Vector2(f * 0.14, f * 0.10), Vector2(0, f * 0.05)], 9)
		if i % 3 == 0:
			k.paint(TONES[i % 6], 0.6, 0.0, 0.15).ball(curve[i] - down * f * 0.9, Vector3(f * 0.3, f * 0.18, f * 0.3), 8, 6)

## Tentáculo que barre: sale del origen hacia +Z.
static func sweeper() -> Mesh:
	return _once("sweeper", func():
		var k := MeshKit.new()
		arm(k, [Vector3(0, 0, 2.0), Vector3(0, 0.2, 10.0), Vector3(0, -0.1, 19.0), Vector3(0, 0.1, 27.0), Vector3(0, 0.6, 33.0)], 1.5)
		return k.commit(AdventureModels.mat(0.55)))

## Tentáculo que sostiene un brote a una altura dada.
static func holder(high: float) -> Mesh:
	return _once("holder%.1f" % high, func():
		var k := MeshKit.new()
		arm(k, [Vector3(0, -1.2, -5.0), Vector3(0.6, 0.2, -3.2), Vector3(0.3, high * 0.45, -1.9), Vector3(-0.2, high * 0.85, -1.2), Vector3(0, high - 0.5, -0.1)], 1.15)
		return k.commit(AdventureModels.mat(0.55)))

static func bud() -> Mesh:
	return _once("bud", func():
		var k := MeshKit.new()
		for ring in 3:
			for i in 7:
				var a := TAU * (i + ring * 0.5) / 7.0
				var d := Vector3(cos(a), 0, sin(a))
				var w := 0.95 - 0.22 * ring
				k.paint(Color("ff7a3a").lerp(Color("ffd04a"), ring * 0.4), 0.35, 0.0, 0.35 + 0.2 * ring).tube([d * 0.2 + Vector3(0, -0.6, 0), d * w + Vector3(0, -0.1, 0), d * w * 0.7 + Vector3(0, 0.75 + 0.1 * ring, 0), d * 0.1 + Vector3(0, 1.05 + 0.1 * ring, 0)], [0.2, 0.36, 0.25, 0.03], 9)
		k.paint(Color("fff2b0"), 0.2, 0.0, 1.0).ball(Vector3(0, 0.4, 0), Vector3(0.55, 0.7, 0.55), 14, 10)
		return k.commit(AdventureModels.mat(0.8)))
