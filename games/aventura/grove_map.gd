## Bosque Gigante (capítulo 5): forma del suelo y dónde está cada cosa, a escala de bichos: un
## metro de acá es medio centímetro de bosque. Lo usan las reglas y el dibujo. Se avanza hacia +X.
class_name GroveMap
extends RefCounted

const HALF := 24.0
const START := Vector2(0, 2)
const GATES := [92.0, 180.0, 268.0, 346.0]  # telarañas que cierran el paso, una por misión
const LANDING := Vector2(448, 0)  # donde bajan las libélulas
const ARENA := Vector2(1500, 0)
const ARENA_R := 22.0
const WATER := 0.35

# 1 · hormigas
const ANTHILL := Vector2(54, -8)
const HOLE := 7.0  # hasta acá hay que traer las cargas
## Cargas: [lugar, qué es, radio].
const LOADS := [[Vector2(17, -13), "seed", 1.5], [Vector2(25, 13), "berry", 1.8], [Vector2(40, 17), "petal", 1.6], [Vector2(78, 11), "acorn", 1.9], [Vector2(82, -15), "crumb", 1.6], [Vector2(31, -17), "seed", 1.5]]
const BEETLES := [Vector2(36, 1), Vector2(67, 5), Vector2(70, -14)]

# 2 · trampolines: [x, z, alto sobre el suelo, radio, envión, tipo]
const PADS := [
	[104, 4, 1.2, 1.7, 15.5, "shroom"],
	[112, -10, 1.2, 1.7, 15.5, "shroom"], [117, -12, 4.6, 2.1, 15.5, "leaf"],
	[116, 13, 1.2, 1.7, 15.5, "shroom"], [122, 11, 4.4, 2.1, 15.5, "leaf"],
	[140, 11, 1.2, 1.7, 15.5, "shroom"], [145, 13, 4.6, 2.1, 15.5, "leaf"], [150, 10, 8.4, 2.1, 15.5, "leaf"],
	[142, -14, 1.2, 1.7, 15.5, "shroom"], [147, -16, 4.6, 2.1, 15.5, "leaf"],
	[167, -13, 1.2, 1.7, 15.5, "shroom"], [170, -8, 4.8, 2.1, 15.5, "leaf"]]
## Campanillas dormidas: x, alto sobre el suelo, z. Las dos de los balancines van aparte.
const BELLS := [Vector3(107.5, 6.4, 2), Vector3(121, 9.4, -14), Vector3(126, 9.0, 13), Vector3(155, 12.6, 7), Vector3(152, 9.2, -14), Vector3(173, 9.6, -3), Vector3(132, 9.6, -3), Vector3(161, 9.6, 4)]
const SEESAWS := [Vector2(132, -3), Vector2(161, 4)]
const SEESAW_R := 2.6  # del centro a cada punta

# 3 · rocío
const SPRINGS := [Vector2(196, -16), Vector2(222, -18), Vector2(248, -16)]
const SPROUTS := [[Vector2(199, 10), 1], [Vector2(213, 3), 2], [Vector2(228, 12), 1], [Vector2(239, 2), 2], [Vector2(254, 9), 3], [Vector2(190, -2), 2]]  # [lugar, cuánta agua]; el último, con 5 o más
const DRY := [[Vector2(206, -5), 3.2], [Vector2(231, -6), 3.4], [Vector2(247, -3), 3.0]]  # musgo seco: chupa agua

# 4 · mariposas: una por vuelta. Manchas del lado derecho; el izquierdo es su espejo.
const MOTHS := [Vector2(286, 0), Vector2(307, 0), Vector2(328, 0)]
const SPOTS := [
	[Vector2(3.2, -3.0), Vector2(6.0, -0.6), Vector2(3.0, 2.6), Vector2(6.4, 3.6)],
	[Vector2(3.0, -3.8), Vector2(6.6, -2.8), Vector2(4.4, 0.0), Vector2(3.0, 3.6), Vector2(6.4, 3.4)],
	[Vector2(2.8, -4.2), Vector2(6.0, -4.0), Vector2(7.0, -0.8), Vector2(3.6, -0.8), Vector2(3.0, 3.0), Vector2(6.4, 3.0)]]

# 5 · el charco
const DOCK := Vector2(359.0, 0)
const POOL := Rect2(358, -17, 66, 34)  # hasta dónde llega la hoja
const LAMPS := [Vector2(373, -9), Vector2(384, 8), Vector2(395, -7), Vector2(405, 10), Vector2(414, -4)]
const REEDS := [[Vector2(379, -1), 1.3], [Vector2(389, -14), 1.6], [Vector2(398, 3), 1.5], [Vector2(407, -13), 1.4], [Vector2(391, 15), 1.5], [Vector2(414, 9), 1.2]]

