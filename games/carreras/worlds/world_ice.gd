## Montaña y cueva de hielo: subida por una cueva de cristales, puente sobre el abismo y bajada.
extends RaceWorld

const CHASM := Vector2(38, -66)
const PEAK := Vector2(48, 14)
const CYAN := Color("58e0ff")
const VIOLET := Color("9a6bff")

var _cave := Vector2.ZERO  # tramo de pista (desde, hasta)
var _bridge := Vector2.ZERO

func _init() -> void:
	title = "PARTY HUB  ·  COPA DEL GLACIAR"
	curb_colors = [Color("2b8fd8"), Color("eaf6ff")]
	gate_colors = [Color("1f7fd0"), Color("eaf6ff"), Color("123a7a")]
	mountain_mat = RaceLook.shader_mat("snow", {"detail": 1.6})
	mountain_height = 150.0
	rim_slope = 0.55
	terrain_seed = 23
	sky_params = {"low": Vector3(0.02, 0.10, 0.17), "high": Vector3(0.002, 0.006, 0.032), "rim": Vector3(0.02, 0.09, 0.10), "aurora_power": 1.55}
	sun_color = Color("a8d8ff")
	sun_energy = 0.6
	ambient_color = Color("3f7fb0")
	ambient_energy = 0.42
	haze = 0.008
	contrast = 1.14
	fog_color = Color("0c2a44")
	haze_glow = Color("03121c")
	road_params = {"packed_a": Vector3(0.34, 0.52, 0.66), "packed_b": Vector3(0.66, 0.80, 0.90), "deep_a": Vector3(0.02, 0.10, 0.16), "deep_b": Vector3(0.06, 0.26, 0.34), "cracks": 0.9}
	flakes = 5200
	flake_params = {"speed": 1.5}
	intro_eyes = [Vector3(20, 60, -150), Vector3(-60, 48, -50), Vector3(-50, 14, 92)]
	intro_looks = [Vector3(38, 16, -50), Vector3(20, 20, 0), Vector3(10, 4, 84)]

func build(t: RaceTrack) -> void:
	_cave = Vector2(t.locate(Vector3(118, 0, 20)).x, t.locate(Vector3(98, 0, -34)).x)
	_bridge = Vector2(t.locate(Vector3(66, 0, -59)).x, t.locate(Vector3(10, 0, -61)).x)
	super.build(t)

func relief(_x: float, _z: float) -> float:
	return 17.0

func shape(x: float, z: float, d: float, h: float) -> float:
	var peak := exp(-Vector2(x, z).distance_squared_to(PEAK) / 900.0) * 34.0 * smoothstep(16.0, 34.0, d)
	var c := Vector2((x - CHASM.x) / 25.0, (z - CHASM.y) / 62.0).length()
	return lerpf(-34.0, h + peak, smoothstep(0.80, 1.08, c))

func bank_floor(p: Vector3, s: float) -> float:
	return p.y - 2.6 if s > _bridge.x - 6.0 and s < _bridge.y + 6.0 else ground(p.x, p.z)

func _scenery() -> void:
	_mountains()
	_fence_lights()
	_build_cave()
	_build_bridge()
	_camp()
	_scatter([[RaceProps.pine(1, 0), RaceProps.pine(0, 0)], [RaceProps.pine(1, 1), RaceProps.pine(0, 1)]], 620, func(x: float, z: float, d: float) -> bool:
		return d > 16.0 and ground(x, z) > -3.0 and ground(x, z) < 30.0 and rng.randf() < smoothstep(80.0, 20.0, d) + 0.1)
	_scatter([[crystal(0)], [crystal(1)], [crystal(2)]], 230, func(_x: float, _z: float, d: float) -> bool: return d > 13.5 and d < 42.0, 0.6, 2.4, 0.3)

func _in(s: float, span: Vector2) -> bool:
	return s > span.x and s < span.y

