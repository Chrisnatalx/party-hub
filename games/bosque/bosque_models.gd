## Personajes, armas y bichos de Bosque encantado, armados por código con MeshKit.
## Todos miran hacia +Z. En los bichos, UV = (fase, peso): peso > 0 mueve patas, < 0 aletea.
class_name BosqueModels
extends RefCounted

const DIR := "res://games/bosque/shaders/"

static func _once(key: String, make: Callable) -> Mesh:
	return RaceProps._once("bosque_" + key, make)

## Como los objetos de Carreras, con menos brillo: acá la luz viene de cerca.
static func mat(coat := 0.0) -> ShaderMaterial:
	return RaceLook.shader_mat("prop", {"snow": 0.0, "coat": coat, "glow_power": 1.25})

static func bug_mat() -> ShaderMaterial:
	return RaceLook._once("bosque_bug", func():
		var m := ShaderMaterial.new()
		m.shader = load(DIR + "bug.gdshader")
		return m)

# ---------------------------------------------------------------- personajes

static func hero(kind: int, color: Color) -> Mesh:
	return _once("hero%d%s" % [kind, color.to_html()], func():
		var k := MeshKit.new()
		var fur: Color = [Color("e8742c"), Color("6d86b8"), Color("a5683a"), Color("e8c79a"), Color("7d5238"), Color("cdb8ea"), Color("6fbf4c"), Color("c98f5a")][kind]
		var pale := fur.lerp(Color("fff6e6"), 0.72)
		# Capa del color de cada persona: es lo que más se ve desde arriba.
		k.paint(color, 0.75).lathe([Vector2(0.60, 0.14), Vector2(0.62, 0.22), Vector2(0.50, 0.6), Vector2(0.36, 1.0), Vector2(0.24, 1.14), Vector2(0, 1.16)], 20)
		k.paint(color.lightened(0.35), 0.6).tube(RaceProps.arc(Vector3(0, 0.2, 0), Vector3.RIGHT, Vector3.BACK, 0.61, 0, TAU, 22), 0.055, 6)
		k.paint(color.darkened(0.35), 0.85).tube(RaceProps.arc(Vector3(0, 1.1, 0), Vector3.RIGHT, Vector3.BACK, 0.30, 0, TAU, 16), 0.13, 8)
		k.paint(RaceProps.GOLD, 0.25, 0.9).ball(Vector3(0, 1.04, 0.36), Vector3.ONE * 0.1, 10, 7)
		k.paint(fur, 0.9)
		k.tube([Vector3(-0.32, 0.92, 0.1), Vector3(-0.55, 0.72, 0.25), Vector3(-0.5, 0.62, 0.42)], [0.12, 0.12, 0.13], 8)
		var head := Vector3(0, 1.62, 0.04)
		var wide := Vector3(0.52, 0.47, 0.48)
		if kind == 4:
			wide = Vector3(0.60, 0.52, 0.52)
		k.ball(head, wide, 20, 13)
		_face(k, kind, head, fur, pale)
		return k.commit(BosqueModels.mat(0.3)))

