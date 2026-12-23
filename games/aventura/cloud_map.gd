## Ciudad de las Nubes (capítulo 6): islas de piedra sobre un mar de nubes y dónde está cada
## cosa. Lo usan las reglas y el dibujo. Se avanza hacia +X; entre isla e isla no hay nada.
class_name CloudMap
extends RefCounted

const VOID := -1000.0
const SEA := -15.0  # techo del mar de nubes
const START := Vector2(0, 0)
const GATES := [93.0, 263.0, 300.0, 362.0, 495.0]  # velos de tinta, uno por misión a pie
const ARENA := Vector2(1500, 0)
const ARENA_R := 20.0
const HEART_R := 5.5  # el centro de la arena nunca se borra

## [centro, alto, radio, tipo]
const ISLES := [
	[Vector2(0, 0), 0.0, 13.0, "garden"], [Vector2(24, -3), 1.0, 7.0, "ruin"], [Vector2(40, 8), 2.5, 6.0, "garden"], [Vector2(42, -14), 3.0, 6.5, "garden"],
	[Vector2(58, -2), 4.0, 8.0, "ruin"], [Vector2(66, -19), 6.0, 5.0, "garden"], [Vector2(70, 15), 5.0, 5.5, "garden"], [Vector2(83, 0), 5.0, 9.0, "ruin"],
	[Vector2(20, 15), 1.5, 3.2, "garden"], [Vector2(27, -19), 3.0, 3.4, "garden"], [Vector2(55, 19), 4.5, 3.4, "garden"], [Vector2(84, -17), 7.5, 3.6, "garden"],
	[Vector2(104, 0), 5.0, 10.0, "ruin"], [Vector2(153, 0), 6.5, 9.0, "garden"], [Vector2(201, 0), 8.0, 9.0, "ruin"], [Vector2(252, 0), 9.0, 10.0, "garden"],
	[Vector2(282, 0), 9.0, 17.0, "plaza"],
	[Vector2(330, 0), 9.5, 15.0, "plaza"], [Vector2(325.5, 25.6), 10.5, 6.0, "garden"], [Vector2(347, 20), 11.0, 6.0, "garden"], [Vector2(350, -17), 11.5, 6.0, "garden"], [Vector2(332, -26), 12.0, 6.0, "garden"], [Vector2(313, -20), 10.5, 6.0, "garden"],
	[Vector2(372, 0), 10.0, 7.0, "ruin"],
	[Vector2(384, 3), 10.5, 4.2, "ruin"], [Vector2(394, -6), 11.0, 4.2, "ruin"], [Vector2(395, 9), 11.0, 4.2, "ruin"], [Vector2(406, 1), 11.8, 4.6, "ruin"], [Vector2(417, -7), 12.8, 4.2, "ruin"], [Vector2(418, 8), 12.4, 4.2, "ruin"],
	[Vector2(429, 1), 13.6, 4.6, "ruin"], [Vector2(440, -7), 14.6, 4.2, "ruin"], [Vector2(441, 8), 14.4, 4.2, "ruin"], [Vector2(452, 1), 15.4, 4.6, "ruin"], [Vector2(463, -7), 16.2, 4.2, "ruin"], [Vector2(464, 8), 16.2, 4.2, "ruin"],
	[Vector2(482, 0), 17.0, 13.0, "plaza"],
	[ARENA, 0.0, ARENA_R, "arena"],
]
## Puentes de piedra, a lo largo de X: [desde x, alto, hasta x, alto, z, medio ancho]
const SLABS := [[90.5, 5.0, 96.0, 5.0, 0.0, 2.2], [260.0, 9.0, 267.0, 9.0, 0.0, 2.4], [297.5, 9.0, 316.5, 9.5, 0.0, 2.4], [343.5, 9.5, 366.5, 10.0, 0.0, 2.4]]
## Precipicios que sólo se cruzan por un puente de luz: mismas medidas.
const CHASMS := [[113.0, 5.0, 145.0, 6.5, 0.0, 1.8], [161.0, 6.5, 193.0, 8.0, 0.0, 1.8], [209.0, 8.0, 243.0, 9.0, 0.0, 1.8]]

