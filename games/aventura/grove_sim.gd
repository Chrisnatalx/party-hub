## Reglas del capítulo 5, Bosque Gigante (sin dibujo): cargas con las hormigas, trampolines,
## gotas de rocío, alas de mariposa, el charco sobre una hoja, vuelo en libélula y la reina.
class_name GroveSim
extends AdventureBase

enum Step { ANTS, LEAVES, DEW, WINGS, POND, WAIT, RIDE, GUARDIAN, DONE }

const REACH := 2.4  # hasta dónde llega la mano
const EASE_T := 14.0  # segundos tirando en soledad de algo violeta: después cede
const TIMING := 0.28  # margen para apretar A justo al caer en un trampolín
const FLING := 21.5  # envión del balancín
const COLORS := 4
const PALE := -1
const BOAT_R := 4.3
const TAPS := 5  # sacudidas para soltarse de la seda
const FULL := 3  # la gota más grande
const STUDY := 60.0  # segundos con unas alas: después lo que está bien ya no se cambia

class Load:
	var p := Vector2.ZERO
	var v := Vector2.ZERO
	var kind := ""
	var r := 1.5
	var need := 1
	var crew: Array = []
	var grips: Array = []  # dirección desde el centro, por persona
	var ants := 2  # hormigas que todavía duermen
	var alone := 0.0
	var done := false

class Ant:
	var p := Vector2.ZERO
	var v := Vector2.ZERO
	var home := Vector2.ZERO
	var of := 0  # carga que le toca
	var slot := 0
	var awake := false
	var t := 0.0

class Bug:  # cascarudo, o pompón de la reina
	var p := Vector2.ZERO
	var home := Vector2.ZERO
	var v := Vector2.ZERO
	var away := 0.0  # patas para arriba
	var t := 0.0

class Drop:
	var p := Vector2.ZERO
	var v := Vector2.ZERO
	var size := 1
	var dry := 0.0
	var idle := 0.0
	var pushers := 0
	var id := 0
	func r() -> float: return 0.85 + 0.42 * size

var loads: Array = []
var ants: Array = []
var bugs: Array = []
var tip := PackedFloat32Array([0, 0])  # balancines: -1 = la punta izquierda abajo
var lady: Array = []  # por balancín: [punta donde está la vaquita (-1, 1), cuánto falta para que caiga o -1]
var _wait := PackedFloat32Array([0, 0])
var _pressed := {}  # última vez que apretó A en el aire
var _pad := {}  # último trampolín de cada persona, para el piloto automático
var drops: Array = []
var drunk := PackedInt32Array()  # agua que tomó cada brote
var gulp: Array = []  # brotes que toman de un solo trago
var _drip := 0.0
var _ids := 0
var sprout_t := 0.0
var moth := 0
var want: Array = []  # color de cada mancha
var have: Array = []
var painted: Array = []  # -1, 1: de qué lado está el dibujo
var both: Array = []  # manchas violetas
var _pair := {}
var _alone := {}
var moth_t := 0.0
var moth_rest := 0.0
var idle_t := 0.0  # segundos sin conseguir una campanilla o un nenúfar
var boat := GroveMap.DOCK
var boat_v := Vector2.ZERO
var lean := Vector2.ZERO  # dónde está el peso, en radios de hoja
var sailing := false
var tilt_t := 0.0  # segundos pasada de inclinación
var ripples: Array = []  # gotas que caen al charco: [punto, falta]
var wait := 0.0
var still := 0.0
var nets: Array = []  # telas en el vuelo: [distancia, Vector2, rota]

var boss_mode := "sleep"  # wake, hunt, free
var boss_t := 0.0
var boss_phase := 0
var stage_t := 0.0
var knots: Array = []  # [punto, cortado, violeta, primer corte (quién), cuándo]
var webs: Array = []  # trampolines de seda: [Vector2, vida]
var slams: Array = []
var silks: Array = []  # seda en el aire: [punto, falta]
var tied := {}  # persona -> sacudidas que le faltan
var hops := {}  # persona -> rebotes seguidos en la seda
var _next_attack := 0.0
var _next_web := 0.0
var _attacks := 0
var _healing := false

func begin(at: int = 0) -> void:
	stars = GroveMap.stars()
	fly_length = 5400.0
	_make_flight(505, Vector2(0.06, 0.60), 0.62)
	for i in rings.size():
		if i % 6 == 4 and rings[i][0] > 700.0:
			var c: Vector2 = rings[i][1]
			nets.append([rings[i][0] - 26.0, Vector2(clampf(c.x + (7.0 if c.x < 0.0 else -7.0), -13.0, 13.0), clampf(c.y, -4.0, 4.0)), false])
	boat = GroveMap.DOCK
	_gather([GroveMap.START, Vector2(97, 1), Vector2(186, 6), Vector2(273, 1), Vector2(351, 0), Vector2(430, 0), GroveMap.LANDING, GroveMap.ARENA + Vector2(0, 14), GroveMap.ARENA + Vector2(0, 14)][at])
	_enter(at)

func _gather(to: Vector2) -> void:
	for i in heroes.size():
		var h: Hero = heroes[i]
		var q := to + (Vector2.from_angle(TAU * i / heroes.size()) * 2.2 if heroes.size() > 1 else Vector2.ZERO)
		h.p = GroveMap.ground(q)
		h.v = Vector3.ZERO
		h.bubble = 0.0
		h.carry = ""
	center = GroveMap.ground(to)

func _enter(s: int) -> void:
	step = s
	step_time = 0.0
	idle_t = 0.0
	got = {}
	shots.clear()
	bugs = []
	tied.clear()
	hops.clear()
	_pair.clear()
	_alone.clear()
	for h in heroes:
		h.carry = ""
	match s:
		Step.ANTS: _wake_hill()
		Step.LEAVES:
			tip = PackedFloat32Array([0, 0])
			_wait = PackedFloat32Array([0, 0])
			lady = [[1, -1.0], [1, -1.0]]
		Step.DEW:
			drops = []
			_drip = 0.0
			drunk = PackedInt32Array()
			drunk.resize(6 if heroes.size() >= 5 else 5)
			gulp = range(drunk.size()).map(func(i): return heroes.size() > 1 and GroveMap.SPROUTS[i][1] > 1)
			sprout_t = 0.0
		Step.WINGS:
			moth = 0
			_new_moth()
		Step.POND:
			boat = GroveMap.DOCK
			boat_v = Vector2.ZERO
			lean = Vector2.ZERO
			sailing = false
			tilt_t = 0.0
			ripples = []
			wait = 0.0
		Step.WAIT:
			boat.x = maxf(boat.x, 418.0)
			wait = 0.0
			still = 0.0
		Step.RIDE:
			dist = 0.0
			for i in heroes.size():
				heroes[i].f = Vector2((i - (heroes.size() - 1) * 0.5) * 4.0, 0)
				heroes[i].fv = Vector2.ZERO
				heroes[i].hearts = HEARTS
				heroes[i].bubble = 0.0
		Step.GUARDIAN:
			_gather(GroveMap.ARENA + Vector2(0, 14))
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
func leash() -> float: return 40.0 if step == Step.POND else (27.0 if step <= Step.DEW else LEASH)

func goal() -> int:
	return [loads.size(), GroveMap.BELLS.size(), drunk.size(), GroveMap.MOTHS.size(), GroveMap.LAMPS.size(), 1, 1, 3, 1][step]

func done_count() -> int:
	match step:
		Step.WINGS: return moth
		Step.GUARDIAN: return boss_phase
	return got.size()

func wall() -> float:
	return GroveMap.GATES[step] if step <= Step.WINGS else 1e9

func buttons(h: Hero) -> Array:
	if flying():
		return ["Pirueta", "Chispa"]
	if tied.has(h):
		return ["¡Sacudirse!", "¡Sacudirse!"]
	match step:
		Step.ANTS:
			if h.carry != "":
				return ["—", "Soltar"]
			if _sleeper(h) != null:
				return ["Saltar", "Despertar"]
			if load_near(h) >= 0:
				return ["Saltar", "Agarrar"]
		Step.WINGS:
			var j := spot_near(h)
			if j >= 0:
				return ["Saltar", "Pintar de a 2" if both[j] else "Pintar"]
		Step.GUARDIAN:
			if _knot_near(h) >= 0:
				return ["Rebotar", "¡Cortar!"]
	return ["Saltar", "Magia"]

