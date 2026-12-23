## Reglas del capítulo 3, Dunas de Cristal (sin dibujo): caminar y deslizarse por las dunas,
## tesoros enterrados, barriletes, espejos, losas, tormenta, carrera en tabla y el escorpión.
class_name DunesSim
extends AdventureBase

enum Step { DIAL, KITES, MIRRORS, PLATES, STORM, BOARDS, RIDE, GUARDIAN, DONE }

const JET := 17.0  # velocidad con que levanta un chorro
const JET_EVERY := 4.0
const JET_ON := 1.7
const DIG := 3  # golpes de magia para desenterrar
const DOWNHILL := 6.5  # cuánto empuja la pendiente
const CALM := 3.4
const WARN := 1.5
const GUST := 2.6
const PATIENCE := 6  # empujones de una sola persona: después cede igual, para que nadie quede trabado
const PATIENCE_T := 75.0  # segundos de una ronda de losas: después ya no hace falta quedarse arriba
const PAIR_TIME := 1.6  # margen para apretar juntos
const RAY := 45.0  # largo máximo de cada tramo de luz
const HOP := 13.0  # salto en la tabla
const RAMP := 19.5

class Bug:  # escarabajo de vidrio
	var p := Vector2.ZERO
	var home := Vector2.ZERO
	var v := Vector2.ZERO
	var away := 0.0  # patas para arriba
	var t := 0.0

var digs: Array = []  # [qué hay ("piece", "bug"), golpes que faltan, lugar]
var pieces: Array = []  # [pos, quién la lleva o null, puesta]
var bugs: Array = []
var mirrors: Array = []  # por sala: [estado de cada espejo]
var beams: Array = []  # por sala: lista de recorridos (puntos)
var heavy: Array = []  # por sala: espejos que giran de a dos
var _pair := {}  # [sala, espejo] -> [quién apretó, cuándo]
var _alone := {}  # [sala, espejo] -> cuántas veces empujó una sola persona
var round_t := 0.0
var held: Array = []  # por losa: true = hay que quedarse arriba
var lit: Array = []  # por sala: metas iluminadas
var round_ := 0
var spots: Array = []  # losas de esta ronda
var plates := PackedFloat32Array()  # segundos que le quedan prendida a cada losa
var plates_rest := 0.0
var wind := "calm"  # calm, warn, gust
var wind_t := 0.0
var _blown := {}  # a quién ya le costó un corazón esta ráfaga
var wait := 0.0
var ramps: Array = []  # [distancia, x]

var boss_mode := "sleep"  # wake, hunt, open
var boss_t := 0.0
var boss_phase := 0
var boss_hp := 0.0
var boss_max := 1.0
var boss_x := 0.0
var shell := 1  # rayos reflejados que faltan para romper el vidrio
var aim := {}  # {who, a (ángulo), t} mientras apunta
var ray: Array = []  # [desde, hasta, rebote o INF, tiempo] rayo recién disparado
var slams: Array = []  # [punto, falta]
var dull := PackedFloat32Array([0, 0, 0, 0])  # espejos de la arena apagados: segundos
var _next_attack := 0.0
var _attacks := 0
var _healing := false

func begin(at: int = 0) -> void:
	stars = DunesMap.stars()
	mirrors = []
	beams = []
	lit = []
	for room in DunesMap.ROOMS:
		mirrors.append(room.mirrors.map(func(q): return q[1]))
		beams.append([])
		lit.append([])
	for q in DunesMap.HEAVY:
		heavy.append([] if heroes.size() < 2 else q.slice(0, 1 if heroes.size() < 5 else 2))
	for i in mirrors.size():
		_trace(i)
	_make_ride()
	_gather([DunesMap.START, Vector2(93, 0), Vector2(178, 0), Vector2(267, 0), Vector2(335, 0), Vector2(436, 0), DunesMap.BOARDS, DunesMap.ARENA + Vector2(0, 12), DunesMap.ARENA + Vector2(0, 12)][at])
	_enter(at)

func _gather(to: Vector2) -> void:
	for i in heroes.size():
		var h: Hero = heroes[i]
		var q := to + (Vector2.from_angle(TAU * i / heroes.size()) * 2.2 if heroes.size() > 1 else Vector2.ZERO)
		h.p = DunesMap.ground(q)
		h.v = Vector3.ZERO
		h.bubble = 0.0
		h.carry = ""
	center = DunesMap.ground(to)

func _enter(s: int) -> void:
	step = s
	step_time = 0.0
	got = {}
	shots.clear()
	bugs = []
	for h in heroes:
		h.carry = ""
	match s:
		Step.DIAL:
			digs = []
			pieces = []
			for i in DunesMap.DIGS.size():
				digs.append(["piece" if i < DunesMap.PIECES else "bug", DIG, DunesMap.DIGS[i]])
			for i in range(digs.size() - 1, 0, -1):
				var j := rng.randi() % (i + 1)
				var keep: String = digs[i][0]
				digs[i][0] = digs[j][0]
				digs[j][0] = keep
		Step.KITES:
			for q in [Vector2(112, 2), Vector2(130, -10), Vector2(146, 4), Vector2(158, -2)]:
				_bug(q)
		Step.PLATES:
			round_ = 0
			_new_round()
		Step.STORM:
			wind = "calm"
			wind_t = 0.0
			wait = 0.0
		Step.BOARDS: wait = 0.0
		Step.RIDE:
			dist = 0.0
			for i in heroes.size():
				heroes[i].f = Vector2((i - (heroes.size() - 1) * 0.5) * 4.0, 0)
				heroes[i].fv = Vector2.ZERO
				heroes[i].hearts = HEARTS
				heroes[i].bubble = 0.0
		Step.GUARDIAN:
			_gather(DunesMap.ARENA + Vector2(0, 12))
			for h in heroes:
				h.hearts = HEARTS
			boss_phase = 0
			_boss_enter("wake")
	events.append(["step", s])

