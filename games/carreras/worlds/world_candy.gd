## Mundo de golosinas al atardecer: casas de jengibre, río de chocolate y túnel de donas.
extends RaceWorld

const CAKE := Vector2(8, 34)
const RIVER_Y := -0.9
const SWEETS := [Color("ff5a8a"), Color("ffc93a"), Color("5ad6b0"), Color("7a8bff"), Color("ff8a4a"), Color("c77dff")]

func _init() -> void:
	title = "PARTY HUB  ·  DULCE NAVIDAD"
	ground_mat = RaceLook.shader_mat("snow", {"col_a": Vector3(0.86, 0.50, 0.62), "col_b": Vector3(0.97, 0.72, 0.76), "back": Vector3(0.30, 0.12, 0.14), "sparkle": 2.2, "detail": 0.5})
	mountain_mat = RaceLook.shader_mat("snow", {"col_a": Vector3(0.90, 0.68, 0.80), "col_b": Vector3(1.0, 0.88, 0.88), "rock_a": Vector3(0.20, 0.09, 0.05), "rock_b": Vector3(0.38, 0.19, 0.10), "detail": 0.7, "sparkle": 0.0})
	bank_mat = RaceLook.shader_mat("snow", {"col_a": Vector3(0.95, 0.88, 0.82), "col_b": Vector3(1.0, 0.96, 0.92), "back": Vector3(0.3, 0.2, 0.18), "sparkle": 0.6, "detail": 0.3})
	road_params = {"packed_a": Vector3(0.115, 0.058, 0.034), "packed_b": Vector3(0.20, 0.108, 0.066), "deep_a": Vector3(0.045, 0.015, 0.008), "deep_b": Vector3(0.10, 0.040, 0.020), "cracks": 0.0, "sprinkles": 0.34}
	curb_colors = [Color("ff5a8a"), Color("fff3ea"), Color("5ad6b0"), Color("fff3ea")]
	gate_colors = [Color("ff5a8a"), Color("fff3ea"), Color("6a2f9e")]
	post_color = Color("fff3ea")
	post_cap = Color("ff5a8a")
	terrain_seed = 31
	mountain_height = 80.0
	rim_slope = 0.2
	sky_params = {"low": Vector3(1.0, 0.38, 0.42), "high": Vector3(0.12, 0.10, 0.48), "rim": Vector3(0.75, 0.38, 0.05), "night": 0.0, "aurora_power": 0.0, "sun": 1.0, "sun_tint": Vector3(1.0, 0.62, 0.36), "clouds": 0.9, "cloud_lit": Vector3(1.5, 0.78, 0.60), "cloud_dark": Vector3(0.50, 0.22, 0.50)}
	sun_dir = Vector3(-0.66, 0.30, -0.55)
	sun_color = Color("ffc498")
	sun_energy = 1.5
	ambient_color = Color("c88ac0")
	ambient_energy = 0.40
	tonemap = Environment.TONE_MAPPER_ACES
	exposure = 0.72
	glow = 0.35
	saturation = 1.0
	contrast = 1.05
	fog_color = Color("b0607a")
	fog_density = 0.0009
	haze = 0.006
	haze_glow = Color("1a0a10")
	flakes = 1500
	flake_params = {"speed": 0.35, "tint": Color(1.0, 0.86, 0.80, 0.85), "grain": 1.2}
	spray_color = Color(0.62, 0.40, 0.28, 0.55)
	frost = 0.0

func relief(x: float, z: float) -> float:
	return 10.0 * smoothstep(26.0, 60.0, Vector2(x, z).distance_to(CAKE))

func _river(x: float) -> float:
	return -6.0 + sin(x * 0.045) * 9.0

func shape(x: float, z: float, d: float, h: float) -> float:
	# El río pasa por el centro y se corta antes de la pista.
	var w := absf(z - _river(x) - 8.0) if x > -95.0 and x < 40.0 else 99.0
	return lerpf(-3.2, h, maxf(smoothstep(6.0, 13.0, w), smoothstep(22.0, 14.0, d)))