func boss_bar() -> Array:
	if step != Step.GUARDIAN or boss_mode == "wake":
		return []
	return [knots.filter(func(q): return not q[1]).size() / maxf(1.0, knots.size()), not webs.is_empty()]

func hint() -> Array:
	var violet := Color("d0a0ff")
	match step:
		Step.ANTS:
			for l in loads:
				if not l.crew.is_empty() and l.ants > 0:
					return ["¡Pesa mucho!   Despierten a sus hormigas con magia", Color("ffe27a")]
				if not l.crew.is_empty() and l.crew.size() < l.need:
					return ["Esa carga es de a dos", violet]
				if l.crew.size() > 1 and _pull(l).length() < 0.35 and l.crew.any(func(h): return absf(h.input.x) + absf(h.input.y) > 0.5):
					return ["¡Todos para el mismo lado!", Color("ffe27a")]
		Step.LEAVES:
			for i in 2:
				if not got.has(6 + i) and _standing(i, -1) + _standing(i, 1) > 0:
					return ["Que alguien caiga en la otra punta" if heroes.size() > 1 else "Quedate ahí:   ya salta la vaquita", violet]
		Step.DEW:
			if drops.any(func(d): return d.pushers == 1 and d.size > 1) and heroes.size() > 1:
				return ["Las gotas grandes ruedan mejor de a dos", violet]
			if drops.any(func(d): return d.dry > 0.2):
				return ["¡El musgo seco se toma la gota!", Color("ffb05a")]
		Step.WINGS:
			for j in _pair:
				if time - _pair[j][1] < PAIR_TIME:
					return ["¡Esa mancha es de a dos, a la vez!", violet]
		Step.POND:
			if not sailing:
				return ["Suban a la hoja", Color("9affc0")]
			if tilt_t > 0.0:
				return ["¡Se da vuelta!   Repártanse", Color("ff8a6a")]
			return ["La hoja va hacia donde está el peso", Color("9affc0")]
		Step.WAIT:
			return ["Quédense quietos: son tímidas" if still < 0.5 else "Shhh…", Color("9affc0")]
		Step.GUARDIAN:
			if not tied.is_empty():
				return ["¡Sacudan los botones!   Con magia se suelta a otra persona", Color("ffb05a")]
			for q in knots:
				if q[2] and not q[1] and time - q[4] < TWICE:
					return ["¡Falta otra persona en ese nudo!", violet]
			if boss_mode == "hunt":
				return ["Salten en su tela:   cada rebote sube más" if not webs.is_empty() else "Esquiven las gotas:   ya va a tejer", Color("ffe27a")]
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
	if step == Step.POND and sailing:
		center = Vector3(boat.x, GroveMap.WATER + 0.4, boat.y)
	_stars()
	_bugs(dt)
	_shoot(dt)
	match step:
		Step.ANTS: _ants(dt)
		Step.LEAVES: _leaves(dt)
		Step.DEW: _dew(dt)
		Step.WINGS: _wings(dt)
		Step.POND: _pond(dt)
		Step.WAIT: _landing(dt)
		Step.GUARDIAN: _guardian(dt)

# ---------------------------------------------------------------- caminar y rebotar

func floor_y(x: float, z: float, y: float) -> float:
	return _floor(x, z, y)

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
	if tied.has(h):  # envuelto en seda: sacudirse
		if jump or act:
			tied[h] -= 1
			events.append(["shake", h.p])
			if tied[h] <= 0:
				_untie(h)
		stick = Vector2.ZERO
		jump = false
		act = false
	if h.carry == "load":
		if act:
			_drop(h)
			h.cool = 0.3
		return  # se mueve con la carga
	if stick != Vector2.ZERO:
		h.face = stick.normalized()
	if jump and not h.ground:
		_pressed[h] = time
	_drive(h, stick * SPEED, 12.0 if h.ground else 6.5, dt)
	_slide(h, dt)
	h.glide = h.input.a and not h.ground and h.v.y < 0.0 and time - _pressed.get(h, -9.0) > 0.14  # un toque para rebotar no es planear
	h.v.y -= GRAVITY * dt
	_short_hop(h, GRAVITY, dt)
	if h.glide:
		h.v.y = maxf(h.v.y, -2.8)
	if _leaps(h, jump, dt):
		h.v.y = JUMP
		h.ground = false
		events.append(["jump", h.p])
	var before := h.p.y
	h.p.y += h.v.y * dt
	if h.v.y < 0.0 and _spring(h, before):
		return
	var low := _floor(h.p.x, h.p.z, before)
	if h.v.y > 0.0:
		h.p.y = maxf(h.p.y, low)
		h.ground = false
	elif h.p.y <= low or (h.ground and h.v.y <= 0.0 and h.p.y - low < 0.5):
		if not h.ground:
			events.append(["land", h.p])
			_landed(h, h.v.y)
		h.p.y = low
		h.v.y = 0.0
		h.ground = true
		h.sprung = false
		hops.erase(h)
		_pad.erase(h)
	else:
		h.ground = false
	if h.p.y < GroveMap.WATER - 0.5 and GroveMap.pool(h.p.x, h.p.z) > 0.4 and not in_arena():
		events.append(["splash", Vector3(h.p.x, GroveMap.WATER, h.p.z)])
		_bubble(h)
		return
	if act and h.cool <= 0.0:
		_act(h)

## Piso con lo que se mueve: balancines y la hoja que flota.
func _floor(x: float, z: float, y: float) -> float:
	var low := GroveMap.floor_at(x, z, y)
	if step == Step.LEAVES:
		for i in 2:
			var d: Variant = Vector2(x, z) - GroveMap.SEESAWS[i]
			if absf(d.x) < GroveMap.SEESAW_R + 1.5 and absf(d.y) < 1.5:
				var top: Variant = GroveMap.height(GroveMap.SEESAWS[i].x, GroveMap.SEESAWS[i].y) + 0.6 + 0.45 * tip[i] * d.x / GroveMap.SEESAW_R
				if top <= y + 0.7:
					low = maxf(low, top)
	elif step >= Step.POND and not in_arena() and Vector2(x, z).distance_to(boat) < BOAT_R + 0.2 and y > GroveMap.WATER - 0.4:
		low = maxf(low, GroveMap.WATER + 0.35)
	return low

## Trampolines: envía para arriba a quien cae encima. true = rebotó.
func _spring(h: Hero, before: float) -> bool:
	var power := 0.0
	var at := Vector2(h.p.x, h.p.z)
	if step == Step.LEAVES:
		for i in GroveMap.PADS.size():
			var q: Array = GroveMap.PADS[i]
			if at.distance_to(Vector2(q[0], q[1])) < q[3]:
				var top := GroveMap.pad(i).y
				if before >= top - 0.05 and h.p.y <= top:
					h.p.y = top
					power = q[4]
					_pad[h] = i
					events.append(["boing", i])
	elif step == Step.GUARDIAN:
		for q in webs:
			if at.distance_to(q[0]) < 2.4 and before >= WEB_Y - 0.05 and h.p.y <= WEB_Y:
				h.p.y = WEB_Y
				hops[h] = mini(hops.get(h, 0) + 1, 3)
				power = [0.0, 15.0, 18.5, 21.0][hops[h]]
				events.append(["web_hop", h.p, hops[h]])
	if power <= 0.0:
		return false
	var fine: bool = time - _pressed.get(h, -9.0) < TIMING
	if fine:
		power *= 1.16 if step == Step.GUARDIAN else 1.26
		_pressed[h] = -9.0
		events.append(["perfect", h.p, h.color])
	h.v.y = power
	h.ground = false
	h.sprung = true
	events.append(["bounce", h.p])
	return true

