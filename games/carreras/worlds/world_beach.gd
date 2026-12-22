## Playa navideña de día: mar, palmeras con luces, sombrillas, muelle, faro y castillos de arena.
extends RaceWorld

const SEA_Y := -1.3
const PALM := Vector2(4, 30)

func _init() -> void:
	title = "PARTY HUB  ·  NAVIDAD EN LA PLAYA"
	ground_mat = RaceLook.shader_mat("snow", {"col_a": Vector3(0.66, 0.48, 0.28), "col_b": Vector3(0.84, 0.68, 0.45), "rock_a": Vector3(0.10, 0.17, 0.05), "rock_b": Vector3(0.24, 0.34, 0.11), "back": Vector3(0.12, 0.08, 0.04), "sparkle": 0.35, "ripple": 0.22, "detail": 0.7, "wet_y": SEA_Y + 0.35})
	mountain_mat = RaceLook.shader_mat("snow", {"col_a": Vector3(0.14, 0.30, 0.10), "col_b": Vector3(0.28, 0.46, 0.17), "rock_a": Vector3(0.20, 0.15, 0.11), "rock_b": Vector3(0.40, 0.31, 0.22), "back": Vector3(0.05, 0.08, 0.02), "sparkle": 0.0, "detail": 2.4})
	road_params = {"packed_a": Vector3(0.50, 0.36, 0.20), "packed_b": Vector3(0.74, 0.58, 0.37), "deep_a": Vector3(0.20, 0.135, 0.075), "deep_b": Vector3(0.32, 0.225, 0.13), "cracks": 0.0}
	curb_colors = [Color("ff6a3a"), Color("fff6e4")]
	gate_colors = [Color("0fa3a3"), Color("fff6e4"), Color("c8142b")]
	post_color = Color("8a6238")
	post_cap = Color("ffc53a")
	terrain_seed = 47
	rim_slope = 0.1
	mountain_height = 85.0
	bank_bump = 0.8
	sky_params = {"low": Vector3(0.38, 0.66, 0.95), "high": Vector3(0.035, 0.17, 0.62), "rim": Vector3(0.22, 0.16, 0.08), "night": 0.0, "aurora_power": 0.0, "sun": 1.0, "clouds": 0.95, "cloud_lit": Vector3(1.25, 1.22, 1.18), "cloud_dark": Vector3(0.62, 0.72, 0.86)}
	sun_dir = Vector3(0.46, 0.62, 0.48)
	sun_color = Color("fff0d2")
	sun_energy = 1.75
	ambient_color = Color("a8c8f0")
	ambient_energy = 0.42
	tonemap = Environment.TONE_MAPPER_ACES
	exposure = 0.58
	glow = 0.3
	saturation = 1.22
	contrast = 1.05
	bank_height = 0.6
	fog_color = Color("a8cbe8")
	fog_density = 0.0006
	haze = 0.0
	haze_glow = Color.BLACK
	flakes = 0
	spray_color = Color(0.86, 0.70, 0.46, 0.6)
	frost = 0.0
	intro_eyes = [Vector3(-90, 26, 170), Vector3(-20, 14, 150), Vector3(-44, 8, 104)]
	intro_looks = [Vector3(10, 4, 60), Vector3(20, 6, 60), Vector3(16, 4, 84)]

func relief(x: float, z: float) -> float:
	return 8.0 * smoothstep(20.0, 55.0, Vector2(x, z).distance_to(PALM))

func _shore(x: float) -> float:
	return 112.0 + sin(x * 0.035) * 5.0

func shape(x: float, z: float, d: float, h: float) -> float:
	var sea := lerpf(h, minf(h, 0.4), smoothstep(98.0, 108.0, z))
	sea = lerpf(sea, -7.0, smoothstep(_shore(x) - 5.0, _shore(x) + 42.0, z))
	# Laguna del medio
	var lag := Vector2((x - 58.0) / 27.0, (z - 38.0) / 17.0).length()
	return lerpf(minf(sea, -3.4), sea, maxf(smoothstep(0.75, 1.2, lag), smoothstep(20.0, 13.0, d)))

func ridge_mask(ang: float) -> float:
	return smoothstep(0.25, -0.35, sin(ang))

func _scenery() -> void:
	_mountains()
	_fence_lights()
	_sea()
	_beach_life()
	_plants()

