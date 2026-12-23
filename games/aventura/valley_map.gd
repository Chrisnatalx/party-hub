## El Valle Dormido (capítulo 1): forma del terreno y dónde está cada cosa. Lo usan las reglas
## y el dibujo, así lo que se ve es lo que se pisa. Se avanza hacia +X; la cámara mira desde +Z.
class_name ValleyMap
extends RefCounted

const WATER := 0.0
const HALF := 25.0  # hasta dónde se puede caminar para cada lado
const START := Vector2(0, 2)
const GATES := [84.0, 152.0, 198.0, 318.0]  # muros de espinas, uno por misión
const FIRE := Vector2(98, 3)
const TREE := Vector2(176, -19)  # el árbol que quiere su canción
const PADS := [Vector2(168, -5), Vector2(171.5, -10), Vector2(177, -12), Vector2(182.5, -10), Vector2(186, -5)]
const LAKE := Vector2(258, -2)
const LAKE_R := Vector2(46, 25)
const DOCK := Vector2(209, 4)
const LANDING := Vector2(312, 4)
const NEST := Vector2(388, -6)
const ARENA := Vector2(1500, 0)  # una isla en el cielo, lejos de todo
const ARENA_R := 19.0

## Luciérnagas, faroles, perlas y frutas: posición y hongo desde donde se salta (si está alto).
const LIGHTS := [Vector2(14, -8), Vector2(22, 12), Vector2(31, -17), Vector2(38, 3), Vector2(46, 17), Vector2(50, -9), Vector2(58, 8), Vector2(63, -18), Vector2(70, 16), Vector2(75, -4), Vector2(18, 3), Vector2(42, -20), Vector2(55, 20), Vector2(67, 1)]
const LANTERNS := [Vector2(112, -13), Vector2(121, 15), Vector2(134, -11), Vector2(144, 9), Vector2(127, 1), Vector2(148, -18)]
const PEARLS := [Vector2(228, -8), Vector2(236, 8), Vector2(246, -14), Vector2(252, 2), Vector2(262, 12), Vector2(268, -10), Vector2(280, 2), Vector2(288, -9), Vector2(240, -2), Vector2(258, -19), Vector2(272, 8), Vector2(292, 3)]
const FRUITS := [Vector2(336, -14), Vector2(346, 14), Vector2(358, -15), Vector2(370, 13), Vector2(329, 13), Vector2(377, -18)]

## Cosas que se pisan: [centro, radio, alto sobre el suelo, tipo]. tipo: rock, bounce (hongo
## que hace saltar), pad (flor musical) y trunk (no se puede subir).
static var _solids: Array = []
static var _noise: FastNoiseLite
static var _extra: Array = []

static func _n(x: float, z: float) -> float:
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.seed = 31
		_noise.frequency = 0.022
		_noise.fractal_octaves = 3
	return _noise.get_noise_2d(x, z)

static func lake(x: float, z: float) -> float:
	return Vector2((x - LAKE.x) / LAKE_R.x, (z - LAKE.y) / LAKE_R.y).length()

static func height(x: float, z: float) -> float:
	if x > 500.0:  # la isla del guardián
		var d := Vector2(x, z).distance_to(ARENA)
		return 30.0 - smoothstep(ARENA_R, ARENA_R + 3.0, d) * 60.0 + 0.12 * _n(x * 6.0, z * 6.0)
	var n := _n(x, z)
	var h := 1.7 + n * 2.0
	h += smoothstep(26.0, 74.0, -z) * (20.0 + 26.0 * _n(x * 0.8 + 90.0, z * 0.8))  # montañas atrás
	h -= smoothstep(27.0, 60.0, z) * 9.0  # baja al mar adelante
	h += 12.0 * smoothstep(330.0, 386.0, x) * smoothstep(60.0, 20.0, z)  # la subida al acantilado
	# claros planos donde pasan cosas
	for q in [[START, 9.0, 1.6], [FIRE, 6.0, 1.7], [Vector2(177, -6), 14.0, 1.7], [DOCK, 5.0, 0.9], [LANDING, 7.0, 1.2], [NEST, 10.0, 13.6]]:
		var d := Vector2(x, z).distance_to(q[0])
		if d < q[1] * 1.7:
			h = lerpf(h, q[2], smoothstep(q[1] * 1.7, q[1], d))
	var l := lake(x, z)
	if l < 1.12:
		h = lerpf(h, -7.6 + n * 3.0, smoothstep(1.04, 0.66, l))
	h -= smoothstep(404.0, 411.0, x) * 46.0  # borde del acantilado
	h -= smoothstep(-26.0, -60.0, x) * 10.0
	return h