## Racimo de cristales que brillan por dentro.
static func crystal(kind: int) -> Mesh:
	return RaceProps._once("crystal%d" % kind, func():
		var r := RandomNumberGenerator.new()
		r.seed = 40 + kind
		var k := MeshKit.new()
		var tone: Color = [CYAN, VIOLET, Color("7ff0e0")][kind]
		for i in 7:
			var a := TAU * i / 7.0 + r.randf()
			var lean := 0.0 if i == 0 else r.randf_range(0.25, 0.75)
			var tall := 2.6 if i == 0 else r.randf_range(0.8, 1.9)
			var wide := tall * r.randf_range(0.13, 0.18)
			k.xf = Transform3D(Basis(Vector3(-sin(a), 0, cos(a)).normalized(), -lean), Vector3(cos(a), 0, sin(a)) * lean * 0.6)
			var prev := []
			for ring in [[wide * 0.7, -0.3, 0.05], [wide, tall * 0.62, 0.22], [0.0, tall, 0.5]]:
				var row := []
				for j in 6:
					row.append(Vector3(cos(TAU * j / 6.0) * ring[0], ring[1], sin(TAU * j / 6.0) * ring[0]))
				if not prev.is_empty():
					for j in 6:  # caras planas: cada una refleja distinto
						var q := (j + 1) % 6
						var mid := cos(TAU * (j + 0.5) / 6.0)
						var nor := Vector3(mid, 0.25, sin(TAU * (j + 0.5) / 6.0))
						k.paint(tone.lerp(Color.WHITE, r.randf() * 0.45), 0.06, 0.1, ring[2] * r.randf_range(0.5, 1.0))
						var o := k.vert(prev[j], nor)
						k.vert(prev[q], nor)
						k.vert(row[q], nor)
						k.vert(row[j], nor)
						k.tri(o, o + 1, o + 2)
						k.tri(o, o + 2, o + 3)
				prev = row
		return k.commit(RaceLook.prop(0.0, 0.5)))

## Cueva: bóveda con relieve, cristales a los costados y luces que cambian de color.
func _build_cave() -> void:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.11
	var step := 2.0
	var n := int((_cave.y - _cave.x) / step)
	const SEG := 18
	for shell in 2:  # 0 = adentro, 1 = la montaña por afuera
		var k := MeshKit.new()
		var grid := []
		for i in n + 1:
			grid.append([])
			var s := _cave.x + i * step
			var c := track.at(s)
			var r := track.right(s)
			for j in SEG + 1:
				var a := lerpf(-0.12, PI + 0.12, float(j) / SEG)
				var d := r * cos(a) + Vector3.UP * sin(a)
				var bump := noise.get_noise_3d(c.x + d.x * 9.0, c.y + d.y * 9.0, c.z + d.z * 9.0)
				var rad := Vector2(11.4, 8.6) + Vector2.ONE * bump * 3.4 if shell == 0 else Vector2(18.0, 13.5) + Vector2.ONE * bump * 5.0
				var p := c + r * cos(a) * rad.x + Vector3.UP * (sin(a) * rad.y - 0.4)
				if shell == 0:
					var jag := 0.55 if (i + j) % 2 == 0 else -0.45
					grid[i].append(p + d * jag * (0.4 + rng.randf()))
				else:
					k.paint(Color(clampf(0.75 - sin(a), 0, 1) * 0.8, 0, 0))
					k.vert(p, d + Vector3.UP * bump)
		if shell == 0:  # hielo tallado: cada cara plana, con su tono y su brillo
			for i in n:
				var c := track.at(_cave.x + i * step) + Vector3.UP * 3.0
				for j in SEG:
					for q in [[grid[i][j], grid[i][j + 1], grid[i + 1][j]], [grid[i][j + 1], grid[i + 1][j + 1], grid[i + 1][j]]]:
						var nor: Vector3 = (q[1] - q[0]).cross(q[2] - q[0]).normalized()
						nor *= signf(nor.dot(c - q[0]))
						var tone := rng.randf()
						k.paint(Color("0f3f6e").lerp(Color("a9e4ff"), tone * tone), 0.08 + 0.3 * rng.randf(), 0.05, 0.10 if tone > 0.93 else 0.012)
						var o := k.vert(q[0], nor)
						k.vert(q[1], nor)
						k.vert(q[2], nor)
						k.tri(o, o + 1, o + 2)
		else:
			_strip(k, n, SEG + 1)
		_add(k.commit(RaceLook.prop(0.0, 0.6) if shell == 0 else ground_mat), Transform3D())
	for e in [_cave.x, _cave.y]:  # bocas: tapa entre las dos cáscaras, con estalactitas
		var t := _across(e)
		var sg := -1.0 if e == _cave.x else 1.0
		var k := MeshKit.new()
		for j in 40:
			var a := lerpf(-0.1, PI + 0.1, j / 39.0)
			var o := Vector3(cos(a) * 14.6, sin(a) * 11.0 - 0.4, 0)
			k.paint(Color("9fd8f5").lerp(Color.WHITE, rng.randf() * 0.6), 0.2, 0.0, 0.03)
			k.ball(o, Vector3(3.6, 2.9, 2.2) * rng.randf_range(0.8, 1.15), 8, 6)
			if sin(a) > 0.35:
				var len_s := rng.randf_range(0.8, 2.6)
				var tip := Vector3(cos(a) * 11.0, sin(a) * 8.2, 0)
				k.tube([tip, tip + Vector3.DOWN * len_s * 0.5, tip + Vector3.DOWN * len_s], [0.32, 0.2, 0.0], 6)
		_add(k.commit(RaceLook.prop(0.5, 0.7)), t)
		_lamp(t.origin + track.dir(e) * sg * 5.0 + Vector3.UP * 5.0, CYAN, 4.0, 18.0, 0.4)
	var i := 0
	var s := _cave.x + 4.0
	while s < _cave.y - 2.0:
		for sg in [-1.0, 1.0]:
			var p := track.point(s + rng.randf() * 2.0, sg * rng.randf_range(9.6, 10.6))
			var tilt := Basis(track.dir(s), sg * rng.randf_range(0.2, 0.6))
			_add(crystal((i + (1 if sg > 0 else 0)) % 3), Transform3D(tilt.scaled(Vector3.ONE * rng.randf_range(0.7, 1.5)), p + Vector3.UP * 0.4))
		if i % 2 == 0:
			var tone: Color = [CYAN, VIOLET, Color("4affc8")][(i / 2) % 3]
			_lamp(track.at(s) + Vector3.UP * 4.6, tone, 5.0, 16.0, 0.35)
			_add(crystal((i / 2) % 3), Transform3D(Basis(Vector3.RIGHT, PI).scaled(Vector3.ONE * 1.3), track.at(s) + Vector3.UP * 8.4))
		i += 1
		s += 4.5