func _sea() -> void:
	_water(Rect2(-200, 92, 387, 80), SEA_Y, 3.0, {})
	_water(Rect2(26, 16, 66, 44), SEA_Y, 2.5, {})
	var k := MeshKit.new()  # mar abierto hasta el horizonte
	k.color = Color(1, 0, 0)
	for q in [[-760.0, 168.5, 760.0, 760.0], [-760.0, -40.0, -198.0, 168.5], [184.5, -40.0, 760.0, 168.5]]:
		k.quad(Vector3(q[0], SEA_Y - 0.03, q[1]), Vector3(q[2], SEA_Y - 0.03, q[1]), Vector3(q[2], SEA_Y - 0.05, q[3]), Vector3(q[0], SEA_Y - 0.05, q[3]), Vector3.UP)
	_add(k.commit(RaceLook.shader_mat("water", {})), Transform3D(), false)

static func palm(kind: int, lights: bool, detail := 1) -> Mesh:
	return RaceProps._once("palm%d%s%d" % [kind, lights, detail], func():
		var r := RandomNumberGenerator.new()
		r.seed = 80 + kind
		var k := MeshKit.new()
		var lean := r.randf_range(0.6, 2.2)
		var trunk := []
		var fat := []
		var n := 15 if detail > 0 else 5
		for i in n + 1:
			var t := float(i) / n
			trunk.append(Vector3(lean * t * t, -0.4 + 8.4 * t, 0.3 * sin(t * 3.0)))
			fat.append(lerpf(0.34, 0.17, t) * (1.0 + 0.13 * (i % 2)))
		k.paint(Color("8a6a45"), 0.9).tube(trunk, fat, 9 if detail > 0 else 5)
		var top: Vector3 = trunk[-1]
		var fronds := 13 if detail > 0 else 8
		for i in fronds:
			var a := TAU * i / fronds + r.randf_range(-0.15, 0.15)
			var d := Vector3(cos(a), 0, sin(a))
			var side := Vector3(-d.z, 0, d.x)
			var up0 := r.randf_range(0.5, 1.5)
			var reach := r.randf_range(3.0, 3.8)
			var segs := 8 if detail > 0 else 4
			var green := Color("2f7a2c").lerp(Color("7fae3a"), r.randf())
			var o := k.v.size()
			for j in segs + 1:
				var t := float(j) / segs
				var p := top + d * reach * t + Vector3.UP * (up0 * sin(t * PI * 0.62) - 2.6 * t * t)
				var w := 0.62 * sin(PI * clampf(t * 0.94 + 0.06, 0, 1)) * (0.72 if j % 2 == 0 else 1.0)
				k.paint(green.lightened(0.15 * t), 0.5)
				k.vert(p - side * w + Vector3.DOWN * w * 0.55, Vector3.UP - side * 0.7)
				k.vert(p, Vector3.UP)
				k.vert(p + side * w + Vector3.DOWN * w * 0.55, Vector3.UP + side * 0.7)
			for j in segs:
				for q in 2:
					var b := o + j * 3 + q
					k.tri(b, b + 1, b + 3)
					k.tri(b + 1, b + 4, b + 3)
		if detail > 0:
			for i in 4:
				k.paint(Color("6b4424"), 0.6).ball(top + Vector3(cos(i * 1.6) * 0.3, -0.25, sin(i * 1.6) * 0.3), Vector3.ONE * 0.2, 9, 7)
		if lights:
			for i in 46:
				var t := i / 45.0
				var c: Vector3 = trunk[int(t * n)].lerp(trunk[mini(int(t * n) + 1, n)], fmod(t * n, 1.0))
				k.blink = Vector2(fmod(i * 0.37, 1.0), 0.6)
				k.paint(RaceProps.BULBS[i % 5], 0.3, 0.0, 1.0).bulb(c + Vector3(cos(i * 0.75), 0, sin(i * 0.75)) * (lerpf(0.34, 0.17, t) + 0.09), 0.1)
			k.blink = Vector2.ZERO
		return k.commit(RaceLook.shader_mat("leaf", {})))