func _bug(p: Vector2) -> void:
	var b := Bug.new()
	b.p = p
	b.home = p
	b.t = rng.randf() * TAU
	bugs.append(b)

func flying() -> bool: return step == Step.RIDE
func last_step() -> int: return Step.DONE
func in_arena() -> bool: return step >= Step.GUARDIAN

func goal() -> int:
	return [DunesMap.PIECES, DunesMap.KITES.size(), DunesMap.ROOMS.size(), DunesMap.PLATES.size(), 1, 1, 1, 3, 1][step]

func done_count() -> int:
	match step:
		Step.PLATES: return round_
		Step.GUARDIAN: return boss_phase
	return got.size()

func wall() -> float:
	return DunesMap.GATES[step] if step <= Step.STORM else 1e9

func buttons(h: Hero) -> Array:
	if flying():
		return ["Saltar", "Magia"]
	if step == Step.MIRRORS and not mirror_near(h).is_empty():
		var m := mirror_near(h)
		return ["Saltar", "Girar de a 2" if heavy[m[0]].has(m[1]) else "Girar"]
	if step == Step.DIAL and _dig_near(h) >= 0:
		return ["Saltar", "Desenterrar"]
	return ["Saltar", "Magia"]

func boss_bar() -> Array:
	return [] if step != Step.GUARDIAN or boss_mode == "wake" else [boss_hp / boss_max, boss_mode == "open"]

func hint() -> Array:
	if step == Step.GUARDIAN and boss_mode != "wake":
		if boss_mode == "open":
			return ["¡Ahora!   Magia al aguijón", Color("ff9ae0")]
		return ["Pónganse detrás de un espejo: el rayo rebota" if shell > 1 or boss_phase == 0 else "¡Un rebote más!", Color("ffe27a")]
	if step == Step.MIRRORS:
		for m in _pair:
			if time - _pair[m][1] < PAIR_TIME:
				return ["¡Ese pesa!   Dos personas, a la vez", Color("d0a0ff")]
	if step == Step.PLATES and held.has(true):
		return ["En las losas violetas alguien se queda arriba", Color("d0a0ff")]
	if step == Step.STORM:
		if wind == "warn":
			return ["¡Viene una ráfaga!   Detrás de un obelisco", Color("ffb05a")]
		if wind == "gust":
			return ["¡Aguanten!", Color("ff8a6a")]
		return ["¡Ahora, avancen!", Color("9affc0")]
	return []

func tick(dt: float) -> void:
	time += dt
	step_time += dt
	if step == Step.DONE:
		return
	if flying():
		_ride(dt)
		return
	for h in heroes:
		if h.auto:
			_think(h)
		_move(h, dt)
	_apart(dt)
	_group()
	_stars()
	_bugs(dt)
	_shoot(dt)
	match step:
		Step.DIAL: _dial()
		Step.KITES: _kites()
		Step.MIRRORS: _mirrors()
		Step.PLATES: _plates(dt)
		Step.STORM: _storm(dt)
		Step.BOARDS: _boards(dt)
		Step.GUARDIAN: _guardian(dt)

# ---------------------------------------------------------------- caminar y deslizarse

func _move(h: Hero, dt: float) -> void:
	h.safe = maxf(0.0, h.safe - dt)
	h.cool = maxf(0.0, h.cool - dt)
	if h.bubble > 0.0:
		h.bubble -= dt
		h.p = h.p.lerp(center + Vector3(0, 3.0, 0), 1.0 - exp(-2.6 * dt))
		h.v = Vector3.ZERO
		if h.bubble <= 0.0:
			h.hearts = HEARTS
			h.safe = 2.0
			events.append(["pop", h.p, h.color])
		return
	var stick := Vector2(h.input.x, h.input.y).limit_length(1.0)
	if stick.length() < 0.15:
		stick = Vector2.ZERO
	var jump: bool = h.input.a and not h.a_was
	var act: bool = h.input.b and not h.b_was
	h.a_was = h.input.a
	h.b_was = h.input.b
	if stick != Vector2.ZERO:
		h.face = stick.normalized()
	var want := stick * SPEED * (0.85 if h.carry == "piece" else 1.0)
	if h.ground and stick != Vector2.ZERO:  # cuesta abajo se desliza más rápido
		var ahead := DunesMap.height(h.p.x + h.face.x, h.p.z + h.face.y) - DunesMap.height(h.p.x - h.face.x, h.p.z - h.face.y)
		want += stick * clampf(-ahead * 0.5, -0.25, 1.0) * DOWNHILL
	if step == Step.STORM and wind == "gust" and not sheltered(h.p):
		want.x -= 12.0
	var flat := Vector2(h.v.x, h.v.z).lerp(want, 1.0 - exp(-(9.0 if h.ground else 6.0) * dt))
	h.v.x = flat.x
	h.v.z = flat.y
	_slide(h, dt)
	h.glide = h.input.a and not h.ground and h.v.y < 0.0
	h.v.y -= GRAVITY * dt
	if h.glide:
		h.v.y = maxf(h.v.y, -2.6)
	if h.ground and jump:
		h.v.y = JUMP
		h.ground = false
		events.append(["jump", h.p])
	if step == Step.KITES:
		for i in DunesMap.JETS.size():
			if jet_on(i) and Vector2(h.p.x, h.p.z).distance_to(DunesMap.JETS[i]) < 1.6 and h.v.y < JET * 0.6 and h.p.y < DunesMap.height(h.p.x, h.p.z) + 2.0:
				h.v.y = JET
				h.ground = false
				h.sprung = true
				events.append(["bounce", h.p])
	var before := h.p.y
	h.p.y += h.v.y * dt
	var low := DunesMap.floor_at(h.p.x, h.p.z, before)
	if h.p.y <= low or (h.ground and h.v.y <= 0.0 and h.p.y - low < 0.5):
		if not h.ground:
			events.append(["land", h.p])
		h.p.y = low
		h.v.y = 0.0
		h.ground = true
		h.sprung = false
	else:
		h.ground = false
	if act and h.cool <= 0.0:
		_act(h)

