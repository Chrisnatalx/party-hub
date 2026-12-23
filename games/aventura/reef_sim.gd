## Reglas del capítulo 2, Arrecife de Luna (sin dibujo): se nada en tres dimensiones. A sube,
## soltarla deja bajar despacio y B tira magia. Nadie pierde del todo: ver AdventureBase.
class_name ReefSim
extends AdventureBase

enum Step { CORALS, FISH, WHEELS, CLAMS, LAMP, MANTA, FLIGHT, GUARDIAN, DONE }

const SWIM := 7.4
const RISE := 5.6
const SINK := -2.3
const FOLLOW := 3  # pececitos que puede llevar cada persona
const TURNS := 2.0  # vueltas para abrir cada rueda
const LAMP_LIGHT := 8.5  # radio de luz de la medusa farol
const LAMP_SPEED := 2.5
const DARK_TIME := 3.5  # segundos que se aguanta en lo oscuro
const HIDDEN := 6  # luces escondidas en las almejas
const EYES := 7
const ALONE := 25.0  # segundos empujando sin ayuda: después la rueda hermana cede
const CLAM_TRIES := 4
## La luz duerme siempre en conchas de un mismo color; lo dice un acertijo.
const SHELL_CLUES := [
	["Del color de una mandarina duerme la luz", "La luz duerme en conchas color zanahoria"],
	["Del color de un flamenco duerme la luz", "La luz duerme en conchas color chicle"],
	["Del color de una rana duerme la luz", "La luz duerme en conchas color pasto"],
]
const SHELL_NAMES := ["mandarina", "flamenco", "rana"]
const BUDS := 6
const REACH := 36.0  # largo del tentáculo que barre

class Eel:
	var home := Vector3.ZERO
	var p := Vector3.ZERO
	var v := Vector3.ZERO
	var away := 0.0  # > 0: envuelta en una burbuja
	var t := 0.0

var eels: Array = []
var fish: Array = []  # [pos, quién la lleva o null, en casa]
var turns := PackedFloat32Array([0, 0, 0])  # vueltas de cada rueda
var spin := PackedFloat32Array([0, 0, 0])  # velocidad, para dibujarla
var sisters: Array = []  # ruedas que sólo giran si giran a la vez
var alone_t := 0.0
var waiting := false  # alguien empuja una rueda hermana y falta la otra
var _pushed := {}  # rueda -> última vez que la empujaron
var clams: Array = []  # [qué guarda ("light", "star", "puff"), abierta, pos de la luz, color, de a dos, [quién, cuándo], intentos]
var clue := ""
var shell := 0  # color de las conchas con luz
var lamp := 0.0  # metros recorridos por la medusa farol
var lamp_on := false  # hay alguien cerca: avanza
var dark := {}  # Hero -> segundos a oscuras
var manta_wait := 0.0
# guardián
var boss_mode := "sleep"  # wake, guard (brotes tapan el corazón), open
var boss_t := 0.0
var boss_phase := 0
var boss_hp := 0.0
var boss_max := 1.0
var buds: Array = []  # [pos, vivo, golpes que faltan]
var sweep: Array = []  # [tiempo, sentido, alto (true = arriba)]; negativo = avisa
var ink: Array = []  # [punto, falta]
var _next_attack := 0.0
var _attacks := 0

func begin(at: int = 0) -> void:
	stars = ReefMap.stars()
	for q in ReefMap.EELS:
		var e := Eel.new()
		e.home = ReefMap.at(q)
		e.p = e.home
		e.t = rng.randf() * TAU
		eels.append(e)
	_make_flight(202, Vector2(0.36, 0.70), 0.62)
	_gather([ReefMap.START, Vector2(94, 0), Vector2(180, 0), Vector2(251, 0), Vector2(314, 0), Vector2(436, 0), ReefMap.MANTA, ReefMap.ARENA + Vector2(0, 10), ReefMap.ARENA + Vector2(0, 10)][at])
	_enter(at)

func _gather(to: Vector2) -> void:
	for i in heroes.size():
		var h: Hero = heroes[i]
		var q := to + (Vector2.from_angle(TAU * i / heroes.size()) * 2.2 if heroes.size() > 1 else Vector2.ZERO)
		h.p = ReefMap.ground(q, 1.0)
		h.v = Vector3.ZERO
		h.bubble = 0.0
		h.carry = ""
	center = ReefMap.ground(to, 1.0)