func _slide(h: Hero, dt: float) -> void:
	var q := Vector2(h.p.x + h.v.x * dt, h.p.z + h.v.z * dt)
	if in_arena():
		q = GroveMap.ARENA + (q - GroveMap.ARENA).limit_length(GroveMap.ARENA_R - 1.0)
		q = _push(q, queen_at(), 5.4)
	else:
		q.x = clampf(q.x, -18.0, minf(wall() - 1.6, 466.0))
		q.y = clampf(q.y, -GroveMap.HALF, GroveMap.HALF)
		for s in GroveMap.near(q.x):
			if not GroveMap.climbs(s) or GroveMap.top_of(s) > h.p.y + 0.55:
				q = _push(q, s[0], s[1] + (0.1 if GroveMap.climbs(s) else 0.45))
		match step:
			Step.ANTS:
				for l in loads:
					if not l.done and not l.crew.has(h) and h.p.y < GroveMap.height(l.p.x, l.p.y) + 1.6:
						q = _push(q, l.p, l.r + 0.35)
			Step.LEAVES:
				for p in GroveMap.PADS:
					if h.p.y < GroveMap.height(p[0], p[1]) + p[2] - 0.3:
						q = _push(q, Vector2(p[0], p[1]), 0.75)
			Step.DEW:
				for d in drops:
					if h.p.y < GroveMap.height(d.p.x, d.p.y) + d.r() * 1.5:
						q = _push(q, d.p, d.r() + 0.3)
			Step.POND, Step.WAIT:
				if h.ground and Vector2(h.p.x, h.p.z).distance_to(boat) < BOAT_R + 0.2 and h.p.y < GroveMap.WATER + 0.7 and GroveMap.height(q.x, q.y) < GroveMap.WATER - 0.1:
					q = boat + (q - boat).limit_length(BOAT_R - 0.35)  # el borde de la hoja hace de baranda
				elif step == Step.POND and h.ground and GroveMap.height(q.x, q.y) < GroveMap.WATER - 0.1 and q.distance_to(boat) > BOAT_R:
					q = Vector2(h.p.x, h.p.z)  # al agua se cae sólo saltando
	h.p.x = q.x
	h.p.z = q.y
	h.p.y = maxf(h.p.y, GroveMap.height(q.x, q.y))

static func _push(q: Vector2, from: Vector2, r: float) -> Vector2:
	var d := q - from
	return q if d.length_squared() >= r * r else from + (d.normalized() if d.length() > 0.001 else Vector2.RIGHT) * r

func _drop(h: Hero) -> void:
	for l in loads:
		var i: int = l.crew.find(h)
		if i >= 0:
			l.crew.remove_at(i)
			l.grips.remove_at(i)
			events.append(["drop", h.p, "load"])
	h.carry = ""
	tied.erase(h)

# ---------------------------------------------------------------- magia

func _act(h: Hero) -> void:
	match step:
		Step.ANTS:
			var a := _sleeper(h)
			if a != null:
				_rouse(a, h)
				h.cool = 0.3
				return
			var i := load_near(h)
			if i >= 0:
				var l: Load = loads[i]
				var d := Vector2(h.p.x, h.p.z) - l.p
				l.crew.append(h)
				l.grips.append(d.normalized() if d.length() > 0.1 else Vector2.RIGHT)
				h.carry = "load"
				h.carry_kind = i
				h.cool = 0.3
				h.v = Vector3.ZERO
				h.ground = true
				h.glide = false
				events.append(["grab", h.p])
				return
		Step.WINGS:
			var j := spot_near(h)
			if j >= 0:
				_paint(j, h)
				return
		Step.GUARDIAN:
			var k := _knot_near(h)
			if k >= 0:
				_cut(k, h)
				return
			for f in tied.keys():
				if f != h and f.p.distance_to(h.p) < 4.0:
					_untie(f)
					h.helped += 1
					h.cool = 0.4
					events.append(["cast", h.p + Vector3(0, 1, 0), h.color])
					return
	h.cool = 0.4
	var dir := Vector3(h.face.x, 0, h.face.y)
	var from := h.p + Vector3(0, 1.0, 0)
	var best := 13.0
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
			out.append(GroveMap.ground(b.p, 0.8))
	if step == Step.ANTS:
		for a in ants:
			if not a.awake:
				out.append(GroveMap.ground(a.p, 0.6))
	for f in tied:
		out.append(f.p + Vector3(0, 1, 0))
	return out

func _shoot(dt: float) -> void:
	for i in range(shots.size() - 1, -1, -1):
		var q: Array = shots[i]
		q[0] += q[1] * dt
		q[2] -= dt
		var hit := false
		for b in bugs:
			if b.away <= 0.0 and q[0].distance_to(GroveMap.ground(b.p, 0.8)) < 1.6:
				b.away = 9.0
				hit = true
				q[3].helped += 1
				events.append(["flip", GroveMap.ground(b.p, 0.8)])
				break
		if step == Step.ANTS and not hit:
			for a in ants:
				if not a.awake and q[0].distance_to(GroveMap.ground(a.p, 0.6)) < 1.5:
					_rouse(a, q[3])
					hit = true
					break
		elif step == Step.DEW and not hit:
			for d in drops:
				if q[0].distance_to(GroveMap.ground(d.p, d.r())) < d.r() + 0.4:
					d.v += Vector2(q[1].x, q[1].z).normalized() * 6.5 / d.size
					d.idle = 0.0
					hit = true
					events.append(["wobble", d.id, q[0]])
					break
		elif step == Step.GUARDIAN and not hit:
			for f in tied.keys():
				if f != q[3] and q[0].distance_to(f.p + Vector3(0, 1, 0)) < 1.6:
					_untie(f)
					q[3].helped += 1
					hit = true
					break
		if hit or q[2] <= 0.0:
			shots.remove_at(i)

## Cascarudos y pompones: pasean por su zona y corren a quien pasa cerca. La magia los da vuelta.
func _bugs(dt: float) -> void:
	for b in bugs:
		b.t += dt
		if b.away > 0.0:
			b.away -= dt
			b.v = Vector2.ZERO
			continue
		var to: Vector2 = b.home + Vector2(cos(b.t * 0.7), sin(b.t * 0.7)) * 4.0
		var speed := 3.0
		var best := 8.0
		for h in heroes:
			var me := Vector2(h.p.x, h.p.z)
			var d := me.distance_to(b.p)
			if h.bubble > 0.0 or h.safe > 0.0:
				continue
			if d < best and b.p.distance_to(b.home) < 12.0:
				best = d
				to = me
				speed = 4.6
			if d < 1.35 and h.p.y < GroveMap.height(b.p.x, b.p.y) + 1.2:
				hurt(h, b.p)
				if h.carry != "":
					_drop(h)
		b.v = b.v.lerp((to - b.p).limit_length(1.0) * speed, 1.0 - exp(-3.0 * dt))
		b.p += b.v * dt
		if in_arena():
			b.p = GroveMap.ARENA + (b.p - GroveMap.ARENA).limit_length(GroveMap.ARENA_R - 1.5)
			b.p = _push(b.p, queen_at(), 5.8)
		else:
			for s in GroveMap.near(b.p.x):
				b.p = _push(b.p, s[0], s[1] + 0.8)

# ---------------------------------------------------------------- 1 · las hormigas

func _wake_hill() -> void:
	loads = []
	ants = []
	var n := heroes.size()
	for i in 6 if n >= 5 else 5:
		var l := Load.new()
		l.p = GroveMap.LOADS[i][0]
		l.kind = GroveMap.LOADS[i][1]
		l.r = GroveMap.LOADS[i][2]
		if n > 1 and (i == 1 or i == 3 or (n >= 5 and i == 2)):
			l.need = 2
		loads.append(l)
		for j in 2:
			var a := Ant.new()
			var out := (l.p - GroveMap.ANTHILL).normalized().rotated(1.1 if j == 0 else -1.1)
			a.p = l.p + out * (l.r + 2.4 + j * 0.7)
			a.home = a.p
			a.of = i
			a.slot = j
			a.t = rng.randf() * TAU
			ants.append(a)
	for q in GroveMap.BEETLES:
		_bug(q)

func _sleeper(h: Hero) -> Ant:
	for a in ants:
		if not a.awake and Vector2(h.p.x, h.p.z).distance_to(a.p) < REACH and h.p.y < GroveMap.height(a.p.x, a.p.y) + 1.5:
			return a
	return null