static func _face(k: MeshKit, kind: int, head: Vector3, fur: Color, pale: Color) -> void:
	var eye_y := 0.06
	var eye_x := 0.21
	for sg in [-1.0, 1.0]:
		match kind:
			0:  # zorro
				k.paint(fur, 0.9).lathe_at(head + Vector3(sg * 0.33, 0.30, -0.02), Vector3(sg * 0.35, 1, 0), [Vector2(0.2, 0), Vector2(0.13, 0.28), Vector2(0, 0.52)], 8)
				k.paint(Color("2a1a18"), 0.9).lathe_at(head + Vector3(sg * 0.42, 0.58, -0.02), Vector3(sg * 0.35, 1, 0), [Vector2(0.10, 0), Vector2(0, 0.22)], 8)
				k.paint(pale, 0.9).ball(head + Vector3(sg * 0.24, -0.14, 0.26), Vector3(0.22, 0.2, 0.2), 10, 7)
			1:  # búho
				k.paint(fur.darkened(0.2), 0.9).lathe_at(head + Vector3(sg * 0.32, 0.30, 0.05), Vector3(sg * 0.6, 1, 0), [Vector2(0.13, 0), Vector2(0, 0.40)], 7)
				k.paint(Color("f6efdc"), 0.8).ball(head + Vector3(sg * 0.2, 0.05, 0.34), Vector3(0.24, 0.24, 0.12), 14, 8)
				k.paint(Color("ffc22e"), 0.2, 0.0, 0.25).ball(head + Vector3(sg * 0.2, 0.05, 0.42), Vector3(0.16, 0.16, 0.08), 12, 8)
				k.paint(fur.darkened(0.15), 0.9).ball(Vector3(sg * 0.56, 0.72, -0.05), Vector3(0.14, 0.42, 0.28), 10, 8)
			2:  # ardilla
				k.paint(fur, 0.9).ball(head + Vector3(sg * 0.32, 0.42, 0), Vector3(0.13, 0.2, 0.09), 9, 7)
				k.paint(pale, 0.9).ball(head + Vector3(sg * 0.16, -0.15, 0.34), Vector3(0.2, 0.17, 0.16), 10, 7)
			3:  # erizo
				k.paint(Color("e8c79a").darkened(0.12), 0.9).ball(head + Vector3(sg * 0.36, 0.22, 0.2), Vector3(0.14, 0.14, 0.08), 9, 6)
			4:  # oso
				k.paint(fur, 0.95).ball(head + Vector3(sg * 0.42, 0.40, -0.02), Vector3(0.2, 0.2, 0.12), 10, 7)
				k.paint(pale, 0.95).ball(head + Vector3(sg * 0.42, 0.40, 0.06), Vector3(0.12, 0.12, 0.07), 9, 6)
			5:  # conejo
				k.paint(fur, 0.9).tube([head + Vector3(sg * 0.18, 0.36, 0), head + Vector3(sg * 0.26, 0.75, -0.06), head + Vector3(sg * 0.34, 1.08, -0.16), head + Vector3(sg * 0.36, 1.18, -0.2)], [0.11, 0.15, 0.1, 0.02], 9)
				k.paint(Color("ffb3d1"), 0.9).tube([head + Vector3(sg * 0.19, 0.42, 0.09), head + Vector3(sg * 0.265, 0.75, 0.05), head + Vector3(sg * 0.33, 1.0, -0.06)], [0.05, 0.08, 0.02], 7)
				k.paint(pale, 0.9).ball(head + Vector3(sg * 0.13, -0.14, 0.38), Vector3(0.15, 0.13, 0.12), 9, 6)
			6:  # sapo
				k.paint(fur, 0.5).ball(head + Vector3(sg * 0.27, 0.38, 0.1), Vector3.ONE * 0.22, 12, 8)
				k.paint(Color("ffd84a"), 0.15, 0.0, 0.2).ball(head + Vector3(sg * 0.28, 0.42, 0.22), Vector3.ONE * 0.16, 11, 8)
			7:  # ciervo
				k.paint(fur, 0.9).ball(head + Vector3(sg * 0.5, 0.18, -0.02), Vector3(0.24, 0.12, 0.08), 9, 6)
				k.paint(Color("f3e4c6"), 0.6)
				var a := head + Vector3(sg * 0.2, 0.4, -0.05)
				k.tube([a, a + Vector3(sg * 0.22, 0.32, -0.05), a + Vector3(sg * 0.24, 0.68, 0.0), a + Vector3(sg * 0.12, 0.9, 0.04)], [0.07, 0.06, 0.05, 0.01], 7)
				k.tube([a + Vector3(sg * 0.2, 0.3, -0.05), a + Vector3(sg * 0.5, 0.52, 0.04)], [0.05, 0.01], 6)
				k.paint(Color("ff8fc0"), 0.5, 0.0, 0.25).ball(a + Vector3(sg * 0.24, 0.66, 0.05), Vector3.ONE * 0.1, 8, 6)
				k.paint(Color("ffe07a"), 0.5, 0.0, 0.25).ball(a + Vector3(sg * 0.2, 0.3, 0.05), Vector3.ONE * 0.09, 8, 6)
		var e := head + (Vector3(sg * 0.28, 0.43, 0.35) if kind == 6 else Vector3(sg * eye_x, eye_y, 0.49 if kind == 1 else 0.43))
		k.paint(Color("0b0b12"), 0.05).ball(e, Vector3(0.085, 0.11, 0.06), 10, 7)
		k.paint(Color.WHITE, 0.1, 0.0, 0.3).ball(e + Vector3(0.03, 0.045, 0.05), Vector3.ONE * 0.028, 6, 4)
	match kind:
		0:
			k.paint(pale, 0.9).tube([head + Vector3(0, -0.08, 0.36), head + Vector3(0, -0.1, 0.68)], [0.19, 0.07], 10)
			k.paint(Color("161016"), 0.2).ball(head + Vector3(0, -0.07, 0.70), Vector3.ONE * 0.07, 8, 6)
			_tail(k, [Vector3(0, 0.3, -0.45), Vector3(0.1, 0.3, -0.85), Vector3(0.25, 0.65, -1.15), Vector3(0.3, 1.0, -1.2)], [0.12, 0.26, 0.27, 0.12], fur)
			_tail(k, [Vector3(0.29, 0.92, -1.2), Vector3(0.31, 1.12, -1.2), Vector3(0.3, 1.3, -1.12)], [0.17, 0.13, 0.01], pale)
		1:
			k.paint(Color("ffb02e"), 0.4).tube([head + Vector3(0, -0.02, 0.44), head + Vector3(0, -0.13, 0.62)], [0.09, 0.01], 7)
		2:
			k.paint(Color("2a1a18"), 0.3).ball(head + Vector3(0, -0.06, 0.5), Vector3.ONE * 0.06, 8, 5)
			_tail(k, [Vector3(0, 0.3, -0.4), Vector3(0, 0.5, -0.9), Vector3(0, 1.15, -1.05), Vector3(0, 1.75, -0.85), Vector3(0, 1.95, -0.55), Vector3(0, 1.8, -0.4)], [0.14, 0.32, 0.38, 0.36, 0.26, 0.05], fur.lightened(0.12))
		3:
			k.paint(Color("e8c79a"), 0.9).tube([head + Vector3(0, -0.06, 0.38), head + Vector3(0, -0.06, 0.64)], [0.17, 0.06], 10)
			k.paint(Color("161016"), 0.2).ball(head + Vector3(0, -0.04, 0.67), Vector3.ONE * 0.075, 8, 6)
			for i in 46:  # púas con punta de luz
				var t := float(i) / 46.0
				var y := 1.0 - 1.5 * t
				var r := sqrt(maxf(0.0, 1.0 - y * y))
				var d := Vector3(cos(i * 2.4) * r, y, sin(i * 2.4) * r)
				if d.z > 0.35:
					continue
				var b := head + d * Vector3(0.48, 0.44, 0.44)
				k.paint(Color("5b4634"), 0.7).tube([b, b + d * 0.2], [0.08, 0.05], 5)
				k.paint(Color("ffe45c"), 0.3, 0.0, 0.6).tube([b + d * 0.2, b + d * 0.36], [0.05, 0.0], 5)
		4:
			k.paint(pale, 0.95).ball(head + Vector3(0, -0.12, 0.46), Vector3(0.24, 0.19, 0.2), 12, 8)
			k.paint(Color("161016"), 0.2).ball(head + Vector3(0, -0.04, 0.65), Vector3(0.1, 0.07, 0.06), 9, 6)
		5:
			k.paint(Color("ff8fb8"), 0.4).ball(head + Vector3(0, -0.04, 0.49), Vector3(0.06, 0.045, 0.04), 8, 5)
			k.paint(Color.WHITE, 1.0).ball(Vector3(0, 0.42, -0.62), Vector3.ONE * 0.2, 10, 7)
		6:
			k.paint(fur.lerp(Color("f4ffd0"), 0.6), 0.5).ball(head + Vector3(0, -0.16, 0.14), Vector3(0.48, 0.24, 0.38), 14, 8)
			k.paint(Color("2c5a22"), 0.5).tube(RaceProps.arc(head + Vector3(0, -0.02, 0.2), Vector3.RIGHT, Vector3(0, -0.35, 1).normalized(), 0.36, 0.25, PI - 0.25, 12), 0.022, 5)
			k.paint(Color("d8322e"), 0.5).lathe_at(head + Vector3(0, 0.4, -0.12), Vector3(0, 1, -0.3), [Vector2(0.10, 0), Vector2(0.10, 0.12), Vector2(0.40, 0.14), Vector2(0.32, 0.32), Vector2(0, 0.42)], 14)
			for q in 5:
				k.paint(Color("fff6e6"), 0.5).ball(head + Vector3(cos(q * 1.26) * 0.24, 0.72, -0.24 + sin(q * 1.26) * 0.22), Vector3(0.06, 0.04, 0.06), 7, 5)
		7:
			k.paint(pale, 0.9).ball(head + Vector3(0, -0.12, 0.44), Vector3(0.2, 0.17, 0.2), 12, 8)
			k.paint(Color("3a2018"), 0.3).ball(head + Vector3(0, -0.05, 0.63), Vector3(0.08, 0.06, 0.05), 8, 6)