func _slide(h: Hero, dt: float) -> void:
	var q := Vector2(h.p.x + h.v.x * dt, h.p.z + h.v.z * dt)
	if in_arena():
		q = DunesMap.ARENA + (q - DunesMap.ARENA).limit_length(DunesMap.ARENA_R - 1.0)
		q = _push(q, boss_at(), 5.2)
		for m in DunesMap.MIRRORS:
			q = _push(q, DunesMap.ARENA + m, 1.2)
	else:
		q.x = clampf(q.x, -18.0, minf(wall() - 1.4, 464.0))
		q.y = clampf(q.y, -DunesMap.HALF, DunesMap.HALF)
		for s in DunesMap.near(q.x):
			if not DunesMap.climbs(s) or DunesMap.top_of(s) > h.p.y + 0.55:
				q = _push(q, s[0], s[1] + (0.1 if DunesMap.climbs(s) else 0.45))
	h.p.x = q.x
	h.p.z = q.y
	h.p.y = maxf(h.p.y, DunesMap.height(q.x, q.y))

static func _push(q: Vector2, from: Vector2, r: float) -> Vector2:
	var d := q - from
	return q if d.length_squared() >= r * r else from + (d.normalized() if d.length() > 0.001 else Vector2.RIGHT) * r

func _drop(h: Hero) -> void:
	for q in pieces:
		if q[1] is Hero and q[1] == h:
			q[1] = null
			q[0] = Vector3(h.p.x, DunesMap.height(h.p.x, h.p.z) + 0.6, h.p.z)
			events.append(["drop", h.p, "piece"])
	h.carry = ""

# ---------------------------------------------------------------- magia

func _act(h: Hero) -> void:
	if step == Step.MIRRORS:
		var m := mirror_near(h)
		if not m.is_empty():
			h.cool = 0.35
			if heavy[m[0]].has(m[1]):
				var first: Array = _pair.get(m, [null, -9.0])
				if first[0] == null or first[0] == h or time - first[1] > PAIR_TIME:
					_pair[m] = [h, time]
					_alone[m] = _alone.get(m, 0) + 1
					if _alone[m] < PATIENCE:
						events.append(["push", m[0], m[1]])
						return
				else:
					first[0].helped += 1
					first[0].cool = 1.0
				_pair.erase(m)
				_alone.erase(m)
				h.helped += 1
				h.cool = 1.0
			mirrors[m[0]][m[1]] = 1 - mirrors[m[0]][m[1]]
			_trace(m[0])
			events.append(["turn", m[0], m[1]])
			return
	if step == Step.DIAL:
		var i := _dig_near(h)
		if i >= 0:
			_dig(i, h)
			return
	h.cool = 0.4
	var dir := Vector3(h.face.x, 0, h.face.y)
	var from := h.p + Vector3(0, 1.0, 0)
	var best := 14.0
	for t in _targets():
		var d: Vector3 = t - from
		if d.length() < best and Vector2(d.x, d.z).normalized().dot(h.face) > 0.5:
			best = d.length()
			dir = d.normalized()
	shots.append([from + dir * 0.7, dir * 21.0, 0.8, h])
	events.append(["cast", from, h.color])

func _targets() -> Array:
	var out := []
	for b in bugs:
		if b.away <= 0.0:
			out.append(DunesMap.ground(b.p, 0.7))
	if step == Step.GUARDIAN and boss_mode == "open":
		out.append(sting())
	return out

func _shoot(dt: float) -> void:
	for i in range(shots.size() - 1, -1, -1):
		var q: Array = shots[i]
		q[0] += q[1] * dt
		q[2] -= dt
		var hit := false
		for b in bugs:
			if b.away <= 0.0 and q[0].distance_to(DunesMap.ground(b.p, 0.7)) < 1.5:
				b.away = 9.0
				hit = true
				q[3].helped += 1
				events.append(["flip", DunesMap.ground(b.p, 0.7)])
				break
		if not hit and step == Step.GUARDIAN and boss_mode == "open" and q[0].distance_to(sting()) < 2.6:
			hit = true
			boss_hp -= 1.0
			q[3].helped += 1
			events.append(["crack", q[0]])
		if hit or q[2] <= 0.0:
			shots.remove_at(i)

## Escarabajos: ruedan por su zona y corren a quien pasa cerca. La magia los da vuelta.
func _bugs(dt: float) -> void:
	for b in bugs:
		b.t += dt
		if b.away > 0.0:
			b.away -= dt
			b.v = Vector2.ZERO
			continue
		var to: Vector2 = b.home + Vector2(cos(b.t * 0.7), sin(b.t * 0.7)) * 4.0
		var speed := 3.0
		var best := 7.5
		for h in heroes:
			var me := Vector2(h.p.x, h.p.z)
			var d := me.distance_to(b.p)
			if h.bubble > 0.0 or h.safe > 0.0:
				continue
			if d < best and b.p.distance_to(b.home) < 12.0:
				best = d
				to = me
				speed = 4.4
			if d < 1.2 and h.p.y < DunesMap.height(b.p.x, b.p.y) + 1.1:
				hurt(h, b.p)
				if h.carry != "":
					_drop(h)
		b.v = b.v.lerp((to - b.p).limit_length(1.0) * speed, 1.0 - exp(-3.0 * dt))
		b.p += b.v * dt
		for s in DunesMap.near(b.p.x):
			b.p = _push(b.p, s[0], s[1] + 0.7)

# ---------------------------------------------------------------- 1 · el reloj de sol

func _dig_near(h: Hero) -> int:
	if h.carry != "":
		return -1
	for i in digs.size():
		if digs[i][1] > 0 and Vector2(h.p.x, h.p.z).distance_to(digs[i][2]) < 2.8:
			return i
	return -1