func _enter(s: int) -> void:
	step = s
	step_time = 0.0
	got = {}
	shots.clear()
	match s:
		Step.FISH:
			fish = []
			for q in ReefMap.FISH:
				fish.append([ReefMap.at(q), null, false])
		Step.WHEELS:
			turns = PackedFloat32Array([0, 0, 0])
			spin = PackedFloat32Array([0, 0, 0])
			sisters = [] if heroes.size() < 2 else ([1, 2] if heroes.size() < 6 else [0, 1, 2])
			alone_t = 0.0
			_pushed = {}
		Step.CLAMS:
			shell = rng.randi() % 3
			var others := range(3).filter(func(q): return q != shell)
			clue = SHELL_CLUES[shell][rng.randi() % 2] if rng.randf() < 0.6 else "Ni %s ni %s: ahí duerme la luz" % [SHELL_NAMES[others[0]], SHELL_NAMES[others[1]]]
			var big := 0 if heroes.size() < 2 else (2 if heroes.size() < 5 else 4)
			clams = []
			for i in ReefMap.CLAMS.size():
				clams.append(["light" if i < HIDDEN else ("star" if i < HIDDEN + 4 else "puff"), false, Vector3.INF, shell if i < HIDDEN else others[i % 2], i < big or (big > 0 and (i == HIDDEN or i == HIDDEN + 5)), [], 0])
			for i in range(clams.size() - 1, 0, -1):  # se mezclan con el azar de la partida
				var j := rng.randi() % (i + 1)
				var keep: Array = clams[i]
				clams[i] = clams[j]
				clams[j] = keep
		Step.LAMP:
			lamp = 0.0
			dark = {}
		Step.MANTA:
			manta_wait = 0.0
		Step.FLIGHT:
			dist = 0.0
			for i in heroes.size():
				heroes[i].f = Vector2((i - (heroes.size() - 1) * 0.5) * 4.0, 0)
				heroes[i].fv = Vector2.ZERO
				heroes[i].hearts = HEARTS
				heroes[i].bubble = 0.0
		Step.GUARDIAN:
			_gather(ReefMap.ARENA + Vector2(0, 10))
			for h in heroes:
				h.hearts = HEARTS
			boss_phase = 0
			_boss_enter("wake")
	events.append(["step", s])

func flying() -> bool: return step == Step.FLIGHT
func last_step() -> int: return Step.DONE
func in_arena() -> bool: return step >= Step.GUARDIAN

func goal() -> int:
	return [ReefMap.CORALS.size(), ReefMap.FISH.size(), ReefMap.WHEELS.size(), HIDDEN, 1, 1, 1, 3, 1][step]

func leash() -> float:
	return 34.0 if step == Step.WHEELS else LEASH

func done_count() -> int:
	match step:
		Step.FISH: return fish.filter(func(q): return q[2]).size()
		Step.WHEELS: return Array(turns).filter(func(q): return q >= TURNS).size()
		Step.GUARDIAN: return boss_phase
	return got.size()

func wall() -> float:
	return ReefMap.GATES[step] if step <= Step.LAMP else 1e9

func buttons(_h: Hero) -> Array:
	return ["Pirueta", "Burbujas"] if flying() else ["Subir", "Magia"]

func boss_bar() -> Array:
	if step != Step.GUARDIAN or boss_mode == "wake":
		return []
	return [boss_hp / boss_max, boss_mode == "open"]

func hint() -> Array:
	if step == Step.GUARDIAN and boss_mode != "wake":
		if boss_mode == "open":
			return ["¡Ahora!   Magia al corazón", Color("ff9ae0")]
		var left := buds.filter(func(q): return q[1]).size()
		return ["%s" % ("¡Un brote más!" if left == 1 else "Revienten los %d brotes" % left), Color("ffe27a")]
	if step == Step.WHEELS and sisters.any(func(i): return turns[i] < TURNS):
		if waiting:
			return ["¡Falta que giren la otra!" if sisters.size() == 2 else "¡Tienen que girar las tres!", Color("ffd27a")]
		return ["Las ruedas violetas giran sólo si giran juntas: repártanse", Color("d9b0ff")]
	if step == Step.CLAMS:
		return ["“%s”" % clue, Color("ffe0a0")]
	if step == Step.LAMP:
		return [] if lamp_on else ["La medusa espera: acérquense", Color("9fd0ff")]
	return []

func tick(dt: float) -> void:
	time += dt
	step_time += dt
	if step == Step.DONE:
		return
	if flying():
		_fly(dt)
		return
	for h in heroes:
		if h.auto:
			_think(h)
		_move(h, dt)
	_apart(dt)
	_group()
	_stars()
	_eels(dt)
	_shoot(dt)
	match step:
		Step.CORALS: _corals()
		Step.FISH: _fish(dt)
		Step.WHEELS: _wheels(dt)
		Step.CLAMS: _clams(dt)
		Step.LAMP: _lamp(dt)
		Step.MANTA: _manta(dt)
		Step.GUARDIAN: _guardian(dt)