# 8 · nudos de sombra que atan a la reina, por etapa: x, alto, z desde el centro del claro.
const KNOTS := [
	[Vector3(-7, 6.6, -3), Vector3(7, 6.6, -3), Vector3(-11, 7.0, 4)],
	[Vector3(-11, 7.4, 0), Vector3(5, 8.4, 6), Vector3(11, 7.4, 0), Vector3(-5, 7.8, 8)],
	[Vector3(-12, 8.2, 3), Vector3(12, 8.2, 3), Vector3(-5.5, 9.0, -1), Vector3(5.5, 9.0, -1), Vector3(-7, 8.4, 9)]]

static var _solids: Array = []
static var _noise: FastNoiseLite

static func n(x: float, z: float) -> float:
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.seed = 58
		_noise.frequency = 0.02
		_noise.fractal_octaves = 3
	return _noise.get_noise_2d(x, z)

## 0..1: dentro del charco.
static func pool(x: float, z: float) -> float:
	var d := maxf(absf(x - POOL.get_center().x) - POOL.size.x * 0.5, absf(z) - 21.0) + 2.0 * n(x * 3.0, z * 3.0)
	return smoothstep(3.0, -2.0, d)

static func height(x: float, z: float) -> float:
	if x > 700.0:  # el claro de la reina: una taza de musgo
		var d := Vector2(x, z).distance_to(ARENA)
		return smoothstep(ARENA_R, ARENA_R + 26.0, d) * (12.0 + 6.0 * n(x * 2.0, z * 2.0)) + 0.25 * n(x * 4.0, z * 4.0) * smoothstep(4.0, 14.0, d)
	var way := smoothstep(2.0, 9.0, absf(z - path_z(x)))
	var flat := maxf(smoothstep(94.0, 100.0, x) * smoothstep(184.0, 178.0, x), smoothstep(182.0, 190.0, x) * smoothstep(346.0, 340.0, x))
	var h := 1.2 + lerpf(1.7, 0.5, flat) * n(x * 1.6, z * 1.6) * lerpf(0.35, 1.0, way) + 0.35 * n(x * 6.0, z * 6.0) * way
	h += smoothstep(182.0, 194.0, x) * smoothstep(266.0, 254.0, x) * 3.4 * smoothstep(4.0, -20.0, z)  # la ladera del rocío
	h += smoothstep(HALF + 1.0, 62.0, -z) * (15.0 + 9.0 * n(x * 1.1, z)) - smoothstep(HALF + 2.0, 60.0, z) * 5.0
	h += 2.6 * smoothstep(6.0, 1.5, Vector2(x, z).distance_to(ANTHILL))
	h = lerpf(h, 1.2, smoothstep(12.0, 7.0, Vector2(x, z).distance_to(LANDING)))
	h = lerpf(h, -2.6 + 0.8 * n(x * 3.0, z * 3.0), pool(x, z))
	return h - smoothstep(472.0, 520.0, x) * 30.0

static func ground(p: Vector2, lift := 0.0) -> Vector3:
	return Vector3(p.x, height(p.x, p.y) + lift, p.y)

static func pad(i: int) -> Vector3:
	var q: Array = PADS[i]
	return ground(Vector2(q[0], q[1]), q[2])

static func bell(i: int) -> Vector3:
	var b: Vector3 = BELLS[i]
	return ground(Vector2(b.x, b.z), b.y)

static func spot(moth: int, j: int, side: int) -> Vector2:
	var s: Vector2 = SPOTS[moth][j]
	return MOTHS[moth] + Vector2(s.x * side, s.y)

static func knot(stage: int, i: int) -> Vector3:
	var k: Vector3 = KNOTS[stage][i]
	return Vector3(ARENA.x + k.x, k.y, ARENA.y + k.z)

const PATH := [Vector2(-60, 5), Vector2(0, 2), Vector2(24, 0), Vector2(46, 3), Vector2(66, -2), Vector2(92, 1), Vector2(128, 3), Vector2(156, -4), Vector2(180, 0), Vector2(224, 8), Vector2(268, 2), Vector2(286, 0), Vector2(360, 0), Vector2(424, 0), Vector2(520, 0)]

static func path_z(x: float) -> float:
	for i in PATH.size() - 1:
		if x < PATH[i + 1].x:
			return lerpf(PATH[i].y, PATH[i + 1].y, smoothstep(PATH[i].x, PATH[i + 1].x, x))
	return PATH[-1].y