const BANNERS := [Vector2(25.5, -7.5), Vector2(42.5, 11), Vector2(44, -17.5), Vector2(60, -7.5), Vector2(67, -21), Vector2(72.5, 17), Vector2(20, 15.5), Vector2(27, -20), Vector2(55, 20), Vector2(84, -18)]

const ARCHES := [Vector2(8.5, 0), Vector2(88, 0), Vector2(268, 0), Vector2(295, 0), Vector2(342.5, 0), Vector2(474, 0)]  # se pasa por debajo
const DIAL := Vector2(282, 0)  # la máquina de los astros
const LEVERS := [Vector2(273, 7.5), Vector2(291, 7.5), Vector2(273.5, -8), Vector2(290.5, -8)]
const HALL := Vector2(330, 0)
const LAMPS := [Vector2(406, 1), Vector2(429, 1), Vector2(452, 1)]
const NEST := Vector2(482, 0)

static func altar(i: int) -> Vector2:
	return HALL + Vector2.from_angle(deg_to_rad(-150.0 + 30.0 * i)) * 9.5

## La isla de cada recuerdo: valle, arrecife, dunas, montaña y bosque.
static func shrine(i: int) -> Vector2:
	return ISLES[18 + i][0]

## Losas de un precipicio: `side` 0 = de este lado, 1 = del otro.
static func plates(i: int, side: int) -> Array:
	var x: float = CHASMS[i][0] - 4.0 if side == 0 else CHASMS[i][2] + 4.0
	var out: float = -3.0 if side == 0 else 3.0
	return [Vector2(x, -4.2), Vector2(x, 4.2), Vector2(x + out, 0.0)]

# ---------------------------------------------------------------- plataformas

static var _noise: FastNoiseLite

static func n(x: float, z: float) -> float:
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.seed = 66
		_noise.frequency = 0.07
	return _noise.get_noise_2d(x, z)

## Islas, después puentes de piedra y al final puentes de luz.
static func count() -> int:
	return ISLES.size() + SLABS.size() + CHASMS.size()

static func beam(i: int) -> int:
	return ISLES.size() + SLABS.size() + i

static func is_beam(i: int) -> bool:
	return i >= ISLES.size() + SLABS.size()

static func strip(i: int) -> Array:
	var k := i - ISLES.size()
	return SLABS[k] if k < SLABS.size() else CHASMS[k - SLABS.size()]

## Radio de la isla hacia el ángulo `a`: el borde es irregular.
static func rim(i: int, a: float) -> float:
	var r: float = ISLES[i][2]
	return r if ISLES[i][3] == "arena" else r * (1.0 + 0.045 * sin(a * 3.0 + i) + 0.03 * sin(a * 7.0 + i * 2.0))

static func inside(i: int, p: Vector2, extra := 0.0) -> bool:
	if i < ISLES.size():
		var d: Vector2 = p - ISLES[i][0]
		var r: float = ISLES[i][2] * 1.08 + extra
		return d.length_squared() < r * r and d.length() < rim(i, d.angle()) + extra
	var s := strip(i)
	return p.x > s[0] - extra and p.x < s[2] + extra and absf(p.y - s[4]) < s[5] + extra

static func top(i: int, p: Vector2) -> float:
	if i < ISLES.size():
		var q: Array = ISLES[i]
		if q[3] == "garden":
			return q[1] + 0.32 * n(p.x, p.y) * smoothstep(1.0, 0.75, p.distance_to(q[0]) / q[2])
		return q[1]
	var s := strip(i)
	return lerpf(s[1], s[3], clampf((p.x - s[0]) / (s[2] - s[0]), 0.0, 1.0))