func _next() -> void:
	shots.clear()
	super._next()

# ---------------------------------------------------------------- nadar

func floor_y(x: float, z: float, y: float) -> float:
	return _floor(Vector3(x, y, z)) + 0.05

func _move(h: Hero, dt: float) -> void:
	h.safe = maxf(0.0, h.safe - dt)
	h.cool = maxf(0.0, h.cool - dt)
	h.swim = true
	h.under = true
	if h.bubble > 0.0:
		h.bubble -= dt
		h.p = h.p.lerp(center + Vector3(0, 2.0, 0), 1.0 - exp(-2.6 * dt))
		h.v = Vector3.ZERO
		if h.bubble <= 0.0:
			h.hearts = HEARTS
			h.safe = 2.0
			events.append(["pop", h.p, h.color])
		return
	var stick := Vector2(h.input.x, h.input.y).limit_length(1.0)
	if stick.length() < 0.15:
		stick = Vector2.ZERO
	var act: bool = h.input.b and not h.b_was
	h.a_was = h.input.a
	h.b_was = h.input.b
	if stick != Vector2.ZERO:
		h.face = stick.normalized()
	var flat := Vector2(h.v.x, h.v.z).lerp(stick * SWIM, 1.0 - exp(-6.5 * dt))
	h.v = Vector3(flat.x, lerpf(h.v.y, RISE if h.input.a else SINK, 1.0 - exp(-(6.0 if h.input.a else 3.0) * dt)), flat.y)
	_slide(h, dt)
	var low := _floor(h.p) + 0.05
	h.p.y = clampf(h.p.y + h.v.y * dt, low, maxf(low, ReefMap.height(h.p.x, h.p.z) + ReefMap.CEILING))
	h.ground = h.p.y <= low + 0.01
	if h.ground:
		h.v.y = maxf(h.v.y, 0.0)
	if act and h.cool <= 0.0:
		_cast(h)

## Fondo, o la punta de lo que haya debajo.
func _floor(p: Vector3) -> float:
	var y := ReefMap.height(p.x, p.z)
	if step < Step.GUARDIAN:
		for s in ReefMap.near(p.x):
			var top: float = ReefMap.height(s[0].x, s[0].y) + s[2]
			if Vector2(p.x, p.z).distance_squared_to(s[0]) < s[1] * s[1] and p.y > top - 0.6:
				y = maxf(y, top)
	return y

func _slide(h: Hero, dt: float) -> void:
	var q := Vector2(h.p.x + h.v.x * dt, h.p.z + h.v.z * dt)
	if step >= Step.GUARDIAN:
		q = ReefMap.ARENA + (q - ReefMap.ARENA).limit_length(ReefMap.ARENA_R - 1.0)
		var b := q - boss_at()
		if b.length() < 6.0:
			q = boss_at() + b.normalized() * 6.0
	else:
		q.x = clampf(q.x, -18.0, minf(wall() - 1.6, 466.0))
		q.y = clampf(q.y, -ReefMap.HALF, ReefMap.HALF)
		for s in ReefMap.near(q.x):
			if ReefMap.height(s[0].x, s[0].y) + s[2] > h.p.y + 0.5:
				var d: Vector2 = q - s[0]
				var r: float = s[1] + 0.45
				if d.length_squared() < r * r:
					q = s[0] + d.normalized() * r
	h.p.x = q.x
	h.p.z = q.y
	h.p.y = maxf(h.p.y, ReefMap.height(q.x, q.y) + 0.05)

## Los pececitos que llevaba se asustan y vuelven a su rincón.
func _drop(h: Hero) -> void:
	for q in fish:
		if q[1] is Hero and q[1] == h:
			q[1] = null
			events.append(["drop", q[0], "fish"])

# ---------------------------------------------------------------- magia y criaturas

func _cast(h: Hero) -> void:
	h.cool = 0.4
	var dir := Vector3(h.face.x, 0, h.face.y)
	var from := h.p + Vector3(0, 1.0, 0)
	var best := 15.0
	for t in _targets():
		var d: Vector3 = t - from
		var flat := Vector2(d.x, d.z)
		if d.length() < best and (flat.length() < 1.5 or flat.normalized().dot(h.face) > 0.5):
			best = d.length()
			dir = d.normalized()
	shots.append([from + dir * 0.7, dir * 21.0, 0.85, h])
	events.append(["cast", from, h.color])