func _rouse(a: Ant, h: Hero) -> void:
	a.awake = true
	loads[a.of].ants -= 1
	h.helped += 1
	events.append(["ant", GroveMap.ground(a.p, 0.8)])

func load_near(h: Hero) -> int:
	for i in loads.size():
		var l: Load = loads[i]
		if not l.done and not l.crew.has(h) and l.crew.size() < 4 and Vector2(h.p.x, h.p.z).distance_to(l.p) < l.r + 1.3 and h.p.y < GroveMap.height(l.p.x, l.p.y) + 1.5:
			return i
	return -1

## Hacia dónde tira la gente: si cada uno tira para su lado, no se mueve.
func _pull(l: Load) -> Vector2:
	var sum := Vector2.ZERO
	for h in l.crew:
		sum += Vector2(h.input.x, h.input.y).limit_length(1.0)
	return sum / maxf(1.0, l.crew.size())

func _ants(dt: float) -> void:
	for i in loads.size():
		var l: Load = loads[i]
		if l.done:
			continue
		var fast := 0.0
		if not l.crew.is_empty() and l.ants <= 0:
			fast = SPEED * 0.62 * minf(1.4, 1.0 + 0.16 * (l.crew.size() - 1))
			if l.crew.size() < l.need:
				fast *= 0.10
				l.alone += dt
				if l.alone > EASE_T:  # vinieron más hormigas: ya no hace falta otra persona
					l.need = 1
					events.append(["ease", GroveMap.ground(l.p, 2.0)])
		l.v = l.v.lerp(_pull(l) * fast, 1.0 - exp(-4.0 * dt))
		l.p += l.v * dt
		l.p.x = clampf(l.p.x, -14.0, wall() - 3.0)
		l.p.y = clampf(l.p.y, -GroveMap.HALF + 1.0, GroveMap.HALF - 1.0)
		for s in GroveMap.near(l.p.x):
			l.p = _push(l.p, s[0], s[1] + l.r)
		for o in loads:
			if o != l and not o.done:
				l.p = _push(l.p, o.p, o.r + l.r + 0.2)
		for j in l.crew.size():
			var h: Hero = l.crew[j]
			var at: Vector2 = l.p + l.grips[j] * (l.r + 0.55)
			h.p = GroveMap.ground(at)
			h.v = Vector3(l.v.x, 0, l.v.y)
			h.face = -l.grips[j]
			h.ground = true
		if l.p.distance_to(GroveMap.ANTHILL) < GroveMap.HOLE:
			l.done = true
			got[i] = true
			for h in l.crew.duplicate():
				h.helped += 3
				h.carry = ""
			l.crew.clear()
			l.grips.clear()
			events.append(["got", GroveMap.ground(l.p, 1.5), "load", got.size()])
	for a in ants:
		a.t += dt
		if not a.awake:
			continue
		var l: Load = loads[a.of]
		var to := GroveMap.ANTHILL + Vector2.from_angle(a.t * 0.35 + a.of * 1.1 + a.slot * 3.0) * (5.6 + 1.4 * sin(a.t * 0.5))
		if not l.done:
			to = l.p + (l.p - GroveMap.ANTHILL).normalized().rotated(0.75 if a.slot == 0 else -0.75) * (l.r + 0.9)
		a.v = a.v.lerp((to - a.p).limit_length(1.0) * (7.5 if not l.done else 3.4), 1.0 - exp(-6.0 * dt))
		a.p += a.v * dt
	if got.size() == loads.size():
		_next()

# ---------------------------------------------------------------- 2 · trampolines

## Dónde cuelga cada campanilla: si pasa mucho sin que nadie llegue, el tallo se va inclinando.
func bell_at(i: int) -> Vector3:
	var tall: float = GroveMap.BELLS[i].y
	return GroveMap.bell(i) - Vector3(0, (tall - 2.6) * smoothstep(60.0, 85.0, idle_t), 0)

func tip_at(i: int, side: int) -> Vector2:
	return GroveMap.SEESAWS[i] + Vector2(side * GroveMap.SEESAW_R, 0)

func _on_tip(h: Hero, i: int, side: int) -> bool:
	return h.bubble <= 0.0 and Vector2(h.p.x, h.p.z).distance_to(tip_at(i, side)) < 1.75 and h.p.y < GroveMap.height(h.p.x, h.p.z) + 1.8

func _standing(i: int, side: int) -> int:
	return heroes.filter(func(h): return h.ground and _on_tip(h, i, side)).size()

## Alguien (o la vaquita) cayó en una punta: sale volando quien está en la otra.
func _fling(i: int, side: int) -> void:
	tip[i] = float(side) * -1.0
	var out := 0
	for h in heroes:
		if h.ground and _on_tip(h, i, -side):
			h.v.y = FLING
			h.ground = false
			h.sprung = true
			out += 1
	events.append(["fling", GroveMap.ground(tip_at(i, side), 0.6), out])

func _landed(h: Hero, fall: float) -> void:
	if step != Step.LEAVES or fall > -4.5:
		return
	for i in 2:
		for side in [-1, 1]:
			if _on_tip(h, i, side):
				if _standing(i, -side) > 0:
					h.helped += 1
				_fling(i, side)
				return

func _leaves(dt: float) -> void:
	idle_t += dt
	for i in 2:
		var a := _standing(i, -1)
		var b := _standing(i, 1)
		if a != b:
			tip[i] = move_toward(tip[i], 1.0 if a > b else -1.0, 4.0 * dt)
		_wait[i] = _wait[i] + dt if a + b > 0 else maxf(0.0, _wait[i] - dt * 0.5)
		var l: Array = lady[i]
		if l[1] >= 0.0:  # la vaquita está en el aire
			l[1] -= dt
			if l[1] < 0.0:
				_fling(i, l[0])
		elif (heroes.size() == 1 and _wait[i] > 1.2) or _wait[i] > 9.0:  # con más gente, sólo si nadie se anima
			if (a > 0) != (b > 0):
				l[0] = 1 if a > 0 else -1
				l[1] = 0.8
				_wait[i] = 0.0 if heroes.size() == 1 else 6.0
				events.append(["lady", i])
	for i in GroveMap.BELLS.size():
		if got.has(i):
			continue
		for h in heroes:
			if h.bubble <= 0.0 and (h.p + Vector3(0, 1.0, 0)).distance_to(bell_at(i)) < (2.3 if i < 6 else 3.4):
				events.append(["got", bell_at(i), "bell", got.size() + 1])
				got[i] = true
				h.helped += 1
				idle_t = 0.0
				break
	if got.size() == GroveMap.BELLS.size():
		_next()

# ---------------------------------------------------------------- 3 · rocío

func thirst(i: int) -> int:
	return maxi(0, GroveMap.SPROUTS[i][1] - drunk[i])

