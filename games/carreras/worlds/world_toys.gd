## Fábrica de juguetes: los karts corren por el piso de un taller gigante, de noche.
extends RaceWorld

const COLS := [Color("e23b3b"), Color("f2b632"), Color("2f9e5b"), Color("2f6fd8"), Color("8a4bd0"), Color("f07a2a")]
const LEFT := -186.0
const RIGHT := 174.0
const BACK := -158.0
const FRONT := 158.0
const TALL := 78.0

func _init() -> void:
	title = "PARTY HUB  ·  GRAN PREMIO DEL TALLER"
	ground_mat = RaceLook.shader_mat("planks")
	road_mat_override = RaceLook.shader_mat("planks", {"rubber": 1.0})
	bank_mat = RaceLook.prop(0.0, 0.9)
	bank_bump = 0.0
	curb_colors = [Color("f2b632"), Color("20242e")]
	gate_colors = [Color("2f6fd8"), Color("f2b632"), Color("a3182a")]
	post_color = Color("f2b632")
	post_cap = Color("e23b3b")
	rim_slope = 0.0
	sky_params = {"low": Vector3(0.10, 0.055, 0.03), "high": Vector3(0.05, 0.028, 0.02), "rim": Vector3(0.0, 0.0, 0.0), "night": 0.0, "aurora_power": 0.0}
	sun_dir = Vector3(-0.35, 0.82, 0.42)
	sun_color = Color("ffcf96")
	sun_energy = 1.1
	ambient_color = Color("a88c78")
	ambient_energy = 2.2
	tonemap = Environment.TONE_MAPPER_ACES
	exposure = 1.08
	glow = 0.45
	saturation = 1.08
	fog_color = Color("2a170c")
	fog_density = 0.0016
	haze = 0.007
	haze_glow = Color("0c0603")
	flakes = 1700
	flake_params = {"speed": 0.06, "tint": Color(1.0, 0.82, 0.55, 0.6), "grain": 0.6}
	spray_color = Color(0.75, 0.62, 0.5, 0.22)
	frost = 0.0
	intro_eyes = [Vector3(-150, 46, 130), Vector3(-70, 30, 40), Vector3(-46, 9, 90)]
	intro_looks = [Vector3(30, 8, 10), Vector3(40, 6, 40), Vector3(16, 4, 82)]

func relief(_x: float, _z: float) -> float:
	return 0.0

func shape(_x: float, _z: float, d: float, h: float) -> float:
	return lerpf(h, 0.0, smoothstep(17.0, 40.0, d))

func bank_color(i: int) -> Color:
	return COLS[posmod(i, 6)]

func _scenery() -> void:
	_fence_lights()
	_room()
	_lights_above()
	_blocks()
	_gears()
	_belt()
	_train()
	_crowd()
	_hoops()

static func block(tone: int) -> Mesh:
	return RaceProps._once("block%d" % tone, func():
		var k := MeshKit.new()
		var a: Color = COLS[tone]
		k.paint(Color("e2b678"), 0.45).box(Vector3(0, 0.5, 0), Vector3(0.96, 0.96, 0.96))
		k.paint(a, 0.3)
		for x in [-0.45, 0.45]:  # marco de color en las aristas
			for y in [0.05, 0.95]:
				k.box(Vector3(x, y, 0), Vector3(0.1, 0.1, 1.0))
				k.box(Vector3(0, y, x), Vector3(1.0, 0.1, 0.1))
			for z in [-0.45, 0.45]:
				k.box(Vector3(x, 0.5, z), Vector3(0.1, 1.0, 0.1))
		for q in 4:  # figura en relieve: estrella, círculo, cruz o rombo
			k.xf = Transform3D(Basis(Vector3.UP, PI * 0.5 * q), Vector3(0, 0.5, 0))
			match (q + tone) % 4:
				0: k.ball(Vector3(0, 0, 0.48), Vector3(0.24, 0.24, 0.04), 16, 6)
				1:
					k.box(Vector3(0, 0, 0.49), Vector3(0.5, 0.16, 0.05))
					k.box(Vector3(0, 0, 0.49), Vector3(0.16, 0.5, 0.05))
				2:
					k.xf = k.xf * Transform3D(Basis(Vector3.BACK, PI * 0.25), Vector3.ZERO)
					k.box(Vector3(0, 0, 0.49), Vector3(0.38, 0.38, 0.05))
				3:
					for j in 5:
						var ang := PI * 0.5 + TAU * j / 5.0
						k.tube([Vector3(0, 0, 0.49), Vector3(cos(ang) * 0.3, sin(ang) * 0.3, 0.49)], [0.13, 0.01], 6)
		return k.commit(RaceLook.prop(0.0, 0.5)))