func _targets() -> Array:
	var out := []
	if step == Step.FISH:
		for e in eels:
			if e.away <= 0.0:
				out.append(e.p)
	elif step == Step.CLAMS:
		for i in clams.size():
			if not clams[i][1]:
				out.append(ReefMap.ground(ReefMap.CLAMS[i], 0.8))
	elif step == Step.GUARDIAN:
		if boss_mode == "open":
			out.append(heart())
		elif boss_mode == "guard":
			for q in buds:
				if q[1]:
					out.append(q[0])
	return out

func _shoot(dt: float) -> void:
	for i in range(shots.size() - 1, -1, -1):
		var q: Array = shots[i]
		q[0] += q[1] * dt
		q[2] -= dt
		var hit := false
		if step == Step.FISH:
			for e in eels:
				if e.away <= 0.0 and q[0].distance_to(e.p) < 1.7:
					e.away = 14.0
					hit = true
					q[3].helped += 1
					events.append(["trapped", e.p])
					break
		elif step == Step.CLAMS:
			for j in clams.size():
				if not clams[j][1] and q[0].distance_to(ReefMap.ground(ReefMap.CLAMS[j], 0.8)) < 1.9:
					hit = true
					_knock(j, q[3])
					break
		elif step == Step.GUARDIAN and boss_mode == "guard":
			for b in buds:
				if b[1] and q[0].distance_to(b[0]) < 1.7:
					b[2] -= 1
					b[1] = b[2] > 0
					hit = true
					events.append(["crack" if b[1] else "bud", b[0]])
					if not b[1]:
						q[3].helped += 1
					break
		elif step == Step.GUARDIAN and boss_mode == "open" and q[0].distance_to(heart()) < 2.4:
			hit = true
			boss_hp -= 1.0
			q[3].helped += 1
			events.append(["crack", q[0]])
		if hit or q[2] <= 0.0:
			shots.remove_at(i)

## Anguilas eléctricas: dan vueltas en su zona y persiguen un rato a quien pasa cerca.
func _eels(dt: float) -> void:
	if step != Step.FISH:
		return
	for e in eels:
		e.t += dt
		if e.away > 0.0:
			e.away -= dt
			e.p.y = minf(e.p.y + 0.9 * dt, e.home.y + 5.0)
			continue
		var to: Vector3 = e.home + Vector3(cos(e.t * 0.6), 0.25 * sin(e.t * 1.1), sin(e.t * 0.6)) * 5.0
		var speed := 3.0
		var best := 6.5
		for h in heroes:
			var at: Vector3 = h.p + Vector3(0, 0.8, 0)
			var d: float = at.distance_to(e.p)
			if h.bubble > 0.0:
				continue
			if d < best and h.safe <= 0.0 and e.p.distance_to(e.home) < 10.0:
				best = d
				to = at
				speed = 4.2
			if d < 1.3 and h.safe <= 0.0:
				hurt(h, Vector2(e.p.x, e.p.z))
				_drop(h)
		var want: Vector3 = (to - e.p).limit_length(1.0) * speed
		e.v = e.v.lerp(want, 1.0 - exp(-2.5 * dt))
		e.p += e.v * dt

# ---------------------------------------------------------------- misiones

func _corals() -> void:
	for i in ReefMap.CORALS.size():
		if got.has(i):
			continue
		var at := ReefMap.at(ReefMap.CORALS[i])
		for h in heroes:
			if h.bubble <= 0.0 and (h.p + Vector3(0, 0.8, 0)).distance_to(at) < 2.0:
				got[i] = true
				h.helped += 1
				events.append(["got", at, "coral", got.size()])
				break
	if got.size() == ReefMap.CORALS.size():
		_next()

func following(h: Hero) -> int:
	return fish.filter(func(q): return q[1] is Hero and q[1] == h).size()

func _fish(dt: float) -> void:
	var line := {}  # cuántos van ya en la fila de cada persona
	for i in fish.size():
		var q: Array = fish[i]
		if q[2]:
			continue
		if q[1] == null:
			q[0] = q[0].lerp(ReefMap.at(ReefMap.FISH[i]) + Vector3(cos(time * 1.3 + i), 0.3 * sin(time * 1.7 + i), sin(time * 1.3 + i)) * 0.8, 1.0 - exp(-1.4 * dt))
			for h in heroes:
				if h.bubble <= 0.0 and (h.p + Vector3(0, 0.8, 0)).distance_to(q[0]) < 2.1 and following(h) < FOLLOW:
					q[1] = h
					events.append(["follow", q[0]])
					break
			continue
		var who: Hero = q[1]
		var place: int = line.get(who, 0) + 1
		line[who] = place
		var back := who.p + Vector3(0, 0.9, 0) - Vector3(who.face.x, 0, who.face.y) * (0.9 + 1.1 * place)
		q[0] = q[0].lerp(back + Vector3(0, 0.25 * sin(time * 3.0 + i), 0), 1.0 - exp(-4.0 * dt))
		if Vector2(who.p.x, who.p.z).distance_to(ReefMap.HOME) < 5.5:
			q[1] = null
			q[2] = true
			who.helped += 2
			events.append(["got", q[0], "fish", done_count()])
	if done_count() == fish.size():
		_next()