func _dig(i: int, h: Hero) -> void:
	var q: Array = digs[i]
	h.cool = 0.3
	q[1] -= 1
	var at := DunesMap.ground(q[2])
	events.append(["dig", at])
	if q[1] > 0:
		return
	h.helped += 1
	if q[0] == "piece":
		pieces.append([at + Vector3(0, 0.6, 0), null, false])
		events.append(["found", at])
	else:
		_bug(q[2])
		bugs[-1].away = 1.0  # da tiempo a reaccionar
		events.append(["bug", at])

func _dial() -> void:
	for i in pieces.size():
		var q: Array = pieces[i]
		if q[2]:
			continue
		if q[1] == null:
			for h in heroes:
				if h.bubble <= 0.0 and h.carry == "" and h.cool <= 0.0 and h.p.distance_to(q[0]) < 1.8:
					q[1] = h
					h.carry = "piece"
					events.append(["pick", q[0]])
					break
			continue
		var who: Hero = q[1]
		q[0] = who.p + Vector3(0, 2.4, 0)
		if Vector2(who.p.x, who.p.z).distance_to(DunesMap.DIAL) < 5.0:
			q[1] = null
			q[2] = true
			who.carry = ""
			who.helped += 1
			got[i] = true
			events.append(["got", DunesMap.ground(DunesMap.DIAL, 1.5), "piece", got.size()])
	if got.size() == DunesMap.PIECES:
		_next()

# ---------------------------------------------------------------- 2 · barriletes

func jet_t(i: int) -> float:
	return fposmod(time + i * 1.3, JET_EVERY)

func jet_on(i: int) -> bool:
	return jet_t(i) < JET_ON

func _kites() -> void:
	for i in DunesMap.KITES.size():
		if got.has(i):
			continue
		for h in heroes:
			if h.bubble <= 0.0 and (h.p + Vector3(0, 1.0, 0)).distance_to(DunesMap.kite(i)) < 2.2:
				got[i] = true
				h.helped += 1
				events.append(["got", DunesMap.kite(i), "kite", got.size()])
				break
	if got.size() == DunesMap.KITES.size():
		_next()

# ---------------------------------------------------------------- 3 · espejos

## [sala, espejo] al alcance de la mano, o vacío.
func mirror_near(h: Hero) -> Array:
	var best := 2.7
	var out := []
	for i in DunesMap.ROOMS.size():
		if got.has(i):
			continue
		for j in DunesMap.ROOMS[i].mirrors.size():
			var d := Vector2(h.p.x, h.p.z).distance_to(DunesMap.ROOMS[i].mirrors[j][0])
			if d < best:
				best = d
				out = [i, j]
	return out

static func bounce(dir: Vector2, state: int) -> Vector2:
	return Vector2(-dir.y, -dir.x) if state == 0 else Vector2(dir.y, dir.x)

## Sigue cada rayo de la sala de espejo en espejo.
func _trace(i: int) -> void:
	var out := trace(i, mirrors[i])
	beams[i] = out[0]
	lit[i] = out[1]

static func trace(i: int, state: Array) -> Array:
	var room: Dictionary = DunesMap.ROOMS[i]
	var paths := []
	var on := []
	for q in room.rays:
		var p: Vector2 = q[0]
		var dir: Vector2 = q[1]
		var path := [p]
		for bounce_ in 12:
			var best := RAY
			var hit := -1
			var end := -1
			for j in room.mirrors.size():
				var d: Vector2 = room.mirrors[j][0] - p
				if absf(d.cross(dir)) < 0.5 and d.dot(dir) > 0.5 and d.dot(dir) < best:
					best = d.dot(dir)
					hit = j
			for j in room.goals.size():
				var d: Vector2 = room.goals[j] - p
				if absf(d.cross(dir)) < 0.5 and d.dot(dir) > 0.5 and d.dot(dir) < best:
					best = d.dot(dir)
					hit = -1
					end = j
			if hit < 0 and end < 0:  # se pierde contra el borde de la sala
				var edge := Rect2(176, -22, 84, 44)
				var t := 40.0
				for s in 80:
					if not edge.has_point(p + dir * s * 0.5):
						t = s * 0.5
						break
				path.append(p + dir * t)
				break
			p += dir * best
			path.append(p)
			if end >= 0:
				if not on.has(end):
					on.append(end)
				break
			dir = bounce(dir, state[hit])
		paths.append(path)
	return [paths, on]

func _mirrors() -> void:
	for i in DunesMap.ROOMS.size():
		if not got.has(i) and lit[i].size() == DunesMap.ROOMS[i].goals.size():
			got[i] = true
			for h in heroes:
				if h.p.distance_to(DunesMap.ground(DunesMap.ROOMS[i].goals[0])) < 26.0:
					h.helped += 2
			events.append(["got", DunesMap.ground(DunesMap.ROOMS[i].goals[0], 2.0), "ray", got.size()])
	if got.size() == DunesMap.ROOMS.size():
		_next()

# ---------------------------------------------------------------- 4 · losas del sol

## Cuánto queda prendida una losa al dejarla: con más gente, menos.
func hold() -> float:
	return lerpf(8.0, 3.2, clampf((heroes.size() - 1) / 5.0, 0.0, 1.0)) + 0.9 * round_

func _new_round() -> void:
	plates = PackedFloat32Array()
	if round_ < DunesMap.PLATES.size():
		spots = DunesMap.PLATES[round_].duplicate()
		spots.append_array(DunesMap.MORE[round_].slice(0, 2 if heroes.size() >= 7 else (1 if heroes.size() >= 5 else 0)))
		plates.resize(spots.size())
		# siempre queda por lo menos una persona libre para correr
		var hold_ := mini(heroes.size() - 1, 1 + round_ + (heroes.size() - 1) / 3)
		held = []
		for i in spots.size():
			held.append(i % 2 == 0 and i / 2 < hold_ or i % 2 == 1 and (spots.size() + 1) / 2 + i / 2 < hold_)
	plates_rest = 1.2
	round_t = 0.0