static func gear(tone: int, teeth: int) -> Mesh:
	return RaceProps._once("gear%d_%d" % [tone, teeth], func():
		var k := MeshKit.new()
		k.xf = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO)
		k.paint(COLS[tone], 0.3, 0.25)
		k.lathe([Vector2(0.52, -0.09), Vector2(0.86, -0.09), Vector2(0.88, -0.07), Vector2(0.88, 0.07), Vector2(0.86, 0.09), Vector2(0.52, 0.09), Vector2(0.52, -0.09)], 40)
		for i in teeth:
			var a := TAU * i / teeth
			k.xf = Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, a), Vector3.ZERO)
			k.box(Vector3(0.93, 0, 0), Vector3(0.18, 0.16, TAU * 0.9 / teeth * 0.5))
		for i in 5:
			k.xf = Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, TAU * i / 5.0), Vector3.ZERO)
			k.box(Vector3(0.34, 0, 0), Vector3(0.5, 0.11, 0.12))
		k.xf = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO)
		k.paint(RaceProps.GOLD, 0.2, 0.95).lathe([Vector2(0, -0.14), Vector2(0.16, -0.13), Vector2(0.18, 0.0), Vector2(0.16, 0.13), Vector2(0, 0.14)], 20)
		return k.commit(RaceLook.prop(0.0, 0.4)))

## Soldadito de madera.
static func soldier(tone: int) -> Mesh:
	return RaceProps._once("soldier%d" % tone, func():
		var k := MeshKit.new()
		var coat: Color = [Color("c8142b"), Color("2457b0"), Color("177a45")][tone]
		k.paint(Color("20242e"), 0.35).lathe([Vector2(0.6, -0.05), Vector2(0.6, 0.12), Vector2(0, 0.14)], 20)
		for sg in [-1.0, 1.0]:
			k.paint(Color("f6f1e6"), 0.35).tube([Vector3(sg * 0.19, 0.2, 0), Vector3(sg * 0.19, 1.25, 0)], 0.17, 12)
			k.paint(Color("20242e"), 0.25).tube([Vector3(sg * 0.19, 0.1, 0), Vector3(sg * 0.19, 0.55, 0)], 0.19, 12)
			k.paint(coat, 0.3).tube([Vector3(sg * 0.42, 2.0, 0), Vector3(sg * 0.52, 1.6, 0.04), Vector3(sg * 0.5, 1.2, 0.1)], [0.13, 0.12, 0.1], 10)
			k.paint(RaceProps.GOLD, 0.25, 0.9).ball(Vector3(sg * 0.44, 2.08, 0), Vector3(0.2, 0.08, 0.17), 10, 6)
			k.paint(Color("f1c9a0"), 0.5).ball(Vector3(sg * 0.5, 1.12, 0.12), Vector3.ONE * 0.1, 8, 6)
		k.paint(coat, 0.3).lathe([Vector2(0.38, 1.2), Vector2(0.35, 1.6), Vector2(0.42, 2.05), Vector2(0.2, 2.2), Vector2(0, 2.2)], 20)
		k.paint(Color("f6f1e6"), 0.4)
		k.tube([Vector3(-0.3, 2.08, 0.26), Vector3(0.0, 1.7, 0.41), Vector3(0.28, 1.34, 0.32)], 0.05, 6)
		k.tube([Vector3(0.3, 2.08, 0.26), Vector3(0.0, 1.7, 0.41), Vector3(-0.28, 1.34, 0.32)], 0.05, 6)
		k.paint(RaceProps.GOLD, 0.25, 0.9).box(Vector3(0, 1.3, 0.36), Vector3(0.2, 0.16, 0.06))
		k.paint(Color("f1c9a0"), 0.5).lathe([Vector2(0.0, 2.15), Vector2(0.24, 2.2), Vector2(0.28, 2.45), Vector2(0.26, 2.72), Vector2(0, 2.76)], 18)
		k.paint(Color("14141a"), 0.2)
		for sg in [-1.0, 1.0]:
			k.ball(Vector3(sg * 0.1, 2.52, 0.26), Vector3(0.04, 0.055, 0.03), 8, 5)
			k.tube([Vector3(0, 2.36, 0.29), Vector3(sg * 0.1, 2.37, 0.28), Vector3(sg * 0.18, 2.42, 0.22)], [0.04, 0.04, 0.01], 6)
			k.paint(Color("e88a78"), 0.6).ball(Vector3(sg * 0.17, 2.42, 0.22), Vector3(0.05, 0.05, 0.03), 8, 5)
			k.paint(Color("14141a"), 0.2)
		k.lathe([Vector2(0.29, 2.66), Vector2(0.31, 2.8), Vector2(0.33, 3.3), Vector2(0.24, 3.45), Vector2(0, 3.48)], 18)
		k.paint(RaceProps.GOLD, 0.25, 0.9).tube(RaceProps.arc(Vector3(0, 2.75, 0), Vector3.RIGHT, Vector3.BACK, 0.31, 0, TAU, 18), 0.04, 6)
		k.ball(Vector3(0, 3.05, 0.32), Vector3(0.1, 0.12, 0.04), 8, 6)
		k.paint(COLS[1], 0.7).ball(Vector3(0, 3.6, 0.2), Vector3(0.08, 0.24, 0.08), 8, 7)
		return k.commit(RaceLook.prop(0.0, 0.7)))