func _scenery() -> void:
	_mountains()
	_fence_lights()
	_water(Rect2(-125, -26, 178, 52), RIVER_Y, 2.6, {"shallow": Vector3(0.24, 0.10, 0.045), "deep": Vector3(0.10, 0.035, 0.015), "foam_col": Vector3(0.62, 0.40, 0.26), "foam": 0.8, "flow": 0.6, "shine": 0.09})
	_town()
	_garden()
	_donuts()

static func lollipop(tone: int) -> Mesh:
	return RaceProps._once("lolly%d" % tone, func():
		var k := MeshKit.new()
		k.paint(Color("fff6ee"), 0.4).tube([Vector3(0, -0.5, 0), Vector3(0, 5.2, 0)], 0.13, 8)
		var c := Vector3(0, 6.6, 0)
		var a: Color = SWEETS[tone]
		k.paint(Color("fff6ee"), 0.12).ball(c, Vector3(1.6, 1.6, 0.34), 28, 12)
		for arm in 3:  # espiral en relieve de los dos lados
			for z in [0.30, -0.30]:
				var path := []
				var fat := []
				for i in 26:
					var t := i / 25.0
					var ang := TAU * (arm / 3.0 + t * 1.15) * signf(z)
					path.append(c + Vector3(cos(ang), sin(ang), 0) * (0.1 + 1.42 * t) + Vector3(0, 0, z * sqrt(maxf(0.0, 1.0 - t * t * 0.86))))
					fat.append(0.06 + 0.17 * t)
				k.paint(a, 0.1).tube(path, fat, 7)
		k.tube(RaceProps.arc(c, Vector3.RIGHT, Vector3.UP, 1.58, 0, TAU, 28), 0.13, 8)
		k.paint(a, 0.35).tube(RaceProps.arc(Vector3(0, 4.75, 0), Vector3.RIGHT, Vector3.BACK, 0.2, 0, TAU, 8), 0.1, 6)
		return k.commit(RaceLook.prop(0.0, 0.9)))

## Árbol de algodón de azúcar.
static func cotton(tone: int, detail: int) -> Mesh:
	return RaceProps._once("cotton%d_%d" % [tone, detail], func():
		var r := RandomNumberGenerator.new()
		r.seed = 60 + tone
		var k := MeshKit.new()
		k.paint(Color("fff3ea"), 0.5).lathe([Vector2(0.34, -0.5), Vector2(0.26, 1.5), Vector2(0.2, 3.4)], 8)
		var a: Color = [Color("ff9ec4"), Color("a7d8ff"), Color("ffe08a")][tone]
		for i in 13 if detail > 0 else 5:
			var t := float(i) / (13 if detail > 0 else 5)
			var ang := i * 2.4
			var rad := 1.5 * sqrt(1.0 - t) if i > 0 else 0.0
			k.paint(a.lerp(Color.WHITE, r.randf() * 0.35), 0.95)
			k.ball(Vector3(cos(ang) * rad, 3.7 + t * 2.8, sin(ang) * rad), Vector3.ONE * lerpf(1.55, 0.8, t), 12 if detail > 0 else 7, 8 if detail > 0 else 5)
		return k.commit(RaceLook.prop(0.0)))

static func gumdrop(tone: int) -> Mesh:
	return RaceProps._once("gum%d" % tone, func():
		var k := MeshKit.new()
		k.paint(SWEETS[tone], 0.35, 0.0, 0.05).lathe([Vector2(1.0, -0.2), Vector2(1.02, 0.15), Vector2(0.92, 0.65), Vector2(0.68, 1.15), Vector2(0.32, 1.42), Vector2(0.0, 1.5)], 18)
		var r := RandomNumberGenerator.new()
		r.seed = tone
		for i in 20:  # azúcar
			var a := r.randf() * TAU
			var t := r.randf()
			var q := Vector2(lerpf(1.02, 0.35, t * t), t * 1.42)
			k.paint(Color.WHITE, 0.2).box(Vector3(cos(a) * q.x, q.y, sin(a) * q.x), Vector3.ONE * 0.07)
		return k.commit(RaceLook.prop(0.0, 0.4)))

