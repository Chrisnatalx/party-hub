## Dunas de Cristal (capítulo 3): forma del desierto y dónde está cada cosa. Lo usan las
## reglas y el dibujo. Se avanza hacia +X; la cámara mira desde +Z.
class_name DunesMap
extends RefCounted

const HALF := 24.0
const START := Vector2(0, 2)
const GATES := [88.0, 172.0, 262.0, 330.0, 430.0]  # muros de vidrio, uno por misión
const DIAL := Vector2(46, 0)  # el gran reloj de sol
const BOARDS := Vector2(450, 0)
const ARENA := Vector2(1500, 0)
const ARENA_R := 20.0
const FLOOR := 1.0  # piso del templo

## Tesoros enterrados: los primeros 8 son piezas del reloj; en los otros duermen escarabajos.
## Se mezclan con el azar de la partida.
const DIGS := [Vector2(14, -12), Vector2(18, 13), Vector2(27, -2), Vector2(30, -19), Vector2(34, 17), Vector2(58, -16), Vector2(62, 10), Vector2(68, -4), Vector2(73, 18), Vector2(76, -17), Vector2(82, 6)]
const PIECES := 8

## Chorros de arena que levantan, y el barrilete que se alcanza planeando desde cada uno.
const JETS := [Vector2(98, 6), Vector2(108, -12), Vector2(117, 12), Vector2(124, -3), Vector2(134, -17), Vector2(140, 9), Vector2(150, -8), Vector2(160, 11)]
const KITES := [Vector3(105, 5.4, 11), Vector3(101, 5.6, -17), Vector3(124, 5.8, 17), Vector3(131, 5.8, 2), Vector3(142, 6.0, -13), Vector3(147, 5.8, 15), Vector3(158, 6.0, -13), Vector3(166, 6.0, 5)]

## Salas de espejos: por dónde entra la luz, espejos (posición, estado inicial) y adónde llega.
## Estado 0 = "/" y 1 = "\" vistos desde la cámara.
const ROOMS := [
	{"rays": [[Vector2(179, 10), Vector2(1, 0)]], "mirrors": [[Vector2(187, 10), 1], [Vector2(187, -3), 0], [Vector2(196, -3), 1]], "goals": [Vector2(196, -14)]},
	{"rays": [[Vector2(203, 14), Vector2(1, 0)]], "mirrors": [[Vector2(210, 14), 1], [Vector2(210, 3), 1], [Vector2(220, 3), 0], [Vector2(220, -9), 0], [Vector2(210, -9), 0]], "goals": [Vector2(210, -18)]},
	{"rays": [[Vector2(231, 14), Vector2(1, 0)], [Vector2(256, -15), Vector2(-1, 0)]], "mirrors": [[Vector2(239, 14), 1], [Vector2(239, 1), 1], [Vector2(251, 1), 0], [Vector2(247, -15), 1], [Vector2(247, -7), 1], [Vector2(233, -7), 0]], "goals": [Vector2(251, 15), Vector2(233, -18)]},
]

## Espejos que sólo giran de a dos (sala -> cuáles, en orden): uno por sala si son 2 o más, dos si son 5 o más.
const HEAVY := [[0, 2], [0, 1], [1, 4]]

## Losas que se suman cuando son muchos (con 5 o más, y con 7 o más).
const MORE := [[Vector3(270, 0, -4), Vector3(294, 0, -14)], [Vector3(312, 0, 6), Vector3(302, 0, 13)], [Vector3(281, 0, -3), Vector3(316, 0, 14)]]

## Losas del sol: cada ronda se prenden juntas. y = altura del bloque donde está la losa.
const PLATES := [
	[Vector3(276, 0, 8), Vector3(284, 0, -6), Vector3(292, 0, 8), Vector3(284, 1.3, 14)],
	[Vector3(300, 0, -10), Vector3(308, 1.3, -14), Vector3(314, 0, -4), Vector3(306, 0, 4), Vector3(297, 1.3, 2)],
	[Vector3(290, 0, -12), Vector3(299, 1.3, -8), Vector3(308, 0, -3), Vector3(307, 0, 6), Vector3(299, 1.3, 11), Vector3(289, 0, 6)],
]