## El lugar de la plataforma más cercano a `p`, un poco hacia adentro.
static func nearest(i: int, p: Vector2, inset := 1.3) -> Vector2:
	if i < ISLES.size():
		var d: Vector2 = p - ISLES[i][0]
		return ISLES[i][0] + d.limit_length(maxf(0.4, rim(i, d.angle()) - inset))
	var s := strip(i)
	return Vector2(clampf(p.x, s[0] + 0.3, s[2] - 0.3), clampf(p.y, s[4] - s[5] + 0.6, s[4] + s[5] - 0.6))

static var _slots := {}
## Plataformas cerca de esta x.
static func around(x: float) -> Array:
	if _slots.is_empty():
		for i in count():
			var a: float = ISLES[i][0].x - ISLES[i][2] if i < ISLES.size() else strip(i)[0]
			var b: float = ISLES[i][0].x + ISLES[i][2] if i < ISLES.size() else strip(i)[2]
			for k in range(int(floorf((a - 3.0) / 16.0)), int(floorf((b + 3.0) / 16.0)) + 1):
				if not _slots.has(k):
					_slots[k] = []
				_slots[k].append(i)
	return _slots.get(int(floorf(x / 16.0)), [])

## Piso firme más alto que no quede por encima de `y`; VOID si no hay nada abajo.
static func floor_at(x: float, z: float, y: float) -> float:
	var best := VOID
	for i in around(x):
		if not is_beam(i) and inside(i, Vector2(x, z)):
			var t := top(i, Vector2(x, z))
			if t <= y + 0.55:
				best = maxf(best, t)
	return best

static func ground(p: Vector2, lift := 0.0) -> Vector3:
	var y := floor_at(p.x, p.y, 1e6)
	return Vector3(p.x, (y if y > VOID else 0.0) + lift, p.y)

static func isle_at(p: Vector2) -> int:
	for i in around(p.x):
		if inside(i, p, 0.4):
			return i
	return -1

# ---------------------------------------------------------------- por dónde se va (piloto automático)

static func gap(i: int, j: int) -> float:
	var a: Vector2 = ISLES[i][0] if i < ISLES.size() else nearest(i, ISLES[j][0] if j < ISLES.size() else Vector2(strip(j)[0], 0))
	return a.distance_to(nearest(j, a, 0.0)) - (ISLES[i][2] if i < ISLES.size() else 0.0)

static var _hop: Array = []
## Próxima plataforma para ir de `i` a `j` (o -1).
static func hop(i: int, j: int) -> int:
	if _hop.is_empty():
		var m := count()
		var cost := []
		for a in m:
			var row := PackedFloat32Array()
			var to := PackedInt32Array()
			for b in m:
				var ok := a != b and gap(a, b) < 8.9
				if ok:
					var pa: Vector2 = nearest(a, nearest(b, nearest(a, Vector2.ZERO)))
					var pb := nearest(b, pa)
					ok = top(b, pb) - top(a, nearest(a, pb)) < 3.3
				row.append(nearest(a, Vector2.ZERO, 99.0).distance_to(nearest(b, Vector2.ZERO, 99.0)) + maxf(0.0, gap(a, b)) * 1.5 + 2.0 if ok else (0.0 if a == b else INF))
				to.append(b if ok else -1)
			cost.append(row)
			_hop.append(to)
		for k in m:
			for a in m:
				if cost[a][k] == INF:
					continue
				for b in m:
					if cost[a][k] + cost[k][b] < cost[a][b]:
						cost[a][b] = cost[a][k] + cost[k][b]
						_hop[a][b] = _hop[a][k]
	return _hop[i][j]

# ---------------------------------------------------------------- cosas con cuerpo

static var _solids: Array = []