func _dew(dt: float) -> void:
	sprout_t += dt
	_drip -= dt
	if _drip <= 0.0 and drops.size() < 4 + heroes.size() / 2:
		_drip = 2.2
		var s: Vector2 = GroveMap.SPRINGS[_ids % 3]
		if drops.all(func(d): return d.p.distance_to(s) > 3.4):
			var d := Drop.new()
			d.p = s
			d.id = _ids
			d.v = Vector2(rng.randf_range(-1, 1), 1.5)
			drops.append(d)
			events.append(["drip", GroveMap.ground(s, 3.0), d.id])
		_ids += 1
	for d in drops:
		var way := Vector2.ZERO
		d.pushers = 0
		for h in heroes:
			var me := Vector2(h.p.x, h.p.z)
			var stick := Vector2(h.input.x, h.input.y).limit_length(1.0)
			if h.bubble <= 0.0 and me.distance_to(d.p) < d.r() + 0.65 and stick.dot((d.p - me).normalized()) > 0.35:
				d.pushers += 1
				way += (d.p - me).normalized() * 0.55 + stick * 0.45
		if d.pushers > 0:
			d.idle = 0.0
			var heavy: float = [1.0, 0.85, 0.7][d.size - 1] if d.pushers > 1 or heroes.size() == 1 else [1.0, 0.5, 0.24][d.size - 1]
			d.v = d.v.lerp(way.normalized() * SPEED * 0.86 * heavy, 1.0 - exp(-5.0 * dt))
		else:
			d.idle += dt
			var e := 0.6
			var slope := Vector2(GroveMap.height(d.p.x + e, d.p.y) - GroveMap.height(d.p.x - e, d.p.y), GroveMap.height(d.p.x, d.p.y + e) - GroveMap.height(d.p.x, d.p.y - e)) / (2.0 * e)
			d.v = (d.v - slope * 9.0 * dt) * exp(-0.85 * dt)
		d.p += d.v * dt
		var was: Vector2 = d.p
		d.p = Vector2(clampf(d.p.x, 184.0 + d.r(), wall() - 1.5 - d.r()), clampf(d.p.y, -21.0, 20.0))
		for s in GroveMap.near(d.p.x):
			d.p = _push(d.p, s[0], s[1] + d.r())
		if was.distance_to(d.p) > 0.001:
			var nor: Vector2 = (d.p - was).normalized()
			if d.v.dot(nor) < -2.0:
				events.append(["wobble", d.id, GroveMap.ground(d.p, d.r())])
			d.v -= nor * minf(0.0, d.v.dot(nor)) * 1.5
		var over := GroveMap.DRY.any(func(q): return d.p.distance_to(q[0]) < q[1])
		d.dry = d.dry + dt if over else maxf(0.0, d.dry - dt)
		if d.dry > 1.6:
			d.dry = 0.0
			d.size -= 1
			events.append(["sip", GroveMap.ground(d.p, 0.8), d.id])
	_merge()
	for i in drunk.size():
		if thirst(i) == 0:
			continue
		for d in drops:
			if d.size > 0 and d.p.distance_to(GroveMap.SPROUTS[i][0]) < d.r() + 1.3:
				if gulp[i] and d.size < thirst(i) and sprout_t < THINK_TIME * 1.5:
					var out: Vector2 = (d.p - GroveMap.SPROUTS[i][0]).normalized()  # la escupe: quiere una más grande
					if d.v.dot(out) < 3.0:
						d.v = out * 4.5
						events.append(["small", GroveMap.ground(GroveMap.SPROUTS[i][0], 2.0), i])
					continue
				var take := mini(d.size, thirst(i))
				drunk[i] += take
				d.size -= take
				events.append(["drink", GroveMap.ground(GroveMap.SPROUTS[i][0], 1.0), i])
				for h in heroes:
					if Vector2(h.p.x, h.p.z).distance_to(d.p) < 6.0:
						h.helped += 1
				if thirst(i) == 0:
					sprout_t = 0.0
					got[i] = true
					events.append(["got", GroveMap.ground(GroveMap.SPROUTS[i][0], 2.0), "sprout", got.size()])
					break
	for i in range(drops.size() - 1, -1, -1):
		var d: Drop = drops[i]
		if d.size <= 0 or d.idle > 22.0:
			events.append(["burst_drop", GroveMap.ground(d.p, 0.8)])
			drops.remove_at(i)
	if got.size() == drunk.size():
		_next()

func _merge() -> void:
	for i in drops.size():
		for j in range(i + 1, drops.size()):
			var a: Drop = drops[i]
			var b: Drop = drops[j]
			if a.size <= 0 or b.size <= 0:
				continue
			var gap: float = a.r() + b.r() - a.p.distance_to(b.p)
			if gap <= 0.0:
				continue
			if a.size + b.size <= FULL:
				a.p = (a.p * a.size + b.p * b.size) / (a.size + b.size)
				a.v = (a.v * a.size + b.v * b.size) / (a.size + b.size)
				a.size += b.size
				a.idle = 0.0
				b.size = 0
				events.append(["merge", a.id, GroveMap.ground(a.p, a.r())])
			else:
				var out := (a.p - b.p).normalized() * gap * 0.5
				a.p += out
				b.p -= out

# ---------------------------------------------------------------- 4 · alas de mariposa

func _new_moth() -> void:
	moth_t = 0.0
	moth_rest = 1.2
	_pair.clear()
	_alone.clear()
	if moth >= GroveMap.MOTHS.size():
		return
	var n := heroes.size()
	var many: int = 3 + moth if n < 5 else GroveMap.SPOTS[moth].size()
	many = mini(many, GroveMap.SPOTS[moth].size())
	want = []
	have = []
	painted = []
	both = []
	for j in many:
		var c := rng.randi() % (3 if moth < 2 else COLORS)
		if j == many - 1 and want.all(func(q): return q == want[0]) and want[0] == c:
			c = (c + 1) % 3  # que no salgan todas iguales
		want.append(c)
		have.append(PALE)
		painted.append(-1 if moth == 0 or rng.randf() < 0.5 else 1)
		both.append(false)
	if moth > 0 and painted.count(painted[0]) == many:
		painted[0] = -painted[0]
	for j in (0 if n < 2 or moth == 0 else moth + (1 if n >= 5 else 0)):
		both[(j * 2 + 1) % many] = true

## Lado que hay que pintar de cada mancha.
func blank(j: int) -> Vector2:
	return GroveMap.spot(moth, j, -painted[j])

## En la última vuelta el dibujo sólo se ve cuando se prenden las luciérnagas.
func shown() -> bool:
	return moth < 2 or fmod(moth_t, 6.0) < 3.6 or moth_t > STUDY

func spot_near(h: Hero) -> int:
	if step != Step.WINGS or moth >= GroveMap.MOTHS.size() or moth_rest > 0.0:
		return -1
	var best := 1.9
	var out := -1
	for j in have.size():
		var d := Vector2(h.p.x, h.p.z).distance_to(blank(j))
		if d < best and not (moth_t > STUDY and have[j] == want[j]):
			best = d
			out = j
	return out

func _paint(j: int, h: Hero) -> void:
	h.cool = 0.3
	if both[j]:
		var first: Array = _pair.get(j, [null, -9.0])
		if first[0] == null or first[0] == h or time - first[1] > PAIR_TIME:
			_pair[j] = [h, time]
			_alone[j] = _alone.get(j, 0) + 1
			if _alone[j] < 6:
				events.append(["half", j])
				return
			both[j] = false  # insistió en soledad: alcanza con una persona
		else:
			first[0].helped += 1
			first[0].cool = 0.8
			h.cool = 0.8
		_pair.erase(j)
	have[j] = (have[j] + 1) % (3 if moth < 2 else COLORS)
	events.append(["paint", j, have[j]])

func _wings(dt: float) -> void:
	moth_rest = maxf(0.0, moth_rest - dt)
	if moth_rest > 0.0:
		return
	moth_t += dt
	if have == want:
		for h in heroes:
			h.helped += 2
		moth += 1
		events.append(["got", GroveMap.ground(GroveMap.MOTHS[moth - 1], 1.5), "moth", moth])
		if moth == GroveMap.MOTHS.size():
			_next()
		else:
			_new_moth()

# ---------------------------------------------------------------- 5 · el charco

func aboard(h: Hero) -> bool:
	return h.bubble <= 0.0 and Vector2(h.p.x, h.p.z).distance_to(boat) < BOAT_R + 0.2 and h.p.y < GroveMap.WATER + 4.0

## Cuánto se puede cargar un borde: con más gente, menos. Una sola persona nunca la vuelca.
func limit() -> float:
	return 9.0 if heroes.size() == 1 else lerpf(0.80, 0.64, clampf((heroes.size() - 2) / 6.0, 0.0, 1.0))