func _plates(dt: float) -> void:
	plates_rest = maxf(0.0, plates_rest - dt)
	if plates_rest > 0.0:
		return
	round_t += dt
	if round_t > PATIENCE_T:
		held.fill(false)
	for i in plates.size():
		var before := plates[i]
		plates[i] = maxf(0.0, plates[i] - dt)
		var at: Vector3 = spots[i]
		for h in heroes:
			if h.bubble <= 0.0 and h.ground and Vector2(h.p.x - at.x, h.p.z - at.z).length() < 1.6 and h.p.y > DunesMap.FLOOR + at.y - 0.3:
				if before <= 0.0:
					events.append(["plate", plate_at(i)])
				plates[i] = 0.25 if held[i] else hold()
		if before > 0.0 and plates[i] <= 0.0:
			events.append(["fade", plate_at(i)])
	if Array(plates).all(func(q): return q > 0.0):
		round_ += 1
		for h in heroes:
			h.helped += 2
		events.append(["got", center + Vector3(0, 2, 0), "plates", round_])
		if round_ == DunesMap.PLATES.size():
			_next()
		else:
			_new_round()

func plate_at(i: int) -> Vector3:
	var q: Vector3 = spots[i]
	return Vector3(q.x, DunesMap.FLOOR + q.y, q.z)

# ---------------------------------------------------------------- 5 · la tormenta

func sheltered(p: Vector3) -> bool:
	if p.x < 336.0:
		return true
	for q in DunesMap.SHELTERS:
		if p.x < q.x and p.x > q.x - DunesMap.COVER.x and absf(p.z - q.y) < DunesMap.COVER.y:
			return true
	return false

func _storm(dt: float) -> void:
	wind_t += dt
	match wind:
		"calm":
			if wind_t > CALM:
				wind = "warn"
				wind_t = 0.0
				events.append(["wind", "warn"])
		"warn":
			if wind_t > WARN:
				wind = "gust"
				wind_t = 0.0
				_blown.clear()
				events.append(["wind", "gust"])
		"gust":
			for h in heroes:
				if h.bubble <= 0.0 and not sheltered(h.p) and wind_t > 0.5 and not _blown.has(h):
					_blown[h] = true
					hurt(h, Vector2(h.p.x + 3.0, h.p.z))
			if wind_t > GUST:
				wind = "calm"
				wind_t = 0.0
				events.append(["wind", "calm"])
	var here := heroes.filter(func(h): return h.bubble <= 0.0)
	var on := here.filter(func(h): return h.p.x > 418.0)
	if not on.is_empty():
		wait += dt
	if not here.is_empty() and (on.size() == here.size() or wait > 14.0):
		for h in heroes:
			h.helped += 2
		events.append(["got", DunesMap.ground(Vector2(424, 0), 2.0), "storm", 1])
		_next()

func _boards(dt: float) -> void:
	var here := heroes.filter(func(h): return h.bubble <= 0.0)
	var on := here.filter(func(h): return Vector2(h.p.x, h.p.z).distance_to(DunesMap.BOARDS) < 7.0)
	if not on.is_empty():
		wait += dt
	if not here.is_empty() and step_time > 2.5 and (on.size() == here.size() or wait > 12.0):
		_next()

# ---------------------------------------------------------------- 7 · la gran bajada

## f.x = carril, f.y = alto sobre la arena. Aros a ras del piso o en el aire detrás de una rampa.
func _make_ride() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 303
	var d := 130.0
	var x := 0.0
	var i := 0
	while d < fly_length - 170.0:
		var t := d / fly_length
		x = clampf(x + r.randf_range(-9, 9), -12.0, 12.0)
		if i % 3 == 2:
			ramps.append([d, x])
			rings.append([d + 19.0, Vector2(x, 7.4), false])
		else:
			rings.append([d, Vector2(x, 1.6), false])
		if t > 0.12 and r.randf() < 0.45 + 0.3 * t:  # rocas de cristal
			var side := -1.0 if x > 0.0 else 1.0
			pillars.append([d + 40.0, side * r.randf_range(1.0, 13.0), r.randf_range(1.7, 2.8)])
		if t > 0.2 and i % 3 != 2 and r.randf() < 0.45:
			foes.append([d + 52.0, Vector2(r.randf_range(-11, 11), 0.9), true, r.randf() * TAU])
		if t > 0.66 and r.randf() < 0.55:  # remolinos
			bolts.append([d + 26.0, r.randf_range(-13, 13), 0.0])
		d += lerpf(74.0, 60.0, t)
		i += 1

func foe_at(q: Array) -> Vector2:
	return q[1] + Vector2(sin(q[3] * 1.1) * 3.0, 0)

func ring_size() -> float:
	return 1.0 + 0.06 * (heroes.size() - 1)