func fish_home(i: int) -> Vector3:
	var a := time * 0.9 + i * 0.7
	return ReefMap.ground(ReefMap.HOME, 2.6 + 0.8 * sin(i * 1.9)) + Vector3(cos(a), 0.2 * sin(a * 2.0), sin(a)) * (2.4 + 0.25 * i)

## Ruedas de la ciudad: giran con quien nada alrededor en el sentido de las flechas. Con más
## gente gira más rápido; sola una persona también puede.
## Las hermanas además se esperan: cada una gira sólo mientras empujan también las otras.
func _wheels(dt: float) -> void:
	waiting = false
	for i in ReefMap.WHEELS.size():
		if turns[i] >= TURNS:
			spin[i] = move_toward(spin[i], 0.0, dt)
			continue
		var push := 0.0
		for h in heroes:
			var d: Variant = Vector2(h.p.x, h.p.z) - ReefMap.WHEELS[i]
			if h.bubble <= 0.0 and d.length() < ReefMap.WHEEL_R + 2.6 and d.length() > 1.4 and h.p.y < ReefMap.height(h.p.x, h.p.z) + 4.0:
				push += maxf(0.0, d.normalized().cross(Vector2(h.v.x, h.v.z))) / SWIM
		if push >= 0.25:
			_pushed[i] = time
		var want := 0.0 if push < 0.25 else 0.11 + 0.10 * sqrt(push)
		if want > 0.0 and sisters.has(i) and sisters.any(func(q): return turns[q] < TURNS and time - _pushed.get(q, -9.0) > PAIR_TIME):
			want = 0.0
			waiting = true
		spin[i] = lerpf(spin[i], want, 1.0 - exp(-3.0 * dt))
		var before := int(turns[i] * 8.0)
		turns[i] = minf(TURNS, turns[i] + spin[i] * dt)
		if int(turns[i] * 8.0) != before:
			events.append(["tick", i])
		if turns[i] >= TURNS:
			for h in heroes:
				if Vector2(h.p.x, h.p.z).distance_to(ReefMap.WHEELS[i]) < ReefMap.WHEEL_R + 3.0:
					h.helped += 2
			events.append(["got", ReefMap.ground(ReefMap.WHEELS[i], 2.0), "wheel", done_count()])
	if waiting:
		alone_t += dt
		if alone_t > ALONE:
			sisters = []
			events.append(["yield"])
	if done_count() == ReefMap.WHEELS.size():
		_next()

## Magia a una almeja: las grandes piden la de dos personas casi a la vez.
func _knock(i: int, by: Hero) -> void:
	var c: Array = clams[i]
	if c[4] and c[6] < CLAM_TRIES and (c[5].is_empty() or c[5][0] == by or time - c[5][1] > PAIR_TIME):
		c[5] = [by, time]
		c[6] += 1
		events.append(["knock", ReefMap.ground(ReefMap.CLAMS[i], 1.2)])
		return
	if not c[5].is_empty() and c[5][0] != by:
		c[5][0].helped += 1
	_open_clam(i, by)

## Almejas cerradas del color del acertijo.
func _right_clams() -> Array:
	return range(clams.size()).filter(func(i): return not clams[i][1] and clams[i][3] == shell).map(func(i): return ReefMap.ground(ReefMap.CLAMS[i], 1.5))

func _open_clam(i: int, by: Hero) -> void:
	var c: Array = clams[i]
	var at := ReefMap.ground(ReefMap.CLAMS[i], 0.9)
	c[1] = true
	events.append(["clam", at, c[0]])
	match c[0]:
		"light": c[2] = at
		"star":
			by.stars += 2
			events.append(["star", at + Vector3.UP])
		"puff":  # bostezo de burbujas: levanta a quien esté encima
			for h in heroes:
				if h.p.distance_to(at) < 5.0:
					h.v.y = 11.0