## Lo que no se atraviesa: [centro, radio, alto, tipo, dónde apoya]. "column", "stub" (rota), "tree", "lamp" y "lever".
static func solids() -> Array:
	if not _solids.is_empty():
		return _solids
	var s := []
	for q in LAMPS:
		s.append([q, 0.7, 4.0, "lamp"])
	for q in LEVERS:
		s.append([q, 0.7, 1.2, "lever"])
	for i in 5:
		s.append([altar(i), 0.9, 1.3, "altar"])
	s.append([DIAL, 2.2, 6.0, "orrery"])
	for q in ARCHES:
		for sg in [-1.0, 1.0]:
			s.append([q + Vector2(0, 5.2 * sg), 1.0, 6.5, "arch"])
	var ways := []  # por dónde se camina: queda libre
	for a in ISLES.size() - 1:
		for b in ISLES.size() - 1:
			if a < b and gap(a, b) < 9.0:
				ways.append([ISLES[a][0], ISLES[b][0]])
	for q in SLABS + CHASMS:
		ways.append([Vector2(q[0] - 7.0, q[4]), Vector2(q[2] + 7.0, q[4])])
	var busy := BANNERS + [START, NEST]
	for i in CHASMS.size():
		busy.append_array(plates(i, 0) + plates(i, 1))
	for i in 5:
		busy.append(shrine(i))
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for i in ISLES.size() - 1:
		var q: Array = ISLES[i]
		if q[2] < 4.0 or (i >= 24 and i < 36):
			continue
		var many := 14 if q[2] > 11.0 else 8
		for j in many:
			var a := TAU * j / many + 0.2 * r.randf()
			var p: Vector2 = q[0] + Vector2.from_angle(a) * rim(i, a) * r.randf_range(0.80, 0.88)
			var free := r.randf() < 0.8
			for w in ways:
				free = free and Geometry2D.get_closest_point_to_segment(p, w[0], w[1]).distance_to(p) > 2.7
			for b in busy:
				free = free and p.distance_to(b) > 2.8
			for b in s:
				free = free and p.distance_to(b[0]) > 2.4
			if free:
				var front := Vector2(p - q[0]).normalized().dot(Vector2(-0.8, 0.6)) > 0.25  # del lado de la cámara, bajo
				var kind := "tree" if q[3] == "garden" and j % 3 == 0 and not front else ("stub" if front or j % 3 == 1 else "column")
				s.append([p, 0.55 if kind == "tree" else 0.75, {"tree": 5.0, "stub": 1.0, "column": 6.5}[kind], kind])
	for q in s:
		q.append(ground(q[0]).y)  # dónde apoya
	_solids = s
	return s

static var _near := {}
static func near(x: float) -> Array:
	if _near.is_empty():
		for q in solids():
			for i in range(int(floorf((q[0].x - 4.0) / 8.0)), int(floorf((q[0].x + 4.0) / 8.0)) + 1):
				if not _near.has(i):
					_near[i] = []
				_near[i].append(q)
	return _near.get(int(floorf(x / 8.0)), [])

static func stars() -> Array:
	var out := []
	for q in [Vector3(-8, 1, 6), Vector3(5, 1, -10), Vector3(12, 5.5, -1), Vector3(24, 1, 1), Vector3(33, 6.5, 2), Vector3(37, 1, 9), Vector3(42, 1, -11), Vector3(50, 7.0, -8), Vector3(58, 1, 3), Vector3(62, 8.5, -11), Vector3(66, 1, 13), Vector3(76, 8.0, 8), Vector3(84, 1, 5), Vector3(84, 11.0, -9),
			Vector3(104, 1, 7), Vector3(129, 7.0, 0), Vector3(153, 1, -7), Vector3(177, 8.5, 0), Vector3(201, 1, 7), Vector3(226, 9.8, 0), Vector3(252, 1, -8), Vector3(282, 1, 14), Vector3(268, 1, -8), Vector3(330, 1, 12), Vector3(322, 14.0, 17), Vector3(340, 14.0, 13), Vector3(340, 15.0, -11), Vector3(372, 1, -5),
			Vector3(389, 14.0, -2), Vector3(400, 15.0, 5), Vector3(423, 16.5, 4), Vector3(435, 17.5, -3), Vector3(458, 19.0, -3), Vector3(482, 1, 9), Vector3(490, 1, -7)]:
		var p := Vector2(q.x, q.z)
		out.append(Vector3(q.x, q.y, q.z) if q.y > 2.0 else ground(p, q.y))
	return out