static func _tail(k: MeshKit, path: Array, rad: Array, c: Color) -> void:
	k.paint(c, 0.95).smooth_tube(path, rad, 14)

static func foot(color: Color) -> Mesh:
	return _once("foot" + color.to_html(), func():
		var k := MeshKit.new()
		k.paint(color.darkened(0.5), 0.6).ball(Vector3(0, 0.12, 0.07), Vector3(0.17, 0.14, 0.26), 10, 7)
		return k.commit(BosqueModels.mat()))

## El arma, con el mango en el origen.
static func weapon(kind: int) -> Mesh:
	return _once("weapon%d" % kind, func():
		var k := MeshKit.new()
		var wood := Color("6b4326")
		var c: Color = BosqueSim.KINDS[kind].color
		match kind:
			0:
				k.paint(wood, 0.8).tube([Vector3(0, -0.4, 0), Vector3(0, 0.9, 0.1), Vector3(0, 1.05, 0.35)], 0.055, 7)
				k.paint(Color("2b2630"), 0.4, 0.6).box(Vector3(0, 0.95, 0.42), Vector3(0.3, 0.05, 0.3))
				k.box(Vector3(0, 0.52, 0.42), Vector3(0.34, 0.06, 0.34))
				k.paint(c, 0.3, 0.0, 1.0).ball(Vector3(0, 0.73, 0.42), Vector3(0.14, 0.2, 0.14), 10, 8)
			1:
				k.paint(Color("dfe9f7"), 0.3, 0.5).tube([Vector3(0, -0.6, 0), Vector3(0, 1.0, 0)], 0.05, 8)
				for q in 5:
					k.paint(c, 0.1, 0.0, 0.7).tube([Vector3(0, 1.0, 0), Vector3(cos(q * 1.26) * 0.22, 1.25, sin(q * 1.26) * 0.22), Vector3(cos(q * 1.26) * 0.1, 1.55, sin(q * 1.26) * 0.1)], [0.05, 0.09, 0.0], 6)
			2:
				k.paint(wood, 0.6).tube([Vector3(0, 0, -0.3), Vector3(0, 0.05, 0.35)], 0.13, 9)
				for q in 5:
					k.paint(Color("c8a24a"), 0.3, 0.8).tube([Vector3(cos(q * 1.26) * 0.09, 0.05 + sin(q * 1.26) * 0.09, 0.3), Vector3(cos(q * 1.26) * 0.09, 0.05 + sin(q * 1.26) * 0.09, 0.95)], 0.045, 6)
				k.paint(Color("8a5a2c"), 0.6).ball(Vector3(0, 0.3, -0.05), Vector3(0.2, 0.22, 0.2), 10, 7)
			3:
				k.paint(Color("4a4460"), 0.4, 0.5).tube([Vector3(0, -0.5, 0), Vector3(0, 0.8, 0)], 0.055, 8)
				k.paint(c, 0.2, 0.0, 1.0).tube([Vector3(0, 0.8, 0), Vector3(0.18, 1.05, 0), Vector3(-0.06, 1.1, 0), Vector3(0.12, 1.5, 0)], [0.05, 0.09, 0.09, 0.0], 6)
			4:
				k.paint(wood, 0.8).tube([Vector3(0, -0.5, 0), Vector3(0, 1.1, 0)], 0.075, 8)
				k.paint(Color("8b8fa3"), 0.55, 0.2).box(Vector3(0, 1.2, 0), Vector3(0.5, 0.5, 0.95))
				k.paint(c.lightened(0.2), 0.2, 0.0, 0.6)
				for z in [-0.3, 0.3]:
					k.box(Vector3(0, 1.2, z), Vector3(0.53, 0.53, 0.09))
			5:
				moon_into(k, Vector3(0, 0.35, 0.1), 0.42)
			6:
				k.paint(wood, 0.8).tube([Vector3(0, 0.0, -0.2), Vector3(0, 0.12, 0.6)], [0.13, 0.17], 9)
				k.paint(c, 0.3, 0.0, 0.7).ball(Vector3(0, 0.14, 0.62), Vector3.ONE * 0.19, 11, 8)
			7:
				k.paint(Color("3f8a3a"), 0.6).tube([Vector3(0, -0.4, 0), Vector3(0.06, 0.4, 0), Vector3(0, 1.1, 0)], 0.05, 7)
				k.paint(c, 0.3, 0.0, 0.7).ball(Vector3(0, 1.2, 0), Vector3(0.17, 0.2, 0.17), 10, 7)
		return k.commit(BosqueModels.mat(0.5)))