func _ride(dt: float) -> void:
	dist += FLY_SPEED * dt
	for h in heroes:
		if h.auto:
			_think_ride(h)
		h.safe = maxf(0.0, h.safe - dt)
		h.cool = maxf(0.0, h.cool - dt)
		var stick := clampf(h.input.x, -1.0, 1.0)
		var on: Variant = h.f.y <= 0.01
		if h.input.a and not h.a_was and on:
			h.fv.y = HOP
			events.append(["flap", h.f, h.color])
		h.a_was = h.input.a
		h.fv.x = lerpf(h.fv.x, stick * 15.0, 1.0 - exp(-(5.0 if on else 2.5) * dt))
		h.fv.y -= 26.0 * dt
		h.f += h.fv * dt
		h.f.x = clampf(h.f.x, -FLY_BOX.x, FLY_BOX.x)
		if h.f.y <= 0.0:
			if not on:
				events.append(["thud", h.f])
			h.f.y = 0.0
			h.fv.y = 0.0
		for q in ramps:
			if q[0] <= dist and q[0] > dist - FLY_SPEED * dt and absf(h.f.x - q[1]) < 3.6 and h.f.y < 1.5:
				h.fv.y = RAMP
				events.append(["ramp", h.f])
		if h.input.b and h.cool <= 0.0:
			h.cool = 0.3
			shots.append([Vector3(h.f.x, h.f.y + 0.9, dist + 3.0), Vector3(h.fv.x * 0.15, 0, FLY_SPEED + 55.0), 1.1, h])
			events.append(["fire", h.f + Vector2(0, 0.9), h.color])
	for i in heroes.size():
		for j in range(i + 1, heroes.size()):
			var d: Vector2 = heroes[i].f - heroes[j].f
			if absf(d.y) < 1.5 and absf(d.x) < 2.2:
				var push := (signf(d.x) if d.x != 0.0 else 1.0) * (2.2 - absf(d.x)) * 3.0 * dt
				heroes[i].f.x += push
				heroes[j].f.x -= push
	for q in rings:
		if q[0] <= dist and q[0] > dist - FLY_SPEED * dt:
			for h in heroes:
				if (h.f + Vector2(0, 0.9)).distance_to(q[1]) < 3.6 * ring_size():
					if not q[2]:
						events.append(["ring", q[1]])
					q[2] = true
					h.stars += 1
	for q in pillars:
		if absf(q[0] - dist) < 1.4:
			for h in heroes:
				if absf(h.f.x - q[1]) < q[2] + 0.5 and h.f.y < 4.2:
					_bump(h, signf(h.f.x - q[1]))
	for q in foes:
		q[3] += dt
		if q[2] and absf(q[0] - dist) < 1.3:
			for h in heroes:
				if absf(h.f.x - foe_at(q).x) < 1.7 and h.f.y < 1.5:
					_bump(h, signf(h.f.x - foe_at(q).x))
	for q in bolts:
		if q[2] <= 0.0 and q[0] - dist < 70.0:
			q[2] = 0.001
			events.append(["warn_bolt", q[1], q[0]])
		elif q[2] > 0.0 and absf(q[0] - dist) < 1.4:
			for h in heroes:
				if absf(h.f.x - q[1]) < 1.9:
					_bump(h, signf(h.f.x - q[1]))
	for i in range(shots.size() - 1, -1, -1):
		var s: Array = shots[i]
		s[0] += s[1] * dt
		s[2] -= dt
		var hit := false
		for q in foes:
			if q[2] and absf(q[0] - s[0].z) < 3.0 and foe_at(q).distance_to(Vector2(s[0].x, s[0].y)) < 2.3:
				q[2] = false
				hit = true
				s[3].helped += 1
				events.append(["poof", foe_at(q), q[0]])
				break
		if hit or s[2] <= 0.0:
			shots.remove_at(i)
	if dist >= fly_length:
		shots.clear()
		_next()

func _think_ride(h: Hero) -> void:
	var turn := heroes.find(h)
	var to := h.f.x
	for q in rings:
		if q[0] > dist:
			to = q[1].x + turn * 1.6 * (1.0 if turn % 2 == 0 else -1.0)
			break
	for q in pillars:
		if q[0] > dist - 2.0 and q[0] - dist < 24.0 and absf(h.f.x - q[1]) < q[2] + 1.8:
			to = q[1] + (q[2] + 3.5) * (signf(h.f.x - q[1]) if absf(h.f.x - q[1]) > 0.1 else 1.0)
	var fire := false
	var hop := false
	for q in foes:
		if q[2] and absf(foe_at(q).x - h.f.x) < 2.2:
			fire = fire or (q[0] - dist > 6.0 and q[0] - dist < 60.0)
			hop = hop or (q[0] - dist > 2.0 and q[0] - dist < 7.0)
	h.input = {"x": clampf((to - h.f.x) / 3.0, -1.0, 1.0), "y": 0.0, "a": hop and not h.a_was, "b": fire}

# ---------------------------------------------------------------- 8 · el escorpión de vidrio

func boss_at() -> Vector2:
	return DunesMap.ARENA + Vector2(boss_x, -11)

## El aguijón: de ahí sale el rayo, y es lo que queda expuesto cuando se le rompe el vidrio.
func sting() -> Vector3:
	return Vector3(boss_at().x, 2.6 if boss_mode == "open" else 8.4, boss_at().y + (5.6 if boss_mode == "open" else 2.0))

func mirror_at(i: int) -> Vector2:
	return DunesMap.ARENA + DunesMap.MIRRORS[i]

func _toughness() -> float:
	return 7.0 + 10.0 * heroes.size() + 3.0 * boss_phase

func _boss_enter(m: String) -> void:
	boss_mode = m
	boss_t = 0.0
	aim = {}
	events.append(["boss", m])
	match m:
		"wake":
			slams = []
			ray = []
			bugs = []
			boss_x = 0.0
			boss_max = _toughness()
			boss_hp = boss_max
			shell = 1
		"hunt":
			shell = 1 if boss_phase == 0 or heroes.size() == 1 else 2  # sola una persona, un rebote alcanza
			_next_attack = 1.6
		"open": slams = []