static func bear(tone: int) -> Mesh:
	return RaceProps._once("bear%d" % tone, func():
		var k := MeshKit.new()
		var fur: Color = [Color("a8703c"), Color("d9b48a"), Color("7a4a2c")][tone]
		var pad := fur.lightened(0.4)
		k.paint(fur, 1.0).ball(Vector3(0, 1.1, 0), Vector3(0.95, 1.1, 0.8), 20, 13)
		k.ball(Vector3(0, 2.55, 0.05), Vector3(0.78, 0.7, 0.7), 20, 13)
		for sg in [-1.0, 1.0]:
			k.paint(fur, 1.0).ball(Vector3(sg * 0.6, 3.1, 0), Vector3(0.27, 0.27, 0.16), 12, 8)
			k.ball(Vector3(sg * 0.62, 0.38, 0.95), Vector3(0.4, 0.4, 0.75), 14, 9)
			k.tube([Vector3(sg * 0.75, 1.7, 0.1), Vector3(sg * 1.15, 1.25, 0.4), Vector3(sg * 1.1, 0.95, 0.75), Vector3(sg * 1.05, 0.88, 0.92)], [0.27, 0.29, 0.28, 0.05], 10)
			k.paint(pad, 1.0).ball(Vector3(sg * 0.6, 3.08, 0.11), Vector3(0.16, 0.16, 0.09), 10, 6)
			k.ball(Vector3(sg * 0.62, 0.4, 1.62), Vector3(0.27, 0.27, 0.1), 12, 7)
			k.paint(Color("0e0c0c"), 0.08).ball(Vector3(sg * 0.27, 2.7, 0.66), Vector3.ONE * 0.085, 10, 7)
			k.paint(RaceProps.RED, 0.6).tube([Vector3(0, 1.95, 0.74), Vector3(sg * 0.3, 2.1, 0.78), Vector3(sg * 0.44, 1.94, 0.76), Vector3(sg * 0.3, 1.82, 0.78), Vector3(0, 1.95, 0.74)], [0.05, 0.12, 0.13, 0.12, 0.05], 8)
		k.paint(pad, 1.0).ball(Vector3(0, 1.05, 0.3), Vector3(0.62, 0.75, 0.58), 16, 10)
		k.ball(Vector3(0, 2.4, 0.58), Vector3(0.33, 0.26, 0.26), 14, 9)
		k.paint(Color("1a1212"), 0.15).ball(Vector3(0, 2.5, 0.83), Vector3(0.12, 0.085, 0.07), 10, 7)
		return k.commit(RaceLook.prop(0.0)))

static func drum() -> Mesh:
	return RaceProps._once("drum", func():
		var k := MeshKit.new()
		k.paint(Color("c8142b"), 0.35).lathe([Vector2(1.0, 0), Vector2(1.0, 1.3)], 28)
		k.paint(Color("f6eedd"), 0.7).lathe([Vector2(1.02, 1.36), Vector2(0, 1.4)], 28)
		k.paint(RaceProps.GOLD, 0.25, 0.9)
		for y in [0.06, 1.3]:
			k.tube(RaceProps.arc(Vector3(0, y, 0), Vector3.RIGHT, Vector3.BACK, 1.02, 0, TAU, 28), 0.08, 7)
		k.paint(Color("f6eedd"), 0.7)
		for i in 12:
			var a := TAU * i / 12.0
			var b := TAU * (i + 0.5) / 12.0
			var c := TAU * (i + 1.0) / 12.0
			k.tube([Vector3(cos(a) * 1.03, 0.1, sin(a) * 1.03), Vector3(cos(b) * 1.03, 1.26, sin(b) * 1.03), Vector3(cos(c) * 1.03, 0.1, sin(c) * 1.03)], 0.03, 5)
		return k.commit(RaceLook.prop(0.0, 0.5)))