static func umbrella(tone: int) -> Mesh:
	return RaceProps._once("umb%d" % tone, func():
		var k := MeshKit.new()
		k.paint(Color("f4f1ea"), 0.4).tube([Vector3(0, -0.4, 0), Vector3(0, 3.0, 0)], 0.06, 7)
		var a: Color = [RaceProps.RED, Color("0f8f5a"), Color("ffb52e"), Color("2f7fd8")][tone]
		for i in 10:
			k.paint(a if i % 2 == 0 else Color("fff8ea"), 0.7)
			var a0 := TAU * i / 10.0
			var a1 := TAU * (i + 1) / 10.0
			for ring in 3:
				var r0: float = [0.0, 0.95, 1.6][ring]
				var r1: float = [0.95, 1.6, 2.1][ring]
				var y0: float = [3.1, 2.86, 2.5][ring]
				var y1: float = [2.86, 2.5, 2.05][ring]
				var p := [Vector3(cos(a0) * r0, y0, sin(a0) * r0), Vector3(cos(a1) * r0, y0, sin(a1) * r0), Vector3(cos(a1) * r1, y1, sin(a1) * r1), Vector3(cos(a0) * r1, y1, sin(a0) * r1)]
				var nor := Vector3(cos((a0 + a1) * 0.5) * 0.5, 1, sin((a0 + a1) * 0.5) * 0.5)
				k.quad(p[0], p[1], p[2], p[3], nor)
				k.quad(p[0] + Vector3.DOWN * 0.03, p[1] + Vector3.DOWN * 0.03, p[2] + Vector3.DOWN * 0.03, p[3] + Vector3.DOWN * 0.03, -nor)
		# Reposera y toalla
		k.xf = Transform3D(Basis(Vector3.UP, 0.3), Vector3(1.4, 0, 0.4))
		k.paint(Color("f4f1ea"), 0.4)
		for x in [-0.42, 0.42]:
			k.tube([Vector3(x, 0.45, 1.1), Vector3(x, 0.42, -0.3), Vector3(x, 1.25, -1.1)], 0.045, 6)
			for z in [0.9, -0.3]:
				k.tube([Vector3(x, 0.43, z), Vector3(x, -0.1, z)], 0.04, 5)
		k.paint(a, 0.8)
		k.quad(Vector3(-0.4, 0.47, 1.1), Vector3(0.4, 0.47, 1.1), Vector3(0.4, 0.44, -0.3), Vector3(-0.4, 0.44, -0.3), Vector3.UP)
		k.quad(Vector3(-0.4, 0.44, -0.3), Vector3(0.4, 0.44, -0.3), Vector3(0.4, 1.27, -1.1), Vector3(-0.4, 1.27, -1.1), Vector3(0, 0.7, 0.7))
		return k.commit(RaceLook.prop(0.0)))

static func castle() -> Mesh:
	return RaceProps._once("castle", func():
		var k := MeshKit.new()
		var sand := Color("d9b378")
		k.paint(sand, 0.95).lathe([Vector2(3.4, -0.3), Vector2(3.0, 0.5), Vector2(0, 0.6)], 24)
		k.box(Vector3(0, 1.2, 0), Vector3(3.0, 1.6, 3.0))
		for q in [[-1.6, -1.6, 2.6], [1.6, -1.6, 2.6], [-1.6, 1.6, 2.6], [1.6, 1.6, 2.6], [0.0, 0.0, 4.4]]:
			var r := 0.62 if q[2] < 4.0 else 0.85
			k.paint(sand.lightened(0.06), 0.95)
			k.xf = Transform3D(Basis(), Vector3(q[0], 0.3, q[1]))
			k.lathe([Vector2(r * 1.15, 0), Vector2(r, q[2] * 0.8), Vector2(r * 1.15, q[2] * 0.82), Vector2(r * 1.15, q[2]), Vector2(0, q[2])], 14)
			for i in 6:
				k.box(Vector3(cos(TAU * i / 6.0) * r, q[2] + 0.12, sin(TAU * i / 6.0) * r), Vector3(0.3, 0.3, 0.3))
			k.paint(Color("6b4a2c"), 0.8).tube([Vector3(0, q[2], 0), Vector3(0, q[2] + 1.1, 0)], 0.03, 5)
			k.paint(RaceProps.RED if q[2] < 4.0 else Color("0f8f5a"), 0.6).box(Vector3(0.32, q[2] + 0.9, 0), Vector3(0.62, 0.36, 0.04))
			k.xf = Transform3D()
		k.paint(Color("5e4226"), 0.95).ball(Vector3(0, 0.9, 1.5), Vector3(0.5, 0.8, 0.08), 12, 8)
		return k.commit(RaceLook.prop(0.0)))