## Obeliscos que cortan el viento en la tormenta: hay reparo del lado izquierdo.
const SHELTERS := [Vector2(345, 7), Vector2(347, -8), Vector2(362, -2), Vector2(365, 13), Vector2(379, -11), Vector2(381, 6), Vector2(396, 0), Vector2(398, -15), Vector2(411, 9), Vector2(413, -7)]
const COVER := Vector2(6.0, 2.6)  # largo y medio ancho del reparo

const MIRRORS := [Vector2(-13, 1), Vector2(-6, 7), Vector2(6, 7), Vector2(13, 1)]  # en la arena, desde el centro

static var _solids: Array = []
static var _noise: FastNoiseLite

static func n(x: float, z: float) -> float:
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.seed = 91
		_noise.frequency = 0.018
		_noise.fractal_octaves = 2
	return _noise.get_noise_2d(x, z)

## Duna: sube suave de un lado y cae de golpe del otro, con el filo curvo.
static func dune(x: float, z: float) -> float:
	var t := fposmod((x + 0.35 * z + 26.0 * n(x * 0.6, z * 0.6)) / 38.0, 1.0)
	return smoothstep(0.0, 0.72, t) * smoothstep(1.0, 0.74, t)

static func height(x: float, z: float) -> float:
	if x > 700.0:  # el circo del escorpión
		var d := Vector2(x, z).distance_to(ARENA)
		return smoothstep(ARENA_R + 1.0, ARENA_R + 20.0, d) * (6.0 + 9.0 * dune(x * 0.8, z))
	var h := 1.0 + 3.2 * dune(x, z) * (0.75 + 0.5 * n(x * 2.0 + 90.0, z)) + 0.8 * n(x * 2.0, z * 2.0)
	h += smoothstep(26.0, 70.0, -z) * (9.0 + 13.0 * dune(x * 0.55 + 12.0, z * 0.5))
	h -= smoothstep(26.0, 60.0, z) * 5.0
	var temple := smoothstep(172.0, 178.0, x) * smoothstep(332.0, 326.0, x) * smoothstep(-31.0, -26.0, z) * smoothstep(31.0, 26.0, z)
	h = lerpf(h, FLOOR, temple)
	for q in [[START, 7.0, 1.2], [DIAL, 8.0, 1.6], [BOARDS, 9.0, 2.0]]:
		var d := Vector2(x, z).distance_to(q[0])
		if d < q[1] * 1.8:
			h = lerpf(h, q[2], smoothstep(q[1] * 1.8, q[1], d))
	h -= smoothstep(468.0, 500.0, x) * 26.0  # la gran bajada
	return h

## Desnivel de la gran bajada, a `d` metros de la largada.
static func wave(d: float) -> float:
	return 5.0 * sin(d * 0.011) + 2.2 * sin(d * 0.026 + 1.0)

static func ground(p: Vector2, lift := 0.0) -> Vector3:
	return Vector3(p.x, height(p.x, p.y) + lift, p.y)

static func kite(i: int) -> Vector3:
	var k: Vector3 = KITES[i]  # el alto se cuenta desde su chorro: así siempre se llega
	return Vector3(k.x, maxf(height(k.x, k.z) + 2.6, height(JETS[i].x, JETS[i].y) + k.y - 1.0), k.z)

