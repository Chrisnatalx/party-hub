## Arrecife de Luna (capítulo 2): forma del fondo del mar y dónde está cada cosa. Lo usan las
## reglas y el dibujo. Se avanza hacia +X; la cámara mira desde +Z.
class_name ReefMap
extends RefCounted

const SURFACE := 34.0  # la luz de la superficie, vista desde abajo
const CEILING := 11.0  # hasta dónde se puede subir sobre el fondo
const HALF := 24.0
const START := Vector2(0, 2)
const GATES := [88.0, 172.0, 246.0, 308.0, 430.0]  # muros de coral negro, uno por misión
const HOME := Vector2(150, -6)  # la gran anémona, casa de los pececitos
const MANTA := Vector2(450, -2)
const ARENA := Vector2(1500, 0)
const ARENA_R := 20.0
const ARENA_Y := 0.0
const WHEEL_R := 4.6  # a esta distancia del eje se nada para girarla

## Corales dormidos y pececitos: (x, alto sobre el fondo, z).
const CORALS := [Vector3(12, 0.8, -6), Vector3(20, 3.6, 8), Vector3(28, 6.8, -12), Vector3(35, 0.8, 14), Vector3(41, 4.6, -3), Vector3(47, 8.0, -17), Vector3(52, 0.8, 5), Vector3(58, 5.6, 17), Vector3(63, 1.6, -14), Vector3(69, 7.6, -2), Vector3(74, 2.8, 12), Vector3(80, 5.0, -9)]
const FISH := [Vector3(100, 2.0, 12), Vector3(106, 7.0, -14), Vector3(114, 3.5, -4), Vector3(119, 8.0, 14), Vector3(126, 1.6, -18), Vector3(131, 5.5, 5), Vector3(138, 2.2, 17), Vector3(162, 6.5, -17), Vector3(164, 3.0, 12)]
const EELS := [Vector3(108, 2.5, 3), Vector3(116, 5.5, -11), Vector3(124, 3.0, 8), Vector3(134, 5.0, -10), Vector3(160, 3.5, 2)]
const WHEELS := [Vector2(192, 9), Vector2(209, -13), Vector2(227, 7)]
## Jardín de las almejas dormilonas: cuáles guardan una luz se sortea en cada partida.
const CLAMS := [Vector2(256, -8), Vector2(259, 10), Vector2(264, -19), Vector2(267, 1), Vector2(271, 17), Vector2(275, -10), Vector2(279, 7), Vector2(283, -20), Vector2(286, -2), Vector2(289, 15), Vector2(294, -13), Vector2(297, 5), Vector2(301, -20), Vector2(302, 16)]
const LAMP_SPOTS := [Vector2(318, 0), Vector2(338, -9), Vector2(360, 8), Vector2(384, -8), Vector2(406, 5), Vector2(424, 0)]  # por dónde va la medusa farol

static var _solids: Array = []
static var _noise: FastNoiseLite

static func n(x: float, z: float) -> float:
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.seed = 52
		_noise.frequency = 0.024
		_noise.fractal_octaves = 3
	return _noise.get_noise_2d(x, z)

static func height(x: float, z: float) -> float:
	if x > 500.0:  # el anillo del pulpo
		var d := Vector2(x, z).distance_to(ARENA)
		return ARENA_Y + 0.12 * n(x * 5.0, z * 5.0) + smoothstep(ARENA_R + 1.0, ARENA_R + 16.0, d) * 9.0 * (0.6 + n(x * 2.0, z * 2.0))
	var h := 0.8 + n(x, z) * 2.6
	h += smoothstep(24.0, 60.0, -z) * (17.0 + 22.0 * n(x * 0.8 + 40.0, z * 0.8))  # pared del arrecife
	h -= smoothstep(25.0, 60.0, z) * 14.0  # adelante baja al azul
	var city := smoothstep(176.0, 184.0, x) * smoothstep(246.0, 238.0, x) * smoothstep(-27.0, -23.0, z) * smoothstep(27.0, 23.0, z)
	h = lerpf(h, 0.5, city)  # plaza de la ciudad
	h -= 9.0 * smoothstep(310.0, 324.0, x) * smoothstep(434.0, 418.0, x)  # la fosa
	for q in [[START, 8.0, 0.8], [HOME, 9.0, 0.8], [MANTA, 9.0, 0.8]]:
		var d := Vector2(x, z).distance_to(q[0])
		if d < q[1] * 1.7:
			h = lerpf(h, q[2], smoothstep(q[1] * 1.7, q[1], d))
	h -= smoothstep(470.0, 482.0, x) * 40.0  # el borde del mar abierto
	return h

static func at(q: Vector3) -> Vector3:
	return Vector3(q.x, height(q.x, q.z) + q.y, q.z)