static func cupcake(tone: int) -> Mesh:
	return RaceProps._once("cup%d" % tone, func():
		var k := MeshKit.new()
		var cup := []
		for i in 9:
			cup.append(Vector2(1.5 + i * 0.075, -0.2 + i * 0.25))
		k.paint(SWEETS[(tone + 2) % 6], 0.5).lathe(cup, 28)
		for i in 28:
			var a := TAU * i / 28.0
			k.paint(Color("fff6ee"), 0.6).tube([Vector3(cos(a) * 1.5, -0.2, sin(a) * 1.5), Vector3(cos(a) * 2.12, 1.85, sin(a) * 2.12)], 0.06, 4)
		var cream := []
		var fat := []
		for i in 90:  # crema en espiral
			var t := i / 89.0
			var a := t * TAU * 4.2
			cream.append(Vector3(cos(a), 0, sin(a)) * 1.62 * (1.0 - t) + Vector3(0, 2.0 + t * 2.3, 0))
			fat.append(0.62 * (1.0 - t * 0.62))
		k.paint([Color("ffb3d1"), Color("fff0e6"), Color("b8f0dc"), Color("d8c4ff")][tone % 4], 0.45).tube(cream, fat, 10)
		k.paint(Color("d8122e"), 0.08).ball(Vector3(0, 4.7, 0), Vector3.ONE * 0.46, 16, 11)
		k.paint(Color("3c7a2a"), 0.6).tube([Vector3(0, 5.1, 0), Vector3(0.15, 5.6, 0), Vector3(0.45, 5.9, 0)], 0.04, 5)
		return k.commit(RaceLook.prop(0.0, 0.8)))

## Hombre de jengibre: el público de esta pista.
static func ginger() -> Mesh:
	return RaceProps._once("ginger", func():
		var k := MeshKit.new()
		var dough := Color("b5702f")
		k.paint(dough, 0.75)
		k.ball(Vector3(0, 2.35, 0), Vector3(0.55, 0.55, 0.2), 18, 10)
		k.ball(Vector3(0, 1.35, 0), Vector3(0.6, 0.75, 0.2), 18, 10)
		for sg in [-1.0, 1.0]:
			k.tube([Vector3(sg * 0.35, 1.65, 0), Vector3(sg * 0.8, 1.85, 0), Vector3(sg * 1.08, 2.05, 0), Vector3(sg * 1.2, 2.12, 0)], [0.2, 0.21, 0.2, 0.03], 10)
			k.tube([Vector3(sg * 0.25, 0.95, 0), Vector3(sg * 0.42, 0.4, 0), Vector3(sg * 0.5, 0.12, 0), Vector3(sg * 0.52, 0.0, 0)], [0.24, 0.23, 0.22, 0.03], 10)
			k.paint(Color("fff6ee"), 0.35)
			k.tube([Vector3(sg * 0.86, 1.68, 0.17), Vector3(sg * 0.78, 1.85, 0.24), Vector3(sg * 0.72, 2.04, 0.17)], 0.035, 5)
			k.ball(Vector3(sg * 0.2, 2.45, 0.18), Vector3.ONE * 0.075, 8, 6)
			k.paint(dough, 0.75)
		k.paint(Color("fff6ee"), 0.35).tube(RaceProps.arc(Vector3(0, 2.32, 0.19), Vector3.RIGHT, Vector3.DOWN, 0.22, 0.3, PI - 0.3, 8), 0.03, 5)
		for i in 3:
			k.paint(SWEETS[i], 0.15).ball(Vector3(0, 1.75 - i * 0.32, 0.2), Vector3.ONE * 0.085, 8, 6)
		k.paint(RaceProps.RED, 0.7).tube(RaceProps.arc(Vector3(0, 1.95, 0), Vector3.RIGHT, Vector3.BACK, 0.34, 0, TAU, 12), 0.09, 6)
		return k.commit(RaceLook.prop(0.0)))

