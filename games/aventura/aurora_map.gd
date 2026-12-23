## Montaña de la Aurora (capítulo 4): forma de la montaña y dónde está cada cosa. Lo usan las
## reglas y el dibujo. Se avanza hacia +X; la cámara va baja, por detrás y a la izquierda.
class_name AuroraMap
extends RefCounted

const HALF := 24.0
const START := Vector2(0, 2)
const GATES := [90.0, 172.0, 262.0, 332.0]  # paredes de hielo, una por misión

# 1 · la aldea
const FIRE := Vector2(26, 1)  # la hoguera de la plaza
const BOWLS := [Vector2(13, -13), Vector2(43, -11), Vector2(40, 15), Vector2(60, 5), Vector2(66, -15), Vector2(78, 11), Vector2(84, -8)]
const BOWL_PAIRS := [[], [3, 5], [1, 3, 5, 6]]  # violetas, según la gente
const HOUSES := [Vector2(5, -20), Vector2(22, -19), Vector2(34, -22), Vector2(53, -20), Vector2(76, -21), Vector2(20, 19), Vector2(52, 20), Vector2(68, 20)]
const HOUSE_R := 3.7

# 2 · las huellas: desde cada lugar salen rastros hasta las madrigueras de la etapa siguiente
const TRAIL := Vector2(97, 0)
const DENS := [
	[Vector2(112, -15), Vector2(114, 14), Vector2(117, 0), Vector2(103, -20), Vector2(105, 20)],
	[Vector2(130, 15), Vector2(131, -17), Vector2(134, 0), Vector2(123, 21), Vector2(124, -9)],
	[Vector2(148, -14), Vector2(149, 13), Vector2(151, 0), Vector2(141, -21), Vector2(140, 20)],
	[Vector2(164, 12), Vector2(163, -13), Vector2(166, 0), Vector2(156, 21), Vector2(157, -21)],
]

# 3 · la cueva: '#' columna de hielo, 'B' bloque que resbala, 'o' hueco donde se traba.
# Buscados por computadora: se resuelven en 3, 5 y 6 empujones, y casi nunca se arruinan.
const CELL := 3.0
const ROOMS := [
	{"x": 183.0, "rows": ["...#..", ".....#", "o....#", "#.....", "...B.."]},
	{"x": 206.0, "rows": ["#.....", "...##.", ".B..o.", "..o...", "...B..", ".#.#.."]},
	{"x": 231.0, "rows": ["..#...#", ".....##", "..B#..o", ".......", ".#.....", "B...o.."]},
]
const FLOOR := 1.0
const CAVE := Vector2(174, 260)

# 4 · el lago y sus campanas
const LAKE := Vector2(297, 0)
const LAKE_R := 19.0
const BELLS := 7
const BELL_R := 12.5

# 5 · el trineo
const SLED_FROM := 343.0
const SLED_TOP := 385.0
const SLED_END := 449.0
const DRIFTS := [353.0, 364.0, 375.0]  # montículos que hay que derretir
const STEEP := 379.0  # acá empujan todos
const PACK := Vector2(468, 0)

const ARENA := Vector2(1500, 0)
const ARENA_R := 20.0
const FIRES := [Vector2(-15, 0), Vector2(-8, 9.5), Vector2(8, 9.5), Vector2(15, 0)]  # cuencos del guardián

static var _solids: Array = []
static var _noise: FastNoiseLite

static func n(x: float, z: float) -> float:
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.seed = 44
		_noise.frequency = 0.018
		_noise.fractal_octaves = 3
	return _noise.get_noise_2d(x, z)