static func moon_into(k: MeshKit, c: Vector3, r: float) -> void:
	var path := []
	var fat := []
	for i in 15:
		var a := lerpf(-2.2, 2.2, i / 14.0)
		path.append(c + Vector3(cos(a), 0, sin(a)) * r)
		fat.append(r * 0.36 * sqrt(maxf(0.0, 1.0 - pow(a / 2.2, 2.0))))
	k.paint(Color("f3e4ff"), 0.2, 0.0, 0.9).tube(path, fat, 9)

static func moon() -> Mesh:
	return _once("moon", func():
		var k := MeshKit.new()
		moon_into(k, Vector3.ZERO, 0.75)
		return k.commit(BosqueModels.mat()))

static func blade() -> Mesh:
	return _once("blade", func():
		var k := MeshKit.new()
		k.paint(Color("ff9ac6"), 0.2, 0.0, 0.55)
		k.loft([[-0.75, 0.01, -0.02, 0.02, 2.0], [-0.3, 0.2, -0.05, 0.05, 2.0], [0.2, 0.17, -0.05, 0.05, 2.0], [0.8, 0.01, -0.02, 0.02, 2.0]], 10)
		k.paint(Color("fff0f8"), 0.2, 0.0, 1.0).tube([Vector3(0, 0.05, -0.7), Vector3(0, 0.07, 0.75)], 0.025, 5)
		return k.commit(BosqueModels.mat()))