static func _far(p: Vector2, a: Vector2, b: Vector2) -> float:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))

## Lugar libre de todo lo que usan las misiones, con `r` de margen.
static func clear_of(p: Vector2, r: float) -> bool:
	for g in GATES:
		if absf(p.x - g) < 3.0 + r:
			return false
	for q in LOADS:
		if _far(p, q[0], ANTHILL) < r + 2.6:
			return false
	for q in BEETLES + SEESAWS + SPRINGS:
		if p.distance_to(q) < r + 4.0:
			return false
	for q in PADS:
		if p.distance_to(Vector2(q[0], q[1])) < r + 3.0:
			return false
	for q in BELLS:
		if p.distance_to(Vector2(q.x, q.z)) < r + 2.0:
			return false
	for q in SPROUTS:
		if p.distance_to(q[0]) < r + 3.0:
			return false
	for q in MOTHS:
		if p.distance_to(q) < r + 11.0:
			return false
	return p.distance_to(ANTHILL) > r + 8.0 and p.distance_to(LANDING) > r + 8.0 and p.distance_to(START) > r + 4.0 and pool(p.x, p.y) < 0.02 and not (absf(p.x - 354.0) < 7.0 and absf(p.y) < 6.0)

## Cosas que no se atraviesan: [centro, radio, alto, tipo]. "pebble" se sube; "stem" y "rock" no.
static func solids() -> Array:
	if not _solids.is_empty():
		return _solids
	var r := RandomNumberGenerator.new()
	r.seed = 9
	var s := []
	for i in 460:
		var p := Vector2(r.randf_range(-12, 462), r.randf_range(-23, 23))
		var kind: String = ["stem", "pebble", "stem", "rock", "pebble"][i % 5]
		var rad: float = {"stem": 0.75, "pebble": r.randf_range(1.7, 2.6), "rock": r.randf_range(2.2, 3.0)}[kind]
		if absf(p.y - path_z(p.x)) < rad + 2.6 or not clear_of(p, rad):
			continue
		if p.x > 183.0 and p.x < 266.0 and absf(p.y) < 21.0:  # la ladera queda despejada para rodar gotas
			continue
		if p.y > 13.0 and kind == "rock":
			continue
		if s.any(func(q): return p.distance_to(q[0]) < rad + q[1] + 2.4):
			continue
		s.append([p, rad, {"stem": 30.0, "pebble": rad * 0.62, "rock": rad * 1.5}[kind], kind])
	_solids = s
	return s

static func top_of(q: Array) -> float:
	return height(q[0].x, q[0].y) + q[2]

static func climbs(q: Array) -> bool:
	return q[3] == "pebble"

static func floor_at(x: float, z: float, y: float) -> float:
	var best := height(x, z)
	for q in near(x):
		if climbs(q) and Vector2(x, z).distance_squared_to(q[0]) < q[1] * q[1]:
			var top := top_of(q)
			if top <= y + 0.55:
				best = maxf(best, top)
	return best

static var _slots := {}
static func near(x: float) -> Array:
	if _slots.is_empty():
		for q in solids():
			for i in range(int(floor((q[0].x - 5.0) / 8.0)), int(floor((q[0].x + 5.0) / 8.0)) + 1):
				if not _slots.has(i):
					_slots[i] = []
				_slots[i].append(q)
	return _slots.get(int(floor(x / 8.0)), [])

static func stars() -> Array:
	var out := []
	for q in [Vector3(9, 1, -20), Vector3(20, 1, 20), Vector3(45, 1, -20), Vector3(62, 1, 18), Vector3(74, 1, -21), Vector3(88, 1, 17),
			Vector3(100, 1, -19), Vector3(104, 6, 4), Vector3(117, 9, -12), Vector3(145, 9.4, 13), Vector3(150, 13, 10), Vector3(170, 9.6, -8), Vector3(176, 1, 18),
			Vector3(188, 1, -19), Vector3(210, 1, -20), Vector3(236, 1, 20), Vector3(262, 1, 18), Vector3(274, 1, -17), Vector3(296, 1, 16), Vector3(318, 1, -18), Vector3(340, 1, 15),
			Vector3(352, 1, -14), Vector3(436, 1, -16), Vector3(440, 1, 15), Vector3(462, 1, -8)]:
		out.append(ground(Vector2(q.x, q.z), q.y))
	for q in [Vector2(368, 4), Vector2(388, -4), Vector2(400, 12), Vector2(420, 5)]:  # flotan sobre el charco
		out.append(Vector3(q.x, WATER + 1.6, q.y))
	return out