static func ball_toy(tone: int) -> Mesh:
	return RaceProps._once("balltoy%d" % tone, func():
		var k := MeshKit.new()
		var rs := []
		for i in 13:
			var t := PI * i / 12.0
			rs.append([sin(t), 1.0 - cos(t)])
		for i in 12:
			k.paint(COLS[tone] if i < 4 or i > 7 else Color("fff6e8"), 0.18)
			if i == 5 or i == 6:
				k.paint(COLS[(tone + 1) % 6], 0.18)
			k.lathe([Vector2(rs[i][0], rs[i][1]), Vector2(rs[i + 1][0], rs[i + 1][1])], 28)
		return k.commit(RaceLook.prop(0.0, 0.9)))

static func top_toy() -> Mesh:
	return RaceProps._once("top", func():
		var k := MeshKit.new()
		var prof := [Vector2(0.03, 0), Vector2(0.25, 0.35), Vector2(0.95, 0.95), Vector2(1.05, 1.15), Vector2(0.8, 1.4), Vector2(0.2, 1.6), Vector2(0.1, 2.2), Vector2(0.17, 2.3), Vector2(0, 2.4)]
		for i in prof.size() - 1:
			k.paint([RaceProps.GOLD, COLS[0], COLS[1], COLS[3], COLS[2], COLS[0], RaceProps.GOLD, RaceProps.GOLD][i], 0.15, 0.2).lathe([prof[i], prof[i + 1]], 28)
		for i in 6:
			var a := TAU * i / 6.0
			k.paint(Color("fff6e8"), 0.2).ball(Vector3(cos(a) * 0.98, 1.05, sin(a) * 0.98), Vector3.ONE * 0.13, 8, 6)
		return k.commit(RaceLook.prop(0.0, 0.9)))

static func pencil(tone: int) -> Mesh:
	return RaceProps._once("pencil%d" % tone, func():
		var k := MeshKit.new()
		k.paint(COLS[tone], 0.3).lathe([Vector2(0.5, 0), Vector2(0.5, 11.0)], 6)
		k.paint(Color("e8c08a"), 0.8).lathe([Vector2(0.5, 11.0), Vector2(0.16, 12.6)], 12)
		k.paint(COLS[tone].darkened(0.3), 0.4).lathe([Vector2(0.16, 12.6), Vector2(0, 13.2)], 12)
		k.paint(Color("c0c6d0"), 0.25, 0.9).lathe([Vector2(0.54, -0.1), Vector2(0.54, 0.9)], 16)
		return k.commit(RaceLook.prop(0.0, 0.6)))