# ---------------------------------------------------------------- bichos

static func _legs(k: MeshKit, pairs: int, from: float, step: float, reach: float, tall: float, fat: float, c: Color) -> void:
	k.paint(c, 0.5)
	for i in pairs:
		for sg in [-1.0, 1.0]:
			var z := from + i * step
			k.blink = Vector2(fmod(i * 0.5 + (0.25 if sg > 0 else 0.0), 1.0), 0.0)
			var a := Vector3(sg * 0.2, tall * 0.6, z)
			k.tube_weighted([a, Vector3(sg * reach * 0.65, tall, z * 1.25), Vector3(sg * reach, 0.02, z * 1.6)], [fat, fat * 0.8, fat * 0.35], [0.0, 0.5, 1.0], 5)
	k.blink = Vector2.ZERO

static func bug(kind: int) -> Mesh:
	return _once("bug%d" % kind, func():
		var k := MeshKit.new()
		match kind:
			0:
				_legs(k, 3, -0.25, 0.25, 0.62, 0.3, 0.05, Color("2a1436"))
				k.paint(Color("5b2a86"), 0.15).ball(Vector3(0, 0.36, -0.08), Vector3(0.42, 0.34, 0.5), 12, 8)
				k.paint(Color("2a1436"), 0.3).ball(Vector3(0, 0.3, 0.4), Vector3(0.25, 0.2, 0.2), 9, 6)
				k.paint(Color("ff4fd0"), 0.2, 0.0, 0.8)
				for q in [[0.0, 0.05], [0.2, -0.2], [-0.2, -0.2], [0.17, 0.2], [-0.17, 0.2]]:
					k.ball(Vector3(q[0], 0.64 - absf(q[0]) * 0.3 - q[1] * q[1] * 0.4, q[1] - 0.08), Vector3(0.07, 0.04, 0.07), 6, 4)
				for sg in [-1.0, 1.0]:
					k.paint(Color("ffe14a"), 0.1, 0.0, 1.0).ball(Vector3(sg * 0.12, 0.38, 0.54), Vector3.ONE * 0.075, 7, 5)
					k.paint(Color("2a1436"), 0.3).tube([Vector3(sg * 0.1, 0.25, 0.52), Vector3(sg * 0.22, 0.22, 0.75), Vector3(sg * 0.06, 0.22, 0.86)], [0.05, 0.04, 0.0], 5)
			1:
				_legs(k, 4, -0.3, 0.2, 0.85, 0.5, 0.045, Color("16343a"))
				k.paint(Color("e9e2cf"), 0.6).ball(Vector3(0, 0.38, 0.05), Vector3(0.24, 0.24, 0.28), 9, 6)
				k.paint(Color("0f7f86"), 0.3).lathe([Vector2(0.14, 0.45), Vector2(0.52, 0.48), Vector2(0.46, 0.68), Vector2(0.24, 0.86), Vector2(0, 0.9)], 12)
				k.paint(Color("7dfff0"), 0.2, 0.0, 0.9)
				for q in 6:
					k.ball(Vector3(cos(q * 1.05) * 0.33, 0.74, sin(q * 1.05) * 0.33), Vector3(0.07, 0.05, 0.07), 6, 4)
				for sg in [-1.0, 1.0]:
					k.paint(Color("ff5a4a"), 0.1, 0.0, 1.0).ball(Vector3(sg * 0.1, 0.38, 0.31), Vector3.ONE * 0.06, 6, 4)
			2:
				k.paint(Color("d8c6a0"), 1.0).ball(Vector3(0, 1.1, 0), Vector3(0.19, 0.2, 0.42), 9, 7)
				k.paint(Color("f4e8cc"), 1.0).ball(Vector3(0, 1.18, 0.33), Vector3(0.2, 0.19, 0.17), 9, 6)
				for sg in [-1.0, 1.0]:
					k.paint(Color("ff8a3c"), 0.1, 0.0, 1.0).ball(Vector3(sg * 0.11, 1.22, 0.45), Vector3.ONE * 0.07, 6, 4)
					k.paint(Color("d8c6a0"), 0.9).tube([Vector3(sg * 0.07, 1.33, 0.36), Vector3(sg * 0.24, 1.58, 0.5)], [0.025, 0.05], 4)
					for w in [[0.95, 0.35, Color("c9a2ff")], [0.7, -0.35, Color("8f6be0")]]:
						k.paint(w[2], 0.5, 0.0, 0.16)
						k.wing(Vector3(sg * 0.12, 1.14, w[1] * 0.4), Vector3(sg * w[0], 0.1, w[1]), 0.42)
						k.paint(Color("fff0a8"), 0.3, 0.0, 0.8)
						k.wing(Vector3(sg * w[0] * 0.55, 1.19, w[1] * 0.75), Vector3(sg * 0.24, 0.0, 0.0), 0.12)
			3:
				k.paint(Color("7f8f5a"), 0.35).loft([[-1.1, 0.12, 0.0, 0.12, 2.0], [-0.5, 0.48, 0.0, 0.42, 2.4], [0.5, 0.48, 0.0, 0.46, 2.4], [1.05, 0.36, 0.05, 0.62, 2.2], [1.35, 0.2, 0.2, 0.6, 2.0]], 14)
				# caparazón: disco abombado con una espiral de luz a cada lado
				k.paint(Color("6a4630"), 0.8).ball(Vector3(0, 1.12, -0.14), Vector3(0.52, 0.98, 0.98), 18, 14)
				for sg in [-1.0, 1.0]:
					var path := []
					var fat := []
					for i in 30:
						var t := i / 29.0
						var a := t * TAU * 2.2 - 0.6
						var r := 0.84 * (1.0 - t * 0.94)
						path.append(Vector3(sg * (0.50 * sqrt(1.0 - r * r) + 0.03), 1.12 + sin(a) * r, -0.14 + cos(a) * r * sg))
						fat.append(0.085 * (1.0 - t * 0.5))
					k.paint(Color("5cffb0"), 0.2, 0.0, 0.55).tube(path, fat, 6)
				for q in 6:
					k.paint(Color("5cffb0"), 0.1, 0.0, 0.75).tube([Vector3(0.1 * sin(q * 2.0), 1.9 + 0.1 * cos(q), -0.7 + q * 0.2), Vector3(0.35 * sin(q * 2.0), 2.45 + 0.2 * sin(q * 1.7), -0.8 + q * 0.24)], [0.12, 0.0], 5)
				for sg in [-1.0, 1.0]:
					k.paint(Color("9fb070"), 0.35).tube([Vector3(sg * 0.15, 0.5, 1.15), Vector3(sg * 0.28, 1.0, 1.35)], 0.06, 6)
					k.paint(Color("ffe14a"), 0.1, 0.0, 1.0).ball(Vector3(sg * 0.28, 1.06, 1.37), Vector3.ONE * 0.12, 8, 6)
			4:
				_boss(k)
		return k.commit(bug_mat()))