## Las luces salen flotando; hay que alcanzarlas.
func _clams(dt: float) -> void:
	for i in clams.size():
		var c: Array = clams[i]
		if c[0] != "light" or not c[1] or got.has(i):
			continue
		var home := ReefMap.ground(ReefMap.CLAMS[i], 5.5)
		c[2] = c[2].move_toward(home + Vector3(cos(time + i) * 1.6, 0.4 * sin(time * 1.3), sin(time + i) * 1.6), 2.6 * dt)
		for h in heroes:
			if h.bubble <= 0.0 and (h.p + Vector3(0, 0.8, 0)).distance_to(c[2]) < 1.9:
				got[i] = true
				h.helped += 1
				events.append(["got", c[2], "clam", got.size()])
				break
	if got.size() == HIDDEN:
		_next()

func lamp_pos() -> Vector3:
	return ReefMap.ground(ReefMap.lamp_at(lamp), 4.2 + 0.4 * sin(time * 0.9))

## La medusa farol cruza la fosa mientras haya alguien cerca. Fuera de su luz acechan ojos.
func _lamp(dt: float) -> void:
	var at := lamp_pos()
	lamp_on = false
	for h in heroes:
		if h.bubble > 0.0:
			dark[h] = 0.0
			continue
		var d := Vector2(h.p.x - at.x, h.p.z - at.z).length()
		if d < LAMP_LIGHT * 0.75:
			lamp_on = true
		if d < LAMP_LIGHT or h.p.x < 316.0:
			dark[h] = maxf(0.0, dark.get(h, 0.0) - dt * 2.0)
			continue
		dark[h] = dark.get(h, 0.0) + dt
		if dark[h] > DARK_TIME:
			dark[h] = DARK_TIME * 0.4
			hurt(h, Vector2(2.0 * h.p.x - at.x, 2.0 * h.p.z - at.z))  # el susto empuja hacia la luz
	if lamp_on:
		lamp += LAMP_SPEED * dt
	if lamp >= ReefMap.lamp_long():
		for h in heroes:
			h.helped += 2
		events.append(["got", lamp_pos(), "lamp", 1])
		_next()

## Ojos que miran desde lo oscuro, siempre fuera de la luz.
func eye(i: int) -> Vector3:
	var a := i * TAU / EYES + sin(time * 0.3 + i) * 0.4
	var at := lamp_pos()
	var q := Vector2(at.x, at.z) + Vector2.from_angle(a) * (LAMP_LIGHT + 3.2 + 1.2 * sin(time * 0.7 + i * 2.0))
	return ReefMap.ground(q, 1.2 + 1.4 * fmod(i * 0.7, 1.0) * 2.0)

func _manta(dt: float) -> void:
	var here := heroes.filter(func(h): return h.bubble <= 0.0)
	var on := here.filter(func(h): return Vector2(h.p.x, h.p.z).distance_to(ReefMap.MANTA) < 7.5)
	if not on.is_empty():
		manta_wait += dt
	if not here.is_empty() and step_time > 3.0 and (on.size() == here.size() or manta_wait > 12.0):
		_next()

# ---------------------------------------------------------------- el pulpo de coral

func boss_at() -> Vector2:
	return ReefMap.ARENA + Vector2(0, -13)

func heart() -> Vector3:
	return Vector3(boss_at().x, ReefMap.ARENA_Y + 4.6, boss_at().y + 5.4)

func _toughness() -> float:
	return 10.0 + 10.0 * heroes.size() + 3.0 * boss_phase

func _make_buds() -> void:
	buds = []
	var many := mini(BUDS, 3 + boss_phase + heroes.size() / 3)
	for i in many:  # en la punta de los tentáculos, a distintas alturas
		var a := lerpf(-1.15, 1.15, i / float(many - 1))
		var y: float = [1.6, 5.4, 8.6][(i * 2 + boss_phase) % 3]
		buds.append([Vector3(ReefMap.ARENA.x + sin(a) * 15.5, ReefMap.ARENA_Y + y, ReefMap.ARENA.y - 4.5 - cos(a) * 3.0), true, 2 + heroes.size() / 2])

func _boss_enter(m: String) -> void:
	boss_mode = m
	boss_t = 0.0
	events.append(["boss", m])
	match m:
		"wake":
			sweep = []
			ink = []
			buds = []
			boss_max = _toughness()
			boss_hp = boss_max
		"guard":
			_make_buds()
			_next_attack = 2.4
		"open":
			sweep = []