func _pond(dt: float) -> void:
	var here := heroes.filter(func(h): return h.bubble <= 0.0)
	var on := heroes.filter(aboard)
	if not sailing:
		if not on.is_empty():
			wait += dt
		if not here.is_empty() and step_time > 1.0 and (on.size() == here.size() or wait > 14.0):
			sailing = true
			for h in heroes:
				if h.bubble <= 0.0 and not aboard(h):
					_bubble(h)
			events.append(["sail"])
		return
	var sum := Vector2.ZERO
	var m := 0
	for h in on:
		sum += (Vector2(h.p.x, h.p.z) - boat) / BOAT_R
		m += 1
	var to := sum / m if m > 0 else Vector2.ZERO
	lean = lean.lerp(to, 1.0 - exp(-5.0 * dt))
	boat_v += lean * 7.6 * dt
	idle_t += dt
	if idle_t > 45.0:  # una brisa la va llevando
		boat_v += (course() - boat_v).limit_length(1.0) * 2.6 * dt
	boat_v *= exp(-0.95 * dt)
	var was := boat
	boat += boat_v * dt
	var edge := Rect2(GroveMap.DOCK.x - 0.5, -15.0, 421.5 - GroveMap.DOCK.x, 30.0)
	var hit := Vector2.ZERO
	for q in GroveMap.REEDS:
		var r: float = q[1] + BOAT_R
		if boat.distance_to(q[0]) < r:
			hit = (boat - q[0]).normalized()
			boat = q[0] + hit * r
	if not edge.has_point(boat):
		var c := boat.clamp(edge.position, edge.end)
		hit = (c - boat).normalized()
		boat = c
	if hit != Vector2.ZERO and boat_v.dot(hit) < 0.0:
		if boat_v.dot(hit) < -2.6:
			events.append(["bonk", Vector3(boat.x, GroveMap.WATER, boat.y) - Vector3(hit.x, 0, hit.y) * BOAT_R])
			for h in on:
				h.v += Vector3(hit.x, 0, hit.y) * 3.0
		boat_v -= hit * boat_v.dot(hit) * 1.6
	for h in on:  # la hoja lleva a quien está arriba
		h.p.x += boat.x - was.x
		h.p.z += boat.y - was.y
	if m > 1 and lean.length() > limit():
		tilt_t += dt
		if tilt_t > 1.7:
			tilt_t = 0.0
			lean = Vector2.ZERO
			events.append(["splash", Vector3(boat.x, GroveMap.WATER, boat.y)])
			for h in on:
				h.hits += 1
				_bubble(h)
	else:
		tilt_t = maxf(0.0, tilt_t - 2.0 * dt)
	_rain(dt, on)
	for i in GroveMap.LAMPS.size():
		if not got.has(i) and boat.distance_to(GroveMap.LAMPS[i]) < BOAT_R + 1.0:
			got[i] = true
			idle_t = 0.0
			for h in on:
				h.helped += 1
			events.append(["got", Vector3(GroveMap.LAMPS[i].x, GroveMap.WATER + 1.0, GroveMap.LAMPS[i].y), "lamp", got.size()])
	if got.size() == GroveMap.LAMPS.size() and boat.x > 419.0:
		events.append(["ashore"])
		_next()

## Hacia dónde conviene ir: el próximo nenúfar, dando la vuelta a los juncos.
func course() -> Vector2:
	var left := range(GroveMap.LAMPS.size()).filter(func(i): return not got.has(i))
	var to: Vector2 = GroveMap.LAMPS[left[0]] if not left.is_empty() else Vector2(423, 0)
	var way := (to - boat).limit_length(4.0)
	for q in GroveMap.REEDS:
		var d: Vector2 = q[0] - boat
		var near: float = d.length() - q[1] - BOAT_R
		if near < 3.5 and d.dot(way) > 0.0:
			var side := signf(d.cross(way)) if absf(d.cross(way)) > 0.1 else 1.0
			way = d.orthogonal().normalized() * -side * 3.4 + way * 0.25 - d.normalized() * maxf(0.0, 0.8 - near)
	return way

## Gotas que caen de las hojas de arriba: hacen olas que corren la hoja.
func _rain(dt: float, on: Array) -> void:
	if ripples.size() < 1 + heroes.size() / 3 and rng.randf() < dt * 0.45:
		var at := boat + boat_v * 1.6 + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(3.0, 7.0)
		ripples.append([at, 1.7])
		events.append(["warn_drop", at, 1.7])
	for i in range(ripples.size() - 1, -1, -1):
		ripples[i][1] -= dt
		if ripples[i][1] > 0.0:
			continue
		var at: Vector2 = ripples[i][0]
		var d := boat - at
		if d.length() < 11.0:
			boat_v += d.normalized() * 4.2 * (1.0 - d.length() / 11.0)
		for h in on:
			if Vector2(h.p.x, h.p.z).distance_to(at) < 1.8:
				hurt(h, at)
		events.append(["plop", Vector3(at.x, GroveMap.WATER, at.y)])
		ripples.remove_at(i)

# ---------------------------------------------------------------- 6 · las libélulas

func _landing(dt: float) -> void:
	var was := boat  # la hoja termina de arrimarse a la orilla
	boat = boat.move_toward(Vector2(422.6, boat.y), 3.5 * dt)
	for h in heroes:
		if h.ground and aboard(h) and h.p.y < GroveMap.WATER + 0.7:
			h.p.x += boat.x - was.x
	var here := heroes.filter(func(h): return h.bubble <= 0.0)
	var on := here.filter(func(h): return Vector2(h.p.x, h.p.z).distance_to(GroveMap.LANDING) < 7.0)
	if not on.is_empty():
		wait += dt
	var calm := on.all(func(h): return h.ground and Vector2(h.v.x, h.v.z).length() < 1.0)
	still = still + dt if calm and not on.is_empty() and on.size() == here.size() else maxf(0.0, still - 2.0 * dt)
	if not here.is_empty() and step_time > 2.5 and (still > 2.2 or wait > 13.0):
		_next()

# ---------------------------------------------------------------- 7 · el vuelo

const NET_R := 4.4

func _ride(dt: float) -> void:
	for q in nets:
		if not q[2]:
			for s in shots:
				if absf(q[0] - s[0].z) < 3.0 and Vector2(s[0].x, s[0].y).distance_to(q[1]) < NET_R:
					q[2] = true
					s[2] = 0.0
					s[3].helped += 1
					events.append(["rip", q[1], q[0]])
					break
			if not q[2] and absf(q[0] - dist) < 1.2:
				for h in heroes:
					if h.f.distance_to(q[1]) < NET_R - 0.6 and h.safe <= 0.0:
						_bump(h, signf(h.f.x - q[1].x))  # la pirueta la atraviesa
						q[2] = true
						events.append(["rip", q[1], q[0]])
	_fly(dt)

func _think_fly(h: Hero) -> void:
	super._think_fly(h)
	for q in nets:
		if not q[2] and q[0] > dist + 6.0 and q[0] - dist < 70.0 and h.f.distance_to(q[1]) < NET_R:
			h.input.b = true

# ---------------------------------------------------------------- 8 · la reina tejedora

const TWICE := 5.0  # margen para el segundo corte de un nudo violeta
const CUT := 3.5
const WEB_Y := 0.7
const WEB_LIFE := 15.0

func queen_at() -> Vector2:
	return GroveMap.ARENA + Vector2(2.2 * sin(time * 0.4), -11.0)

func knot_at(i: int) -> Vector3:
	return knots[i][0] - Vector3(0, 3.4 * smoothstep(70.0, 80.0, stage_t), 0)  # si no salen, bajan

func _boss_enter(m: String) -> void:
	boss_mode = m
	boss_t = 0.0
	events.append(["boss", m])
	match m:
		"wake":
			slams = []
			silks = []
			webs = []
			_tie_knots()
		"hunt":
			_next_attack = 1.8
			_next_web = 1.0
		"free":
			slams = []
			silks = []
			for h in tied.keys():
				_untie(h)

func _tie_knots() -> void:
	stage_t = 0.0
	knots = []
	var n := heroes.size()
	var many := 2 + boss_phase + (1 if n >= 5 else 0)
	for i in many:
		knots.append([GroveMap.knot(boss_phase, i), false, n > 1 and i < (1 if n < 5 else 2), null, -99.0])

func _knot_near(h: Hero) -> int:
	var best := CUT
	var out := -1
	for i in knots.size():
		var d := knot_at(i).distance_to(h.p + Vector3(0, 1.0, 0))
		if not knots[i][1] and d < best:
			best = d
			out = i
	return out

func _cut(i: int, h: Hero) -> void:
	var q: Array = knots[i]
	h.cool = 0.35
	if q[2] and stage_t < 75.0:
		if q[3] == null or q[3] == h or time - q[4] > TWICE:
			_alone[i] = _alone.get(i, 0) + 1
			if _alone[i] < 3:
				q[3] = h
				q[4] = time
				events.append(["snag", knot_at(i)])
				return
		else:
			q[3].helped += 1
	q[1] = true
	h.helped += 2
	events.append(["cut", knot_at(i), knots.filter(func(k): return not k[1]).size()])