## Puente: arcos de hielo que bajan al abismo, con cascadas congeladas en las paredes.
func _build_bridge() -> void:
	var under := MeshKit.new()
	under.paint(Color("6fb4d8"), 0.25)
	var n := int((_bridge.y - _bridge.x) / 3.0)
	for i in n + 1:
		var s := lerpf(_bridge.x, _bridge.y, float(i) / n)
		for x in [-14.6, 14.6]:
			under.vert(track.point(s, x) + Vector3.DOWN * 2.6, Vector3.DOWN)
	_strip(under, n, 2)
	_add(under.commit(RaceLook.prop(0.0, 0.5)), Transform3D())
	for i in 5:
		var s := lerpf(_bridge.x, _bridge.y, (i + 0.5) / 5.0)
		var k := MeshKit.new()
		for sg in [-1.0, 1.0]:
			k.paint(Color("9ad6f2"), 0.12, 0.05, 0.03)
			k.tube([Vector3(sg * 12.5, -2.0, 0), Vector3(sg * 12.0, -14, 0), Vector3(sg * 14.0, -60, 0)], [2.0, 1.4, 3.4], 9)
			k.tube(RaceProps.arc(Vector3(0, -15.0, 0), Vector3.RIGHT * sg, Vector3.UP, 12.0, 0.0, PI * 0.5, 8), 1.0, 7)
		_add(k.commit(RaceLook.prop(0.4, 0.6)), _across(s))
	for sg in [-1.0, 1.0]:
		for i in 7:
			var a := lerpf(-0.9, 0.9, i / 6.0) + (0.0 if sg > 0 else PI)
			var p := CHASM + Vector2(cos(a) * 22.5, sin(a) * 52.0)
			if road_dist(p.x, p.y) < 14.0:
				continue
			var k := MeshKit.new()
			for q in 9:
				var x := (q - 4) * 0.9
				var top := rng.randf_range(-1.0, 1.0)
				k.paint(Color("7fd0f5").lerp(Color.WHITE, rng.randf() * 0.7), 0.1, 0.0, 0.05)
				k.tube([Vector3(x, 14 + top, -1.5), Vector3(x, 12 + top, 0.6), Vector3(x * 0.95, 0, 1.2), Vector3(x * 0.9, rng.randf_range(-18, -8), 1.4)], [0.5, 0.8, 0.6, 0.0], 7)
			var z := Vector3(-cos(a), 0, 0).normalized()
			_add(k.commit(RaceLook.prop(0.2, 0.7)), Transform3D(Basis(Vector3.UP.cross(z), Vector3.UP, z), Vector3(p.x, ground(CHASM.x + cos(a) * 30.0, p.y) - 14.0, p.y)))
	_lamp(Vector3(CHASM.x, -8, CHASM.y - 24.0), CYAN, 14.0, 42.0, 2.5)
	_lamp(Vector3(CHASM.x, -8, CHASM.y + 24.0), VIOLET, 14.0, 42.0, 2.5)