## El cuarto: paredes con zócalo, estanterías con juguetes y ventanales a la noche nevada.
func _room() -> void:
	var walls := [[Vector3(LEFT, 0, 0), Vector3.RIGHT, FRONT - BACK], [Vector3(RIGHT, 0, 0), Vector3.LEFT, FRONT - BACK], [Vector3(-6, 0, BACK), Vector3.BACK, RIGHT - LEFT], [Vector3(-6, 0, FRONT), Vector3.FORWARD, RIGHT - LEFT]]
	for w in walls.size():
		var nor: Vector3 = walls[w][1]
		var b := Basis(Vector3.UP.cross(nor), Vector3.UP, nor)
		var span: float = walls[w][2]
		var k := MeshKit.new()
		k.paint(Color("7a2f2a"), 0.85).box(Vector3(0, TALL * 0.5, -0.5), Vector3(span, TALL, 1.0))
		for i in int(span / 9.0):  # rayas del empapelado
			k.paint(Color("923a32"), 0.85).box(Vector3(-span * 0.5 + 4.5 + i * 9.0, 46, 0.05), Vector3(3.4, TALL - 28, 0.12))
		k.paint(Color("3f2414"), 0.5).box(Vector3(0, 8.0, 0.4), Vector3(span, 16.0, 0.9))
		for y in [1.0, 16.5, 72.0]:
			k.paint(Color("5a3520"), 0.4).box(Vector3(0, y, 1.0), Vector3(span, 2.2, 2.0))
		for i in int(span / 14.0):
			k.paint(Color("4e2d1a"), 0.45).box(Vector3(-span * 0.5 + 7.0 + i * 14.0, 8.6, 1.0), Vector3(10.5, 10.5, 0.5))
		var n := int(span / 62.0)
		for i in n:
			var x := (i - (n - 1) * 0.5) * 60.0
			var cw := 17.0
			for px in 3:  # vidrios: azul noche, más claros abajo
				for py in 4:
					var c := Vector3(x + (px - 1) * 11.4, 26.5 + py * 9.6, 0.6)
					k.paint(Color("3d6fc4").lerp(Color("14244e"), py / 3.0 + 0.1 * (px % 2)), 0.1, 0.0, 0.20 - py * 0.035)
					k.box(c, Vector3(10.6, 8.8, 0.4))
			k.paint(Color("f4e8d4"), 0.5)
			for px in 4:
				k.box(Vector3(x + (px - 1.5) * 11.4, 41, 1.2), Vector3(0.9, 39.6, 1.2))
			for py in 5:
				k.box(Vector3(x, 21.7 + py * 9.6, 1.2), Vector3(35.1, 0.9, 1.2))
			k.box(Vector3(x, 20.6, 2.6), Vector3(39, 1.4, 4.4))
			k.paint(Color("eaf2ff"), 0.8)
			for px in 3:
				k.ball(Vector3(x + (px - 1) * 11.4, 22.6, 1.0), Vector3(5.4, 1.5, 0.7), 12, 6)
			for sg in [-1.0, 1.0]:
				k.paint(Color("c8142b"), 0.9)
				for q in 5:
					k.tube([Vector3(x + sg * (cw + 2.0 + q * 1.5), 63, 2.0), Vector3(x + sg * (cw + 2.6 + q * 1.3), 40, 2.4), Vector3(x + sg * (cw + 4.2 + q * 0.9), 21, 2.0)], [1.0, 1.1, 0.9], 7)
			k.paint(RaceProps.GOLD, 0.25, 0.9).tube([Vector3(x - 27, 63.6, 2.4), Vector3(x + 27, 63.6, 2.4)], 0.7, 8)
		_add(k.commit(RaceLook.prop(0.0)), Transform3D(b, walls[w][0]), false)
		for i in n + 1:  # estantes entre ventanas
			var x := (i - n * 0.5) * 60.0
			for sh in 2:
				var p: Vector3 = walls[w][0] + b * Vector3(x, 24.0 + sh * 17.0, 4.0)
				var sk := MeshKit.new()
				sk.paint(Color("6a4024"), 0.5).box(Vector3.ZERO, Vector3(16, 1.0, 7.0))
				_add(sk.commit(RaceLook.prop(0.0)), Transform3D(b, p), false)
				for q in 3:
					var m: Mesh = [bear(q), ball_toy((i + q) % 6), soldier(q), drum(), RaceProps.gift((i + sh) % 5)][(i * 2 + q * 3 + sh) % 5]
					_add(m, Transform3D(b.scaled(Vector3.ONE * (2.4 if m != soldier(q) else 2.8)), p + b * Vector3((q - 1) * 5.2, 0.5, 0.2)), false)