static func board(tone: int) -> Mesh:
	return RaceProps._once("board%d" % tone, func():
		var k := MeshKit.new()
		var a: Color = [Color("ff5a4a"), Color("22b8b0"), Color("ffc53a")][tone]
		var secs := []
		for i in 13:
			var t := i / 12.0
			secs.append([lerpf(-1.9, 1.9, t), 0.52 * pow(sin(PI * clampf(t, 0.015, 0.985)), 0.55), -0.05, 0.05, 2.0])
		k.xf = Transform3D(Basis(Vector3.RIGHT, PI * 0.5 - 0.12), Vector3(0, 1.6, 0))
		k.paint(Color("fff6e4"), 0.15).loft(secs, 16)
		k.paint(a, 0.15)
		for x in [-0.2, 0.2]:
			k.box(Vector3(x, 0.0, 0), Vector3(0.12, 0.125, 2.9))
		return k.commit(RaceLook.prop(0.0, 0.8)))

static func lighthouse() -> Mesh:
	return RaceProps._once("lighthouse", func():
		var k := MeshKit.new()
		for i in 8:
			k.paint(RaceProps.RED if i % 2 == 0 else Color("fbf6ea"), 0.5).lathe([Vector2(3.2 - i * 0.2, i * 2.6 - 1.0), Vector2(3.0 - i * 0.2, (i + 1) * 2.6 - 1.0)], 24)
		k.paint(Color("2b2f3a"), 0.5).lathe([Vector2(1.7, 19.8), Vector2(2.4, 20.0), Vector2(2.4, 20.3), Vector2(0, 20.3)], 24)
		k.paint(Color("ffe6a0"), 0.1, 0.0, 1.0).lathe([Vector2(1.05, 20.3), Vector2(1.05, 22.2)], 18)
		k.paint(RaceProps.RED, 0.4).lathe([Vector2(1.6, 22.2), Vector2(1.2, 23.0), Vector2(0.0, 24.0)], 20)
		return k.commit(RaceLook.prop(0.0, 0.3)))

static func boat(tone: int) -> Mesh:
	return RaceProps._once("boat%d" % tone, func():
		var k := MeshKit.new()
		k.paint(Color("fbf6ea"), 0.3).loft([[-4.2, 0.05, 0.7, 1.5, 2.2], [-3.2, 0.8, -0.1, 1.4, 2.4], [-1.0, 1.4, -0.5, 1.25, 2.6], [2.0, 1.4, -0.5, 1.25, 2.6], [3.4, 1.1, -0.2, 1.3, 2.6]], 20)
		k.paint([RaceProps.RED, Color("0f8f8a"), Color("ffb52e")][tone], 0.3).loft([[-3.4, 0.7, 1.2, 1.5, 2.6], [-1.0, 1.5, 1.05, 1.36, 2.8], [2.0, 1.5, 1.05, 1.36, 2.8], [3.45, 1.2, 1.1, 1.42, 2.8]], 20)
		k.paint(Color("8a6238"), 0.6).tube([Vector3(0, 1, -0.4), Vector3(0, 9.6, -0.4)], [0.13, 0.07], 8)
		for sg in [1.0, -1.0]:
			k.paint([Color("fff8ea"), Color("ffe0d0"), Color("e0f4f4")][tone], 0.8)
			var nor := Vector3(sg, 0.1, 0)
			for q in [[Vector3(0, 1.9, -0.2), Vector3(0, 9.2, -0.3), Vector3(0, 2.0, 3.6)], [Vector3(0, 1.9, -0.7), Vector3(0, 8.2, -0.6), Vector3(0, 1.7, -3.8)]]:
				var o := k.vert(q[0] + nor * 0.02, nor)
				k.vert(q[1] + nor * 0.02, nor)
				k.vert(q[2] + nor * 0.02, nor)
				k.tri(o, o + 1, o + 2)
		RaceProps.garland(k, Vector3(0, 9.6, -0.4), Vector3(0, 1.6, -4.0), 0.2, 0.5, 0.1)
		RaceProps.garland(k, Vector3(0, 9.6, -0.4), Vector3(0, 1.5, 3.4), 0.2, 0.5, 0.1)
		return k.commit(RaceLook.prop(0.0, 0.3)))