static func donut(tone: int) -> Mesh:
	return RaceProps._once("donut%d" % tone, func():
		var k := MeshKit.new()
		k.paint(Color("c98a48"), 0.7).tube(RaceProps.arc(Vector3(0, 2.6, 0), Vector3.RIGHT, Vector3.UP, 11.2, 0, TAU, 40), 2.0, 14)
		k.paint([Color("ff7fae"), Color("5a2c18"), Color("fff0e6"), Color("9fe8d0")][tone], 0.12)
		for sg in [-1.0, 1.0]:
			k.xf = Transform3D(Basis(), Vector3(0, 0, sg * 0.45))
			k.tube(RaceProps.arc(Vector3(0, 2.6, 0), Vector3.RIGHT, Vector3.UP, 11.2, 0, TAU, 40), 1.88, 14)
		k.xf = Transform3D()
		var r := RandomNumberGenerator.new()
		r.seed = tone
		for i in 150:
			var a := r.randf() * TAU
			var b := r.randf() * TAU
			var c := Vector3(cos(a), sin(a), 0)
			var d := c * cos(b) + Vector3(0, 0, sin(b))
			var p := Vector3(0, 2.6, 0) + c * 11.2 + d * 1.9 + Vector3(0, 0, signf(sin(b)) * 0.45)
			var side := d.cross(Vector3(r.randf(), r.randf(), r.randf())).normalized() * 0.28
			k.paint(SWEETS[r.randi() % 6], 0.2, 0.0, 0.08).tube([p - side, p + side], 0.08, 5)
		return k.commit(RaceLook.prop(0.0, 0.7)))

## Torta gigante de tres pisos con velas encendidas, en la plaza.
static func cake() -> Mesh:
	return RaceProps._once("cake", func():
		var k := MeshKit.new()
		var y := -1.0
		for f in 3:
			var r: float = [10.5, 7.4, 4.5][f]
			var h: float = [6.5, 5.4, 4.6][f]
			k.paint([Color("ff9ec4"), Color("fff0e6"), Color("a8ecd0")][f], 0.4).lathe([Vector2(r, y), Vector2(r, y + h - 0.5), Vector2(r - 0.5, y + h), Vector2(0, y + h)], 48)
			k.paint(Color("6b341c"), 0.12)
			for i in 26:  # chocolate que chorrea
				var a := TAU * i / 26.0
				var d := Vector3(cos(a), 0, sin(a))
				var drip := 0.9 + 1.6 * absf(sin(i * 2.3))
				k.tube([d * (r - 1.0) + Vector3(0, y + h + 0.1, 0), d * (r + 0.05) + Vector3(0, y + h - 0.15, 0), d * (r + 0.16) + Vector3(0, y + h - drip, 0)], [0.6, 0.62, 0.42], 8)
			k.lathe([Vector2(r - 0.2, y + h - 0.05), Vector2(r - 0.6, y + h + 0.3), Vector2(0, y + h + 0.3)], 40)
			for i in 20 - f * 5:
				var a := TAU * i / (20 - f * 5)
				k.paint(Color("fffaf5"), 0.4)
				k.ball(Vector3(cos(a) * (r - 1.1), y + h + 0.7, sin(a) * (r - 1.1)), Vector3(0.62, 0.55, 0.62), 10, 7)
				k.paint(SWEETS[i % 6], 0.1).ball(Vector3(cos(a) * (r - 1.1), y + h + 1.4, sin(a) * (r - 1.1)), Vector3.ONE * 0.36, 10, 7)
			y += h
		for i in 7:
			var a := TAU * i / 6.0
			var p := Vector3(cos(a), 0, sin(a)) * (2.6 if i < 6 else 0.0) + Vector3(0, y, 0)
			k.paint(Color.WHITE, 0.4).tube([p, p + Vector3(0, 0.9, 0), p + Vector3(0, 1.8, 0), p + Vector3(0, 2.7, 0)], 0.2, 12, [SWEETS[i % 6], Color("fff6ee")], 1.0)
			k.blink = Vector2(i * 0.3, 0.3)
			k.paint(Color("ffb347"), 0.3, 0.0, 1.0).ball(p + Vector3(0, 3.2, 0), Vector3(0.2, 0.42, 0.2), 8, 7)
			k.blink = Vector2.ZERO
		return k.commit(RaceLook.prop(0.0, 0.6)))