func _lights_above() -> void:
	var shade := MeshKit.new()
	shade.paint(Color("1f5a44"), 0.35, 0.3).lathe([Vector2(0.4, 2.2), Vector2(1.2, 1.9), Vector2(4.2, 0.0), Vector2(4.3, -0.2)], 28)
	shade.paint(Color("f4e8d4"), 0.6).lathe([Vector2(4.2, -0.2), Vector2(1.1, 1.5), Vector2(0, 1.6)], 28)
	shade.paint(Color("ffd9a0"), 0.3, 0.0, 1.0).ball(Vector3(0, 0.1, 0), Vector3(1.4, 1.2, 1.4), 16, 10)
	shade.paint(Color("20242e"), 0.6).tube([Vector3(0, 2, 0), Vector3(0, 50, 0)], 0.16, 6)
	var lamp := shade.commit(RaceLook.prop(0.0, 0.3))
	for q in 22:
		var s := track.length * q / 22.0
		var p := track.point(s, 5.0 if q % 2 == 0 else -5.0) + Vector3.UP * 21.0
		_add(lamp, Transform3D(Basis(), p), false)
		var l := SpotLight3D.new()
		l.position = p + Vector3.DOWN * 0.5
		l.rotation.x = -PI * 0.5
		l.light_color = Color("ffc98a")
		l.light_energy = 19.0
		l.spot_range = 36.0
		l.spot_angle = 50.0
		l.spot_attenuation = 0.8
		l.light_volumetric_fog_energy = 1.2
		l.distance_fade_enabled = true
		l.distance_fade_begin = 120.0
		l.distance_fade_length = 40.0
		add_child(l)
	var beams := MeshKit.new()
	beams.paint(Color("3a2010"), 0.8)
	for i in 9:
		beams.box(Vector3(-6, 71, BACK + 18 + i * 35.0), Vector3(RIGHT - LEFT, 3.0, 3.4))
	_add(beams.commit(RaceLook.prop(0.0)), Transform3D(), false)

func _free(x: float, z: float, margin: float) -> bool:
	return road_dist(x, z) > margin and x > LEFT + 14 and x < RIGHT - 14 and z > BACK + 14 and z < FRONT - 14 and not (x > -18 and x < 82 and z > 33 and z < 69)

func _blocks() -> void:
	for i in 58:  # torres de cubos
		var x := rng.randf_range(LEFT, RIGHT)
		var z := rng.randf_range(BACK, FRONT)
		if not _free(x, z, 18.5):
			continue
		var size := rng.randf_range(3.2, 5.6)
		var y := ground(x, z)
		for h in rng.randi_range(1, 4):
			_add(block(rng.randi() % 6), Transform3D(Basis(Vector3.UP, rng.randf_range(-0.5, 0.5) + i).scaled(Vector3.ONE * size), Vector3(x + rng.randf_range(-0.4, 0.4), y, z + rng.randf_range(-0.4, 0.4))))
			y += size
			size *= 0.88
	for i in 40:  # regalos, pelotas, tambores, osos y trompos enormes
		var x := rng.randf_range(LEFT, RIGHT)
		var z := rng.randf_range(BACK, FRONT)
		if not _free(x, z, 20.0):
			continue
		var m: Mesh = [RaceProps.gift(i % 5), ball_toy(i % 6), drum(), bear(i % 3), top_toy()][i % 5]
		var size: float = [rng.randf_range(5, 9), rng.randf_range(2.5, 4.5), 4.0, rng.randf_range(3.2, 5.0), 3.4][i % 5]
		var n := _add(m, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * size), Vector3(x, ground(x, z), z)))
		if i % 5 == 4:
			_moving.append(func(t: float) -> void: n.basis = (Basis(Vector3.UP, t * 1.3) * Basis(Vector3.RIGHT, 0.16) * Basis(Vector3.UP, t * 9.0)).scaled(Vector3.ONE * size))
	for i in 20:  # lápices parados
		var s := track.length * (i + 0.5) / 20.0
		_beside(pencil(i % 6), s, 13.6 if i % 2 == 0 else -13.6, 0.75, 0.0)

## Engranajes de pie que se mueven entre ellos, en las curvas.
func _gears() -> void:
	for q in [[0.20, 23.0], [0.36, -24.0], [0.55, 24.0], [0.70, -24.0], [0.82, 24.0]]:
		var s: float = track.length * q[0]
		var p := track.point(s, q[1])
		var z := -track.right(s) * signf(q[1])
		var b := Basis(Vector3.UP.cross(z), Vector3.UP, z)
		var base := Vector3(p.x, ground(p.x, p.z), p.z)
		for g in [[0.0, 6.2, 6.4, 16, 0, 1.0], [10.7, 4.6, 4.6, 12, 3, -1.39], [-8.9, 3.0, 3.1, 8, 1, -2.06]]:
			var n := _add(gear(g[4], g[3]), Transform3D(b.scaled(Vector3.ONE * g[1]), base + b * Vector3(g[0], g[2] + 0.4, 0)))
			var bb := n.basis
			_moving.append(func(t: float) -> void: n.basis = bb * Basis(Vector3.BACK, t * 0.55 * g[5]))
			var k := MeshKit.new()
			k.paint(Color("4e2d1a"), 0.5).box(Vector3(0, g[2] * 0.5, -1.2), Vector3(1.0, g[2] + 0.6, 1.0))
			_add(k.commit(RaceLook.prop(0.0)), Transform3D(b, base + b * Vector3(g[0], 0, 0)))