## Muñeco de arena con gorro y anteojos de sol.
static func sandman() -> Mesh:
	return RaceProps._once("sandman", func():
		var k := MeshKit.new()
		k.paint(Color("dcb87e"), 0.95)
		k.ball(Vector3(0, 0.7, 0), Vector3(0.95, 0.85, 0.95), 18, 12)
		k.ball(Vector3(0, 1.85, 0), Vector3(0.68, 0.64, 0.68), 16, 10)
		k.ball(Vector3(0, 2.75, 0), Vector3(0.48, 0.47, 0.48), 16, 10)
		k.paint(Color("0c0c12"), 0.05)
		for sg in [-1.0, 1.0]:
			k.ball(Vector3(sg * 0.19, 2.85, 0.42), Vector3(0.17, 0.13, 0.06), 12, 7)
			k.tube([Vector3(sg * 0.35, 2.88, 0.38), Vector3(sg * 0.48, 2.88, 0.05)], 0.025, 5)
		k.box(Vector3(0, 2.89, 0.46), Vector3(0.12, 0.04, 0.04))
		k.paint(Color("f0701a"), 0.6).tube([Vector3(0, 2.7, 0.44), Vector3(0, 2.68, 0.85)], [0.09, 0.01], 8)
		k.paint(RaceProps.RED, 0.8).tube([Vector3(0, 3.05, 0), Vector3(0.05, 3.5, -0.05), Vector3(0.35, 3.75, -0.15), Vector3(0.62, 3.6, -0.2)], [0.42, 0.27, 0.13, 0.05], 14)
		k.paint(Color("f7f5f0"), 0.95).tube(RaceProps.arc(Vector3(0, 3.05, 0), Vector3.RIGHT, Vector3.BACK, 0.42, 0, TAU, 16), 0.11, 8)
		k.ball(Vector3(0.68, 3.55, -0.2), Vector3.ONE * 0.13, 9, 6)
		for i in 9:  # collar de flores
			var a := TAU * i / 9.0
			k.paint([Color("ff5ad1"), Color("ffc53a"), Color("fff8ea")][i % 3], 0.6).ball(Vector3(cos(a) * 0.47, 2.33 - sin(a) * 0.08, sin(a) * 0.47), Vector3.ONE * 0.12, 8, 5)
		return k.commit(RaceLook.prop(0.0)))

static func gull() -> Mesh:
	return RaceProps._once("gull", func():
		var k := MeshKit.new()
		k.paint(Color("fbfbfd"), 0.6).ball(Vector3.ZERO, Vector3(0.16, 0.15, 0.5), 10, 7)
		k.ball(Vector3(0, 0.08, -0.48), Vector3(0.12, 0.12, 0.15), 8, 6)
		k.paint(Color("ff9a2e"), 0.5).tube([Vector3(0, 0.06, -0.6), Vector3(0, 0.03, -0.78)], [0.04, 0.01], 5)
		for sg in [-1.0, 1.0]:
			k.paint(Color("dfe5ee"), 0.6).tube([Vector3(sg * 0.1, 0.05, -0.05), Vector3(sg * 0.7, 0.32, -0.12), Vector3(sg * 1.35, 0.16, 0.12)], [0.09, 0.08, 0.02], 6)
		return k.commit(RaceLook.prop(0.0)))