static func penguin(scarf: int) -> Mesh:
	return RaceProps._once("penguin%d" % scarf, func():
		var k := MeshKit.new()
		var ink := Color("171c2b")
		k.paint(ink, 0.5).ball(Vector3(0, 0.85, 0), Vector3(0.52, 0.85, 0.46), 16, 11)
		k.paint(Color("f3f6fb"), 0.7).ball(Vector3(0, 0.78, 0.13), Vector3(0.41, 0.70, 0.38), 16, 11)
		k.paint(ink, 0.5).ball(Vector3(0, 1.72, 0), Vector3(0.37, 0.36, 0.36), 16, 10)
		for sg in [-1.0, 1.0]:
			k.paint(Color("f3f6fb"), 0.7).ball(Vector3(sg * 0.14, 1.74, 0.21), Vector3(0.15, 0.18, 0.16), 10, 7)
			k.paint(Color("0a0a0e"), 0.1).ball(Vector3(sg * 0.13, 1.78, 0.36), Vector3.ONE * 0.05, 8, 5)
			k.paint(ink, 0.5).tube([Vector3(sg * 0.42, 1.25, 0), Vector3(sg * 0.68, 0.95, 0.06), Vector3(sg * 0.80, 0.62, 0.12)], [0.12, 0.13, 0.03], 7)
			k.paint(Color("ff9a2e"), 0.5).ball(Vector3(sg * 0.22, 0.05, 0.2), Vector3(0.18, 0.07, 0.28), 8, 5)
		k.paint(Color("ff9a2e"), 0.5).tube([Vector3(0, 1.66, 0.32), Vector3(0, 1.63, 0.56)], [0.1, 0.01], 8)
		k.paint([RaceProps.RED, Color("ffc53a"), Color("2f9e5b")][scarf], 0.9)
		k.tube(RaceProps.arc(Vector3(0, 1.42, 0), Vector3.RIGHT, Vector3.BACK, 0.35, 0, TAU, 14), 0.1, 7)
		k.tube([Vector3(0.2, 1.38, 0.32), Vector3(0.24, 1.05, 0.5)], 0.09, 6)
		return k.commit(RaceLook.prop(0.0)))

static func igloo() -> Mesh:
	return RaceProps._once("igloo", func():
		var k := MeshKit.new()
		for row in 6:  # hileras de bloques
			var a0 := PI * 0.5 * row / 6.0
			var m := 16 - row * 2
			for i in m:
				var a := TAU * (i + (row % 2) * 0.5) / m
				if row < 3 and absf(wrapf(a - PI * 0.5, -PI, PI)) < 0.42:
					continue
				var am := a0 + PI / 24.0
				var c := Vector3(cos(a) * cos(am), sin(am), sin(a) * cos(am)) * 3.0
				var out := c.normalized()
				var side := Vector3(-sin(a), 0, cos(a))
				k.paint(Color("cfe6f7").lerp(Color.WHITE, fmod(i * 0.37 + row * 0.2, 1.0) * 0.6), 0.45)
				k.xf = Transform3D(Basis(side, side.cross(out) * -1.0, out), c)
				k.box(Vector3.ZERO, Vector3(TAU * 3.0 * cos(am) / m * 0.95, 0.76, 0.5))
		k.xf = Transform3D()
		k.paint(Color("e2f0fb"), 0.5)
		for z in [3.0, 3.6, 4.2]:
			k.tube(RaceProps.arc(Vector3(0, 0.3, z), Vector3.RIGHT, Vector3.UP, 1.2, -0.2, PI + 0.2, 12), 0.34, 8)
		k.paint(Color("ffb14f"), 0.4, 0.0, 0.55).ball(Vector3(0, 0.7, 2.2), Vector3(0.95, 0.95, 0.2), 12, 7)
		return k.commit(RaceLook.prop(0.3)))

func _camp() -> void:
	for i in 34:  # pingüinos hinchas en grupitos, que saltan
		var s := 8.0 + i * 1.7 if i < 20 else track.length * (0.62 + (i - 20) * 0.022)
		var p := _beside(penguin(i % 3), s, (1.0 if i % 2 == 0 else -1.0) * rng.randf_range(12.6, 14.5), rng.randf_range(0.8, 1.15), 0.02, rng.randf_range(-0.4, 0.4))
		var y := p.position.y
		var ph := rng.randf() * TAU
		_moving.append(func(t: float) -> void: p.position.y = y + maxf(0.0, sin(t * 6.0 + ph)) * 0.35)
	for q in [[-28.0, 22.0], [22.0, -23.0], [52.0, 24.0], [70.0, -22.0], [-50.0, -23.0]]:
		_beside(igloo(), q[0], q[1], 1.5, 0.2)
		var p := track.point(q[0], q[1] - signf(q[1]) * 7.0)
		_lamp(Vector3(p.x, ground(p.x, p.z) + 1.6, p.z), Color("ffa24d"), 3.6, 12.0)
	for q in [[2.0, -25.0, 1], [36.0, 26.0, 4], [track.length - 66.0, 24.0, 0]]:
		var p := track.point(q[0], q[1])
		var f := -track.right(q[0]) * signf(q[1])
		_house(Vector2(p.x, p.z), Vector2(f.x, f.z), q[2], 1.15)
	var s := -60.0
	var side := 1.0
	while s < track.length - 70.0:
		if not _in(s, _cave):
			var p := track.point(s, 10.6 * side) + Vector3.UP * 0.95
			_cane(p, -track.right(s) * side)
		side = -side
		s += 24.0