func _guardian(dt: float) -> void:
	boss_t += dt
	var hurry := 1.0 - 0.13 * boss_phase
	match boss_mode:
		"wake":
			if boss_t > 4.0:
				_boss_enter("guard")
		"guard":
			_next_attack -= dt
			if _next_attack <= 0.0:
				_attacks += 1
				if _attacks % 3 == 0:
					for i in 3 + boss_phase + heroes.size() / 3:
						var h: Hero = heroes[rng.randi() % heroes.size()]
						var at := Vector2(h.p.x, h.p.z) + (Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(3.0, 8.0) if i > 0 else Vector2.ZERO)
						at = ReefMap.ARENA + (at - ReefMap.ARENA).limit_length(ReefMap.ARENA_R - 2.0)
						ink.append([at, 1.6 + 0.25 * i])
						events.append(["warn_ink", at, 1.6 + 0.25 * i])
				else:
					var high := rng.randf() < 0.5
					sweep = [-1.7 * hurry, 1.0 if rng.randf() < 0.5 else -1.0, high]
					events.append(["warn_sweep", high])
				_next_attack = 5.2 * hurry
			if buds.all(func(q): return not q[1]):
				_boss_enter("open")
		"open":  # sin brotes el corazón queda a la vista
			if boss_hp <= 0.0:
				boss_phase += 1
				events.append(["got", heart(), "heart", boss_phase])
				if boss_phase >= 3:
					ink.clear()
					_next()
					return
				boss_max = _toughness()
				boss_hp = boss_max
				_boss_enter("guard")
			elif boss_t > 7.0:
				_boss_enter("guard")
	_sweep(dt, hurry)
	for i in range(ink.size() - 1, -1, -1):
		ink[i][1] -= dt
		if ink[i][1] <= 0.0:
			for h in heroes:
				if h.bubble <= 0.0 and Vector2(h.p.x, h.p.z).distance_to(ink[i][0]) < 2.5:
					hurt(h, ink[i][0])
			events.append(["ink", ink[i][0]])
			ink.remove_at(i)
	if heroes.all(func(h): return h.bubble > 0.0) and boss_hp < boss_max:
		boss_hp = boss_max
		events.append(["boss_heal"])

## Ángulo del tentáculo que barre, desde el cuerpo: va de un lado al otro.
func sweep_angle() -> float:
	var t := clampf(sweep[0] / (2.7 * (1.0 - 0.13 * boss_phase)), 0.0, 1.0)
	return PI * 0.5 + lerpf(-1.35, 1.35, t) * sweep[1]

const HIGH_FROM := 3.4  # el barrido alto pega de acá para arriba; el bajo, de acá para abajo

func _sweep(dt: float, hurry: float) -> void:
	if sweep.is_empty():
		return
	sweep[0] += dt
	if sweep[0] < 0.0:
		return
	var dir := Vector2.from_angle(sweep_angle())
	for h in heroes:
		var d := Vector2(h.p.x, h.p.z) - boss_at()
		var y: Variant = h.p.y - ReefMap.ARENA_Y
		if h.bubble <= 0.0 and d.dot(dir) > 0.0 and absf(d.cross(dir)) < 1.1 and (y > HIGH_FROM if sweep[2] else y < HIGH_FROM):
			hurt(h, Vector2(h.p.x, h.p.z) + dir.orthogonal() * sweep[1])  # empuja hacia donde va
	if sweep[0] > 2.7 * hurry:
		sweep = []

# ---------------------------------------------------------------- flecha y piloto automático

func target(from: Vector3) -> Vector3:
	match step:
		Step.CORALS: return _closest(from, range(ReefMap.CORALS.size()).filter(func(i): return not got.has(i)).map(func(i): return ReefMap.at(ReefMap.CORALS[i])))
		Step.FISH:
			var free := fish.filter(func(q): return q[1] == null and not q[2]).map(func(q): return q[0])
			if free.is_empty() or heroes.all(func(h): return h.bubble > 0.0 or following(h) >= FOLLOW):
				return ReefMap.ground(ReefMap.HOME, 2.0)
			return _closest(from, free)
		Step.WHEELS: return _closest(from, range(3).filter(func(i): return turns[i] < TURNS).map(func(i): return ReefMap.ground(ReefMap.WHEELS[i], 2.0)))
		Step.CLAMS:
			var out := clams.filter(func(c): return c[0] == "light" and c[1]).filter(func(c): return not got.has(clams.find(c))).map(func(c): return c[2])
			if out.is_empty():
				if step_time < THINK_TIME:  # no se sopla la respuesta: sólo dónde está el jardín
					return ReefMap.ground(Vector2(279, 0), 3.0) if from.x < 254.0 else Vector3.INF
				out = _right_clams()
			return _closest(from, out)
		Step.LAMP: return lamp_pos()
		Step.MANTA: return ReefMap.ground(ReefMap.MANTA, 2.0)
	return Vector3.INF

static func _closest(from: Vector3, list: Array) -> Vector3:
	var best := Vector3.INF
	for q in list:
		if best == Vector3.INF or from.distance_squared_to(q) < from.distance_squared_to(best):
			best = q
	return best