func _untie(h: Hero) -> void:
	tied.erase(h)
	h.safe = maxf(h.safe, 1.0)
	events.append(["untie", h.p + Vector3(0, 1, 0)])

func _guardian(dt: float) -> void:
	boss_t += dt
	stage_t += dt
	var hurry := 1.0 - 0.12 * boss_phase
	for i in range(webs.size() - 1, -1, -1):
		webs[i][1] -= dt
		if webs[i][1] <= 0.0:
			webs.remove_at(i)
	match boss_mode:
		"wake":
			if boss_t > 4.0:
				_boss_enter("hunt")
		"hunt":
			if knots.all(func(q): return q[1]):
				boss_phase += 1
				events.append(["got", Vector3(queen_at().x, 6.0, queen_at().y), "heart", boss_phase])
				if boss_phase >= 3:
					slams.clear()
					bugs.clear()
					webs.clear()
					silks.clear()
					tied.clear()
					_next()
					return
				_boss_enter("free")
			else:
				_attack(dt, hurry)
		"free":
			if boss_t > 3.2:
				_alone.clear()
				_tie_knots()
				_boss_enter("hunt")
				if boss_phase == 2:
					for i in 2 + heroes.size() / 4:
						_bug(GroveMap.ARENA + Vector2.from_angle(0.5 + i * 1.1) * 16.0)
	for i in range(slams.size() - 1, -1, -1):
		slams[i][1] -= dt
		if slams[i][1] <= 0.0:
			for h in heroes:
				if h.bubble <= 0.0 and Vector2(h.p.x, h.p.z).distance_to(slams[i][0]) < 2.7 and h.p.y < 2.2:
					hurt(h, slams[i][0])
			events.append(["slam", slams[i][0]])
			slams.remove_at(i)
	for i in range(silks.size() - 1, -1, -1):
		silks[i][1] -= dt
		if silks[i][1] <= 0.0:
			for h in heroes:
				if h.bubble <= 0.0 and h.safe <= 0.0 and Vector2(h.p.x, h.p.z).distance_to(silks[i][0]) < 2.2 and h.p.y < 2.0 and not tied.has(h):
					tied[h] = TAPS
					h.hits += 1
					events.append(["tied", h.p])
			events.append(["silk", silks[i][0]])
			silks.remove_at(i)
	if heroes.all(func(h): return h.bubble > 0.0):  # sin nadie enfrente, un nudo se vuelve a atar
		if not _healing:
			_healing = true
			for q in knots:
				if q[1]:
					q[1] = false
					q[3] = null
					events.append(["boss_heal"])
					break
	else:
		_healing = false

func _attack(dt: float, hurry: float) -> void:
	_next_web -= dt
	if _next_web <= 0.0:
		_next_web = 4.6
		if webs.size() < 2 + boss_phase / 2 + heroes.size() / 3:
			_weave()
	_next_attack -= dt
	if _next_attack > 0.0:
		return
	_attacks += 1
	_next_attack = 3.3 * hurry
	if boss_phase > 0 and _attacks % 2 == 0:
		for i in 1 + heroes.size() / 4:
			var who := heroes.filter(func(h): return h.bubble <= 0.0 and not tied.has(h) and h.p.y < 2.0)
			if not who.is_empty():
				var h: Hero = who[rng.randi() % who.size()]
				var at := Vector2(h.p.x, h.p.z) + Vector2(h.v.x, h.v.z) * 0.35
				silks.append([at, 1.5])
				events.append(["warn_silk", at, 1.5])
		return
	for i in 2 + boss_phase + heroes.size() / 3:
		var h: Hero = heroes[rng.randi() % heroes.size()]
		var at := Vector2(h.p.x, h.p.z) + (Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(3.5, 8.0) if i > 0 else Vector2.ZERO)
		at = GroveMap.ARENA + (at - GroveMap.ARENA).limit_length(GroveMap.ARENA_R - 2.0)
		slams.append([at, 1.5 + 0.25 * i])
		events.append(["warn_slam", at, 1.5 + 0.25 * i])

## Teje un trampolín cerca de algún nudo: nunca falta por dónde subir.
func _weave() -> void:
	var left := range(knots.size()).filter(func(i): return not knots[i][1])
	left.sort_custom(func(a, b): return _cover(a) < _cover(b))
	var k: Vector3 = knots[left[0]][0]
	var at := Vector2(k.x, k.z)
	at += (GroveMap.ARENA + Vector2(0, 4) - at).limit_length(1.4)
	at = _push(at, queen_at(), 8.6)
	webs.append([at, WEB_LIFE])
	events.append(["weave", at])

func _cover(i: int) -> int:
	var k: Vector3 = knots[i][0]
	return webs.filter(func(q): return q[0].distance_to(Vector2(k.x, k.z)) < 4.0).size()

# ---------------------------------------------------------------- flecha y piloto automático

func target(from: Vector3) -> Vector3:
	match step:
		Step.ANTS:
			if loads.any(func(l): return not l.crew.is_empty() and l.ants <= 0):
				return GroveMap.ground(GroveMap.ANTHILL, 1.0)
			var sleep := []
			for a in ants:
				if not a.awake:
					sleep.append(GroveMap.ground(a.p, 0.6))
			return ReefSim._closest(from, sleep if not sleep.is_empty() else loads.filter(func(l): return not l.done).map(func(l): return GroveMap.ground(l.p, 1.0)))
		Step.LEAVES:
			return ReefSim._closest(from, range(GroveMap.BELLS.size()).filter(func(i): return not got.has(i)).map(func(i): return bell_at(i)))
		Step.DEW:
			return ReefSim._closest(from, range(drunk.size()).filter(func(i): return thirst(i) > 0).map(func(i): return GroveMap.ground(GroveMap.SPROUTS[i][0], 1.5)))
		Step.WINGS:
			if moth < GroveMap.MOTHS.size():
				if moth_t > THINK_TIME:
					for j in have.size():
						if have[j] != want[j]:
							return GroveMap.ground(blank(j), 0.5)
				return GroveMap.ground(GroveMap.MOTHS[moth], 1.0)
		Step.POND:
			if not sailing:
				return Vector3(boat.x, GroveMap.WATER + 1.0, boat.y)
			var left := range(GroveMap.LAMPS.size()).filter(func(i): return not got.has(i)).map(func(i): return Vector3(GroveMap.LAMPS[i].x, GroveMap.WATER + 1.0, GroveMap.LAMPS[i].y))
			return ReefSim._closest(from, left) if not left.is_empty() else GroveMap.ground(Vector2(427, 0), 1.0)
		Step.WAIT: return GroveMap.ground(GroveMap.LANDING, 1.0)
	return Vector3.INF

## Trampolines que llevan hasta cada campanilla.
const ROUTES := [[0], [1, 2], [3, 4], [5, 6, 7], [8, 9], [10, 11]]