## El Rey Tronco: escarabajo gigante con un bosque muerto en el lomo y un corazón que late.
static func _boss(k: MeshKit) -> void:
	_legs(k, 3, -1.3, 1.25, 3.4, 1.9, 0.30, Color("241a2e"))
	k.paint(Color("3a2444"), 0.2).ball(Vector3(0, 1.75, -0.5), Vector3(2.1, 1.5, 2.4), 26, 16)
	k.paint(Color("241a2e"), 0.3).ball(Vector3(0, 1.4, 1.9), Vector3(1.25, 0.95, 0.95), 18, 12)
	k.paint(Color("ff3f9a"), 0.2, 0.0, 0.9)
	for i in 9:  # grietas de luz en el caparazón
		var a := i * 0.7
		var path := []
		for q in 5:
			var t := 0.35 + q * 0.2
			var b := a + sin(q * 2.0 + i) * 0.14
			path.append(Vector3(cos(b) * sin(t) * 2.13, 1.75 + cos(t) * 1.53, -0.5 + sin(b) * sin(t) * 2.43))
		k.tube(path, [0.03, 0.08, 0.06, 0.08, 0.02], 5)
	k.ball(Vector3(0, 3.2, -0.5), Vector3(0.6, 0.45, 0.6), 14, 9)
	for i in 7:  # troncos retorcidos
		var a := TAU * i / 7.0 + 0.3
		var o := Vector3(cos(a) * 1.1, 2.7, -0.5 + sin(a) * 1.2)
		var d := Vector3(cos(a), 1.5, sin(a)).normalized()
		k.paint(Color("4a3428"), 0.9).tube([o, o + d * 0.9, o + d * 1.7 + Vector3(sin(i * 2.0), 0.2, cos(i * 3.0)) * 0.5, o + d * 2.5 + Vector3(sin(i * 2.0), 0.4, cos(i * 3.0)) * 0.9], [0.34, 0.24, 0.15, 0.02], 7)
		k.tube([o + d * 1.1, o + d * 1.5 + Vector3(cos(i * 4.0), 0.5, sin(i * 4.0)) * 0.6], [0.14, 0.01], 5)
		k.paint(Color("ff8a3c"), 0.4, 0.0, 0.6).ball(o + d * 0.5 + Vector3(0.2, 0.1, 0), Vector3(0.26, 0.12, 0.26), 8, 5)
	for sg in [-1.0, 1.0]:
		k.paint(Color("1a1220"), 0.2).tube([Vector3(sg * 0.7, 1.2, 2.5), Vector3(sg * 1.5, 1.2, 3.3), Vector3(sg * 1.3, 1.25, 4.3), Vector3(sg * 0.45, 1.3, 4.8)], [0.36, 0.33, 0.22, 0.02], 10)
		k.tube([Vector3(sg * 1.42, 1.2, 3.7), Vector3(sg * 0.8, 1.2, 3.9)], [0.18, 0.02], 7)
		for q in 2:
			k.paint(Color("ffd23a"), 0.1, 0.0, 1.0).ball(Vector3(sg * (0.42 + q * 0.38), 1.95 - q * 0.28, 2.55 - q * 0.12), Vector3.ONE * (0.24 - q * 0.07), 10, 7)