## Cinta transportadora con regalos, paralela a la recta de largada.
func _belt() -> void:
	const Z := 104.0
	const X0 := -90.0
	const X1 := 90.0
	var k := MeshKit.new()
	k.paint(Color("20242e"), 0.6).box(Vector3(0, 4.2, Z), Vector3(X1 - X0, 0.4, 7.0))
	for z in [Z - 3.8, Z + 3.8]:
		k.paint(Color("f2b632"), 0.35).box(Vector3(0, 4.2, z), Vector3(X1 - X0, 1.2, 0.6))
	for i in 46:
		var x := lerpf(X0, X1, i / 45.0)
		k.paint(Color("aeb6c4"), 0.25, 0.9).tube([Vector3(x, 3.7, Z - 3.6), Vector3(x, 3.7, Z + 3.6)], 0.34, 8)
		if i % 5 == 0:
			for z in [Z - 3.4, Z + 3.4]:
				k.paint(Color("a3182a"), 0.4).box(Vector3(x, 1.8, z), Vector3(0.9, 4.0, 0.9))
	for x in [X0 + 22.0, X1 - 22.0]:  # máquinas por donde pasan
		k.paint(Color("2f6fd8"), 0.3).box(Vector3(x, 12.0, Z), Vector3(14, 6.5, 11))
		for sg in [-1.0, 1.0]:
			k.box(Vector3(x, 6.0, Z + sg * 4.9), Vector3(14, 8, 1.2))
		k.paint(Color("e23b3b"), 0.3)
		k.tube([Vector3(x - 3, 15, Z), Vector3(x - 3, 20, Z), Vector3(x - 2, 22, Z)], [1.3, 1.1, 1.6], 12)
		for i in 7:
			k.blink = Vector2(i * 0.2, 1.0)
			k.paint(COLS[i % 6], 0.2, 0.0, 1.0).ball(Vector3(x - 5.4 + i * 1.8, 11.0, Z - 5.7), Vector3.ONE * 0.5, 10, 7)
		k.blink = Vector2.ZERO
	_add(k.commit(RaceLook.prop(0.0, 0.4)), Transform3D())
	for i in 15:
		var n := _add([RaceProps.gift(i % 5), bear(i % 3), ball_toy(i % 6)][i % 3], Transform3D(), i % 2 == 0)
		var size: float = [3.6, 1.5, 1.8][i % 3]
		_moving.append(func(t: float) -> void:
			n.transform = Transform3D(Basis(Vector3.UP, PI + i).scaled(Vector3.ONE * size), Vector3(lerpf(X0, X1, fposmod(t * 0.028 + i / 15.0, 1.0)), 4.4, Z)))

## Tren de juguete que da vueltas por el medio.
func _train() -> void:
	const C := Vector3(32, 0, 51)
	const R := Vector2(40, 11)
	var at := func(a: float) -> Vector3: return C + Vector3(cos(a) * R.x, 0.35, sin(a) * R.y)
	var k := MeshKit.new()
	for i in 90:
		var a := TAU * i / 90.0
		var p: Vector3 = at.call(a)
		var d: Vector3 = (at.call(a + 0.01) - p).normalized()
		k.xf = Transform3D(Basis(Vector3.UP.cross(d), Vector3.UP, d), p)
		k.paint(Color("8a5a30"), 0.7).box(Vector3.ZERO, Vector3(3.4, 0.24, 0.7))
	k.xf = Transform3D()
	for sg in [-1.0, 1.0]:
		var rail := []
		for i in 91:
			var a := TAU * i / 90.0
			var p: Vector3 = at.call(a)
			var d: Vector3 = (at.call(a + 0.01) - p).normalized()
			rail.append(p + Vector3.UP.cross(d) * sg * 1.1 + Vector3.UP * 0.22)
		k.paint(Color("c0c6d0"), 0.25, 0.95).tube(rail, 0.13, 6)
	_add(k.commit(RaceLook.prop(0.0)), Transform3D())
	for i in 6:
		var n := _add(_wagon(i), Transform3D())
		_moving.append(func(t: float) -> void:
			var a := t * 0.24 - i * 0.135
			var p: Vector3 = at.call(a)
			var d: Vector3 = (at.call(a + 0.01) - p).normalized()
			n.transform = Transform3D(Basis(Vector3.UP.cross(d), Vector3.UP, d), p + Vector3.UP * 0.3))