static func ground(p: Vector2, lift := 0.0) -> Vector3:
	return Vector3(p.x, height(p.x, p.y) + lift, p.y)

## Cosas que no se atraviesan: [centro, radio, alto sobre el fondo, tipo].
## tipo: pillar (columna de la ciudad), stump (columna rota), stack (torre de coral), arch (arco: sólo se dibuja).
static func solids() -> Array:
	if not _solids.is_empty():
		return _solids
	var r := RandomNumberGenerator.new()
	r.seed = 9
	var s := []
	for i in 110:  # torres de coral
		var p := Vector2(r.randf_range(8, 428), r.randf_range(-23, 21))
		if (p.x > 178 and p.x < 250) or absf(p.y - path_z(p.x)) < 4.5:
			continue
		var free := p.distance_to(HOME) > 12.0
		for g in GATES:
			free = free and absf(p.x - g) > 5.0
		for q in CORALS + FISH:
			free = free and p.distance_to(Vector2(q.x, q.z)) > 4.0
		for q in CLAMS:
			free = free and p.distance_to(q) > 4.5
		for q in s:
			free = free and p.distance_to(q[0]) > 9.0
		for i2 in LAMP_SPOTS.size() - 1:
			free = free and p.distance_to(Geometry2D.get_closest_point_to_segment(p, LAMP_SPOTS[i2], LAMP_SPOTS[i2 + 1])) > 7.0
		if free:
			s.append([p, r.randf_range(1.4, 2.3), r.randf_range(3.0, 8.0), "stack"])
	for x in [184.0, 200.0, 218.0, 236.0]:  # avenida de columnas de la ciudad
		for z in [-20.0, 19.0]:
			s.append([Vector2(x, z), 1.3, 9.5, "pillar"] if z < 0.0 else [Vector2(x, z), 1.3, 2.6, "stump"])  # las de adelante, rotas: no tapan
	_solids = s
	return s

static var _slots := {}
static func near(x: float) -> Array:
	if _slots.is_empty():
		for q in solids():
			for i in range(int(floor((q[0].x - 4.0) / 8.0)), int(floor((q[0].x + 4.0) / 8.0)) + 1):
				if not _slots.has(i):
					_slots[i] = []
				_slots[i].append(q)
	return _slots.get(int(floor(x / 8.0)), [])

const PATH := [Vector2(-60, 4), Vector2(0, 2), Vector2(30, -3), Vector2(60, 3), Vector2(88, 0), Vector2(120, 2), Vector2(150, 0), Vector2(172, 0), Vector2(246, 0), Vector2(275, 4), Vector2(308, 0), Vector2(338, -9), Vector2(360, 8), Vector2(384, -8), Vector2(406, 5), Vector2(430, 0), Vector2(490, -2)]

static func path_z(x: float) -> float:
	for i in PATH.size() - 1:
		if x < PATH[i + 1].x:
			return lerpf(PATH[i].y, PATH[i + 1].y, smoothstep(PATH[i].x, PATH[i + 1].x, x))
	return PATH[-1].y

## Punto del recorrido de la medusa farol a `d` metros del comienzo.
static func lamp_at(d: float) -> Vector2:
	for i in LAMP_SPOTS.size() - 1:
		var long: float = LAMP_SPOTS[i].distance_to(LAMP_SPOTS[i + 1])
		if d <= long:
			return LAMP_SPOTS[i].lerp(LAMP_SPOTS[i + 1], d / long)
		d -= long
	return LAMP_SPOTS[-1]

static func lamp_long() -> float:
	var out := 0.0
	for i in LAMP_SPOTS.size() - 1:
		out += LAMP_SPOTS[i].distance_to(LAMP_SPOTS[i + 1])
	return out

## Estrellitas escondidas: arriba, atrás de las torres y en los rincones de la ciudad.
static func stars() -> Array:
	var out := []
	for q in [Vector3(6, 7, -18), Vector3(24, 1, 20), Vector3(38, 9, -20), Vector3(55, 1, -21), Vector3(66, 8, 19), Vector3(84, 1, 20), Vector3(94, 8, -19), Vector3(110, 1, 20), Vector3(122, 9, -20), Vector3(144, 8, 19), Vector3(168, 1, -20),
			Vector3(180, 8, 0), Vector3(200, 9.8, -20), Vector3(218, 9.8, 19), Vector3(243, 1, -20), Vector3(262, 8, 3), Vector3(292, 9, 0), Vector3(306, 1, -8), Vector3(328, 5, 12), Vector3(348, 5, -12), Vector3(372, 6, 0), Vector3(396, 6, -10), Vector3(418, 5, 9), Vector3(438, 8, -18), Vector3(442, 1, 18), Vector3(462, 7, 6)]:
		out.append(at(q))
	return out