func _guardian(dt: float) -> void:
	boss_t += dt
	var hurry := 1.0 - 0.12 * boss_phase
	for i in 4:
		dull[i] = maxf(0.0, dull[i] - dt)
	if not ray.is_empty():
		ray[3] += dt
		if ray[3] > 0.6:
			ray = []
	match boss_mode:
		"wake":
			if boss_t > 4.0:
				_boss_enter("hunt")
		"hunt":
			if aim.is_empty():  # para apuntar se queda quieto: el reparo elegido sigue sirviendo
				boss_x = move_toward(boss_x, 5.5 * sin(boss_t * 0.45), 2.0 * dt)
			if not aim.is_empty():
				_aim(dt, hurry)
			else:
				_next_attack -= dt
				if _next_attack <= 0.0:
					_attacks += 1
					if _attacks % 3 == 0:
						_claws()
						_next_attack = 3.2 * hurry
					else:
						var who := heroes.filter(func(h): return h.bubble <= 0.0)
						if not who.is_empty():
							aim = {"who": who[rng.randi() % who.size()], "a": PI * 0.5, "t": 0.0}
							events.append(["aim", aim.who.color])
		"open":
			if boss_hp <= 0.0:
				boss_phase += 1
				events.append(["got", sting(), "heart", boss_phase])
				if boss_phase >= 3:
					slams.clear()
					bugs.clear()
					_next()
					return
				boss_max = _toughness()
				boss_hp = boss_max
				_boss_enter("hunt")
				if boss_phase > 0:
					for i in 1 + boss_phase:
						_bug(DunesMap.ARENA + Vector2((i - boss_phase * 0.5) * 12.0, 2.0))
			elif boss_t > 8.0:
				_boss_enter("hunt")
	for i in range(slams.size() - 1, -1, -1):
		slams[i][1] -= dt
		if slams[i][1] <= 0.0:
			for h in heroes:
				if h.bubble <= 0.0 and Vector2(h.p.x, h.p.z).distance_to(slams[i][0]) < 2.7 and h.p.y < 2.2:
					hurt(h, slams[i][0])
			events.append(["slam", slams[i][0]])
			slams.remove_at(i)
	if heroes.all(func(h): return h.bubble > 0.0) and boss_hp < boss_max:
		boss_hp = minf(boss_max, boss_hp + boss_max * 0.5 / BUBBLE * dt)  # sin nadie enfrente se va curando
		if not _healing:
			events.append(["boss_heal"])
		_healing = true
	else:
		_healing = false

func _claws() -> void:
	for i in 2 + boss_phase + heroes.size() / 3:
		var h: Hero = heroes[rng.randi() % heroes.size()]
		var at := Vector2(h.p.x, h.p.z) + (Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(3.5, 8.0) if i > 0 else Vector2.ZERO)
		at = DunesMap.ARENA + (at - DunesMap.ARENA).limit_length(DunesMap.ARENA_R - 2.0)
		slams.append([at, 1.4 + 0.25 * i])
		events.append(["warn_slam", at, 1.4 + 0.25 * i])

const AIM_TIME := 2.8
const LOCK := 0.55  # al final deja de seguir: ahí se puede salir de la línea

func _aim(dt: float, hurry: float) -> void:
	aim.t += dt
	var long := AIM_TIME * hurry
	if aim.who.bubble > 0.0:
		aim = {}
		_next_attack = 0.8
		return
	if aim.t < long - LOCK:
		aim.a = lerp_angle(aim.a, (Vector2(aim.who.p.x, aim.who.p.z) - boss_at()).angle(), 1.0 - exp(-6.0 * dt))
	if aim.t < long:
		return
	var from := boss_at()
	var dir := Vector2.from_angle(aim.a)
	var hit := mirror_on(aim.a)
	var far: float = (mirror_at(hit) - from).dot(dir) if hit >= 0 else 40.0
	for h in heroes:
		var d := Vector2(h.p.x, h.p.z) - from
		if h.bubble <= 0.0 and d.dot(dir) > 0.0 and d.dot(dir) < far and absf(d.cross(dir)) < 1.1:
			hurt(h, from + dir * maxf(0.0, d.dot(dir) - 2.0))
	ray = [from, from + dir * far, hit, 0.0]
	events.append(["ray", hit])
	aim = {}
	_next_attack = 2.2 * hurry
	if hit >= 0:
		dull[hit] = 0.0 if boss_phase == 0 else 7.0  # después el espejo tarda en volver a brillar
		shell -= 1
		for h in heroes:
			if Vector2(h.p.x, h.p.z).distance_to(mirror_at(hit)) < 5.0:
				h.helped += 1
		events.append(["glass", shell])
		if shell <= 0:
			_boss_enter("open")

func pushing(m: Array) -> bool:
	return _pair.has(m) and time - _pair[m][1] < PAIR_TIME

## Espejo sobre el que caería un rayo con este ángulo, o -1.
func mirror_on(a: float) -> int:
	var dir := Vector2.from_angle(a)
	for i in 4:
		var d := mirror_at(i) - boss_at()
		if dull[i] <= 0.0 and d.dot(dir) > 0.0 and absf(d.cross(dir)) < 1.3:
			return i
	return -1

# ---------------------------------------------------------------- flecha y piloto automático

func target(from: Vector3) -> Vector3:
	match step:
		Step.DIAL:
			for h in heroes:
				if h.carry != "":
					return DunesMap.ground(DunesMap.DIAL, 1.0)
			var loose := pieces.filter(func(q): return q[1] == null and not q[2]).map(func(q): return q[0])
			if loose.is_empty():
				loose = digs.filter(func(q): return q[1] > 0).map(func(q): return DunesMap.ground(q[2]))
			return ReefSim._closest(from, loose)
		Step.KITES:
			var left := range(DunesMap.KITES.size()).filter(func(i): return not got.has(i))
			return Vector3.INF if left.is_empty() else ReefSim._closest(from, left.map(func(i): return DunesMap.kite(i)))
		Step.MIRRORS:
			for i in DunesMap.ROOMS.size():
				if not got.has(i):
					return DunesMap.ground(DunesMap.ROOMS[i].mirrors[1][0], 1.0)
		Step.PLATES:
			return ReefSim._closest(from, range(plates.size()).filter(func(i): return plates[i] <= 0.0).map(func(i): return plate_at(i)))
		Step.STORM: return DunesMap.ground(Vector2(423, 0), 1.0)
		Step.BOARDS: return DunesMap.ground(DunesMap.BOARDS, 1.0)
	return Vector3.INF