static func _wagon(i: int) -> Mesh:
	return RaceProps._once("wagon%d" % i, func():
		var k := MeshKit.new()
		k.paint(Color("20242e"), 0.4).box(Vector3(0, 0.75, 0), Vector3(2.3, 0.35, 4.4))
		for z in [-1.4, 1.4]:
			for sg in [-1.0, 1.0]:
				k.paint(COLS[1], 0.3).tube([Vector3(sg * 1.0, 0.55, z), Vector3(sg * 1.35, 0.55, z)], 0.55, 16)
				k.ball(Vector3(sg * 1.35, 0.55, z), Vector3(0.08, 0.55, 0.55), 14, 8)
		if i == 0:
			k.paint(COLS[2], 0.25).tube([Vector3(0, 1.9, -0.9), Vector3(0, 1.9, 1.95), Vector3(0, 1.9, 2.1)], [1.0, 1.0, 0.7], 18)
			k.box(Vector3(0, 2.4, -1.3), Vector3(2.2, 2.9, 1.7))
			k.paint(COLS[0], 0.3).box(Vector3(0, 3.95, -1.3), Vector3(2.7, 0.3, 2.3))
			k.paint(Color("20242e"), 0.3)
			k.tube([Vector3(0, 2.7, 1.3), Vector3(0, 3.6, 1.3), Vector3(0, 4.1, 1.3)], [0.3, 0.32, 0.55], 12)
			k.paint(RaceProps.GOLD, 0.2, 0.9).tube([Vector3(0, 2.8, 0.2), Vector3(0, 3.3, 0.2)], [0.35, 0.1], 12)
			k.paint(Color("fff0c0"), 0.1, 0.0, 1.0).ball(Vector3(0, 1.9, 2.2), Vector3(0.4, 0.4, 0.15), 12, 7)
			for sg in [-1.0, 1.0]:
				k.paint(Color("ffcf7a"), 0.2, 0.0, 0.5).box(Vector3(sg * 1.1, 2.9, -1.3), Vector3(0.08, 1.0, 0.9))
		else:
			k.paint(COLS[i % 6], 0.3).box(Vector3(0, 1.5, 0), Vector3(2.3, 1.2, 4.0))
			k.xf = Transform3D(Basis(), Vector3(0, 2.0, 0))
			for q in 5:
				k.paint(COLS[(i + q) % 6], 0.25).box(Vector3((q % 2) * 0.9 - 0.45, 0.4 + 0.25 * (q % 3), -1.4 + q * 0.7), Vector3.ONE * 0.9)
			k.xf = Transform3D()
		return k.commit(RaceLook.prop(0.0, 0.6)))

func _crowd() -> void:
	for i in 40:
		var s := -10.0 + i * 3.6 if i < 24 else track.length * (0.25 + (i - 24) * 0.042)
		var n := _beside(soldier(i % 3), s, (1.0 if i % 2 == 0 else -1.0) * (12.9 if i < 24 else 14.5), 1.15 if i < 24 else 1.7, 0.0)
		var b := n.basis
		_moving.append(func(t: float) -> void: n.basis = b * Basis(Vector3.BACK, sin(t * 5.0 + i) * 0.05))

## Aros de plástico de colores por donde se pasa.
func _hoops() -> void:
	var s0 := track.locate(Vector3(-119, 0, 0)).x - 28.0
	for i in 11:
		var tone := i % 6
		var m := RaceProps._once("hoop%d" % tone, func():
			var k := MeshKit.new()
			k.paint(COLS[tone], 0.12, 0.0, 0.06).tube(RaceProps.arc(Vector3(0, 1.6, 0), Vector3.RIGHT, Vector3.UP, 10.6, 0, TAU, 44), 0.6, 12)
			for j in 40:
				var a := TAU * j / 40.0
				k.blink = Vector2(j / 10.0, 0.9)
				k.paint(Color("fff0c8"), 0.2, 0.0, 0.9).bulb(Vector3(cos(a) * 10.0, 1.6 + sin(a) * 10.0, 0), 0.13)
			return k.commit(RaceLook.prop(0.0, 0.9)))
		_add(m, _across(s0 + i * 5.5))
		if i % 3 == 0:
			_lamp(track.at(s0 + i * 5.5) + Vector3.UP * 5.5, COLS[tone].lerp(Color("ffd9a0"), 0.4), 3.0, 14.0)