static func height(x: float, z: float) -> float:
	if x > 700.0:
		var d := Vector2(x, z).distance_to(ARENA)
		return smoothstep(ARENA_R + 0.5, ARENA_R + 26.0, d) * (9.0 + 9.0 * n(x * 1.6, z * 1.6) + (8.0 if z < 0.0 else -3.0))
	var h := 1.3 + 1.5 * n(x * 1.3, z * 1.3) + 0.5 * absf(n(x * 4.0 + 50.0, z * 4.0))
	h -= 0.22 * smoothstep(3.0, 0.8, absf(z - path_z(x)))
	h += smoothstep(25.0, 74.0, -z) * (13.0 + 15.0 * n(x * 0.8, z * 0.8 + 30.0)) + smoothstep(60.0, 140.0, -z) * 14.0
	h += smoothstep(26.0, 44.0, z) * (1.0 + 2.0 * n(x, z)) - smoothstep(44.0, 90.0, z) * 6.0
	h += 14.0 * smoothstep(338.0, SLED_TOP - 3.0, x) * smoothstep(SLED_END - 4.0, SLED_TOP + 6.0, x)
	var cave := smoothstep(170.0, 178.0, x) * smoothstep(263.0, 257.0, x) * smoothstep(-26.0, -21.0, z) * smoothstep(26.0, 21.0, z)
	h = lerpf(h, FLOOR, cave)
	for q in [[START, 7.0, 1.4], [FIRE, 8.0, 1.5], [LAKE, LAKE_R, 0.7], [PACK, 8.0, 2.4]]:
		var d := Vector2(x, z).distance_to(q[0])
		if d < q[1] * 1.5:
			h = lerpf(h, q[2], smoothstep(q[1] * 1.5, q[1], d))
	h -= smoothstep(482.0, 540.0, x) * 34.0  # la gran bajada
	return h

static func ground(p: Vector2, lift := 0.0) -> Vector3:
	return Vector3(p.x, height(p.x, p.y) + lift, p.y)

## Desnivel de la bajada con los lobos, a `d` metros de la largada.
static func wave(d: float) -> float:
	return 5.5 * sin(d * 0.0105) + 2.0 * sin(d * 0.027 + 1.0)

const PATH := [Vector2(-60, 5), Vector2(0, 2), Vector2(26, 6), Vector2(46, 2), Vector2(70, -2), Vector2(90, 0), Vector2(172, 0), Vector2(338, 0), Vector2(356, 4), Vector2(372, -4), Vector2(388, 0), Vector2(408, 5), Vector2(430, -5), Vector2(449, 0), Vector2(520, 0)]

static func path_z(x: float) -> float:
	for i in PATH.size() - 1:
		if x < PATH[i + 1].x:
			return lerpf(PATH[i].y, PATH[i + 1].y, smoothstep(PATH[i].x, PATH[i + 1].x, x))
	return PATH[-1].y

## ¿Se resbala acá? En la cueva y en el lago.
static func icy(x: float, z: float) -> bool:
	return Vector2(x, z).distance_to(LAKE) < LAKE_R or (x > 176.0 and x < 258.0 and absf(z) < 21.0)

static func cell(room: int, q: Vector2i) -> Vector2:
	return Vector2(ROOMS[room].x + q.x * CELL, (q.y - (ROOMS[room].rows.size() - 1) * 0.5) * CELL)

## Todas las casillas de una sala con esa letra.
static func cells(room: int, what: String) -> Array:
	var out := []
	var rows: Array = ROOMS[room].rows
	for y in rows.size():
		for x in rows[y].length():
			if rows[y][x] == what:
				out.append(Vector2i(x, y))
	return out

static func bell(i: int) -> Vector2:
	return LAKE + Vector2.from_angle(TAU * i / BELLS - PI * 0.5) * BELL_R