func _think(h: Hero) -> void:
	var turn := heroes.find(h)
	var me := Vector2(h.p.x, h.p.z)
	var c := Vector2(center.x, center.z)
	var to := c + Vector2.from_angle(turn * 1.3) * 2.5
	var a := false
	var b := false
	if tied.has(h):
		h.input = {"x": 0.0, "y": 0.0, "a": not h.a_was and int(time * 8.0) % 2 == 0, "b": false}
		return
	match step:
		Step.ANTS:
			if h.carry != "":
				var l: Load = loads[h.carry_kind]
				var d := (GroveMap.ANTHILL - l.p).normalized()
				h.stuck = h.stuck + 0.016 if l.v.length() < 0.8 and l.crew.size() >= l.need else maxf(0.0, h.stuck - 0.01)
				if h.stuck > 0.8:
					d = d.rotated(1.3 if int(time / 2.5) % 2 == 0 else -1.3)
				h.input = {"x": d.x, "y": d.y, "a": false, "b": l.ants > 0 and not h.b_was}
				return
			var left := loads.filter(func(l): return not l.done)
			# las primeras pesan un poco menos: con dos a la misma distancia, los grupos se las cambiaban sin parar
			left.sort_custom(func(p, q): return p.p.distance_to(c) + 2.5 * loads.find(p) < q.p.distance_to(c) + 2.5 * loads.find(q))
			if not left.is_empty():
				var pick: Load = left[(turn / 2) % mini(2, left.size())]
				to = pick.p
				for q in ants:
					if not q.awake and loads[q.of] == pick:
						to = q.p
				b = not h.b_was and (_sleeper(h) != null or (pick.ants <= 0 and load_near(h) == loads.find(pick)))
		Step.LEAVES:
			var left := range(6).filter(func(i): return not got.has(i))
			if not left.is_empty():
				var i: int = left[turn % mini(2, left.size())]
				var way: Array = ROUTES[i]
				var k: int = way.find(_pad.get(h, -1))
				if k < 0:
					var p: Array = GroveMap.PADS[way[0]]
					to = Vector2(p[0], p[1])
					a = h.ground and me.distance_to(to) < 2.9 and me.distance_to(to) > 1.0 and not h.a_was
				else:
					var goal_ := bell_at(i) if k == way.size() - 1 else GroveMap.pad(way[k + 1])
					to = Vector2(goal_.x, goal_.z)
					a = h.v.y < 0.0 and h.p.y > goal_.y and me.distance_to(to) > 1.5
			else:
				var i := 0 if not got.has(6) else 1
				if not h.ground and h.sprung:
					to = GroveMap.SEESAWS[i]
				else:
					var waits := turn == (int(time / 20.0) % heroes.size())
					to = tip_at(i, -1 if waits else 1)
					if not waits and h.ground and _standing(i, -1) > 0:
						a = me.distance_to(to) < 3.4 and int(time * 1.2 + turn) % 2 == 0 and not h.a_was
		Step.DEW: to = _think_dew(turn, me)
		Step.WINGS:
			if moth < GroveMap.MOTHS.size():
				var wrong := range(have.size()).filter(func(j): return have[j] != want[j])
				wrong.sort_custom(func(p, q): return int(both[p]) > int(both[q]) if both[p] != both[q] else p < q)
				if not wrong.is_empty():
					var j: int = wrong[0] if both[wrong[0]] else wrong[turn % wrong.size()]
					to = blank(j) + Vector2.from_angle(turn * 2.0) * (0.9 if both[j] else 0.3)
					b = spot_near(h) == j and h.cool <= 0.0 and not h.b_was and (both[j] or turn < wrong.size()) and moth_t > 2.5 + turn * 0.1
		Step.POND:
			to = boat + Vector2.from_angle(turn * 1.3) * 1.0
			if sailing:
				var way := course()
				var push := ((way - boat_v) * 0.35 / BOAT_R * 2.0).limit_length(0.55)
				to = boat + push * BOAT_R + Vector2.from_angle(TAU * turn / heroes.size()) * (0.8 if heroes.size() > 1 else 0.0)
			elif h.p.x < 357.5:
				to.y = clampf(to.y, -2.0, 2.0)
		Step.WAIT: to = GroveMap.LANDING + Vector2.from_angle(turn * 0.9) * (2.0 + 0.3 * turn)
		Step.GUARDIAN:
			var r := _think_queen(h, turn, me)
			to = r[0]
			a = r[1]
			b = r[2]
	for q in bugs:
		if q.away <= 0.0 and q.p.distance_to(me) < 7.0 and h.cool <= 0.0 and h.carry == "" and not b and h.ground:
			h.face = (q.p - me).normalized()
			b = not h.b_was
			if b:
				h.input = {"x": h.face.x * 0.3, "y": h.face.y * 0.3, "a": false, "b": true}
				return
	var d := to - me
	if not in_arena() and step != Step.POND:
		h.stuck = h.stuck + 0.016 if d.length() > 1.5 and Vector2(h.v.x, h.v.z).length() < 2.0 else maxf(0.0, h.stuck - 0.008)
		if h.stuck > 0.5 and h.ground and step != Step.DEW:
			d = d.rotated(1.2 if (turn + int(time / 3.0)) % 2 == 0 else -1.2)
	d = d.limit_length(1.0) if d.length() > 0.25 else Vector2.ZERO
	h.input = {"x": d.x, "y": d.y, "a": a, "b": b}

## Empujar una gota hasta un brote (o hasta otra gota, si el brote quiere una grande).
func _think_dew(turn: int, me: Vector2) -> Vector2:
	var dry := range(drunk.size()).filter(func(i): return thirst(i) > 0)
	if dry.is_empty() or drops.is_empty():
		return me
	var i: int = dry[(turn / 2) % dry.size()]
	var to: Vector2 = GroveMap.SPROUTS[i][0]
	var order := drops.filter(func(d): return d.size > 0)
	order.sort_custom(func(p, q): return p.p.distance_to(to) - p.size * 6.0 < q.p.distance_to(to) - q.size * 6.0)
	var d: Drop = order[0]
	if gulp[i] and d.size < thirst(i):
		if order.size() < 2:
			return d.p + (d.p - to).normalized() * (d.r() + 1.2)
		var other: Drop = null
		for q in order.slice(1):
			if q.size + d.size <= FULL and (other == null or q.p.distance_to(d.p) < other.p.distance_to(d.p)):
				other = q
		if other == null:
			return me
		to = d.p
		d = other
	elif not gulp[i] and d.size > thirst(i):
		for q in order:
			if q.size <= thirst(i):
				d = q
				break
	elif turn % 2 == 1 and not gulp[i] and order.size() > 1:
		d = order[1]
	var way := (to - d.p).normalized()
	for q in GroveMap.DRY:  # rodea el musgo seco
		var off: Vector2 = q[0] - d.p
		if off.length() < q[1] + 4.0 and off.dot(way) > 0.0 and absf(off.cross(way)) < q[1] + 1.0:
			way = way.rotated(0.9 * (1.0 if off.cross(way) > 0.0 else -1.0))
	var behind := d.p - way * (d.r() + 0.4) + way.orthogonal() * (0.5 if turn % 2 == 0 else -0.5) * (1.0 if heroes.size() > 1 else 0.0)
	var side := (me - d.p).normalized()
	if side.dot(way) > -0.55 and me.distance_to(d.p) < d.r() + 4.0:  # da la vuelta sin empujar
		var spin := 1.0 if way.cross(side) > 0.0 else -1.0
		return d.p + side.rotated(0.7 * spin) * (d.r() + 1.3)
	return behind if me.distance_to(behind) > 0.6 else me + way * 2.0

func _think_queen(h: Hero, turn: int, me: Vector2) -> Array:
	var to := GroveMap.ARENA + Vector2((turn - (heroes.size() - 1) * 0.5) * 3.0, 11)
	var a := false
	var left := range(knots.size()).filter(func(i): return not knots[i][1])
	left.sort_custom(func(p, q): return int(knots[p][2]) > int(knots[q][2]) if knots[p][2] != knots[q][2] else p < q)
	if boss_mode == "hunt" and not left.is_empty():
		var best := INF
		for q in webs:
			for i in left:
				var k := knot_at(i)
				var far: float = q[0].distance_to(Vector2(k.x, k.z))
				if far < 4.6:
					var cost: float = q[0].distance_to(me) + (0.0 if knots[i][2] or heroes.size() == 1 else 4.0 * (turn % 2))
					if cost < best:
						best = cost
						to = q[0]
						if hops.get(h, 0) > 1:
							to = q[0].lerp(Vector2(k.x, k.z), 0.5) if h.v.y > 0.0 else q[0]
						a = (h.ground and me.distance_to(q[0]) < 3.2 and me.distance_to(q[0]) > 0.4 and not h.a_was)
	if h.ground:
		for q in slams:
			if q[0].distance_to(me) < 3.8:
				to = me + (me - q[0] + Vector2(0.1, 0.05)).normalized() * 5.0
		for q in silks:
			if q[0].distance_to(me) < 3.2 and turn % 3 != 0:
				to = me + (me - q[0] + Vector2(0.1, 0.05)).normalized() * 5.0
	var b: bool = _knot_near(h) >= 0 and not h.b_was and h.cool <= 0.0
	if b:
		var q: Array = knots[_knot_near(h)]
		b = not q[2] or q[3] != h or time - q[4] > 1.2
	return [to, a, b]