func _think(h: Hero) -> void:
	var turn := heroes.find(h)
	var me := Vector2(h.p.x, h.p.z)
	var c := Vector2(center.x, center.z)
	var to := c + Vector2.from_angle(turn * 1.3) * 2.5
	var a := false
	var b := false
	match step:
		Step.DIAL:
			if h.carry != "":
				to = DunesMap.DIAL
			else:
				var list := []
				for q in pieces:
					if q[1] == null and not q[2]:
						list.append(Vector2(q[0].x, q[0].z))
				if list.is_empty():
					for q in digs:
						if q[1] > 0:
							list.append(q[2])
				if not list.is_empty():
					list.sort_custom(func(p, q): return p.distance_squared_to(c) < q.distance_squared_to(c))
					to = list[turn % mini(3, list.size())]
				b = _dig_near(h) >= 0 and not h.b_was
		Step.KITES:
			var left := range(DunesMap.KITES.size()).filter(func(i): return not got.has(i))
			if not left.is_empty():
				var i: int = left[turn % mini(2, left.size())]
				if h.ground or (h.v.y > 0.0 and h.sprung and h.p.y < DunesMap.kite(i).y - 1.5):
					to = DunesMap.JETS[i]
				else:
					to = Vector2(DunesMap.KITES[i].x, DunesMap.KITES[i].z)
					a = true
		Step.MIRRORS:
			for i in DunesMap.ROOMS.size():
				if got.has(i):
					continue
				var fix := _solve(i)
				if not fix.is_empty():
					var j: int = fix[0] if not heavy[i].is_empty() else fix[turn % fix.size()]
					var at: Vector2 = DunesMap.ROOMS[i].mirrors[j][0]
					to = at + (me - at).normalized() * 1.6
					b = mirror_near(h) == [i, j] and not h.b_was and h.cool <= 0.0 and (heavy[i].has(j) or int(time * 2.0) % heroes.size() == turn)
				break
		Step.PLATES:
			var keep := range(plates.size()).filter(func(i): return held[i])
			var off := range(plates.size()).filter(func(i): return plates[i] <= 0.0 and not held[i])
			if turn < keep.size():
				off = [keep[turn]]
			if not off.is_empty():
				var i: int = off[turn % off.size()]
				if heroes.size() - keep.size() == 1:  # sola una persona: en orden, sin volver atrás
					i = off[0]
				var at := plate_at(i)
				to = Vector2(at.x, at.z)
				a = at.y > h.p.y + 0.3 and me.distance_to(to) < 3.6 and h.ground and not h.a_was
				if not h.ground:
					a = true
		Step.STORM:
			var next := Vector2(424, (turn % 5 - 2) * 1.6)
			var cover := Vector2.INF
			for q in DunesMap.SHELTERS:
				var s: Vector2 = q + Vector2(-2.6 - 0.9 * (turn / 3), (turn % 3 - 1) * 1.5)
				if q.x > c.x + (9.0 if c.x > 337.0 else 3.0) and q.x < c.x + 20.0 and (cover == Vector2.INF or s.distance_to(c) < cover.distance_to(c)):
					cover = s
			var here := sheltered(h.p) and h.p.x > 337.0
			to = me if here and (wind != "calm" or wind_t > 1.4) else (cover if cover != Vector2.INF else next)
			if c.x > 408.0 and wind == "calm":
				to = next
		Step.BOARDS: to = DunesMap.BOARDS + Vector2.from_angle(turn * 1.1) * 3.0
		Step.GUARDIAN: to = _think_boss(h, turn, me)
	if step == Step.GUARDIAN and boss_mode == "open" and h.p.distance_to(sting()) < 12.0:
		b = not h.b_was
	for q in bugs:
		if q.away <= 0.0 and q.p.distance_to(me) < 7.0 and h.cool <= 0.0 and h.carry == "" and not b:
			h.face = (q.p - me).normalized()
			b = not h.b_was
			if b:
				h.input = {"x": h.face.x * 0.3, "y": h.face.y * 0.3, "a": false, "b": true}
				return
	var d := to - me
	if not in_arena():
		h.stuck = h.stuck + 0.016 if d.length() > 1.5 and Vector2(h.v.x, h.v.z).length() < 2.0 else maxf(0.0, h.stuck - 0.008)
		if h.stuck > 0.5 and step != Step.KITES:
			d = d.rotated(1.2 if (turn + int(time / 3.0)) % 2 == 0 else -1.2)
	d = d.limit_length(1.0) if d.length() > 0.3 else Vector2.ZERO
	if step == Step.GUARDIAN and b:
		var s := sting()
		d = (Vector2(s.x, s.z) - me).normalized() * 0.3
	h.input = {"x": d.x, "y": d.y, "a": a, "b": b}

func _think_boss(h: Hero, turn: int, me: Vector2) -> Vector2:
	var to := DunesMap.ARENA + Vector2((turn - (heroes.size() - 1) * 0.5) * 3.0, 11)
	if boss_mode == "open":
		to = Vector2(sting().x, sting().z) + Vector2(sin(turn * 1.3) * 4.0, 5.5)
	elif not aim.is_empty():
		var best := INF
		for i in 4:
			var out := (mirror_at(i) - boss_at()).normalized()
			var spot := mirror_at(i) + out * 2.6
			if dull[i] <= 0.0 and spot.distance_to(me) < best and spot.distance_to(DunesMap.ARENA) < DunesMap.ARENA_R - 1.0:
				best = spot.distance_to(me)
				to = spot
		if aim.who != h:  # los demás, lejos de la línea
			var dir := Vector2.from_angle(aim.a)
			var side := (me - boss_at()).cross(dir)
			to = me + dir.orthogonal() * (4.0 if side < 0.0 else -4.0) if absf(side) < 3.0 else me
	for q in slams:
		if q[0].distance_to(me) < 3.8:
			to = me + (me - q[0] + Vector2(0.1, 0.05)).normalized() * 5.0
	return to

## Espejos que hay que dar vuelta para que la sala quede resuelta (el menor número posible).
func _solve(i: int) -> Array:
	var n: int = mirrors[i].size()
	var best := []
	for mask in range(1, 1 << n):
		var state: Array = mirrors[i].duplicate()
		var flips := []
		for j in n:
			if mask & (1 << j):
				state[j] = 1 - state[j]
				flips.append(j)
		if (best.is_empty() or flips.size() < best.size()) and trace(i, state)[1].size() == DunesMap.ROOMS[i].goals.size():
			best = flips
	return best