## Cosas que no se atraviesan: [centro, radio, alto, tipo]. Las rocas se suben.
static func solids() -> Array:
	if not _solids.is_empty():
		return _solids
	var r := RandomNumberGenerator.new()
	r.seed = 9
	var s := []
	for q in HOUSES:
		s.append([q, HOUSE_R, 6.0, "house"])
	for i in ROOMS.size():
		for q in cells(i, "#"):
			s.append([cell(i, q), 1.35, 7.0, "pillar"])
	for i in 900:
		var p := Vector2(r.randf_range(-14, 480), r.randf_range(-23.5, 23.5))
		var woods := p.x > 92.0 and p.x < 170.0
		if p.x < 92.0 and i % 6 > 0 and absf(p.y - path_z(p.x)) < 12.0:  # la aldea, despejada
			continue
		if (p.x > 168.0 and p.x < 334.0) or absf(p.y - path_z(p.x)) < (3.4 if woods else 6.0) or (p.x > 338.0 and p.x < 456.0 and absf(p.y - path_z(p.x)) < 9.0):
			continue
		var free := p.distance_to(FIRE) > 11.0 and p.distance_to(START) > 8.0 and p.distance_to(PACK) > 11.0
		for g in GATES:
			free = free and absf(p.x - g) > 4.0
		for q in BOWLS:
			free = free and p.distance_to(q) > 5.0
		for row in DENS:
			for q in row:
				free = free and p.distance_to(q) > 4.4
		for q in s:
			free = free and p.distance_to(q[0]) > (8.2 if woods else 8.0) + (3.0 if q[3] == "house" else 0.0)
		if free:
			s.append([p, r.randf_range(1.5, 2.1), r.randf_range(1.0, 1.4), "rock"] if i % 6 == 0 else [p, 0.75, 14.0, "fir"])
	_solids = s
	return s

static func climbs(q: Array) -> bool:
	return q[3] == "rock"

static func top_of(q: Array) -> float:
	return height(q[0].x, q[0].y) + q[2]

static var _slots := {}
static func near(x: float) -> Array:
	if _slots.is_empty():
		for q in solids():
			for i in range(int(floor((q[0].x - 5.0) / 8.0)), int(floor((q[0].x + 5.0) / 8.0)) + 1):
				if not _slots.has(i):
					_slots[i] = []
				_slots[i].append(q)
	return _slots.get(int(floor(x / 8.0)), [])

static func floor_at(x: float, z: float, y: float) -> float:
	var best := height(x, z)
	for q in near(x):
		if climbs(q) and Vector2(x, z).distance_squared_to(q[0]) < q[1] * q[1] and top_of(q) <= y + 0.55:
			best = maxf(best, top_of(q))
	return best

## Rastro de `a` hasta `b`: serpentea y esquiva árboles y rocas. Un punto cada medio metro.
static func trail(a: Vector2, b: Vector2, seed_i: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	var long := a.distance_to(b)
	var side := (b - a).normalized().orthogonal()
	var many := maxi(2, int(long / 0.5))
	for i in many + 1:
		var t := float(i) / many
		var p := a.lerp(b, t) + side * sin(t * PI) * (2.2 * sin(t * 7.0 + seed_i) + (1.6 if seed_i % 2 == 0 else -1.6))
		for q in near(p.x):
			var d: Vector2 = p - q[0]
			if d.length() < q[1] + 1.0:
				p = q[0] + d.normalized() * (q[1] + 1.0)
		out.append(p)
	return out

static func stars() -> Array:
	var out := []
	for q in [Vector3(-10, 1, -8), Vector3(12, 1, 21), Vector3(30, 1, -15), Vector3(48, 1, -4), Vector3(58, 1, -15), Vector3(60, 1, 20), Vector3(87, 1, 19), Vector3(74, 1, -14),
			Vector3(100, 1, 12), Vector3(109, 1, -21), Vector3(120, 1, 9), Vector3(127, 1, -21), Vector3(143, 1, 6), Vector3(144, 1, -8), Vector3(158, 1, 7), Vector3(169, 1, -20),
			Vector3(180, 1, -17), Vector3(200, 1, 16), Vector3(202, 1, -16), Vector3(226, 1, 0), Vector3(226, 1, 17), Vector3(255, 1, -15), Vector3(255, 1, 13),
			Vector3(275, 1, -19), Vector3(297, 1, 0), Vector3(320, 1, 18), Vector3(348, 1, -9), Vector3(368, 1, 8), Vector3(384, 1, -8), Vector3(400, 1.2, 1), Vector3(420, 1.2, 0), Vector3(438, 1.2, -5), Vector3(462, 1, 12), Vector3(474, 1, -14)]:
		out.append(ground(Vector2(q.x, q.z), q.y))
	return out