func _beach_life() -> void:
	for i in 26:  # sombrillas entre la pista y el mar
		var x := rng.randf_range(-110, 110)
		var z := rng.randf_range(100.5, 106.0)
		if road_dist(x, z) > 14.5:
			_add(umbrella(i % 4), Transform3D(Basis(Vector3.UP, rng.randf_range(-0.5, 0.5)), Vector3(x, ground(x, z) - 0.05, z)))
	for i in 5:  # veleros
		var x := -110.0 + i * 55.0
		var b := _add(boat(i % 3), Transform3D(Basis(Vector3.UP, 1.2 + i), Vector3(x, SEA_Y, 150.0 + (i % 3) * 26.0)))
		var o := b.position
		var bb := b.basis
		_moving.append(func(t: float) -> void:
			b.position = o + Vector3(sin(t * 0.06 + i) * 26.0, sin(t * 0.9 + i) * 0.18, 0)
			b.basis = bb * Basis(Vector3.BACK, sin(t * 0.8 + i * 2.0) * 0.07))
	_add(lighthouse(), Transform3D(Basis().scaled(Vector3.ONE * 1.25), Vector3(142, ground(142, 96) - 0.5, 96)))
	_pier()
	var style := 0
	for q in [[-46.0, -23.0], [-22.0, -24.0], [4.0, -23.0], [30.0, -24.0], [54.0, -23.0], [track.length * 0.33, 24.0], [track.length * 0.52, -24.0], [track.length * 0.66, 24.0]]:
		var p := track.point(q[0], q[1])
		if road_dist(p.x, p.z) > 17.0 and ground(p.x, p.z) > -0.6:
			var f := -track.right(q[0]) * signf(q[1])
			_house(Vector2(p.x, p.z), Vector2(f.x, f.z), style % 6, 1.15, "beach")
			style += 1
	for i in 9:
		_beside(castle(), track.length * (i + 0.3) / 9.0, 17.0 if i % 2 == 0 else -17.0, rng.randf_range(0.8, 1.3), 0.1, rng.randf())
	for i in 14:
		_beside(sandman(), track.length * (i + 0.5) / 14.0, 14.0 if i % 2 == 0 else -14.0, rng.randf_range(0.85, 1.1))
	for i in 12:
		_beside(board(i % 3), -36.0 + i * 1.3 if i < 5 else 20.0 + i * 5.0, -13.6, 1.0, 0.2, rng.randf_range(-0.3, 0.3))
	for i in 12:  # gaviotas en círculos
		var g := _add(gull(), Transform3D(), false)
		var c := Vector3(rng.randf_range(-80, 90), rng.randf_range(12, 24), rng.randf_range(60, 125))
		var r := rng.randf_range(9.0, 22.0)
		var sp := rng.randf_range(0.25, 0.45)
		_moving.append(func(t: float) -> void:
			var a := t * sp + i
			g.transform = Transform3D(Basis(Vector3.UP, -a - PI * 0.5 + PI * 0.5) * Basis(Vector3.BACK, 0.35 + sin(t * 5.0 + i) * 0.12), c + Vector3(cos(a) * r, sin(t * 0.7 + i) * 1.2, sin(a) * r)))

## Muelle con guirnaldas que entra al mar.
func _pier() -> void:
	var k := MeshKit.new()
	var x0 := 34.0
	for i in 34:
		k.paint(Color("8a6238").lerp(Color("b58a56"), rng.randf()), 0.85).box(Vector3(x0, 0.75, 106.0 + i * 1.5), Vector3(5.6, 0.16, 1.35))
	for i in 9:
		for sg in [-1.0, 1.0]:
			var p := Vector3(x0 + sg * 2.8, 0, 106.0 + i * 6.0)
			k.paint(Color("6b4a2c"), 0.9).tube([p + Vector3.DOWN * 7.0, p + Vector3.UP * 3.6], 0.17, 7)
			if i < 8:
				RaceProps.garland(k, p + Vector3.UP * 3.5, p + Vector3(0, 3.5, 6.0), 0.5, 0.7, 0.11, RaceProps.BULBS, i)
	_add(k.commit(RaceLook.prop(0.0)), Transform3D())

func _plants() -> void:
	var y := ground(PALM.x, PALM.y)
	for i in 5:  # la palmera de Navidad: cinco juntas, enormes y llenas de luces
		var a := TAU * i / 5.0
		_add(palm(i % 3, true), Transform3D(Basis(Vector3.UP, -a).scaled(Vector3.ONE * (2.3 if i > 0 else 2.9)), Vector3(PALM.x + cos(a) * 2.0, y, PALM.y + sin(a) * 2.0)))
	for i in 24:
		var a := rng.randf() * TAU
		var r := rng.randf_range(5.0, 10.0)
		var x := PALM.x + cos(a) * r
		var z := PALM.y + sin(a) * r
		_add(RaceProps.gift(i % 5), Transform3D(Basis(Vector3.UP, a).scaled(Vector3.ONE * rng.randf_range(0.8, 1.8)), Vector3(x, ground(x, z) - 0.05, z)))
	var s := -56.0
	var i := 0
	while s < track.length - 60.0:  # palmeras con luces al borde
		_beside(palm(i % 3, true), s, 12.6 if i % 2 == 0 else -12.6, rng.randf_range(0.85, 1.15), 0.2, rng.randf() * 0.8)
		s += 15.0
		i += 1
	_scatter([[palm(0, false), palm(0, false, 0)], [palm(1, false), palm(1, false, 0)], [palm(2, false), palm(2, false, 0)]], 420, func(x: float, z: float, d: float) -> bool:
		return d > 18.0 and z < 97.0 and ground(x, z) > 0.0 and Vector2(x, z).distance_to(PALM) > 17.0 and not (d < 34.0 and z > 45.0 and x > -60.0 and x < 75.0) and rng.randf() < smoothstep(90.0, 20.0, d) * 0.8 + 0.2, 0.8, 1.6)