func _town() -> void:
	var style := 0
	for side in [-1.0, 1.0]:
		var s := -58.0
		while s < 78.0:
			var p := track.point(s, (22.0 + rng.randf() * 3.0) * side)
			if road_dist(p.x, p.z) > 18.0:
				var f: Vector3 = -track.right(s) * side
				_house(Vector2(p.x, p.z), Vector2(f.x, f.z).rotated(rng.randf_range(-0.15, 0.15)), style % 6, 1.2, "candy")
				style += 1
			s += rng.randf_range(13.0, 16.0)
	_add(cake(), Transform3D(Basis(), Vector3(CAKE.x, ground(CAKE.x, CAKE.y), CAKE.y)))
	_lamp(Vector3(CAKE.x, 22, CAKE.y), Color("ffc070"), 8.0, 26.0)
	for i in 26:
		var a := TAU * i / 26.0
		var p := CAKE + Vector2(cos(a), sin(a)) * (17.0 + 3.0 * (i % 2))
		if road_dist(p.x, p.y) > 13.0:
			_add(gumdrop(i % 6), Transform3D(Basis().scaled(Vector3.ONE * (1.2 + 0.5 * (i % 3))), Vector3(p.x, ground(p.x, p.y), p.y)))
	for i in 30:  # público
		var s := 5.0 + i * 2.4 if i < 18 else track.length * (0.3 + (i - 18) * 0.045)
		var g := _beside(ginger(), s, (1.0 if i % 2 == 0 else -1.0) * rng.randf_range(12.8, 14.6), rng.randf_range(0.85, 1.2))
		var b := g.basis
		var ph := rng.randf() * TAU
		_moving.append(func(t: float) -> void: g.basis = b * Basis(Vector3.BACK, sin(t * 4.0 + ph) * 0.16))

func _garden() -> void:
	var s := -40.0
	var i := 0
	while s < track.length - 55.0:  # chupetines a los costados, como faroles
		_beside(lollipop(i % 6), s, 12.2 if i % 2 == 0 else -12.2, rng.randf_range(0.8, 1.15), 0.2)
		s += 14.0
		i += 1
	for q in 16:
		var ss := track.length * (q + 0.4) / 16.0
		var side := 1.0 if q % 2 == 0 else -1.0
		var p := track.point(ss, side * 23.0)
		if road_dist(p.x, p.z) > 17.0 and (ss > 85.0 and ss < track.length - 60.0):
			_beside(cupcake(q), ss, side * 23.0, rng.randf_range(1.2, 2.2), 0.3)
	_scatter([[cotton(0, 1), cotton(0, 0)], [cotton(1, 1), cotton(1, 0)], [cotton(2, 1), cotton(2, 0)]], 420, func(x: float, z: float, d: float) -> bool:
		return d > 19.0 and Vector2(x, z).distance_to(CAKE) > 27.0 and ground(x, z) > 0.2 and not (z > 50.0 and x > -80.0 and x < 80.0 and d < 34.0) and rng.randf() < smoothstep(80.0, 25.0, d) + 0.12, 0.8, 1.7)
	_scatter([[gumdrop(0)], [gumdrop(1)], [gumdrop(2)], [gumdrop(3)], [gumdrop(4)], [gumdrop(5)]], 330, func(x: float, z: float, d: float) -> bool:
		return d > 15.0 and d < 60.0 and ground(x, z) > -0.5, 0.4, 1.3, 0.1)

func _donuts() -> void:
	var s0 := track.locate(Vector3(-119, 0, -22)).x
	for i in 8:
		_add(donut(i % 4), _across(s0 + i * 7.0))
		if i % 2 == 0:
			_lamp(track.at(s0 + i * 7.0) + Vector3.UP * 6.0, SWEETS[i % 6].lerp(Color("ffd0a0"), 0.5), 3.0, 13.0)