## Cosas que no se atraviesan: [centro, radio, alto, tipo]. "crystal", "column", "obelisk",
## "mirror" y "source" no se suben; "rock" y "block" sí.
static func solids() -> Array:
	if not _solids.is_empty():
		return _solids
	var r := RandomNumberGenerator.new()
	r.seed = 4
	var s := []
	for i in 120:
		var p := Vector2(r.randf_range(8, 428), r.randf_range(-23, 22))
		if (p.x > 170 and p.x < 334) or absf(p.y - path_z(p.x)) < 3.5 or p.distance_to(DIAL) < 11.0:
			continue
		var free := true
		for g in GATES:
			free = free and absf(p.x - g) > 4.0
		for q in DIGS + JETS + SHELTERS:
			free = free and p.distance_to(q) > 5.0
		for q in KITES:
			free = free and p.distance_to(Vector2(q.x, q.z)) > 4.0
		for q in SHELTERS:  # el reparo queda libre
			free = free and not (p.x < q.x + 2.0 and p.x > q.x - 9.0 and absf(p.y - q.y) < 5.0)
		for q in s:
			free = free and p.distance_to(q[0]) > 9.0
		if free:
			s.append([p, r.randf_range(1.1, 1.7), r.randf_range(2.6, 5.5), "crystal"] if i % 5 < 3 else [p, r.randf_range(1.5, 2.3), r.randf_range(1.1, 1.6), "rock"])
	for room in ROOMS:
		for q in room.mirrors:
			s.append([q[0], 0.9, 3.0, "mirror"])
		for q in room.rays:
			s.append([q[0], 1.0, 3.0, "source"])
		for q in room.goals:
			s.append([q, 1.0, 2.5, "source"])
	for round_ in PLATES:
		for q in round_:
			if q.y > 0.0:
				s.append([Vector2(q.x, q.z), 1.9, q.y, "block"])
	for x in range(180, 328, 12):
		s.append([Vector2(x, -23), 1.3, 9.0, "column"])
	for q in SHELTERS:
		s.append([q, 1.5, 7.0, "obelisk"])
	_solids = s
	return s

static func top_of(q: Array) -> float:
	return height(q[0].x, q[0].y) + q[2]

static func climbs(q: Array) -> bool:
	return q[3] == "rock" or q[3] == "block"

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
			for i in range(int(floor((q[0].x - 4.0) / 8.0)), int(floor((q[0].x + 4.0) / 8.0)) + 1):
				if not _slots.has(i):
					_slots[i] = []
				_slots[i].append(q)
	return _slots.get(int(floor(x / 8.0)), [])

const PATH := [Vector2(-60, 4), Vector2(0, 2), Vector2(22, 4), Vector2(46, 0), Vector2(70, 3), Vector2(88, 0), Vector2(112, 1), Vector2(130, -6), Vector2(152, 1), Vector2(172, 0), Vector2(330, 0), Vector2(354, 1), Vector2(372, 5), Vector2(390, -5), Vector2(404, 2), Vector2(430, 0), Vector2(500, 0)]

static func path_z(x: float) -> float:
	for i in PATH.size() - 1:
		if x < PATH[i + 1].x:
			return lerpf(PATH[i].y, PATH[i + 1].y, smoothstep(PATH[i].x, PATH[i + 1].x, x))
	return PATH[-1].y

static func stars() -> Array:
	var out := []
	for q in [Vector3(8, 1, -20), Vector3(22, 1, 21), Vector3(40, 1, -21), Vector3(52, 1, 20), Vector3(66, 1, -22), Vector3(84, 1, -8), Vector3(96, 1, 20), Vector3(98, 4.5, 6), Vector3(117, 5, 12), Vector3(120, 1, -21), Vector3(134, 5, -17), Vector3(150, 5, -8), Vector3(168, 1, -20),
			Vector3(184, 1, 21), Vector3(203, 1, -20), Vector3(226, 1, 8), Vector3(244, 1, 20), Vector3(258, 1, 5), Vector3(268, 1, -20), Vector3(284, 2.5, 21), Vector3(322, 1, -19), Vector3(341, 1, -18), Vector3(357, 1, 19), Vector3(372, 1, -19), Vector3(388, 1, 17), Vector3(404, 1, -20), Vector3(424, 1, 16), Vector3(442, 1, -16), Vector3(460, 1, 14)]:
		out.append(ground(Vector2(q.x, q.z), q.y))
	return out