## Suma cosas que no se atraviesan (o las saca, con []). Lo usa la prueba "Bosque de cine",
## que necesita árboles y rocas donde el capítulo 1 tiene prado.
static func furnish(extra: Array) -> void:
	_extra = extra
	_solids = []
	_slots = {}

static func solids() -> Array:
	if not _solids.is_empty():
		return _solids
	var r := RandomNumberGenerator.new()
	r.seed = 4
	var s := []
	# escalones de roca y hongos que alcanzan lo que está alto
	s.append([Vector2(31, -17), 2.4, 3.6, "rock"])
	s.append([Vector2(26, -13), 1.3, 0.9, "bounce"])
	s.append([Vector2(63, -18), 2.4, 4.2, "rock"])
	s.append([Vector2(59, -13), 1.3, 0.9, "bounce"])
	s.append([Vector2(46, 17), 2.6, 1.1, "rock"])
	s.append([LANTERNS[2], 2.6, 3.4, "rock"])
	s.append([Vector2(129, -7), 1.3, 0.9, "bounce"])
	for p in PADS:
		s.append([p, 1.7, 0.4, "pad"])
	for f in FRUITS:
		s.append([f, 1.9, 3.8, "rock"])
		s.append([f + Vector2(-5.0, 2.0 * signf(-f.y)), 1.3, 0.9, "bounce"])
	# árboles gigantes del bosque: troncos entre los que se camina
	for i in 260:
		var p := Vector2(r.randf_range(86, 196), r.randf_range(-24, 3))
		var free := p.distance_to(FIRE) > 9.0 and p.distance_to(Vector2(177, -7)) > 17.0 and absf(p.x - GATES[1]) > 5.0 and absf(p.x - 198.0) > 5.0
		for q in LANTERNS + [Vector2(129, -7)]:
			free = free and p.distance_to(q) > 5.5
		for q in s:
			free = free and p.distance_to(q[0]) > (11.0 if q[3] == "trunk" else 4.0)
		if free:
			s.append([p, 1.25, 40.0, "trunk"])
	_solids = s + _extra
	return _solids

## Suelo bajo los pies en (x, z) para quien está a la altura y: [altura, tipo].
static func floor_at(x: float, z: float, y: float) -> Array:
	var best := height(x, z)
	var kind := "ground"
	for q in near(x):
		if q[3] != "trunk" and Vector2(x, z).distance_squared_to(q[0]) < q[1] * q[1]:
			var top: float = top_of(q)
			if top <= y + 0.55 and top > best:
				best = top
				kind = q[3]
	return [best, kind]

static func top_of(q: Array) -> float:
	return height(q[0].x, q[0].y) + q[2]

static var _slots := {}
static func near(x: float) -> Array:
	if _slots.is_empty():
		for q in solids():
			for i in range(int(floor((q[0].x - 4.0) / 8.0)), int(floor((q[0].x + 4.0) / 8.0)) + 1):
				if not _slots.has(i):
					_slots[i] = []
				_slots[i].append(q)
	return _slots.get(int(floor(x / 8.0)), [])

## Sendero que guía de una misión a la otra (z según x).
const PATH := [Vector2(-60, 6), Vector2(0, 2), Vector2(30, -4), Vector2(60, 4), Vector2(84, 0), Vector2(98, 3), Vector2(125, -3), Vector2(152, 0), Vector2(177, 0), Vector2(198, 2), Vector2(210, 4), Vector2(306, 4), Vector2(312, 4), Vector2(340, -3), Vector2(365, 3), Vector2(388, -4), Vector2(420, -4)]

static func path_z(x: float) -> float:
	for i in PATH.size() - 1:
		if x < PATH[i + 1].x:
			return lerpf(PATH[i].y, PATH[i + 1].y, smoothstep(PATH[i].x, PATH[i + 1].x, x))
	return PATH[-1].y

## Estrellitas escondidas: suman puntos y premian explorar.
static func stars() -> Array:
	var out := []
	for q in [Vector2(8, -20), Vector2(28, 20), Vector2(46, 17), Vector2(54, -21), Vector2(78, 20), Vector2(92, -20), Vector2(106, 20), Vector2(118, -21), Vector2(134, 20), Vector2(150, -20), Vector2(160, 14), Vector2(192, 15), Vector2(194, -20),
		Vector2(322, 18), Vector2(330, -20), Vector2(352, 20), Vector2(364, -21), Vector2(378, 17), Vector2(396, 12)]:
		out.append(Vector3(q.x, floor_at(q.x, q.y, 90.0)[0] + 1.0, q.y))
	for i in 5:  # en el fondo de la laguna
		var q := LAKE + Vector2.from_angle(i * 1.257 + 0.5) * Vector2(27, 12)
		out.append(Vector3(q.x, height(q.x, q.y) + 0.8, q.y))
	return out