func _think(h: Hero) -> void:
	var turn := heroes.find(h)
	var me := Vector2(h.p.x, h.p.z)
	var to := center + Vector3(cos(turn * 1.3), 0, sin(turn * 1.3)) * 2.5
	var b := false
	match step:
		Step.CORALS:
			var left := range(ReefMap.CORALS.size()).filter(func(i): return not got.has(i))
			if not left.is_empty():
				to = ReefMap.at(ReefMap.CORALS[left[mini(turn % 3, left.size() - 1)]]) - Vector3(0, 0.8, 0)
		Step.FISH:
			var free := fish.filter(func(q): return q[1] == null and not q[2])
			if following(h) >= FOLLOW or free.is_empty() or (following(h) > 0 and me.distance_to(ReefMap.HOME) < 14.0):
				to = ReefMap.ground(ReefMap.HOME, 1.0)
			else:
				to = free[mini(turn % 3, free.size() - 1)][0] - Vector3(0, 0.8, 0)
			for e in eels:
				if e.away <= 0.0 and e.p.distance_to(h.p) < 8.0 and h.cool <= 0.0:
					h.face = Vector2(e.p.x - h.p.x, e.p.z - h.p.z).normalized()
					b = not h.b_was
		Step.WHEELS:
			var left := range(3).filter(func(q): return turns[q] < TURNS)
			var free := left.filter(func(q): return not sisters.has(q))
			if not left.is_empty():
				var i: int = free[0] if not free.is_empty() else left[turn % left.size()]
				var c: Vector2 = ReefMap.WHEELS[i]
				to = ReefMap.ground(c + Vector2.from_angle((me - c).angle() + 0.55) * ReefMap.WHEEL_R, 0.6)
		Step.CLAMS:
			var at := target(h.p)
			if at == Vector3.INF or step_time < THINK_TIME and at.x == 279.0:
				at = _closest(center, _right_clams())
			for i in clams.size():
				if not clams[i][1] and clams[i][3] == shell and ReefMap.ground(ReefMap.CLAMS[i], 0.8).distance_to(h.p) < 7.0 and h.cool <= 0.0:
					h.face = (ReefMap.CLAMS[i] - me).normalized()
					b = not h.b_was
			if at != Vector3.INF:
				to = at - Vector3(0, 0.8, 0)
		Step.LAMP:
			var at := lamp_pos()
			to = Vector3(at.x, at.y - 2.0, at.z) + Vector3(cos(turn * 2.4), 0, sin(turn * 2.4)) * 3.0
		Step.MANTA: to = ReefMap.ground(ReefMap.MANTA, 1.5) + Vector3(cos(turn * 1.1), 0, sin(turn * 1.1)) * 3.0
		Step.GUARDIAN:
			var goal_at := heart() if boss_mode == "open" else Vector3.INF
			if boss_mode == "guard":
				var left := buds.filter(func(q): return q[1])
				if not left.is_empty():
					goal_at = left[turn % left.size()][0]
			to = Vector3(ReefMap.ARENA.x + (turn - (heroes.size() - 1) * 0.5) * 2.0, ReefMap.ARENA_Y, ReefMap.ARENA.y + 6.0)
			if goal_at != Vector3.INF:
				to = goal_at + Vector3(sin(turn * 1.3) * 3.0, -1.0, 7.0)
				if h.p.distance_to(goal_at) < 12.5 and h.cool <= 0.0:
					h.face = Vector2(goal_at.x - h.p.x, goal_at.z - h.p.z).normalized()
					b = not h.b_was
			if not sweep.is_empty():
				to.y = ReefMap.ARENA_Y + (0.3 if sweep[2] else 6.0)
			for q in ink:
				if q[0].distance_to(me) < 3.6:
					var off: Vector2 = me + (me - q[0] + Vector2(0.1, 0.05)).normalized() * 5.0
					to.x = off.x
					to.z = off.y
	var d := Vector2(to.x, to.z) - me
	if step != Step.GUARDIAN and step != Step.WHEELS:
		h.stuck = h.stuck + 0.016 if d.length() > 1.5 and Vector2(h.v.x, h.v.z).length() < 2.0 else maxf(0.0, h.stuck - 0.008)
		if h.stuck > 0.5:  # trabado contra una torre: la rodea
			d = d.rotated(1.25 if (turn + int(time / 3.0)) % 2 == 0 else -1.25)
	d = d.limit_length(1.0) if d.length() > 0.3 else Vector2.ZERO
	var up := h.p.y < to.y - 0.15 or (d.length() > 0.5 and h.ground)
	if b:
		d = h.face * 0.2
	h.input = {"x": d.x, "y": d.y, "a": up, "b": b}
