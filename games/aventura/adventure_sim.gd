## Reglas de la aventura (sin dibujo): caminar, saltar, planear, nadar, volar y las misiones
## del capítulo 1. Nadie pierde del todo: quien se queda sin corazones viaja unos segundos en
## una burbuja y vuelve con el grupo. Lo que pasa se avisa en `events`; la vista los vacía.
class_name AdventureSim
extends RefCounted

enum Step { LIGHTS, LANTERNS, SONG, PEARLS, TURTLE, FRUITS, FLIGHT, GUARDIAN, DONE }

const SPEED := 7.2
const GRAVITY := 22.0
const JUMP := 9.2
const BOUNCE := 16.0
const LEASH := 20.0  # más lejos que esto del grupo: burbuja
const HEARTS := 3
const AIR := 15.0
const BUBBLE := 4.0
const FLAME := 24.0  # segundos que dura el fuego en la mano
const SONGS := 4
const FLY_SPEED := 27.0
const FLY_LENGTH := 5600.0
const FLY_BOX := Vector2(17, 8.5)
const SHADOWS := [Vector2(108, -4), Vector2(118, 6), Vector2(126, -15), Vector2(132, 12), Vector2(140, -2), Vector2(147, -10)]

class Hero:
	var id := 0
	var name := ""
	var kind := 0
	var color := Color.WHITE
	var auto := false
	var input := {"x": 0.0, "y": 0.0, "a": false, "b": false}
	var p := Vector3.ZERO
	var v := Vector3.ZERO
	var face := Vector2(1, 0)
	var ground := false
	var swim := false
	var under := false
	var glide := false
	var air := AIR
	var hearts := HEARTS
	var safe := 0.0
	var bubble := 0.0
	var carry := ""  # "", "flame" o "fruit"
	var carry_t := 0.0
	var cool := 0.0
	var a_was := false
	var b_was := false
	var stars := 0
	var helped := 0
	var hits := 0
	var f := Vector2.ZERO  # en el vuelo: posición en el cuadro
	var fv := Vector2.ZERO
	var roll := 0.0
	var sprung := false  # viene de rebotar en un hongo
	var stuck := 0.0  # del piloto automático

class Shadow:
	var home := Vector2.ZERO
	var p := Vector2.ZERO
	var away := 0.0  # > 0: disuelta, vuelve después
	var t := 0.0

var heroes: Array = []
var shadows: Array = []
var shots: Array = []  # [Vector3 pos, Vector3 vel, vida, Hero]
var events: Array = []
var rng := RandomNumberGenerator.new()
var step := Step.LIGHTS
var step_time := 0.0
var time := 0.0
var got := {}  # índices ya resueltos de la misión actual
var stars: Array = []
var star_got := {}
var center := Vector3.ZERO
# canción
var song: Array = []
var song_round := 0
var song_at := -1  # nota que se está mostrando; -1 = toca la gente
var song_t := 0.0
var song_done := 0
# tortuga
var turtle := Vector2(217, 6)
var turtle_up := false
var turtle_go := false
var turtle_wait := 0.0
# vuelo
var dist := 0.0
var rings: Array = []  # [distancia, Vector2, agarrado]
var pillars: Array = []  # [distancia, x, radio]
var foes: Array = []  # [distancia, Vector2, vivo, fase]
var bolts: Array = []  # rayos de la tormenta: [distancia, x, tiempo]
# guardián
var boss_mode := "sleep"
var boss_t := 0.0
var boss_phase := 0
var boss_hp := 0.0
var boss_max := 1.0
var boss_hand := Vector2.ZERO
var waves: Array = []  # [centro, radio]
var rocks: Array = []  # [punto, falta]

func add_hero(id: int, name: String, kind: int, color: Color, auto := false) -> Hero:
	var h := Hero.new()
	h.id = id
	h.name = name
	h.kind = kind
	h.color = color
	h.auto = auto
	heroes.append(h)
	return h

func begin(at: int = Step.LIGHTS) -> void:
	stars = ValleyMap.stars()
	for q in SHADOWS:
		var s := Shadow.new()
		s.home = q
		s.p = q
		s.t = rng.randf() * TAU
		shadows.append(s)
	_make_flight()
	var from: Vector2 = [ValleyMap.START, Vector2(88, 3), Vector2(156, 0), Vector2(204, 3), Vector2(207, 3), ValleyMap.LANDING + Vector2(8, 0), ValleyMap.NEST, ValleyMap.ARENA + Vector2(0, 9), ValleyMap.ARENA + Vector2(0, 9)][at]
	_gather(from)
	_enter(at)

func _gather(at: Vector2) -> void:
	for i in heroes.size():
		var h: Hero = heroes[i]
		var q := at + (Vector2.from_angle(TAU * i / heroes.size()) * 2.2 if heroes.size() > 1 else Vector2.ZERO)
		h.p = Vector3(q.x, ValleyMap.floor_at(q.x, q.y, 90.0)[0], q.y)
		h.v = Vector3.ZERO
		h.bubble = 0.0
		h.carry = ""
	center = Vector3(at.x, ValleyMap.height(at.x, at.y), at.y)

func _enter(s: int) -> void:
	step = s
	step_time = 0.0
	got = {}
	match s:
		Step.SONG:
			song_round = 0
			_new_song()
			song_t = -7.5  # tiempo para leer el cartel
		Step.TURTLE:
			turtle_up = true
			turtle_go = false
			turtle_wait = 0.0
			turtle = Vector2(217, 6)
		Step.FLIGHT:
			dist = 0.0
			for i in heroes.size():
				heroes[i].f = Vector2((i - (heroes.size() - 1) * 0.5) * 4.0, 0)
				heroes[i].fv = Vector2.ZERO
				heroes[i].hearts = HEARTS
				heroes[i].carry = ""
				heroes[i].bubble = 0.0
		Step.GUARDIAN:
			_gather(ValleyMap.ARENA + Vector2(0, 9))
			for h in heroes:
				h.hearts = HEARTS
			boss_phase = 0
			_boss_enter("wake")
			_boss_crystal()
	events.append(["step", s])

func goal() -> int:
	return [ValleyMap.LIGHTS.size(), ValleyMap.LANTERNS.size(), SONGS, ValleyMap.PEARLS.size(), 1, ValleyMap.FRUITS.size(), 1, 3, 1][step]

func done_count() -> int:
	match step:
		Step.SONG: return song_round
		Step.GUARDIAN: return boss_phase
	return got.size()

## Hasta dónde se puede avanzar ahora.
func wall() -> float:
	if step <= Step.SONG:
		return ValleyMap.GATES[step]
	return ValleyMap.GATES[3] if step <= Step.TURTLE else 1e9

func flying() -> bool:
	return step == Step.FLIGHT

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
			_think(h, dt)
		_move(h, dt)
	_apart(dt)
	_group()
	_shadows(dt)
	_shoot(dt)
	_stars()
	match step:
		Step.LIGHTS: _collect(ValleyMap.LIGHTS, 1.9, "light")
		Step.LANTERNS: _lanterns(dt)
		Step.SONG: _song(dt)
		Step.PEARLS: _collect(ValleyMap.PEARLS, 1.8, "pearl")
		Step.TURTLE: _turtle(dt)
		Step.FRUITS: _fruits()
		Step.GUARDIAN: _guardian(dt)

func _next() -> void:
	for h in heroes:
		h.hearts = HEARTS
	_enter(step + 1)

# ---------------------------------------------------------------- moverse

func _move(h: Hero, dt: float) -> void:
	h.safe = maxf(0.0, h.safe - dt)
	h.cool = maxf(0.0, h.cool - dt)
	if h.bubble > 0.0:
		h.bubble -= dt
		var to := center + Vector3(0, 3.0, 0)
		h.p = h.p.lerp(to, 1.0 - exp(-2.6 * dt))
		h.v = Vector3.ZERO
		if h.bubble <= 0.0:
			h.hearts = HEARTS
			h.air = AIR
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
	var fast := SPEED * (0.8 if h.carry == "fruit" else 1.0) * (0.78 if h.swim else 1.0)
	var grip := 12.0 if h.ground else (5.0 if h.swim else 6.0)
	var flat := Vector2(h.v.x, h.v.z).lerp(stick * fast, 1.0 - exp(-grip * dt))
	h.v.x = flat.x
	h.v.z = flat.y
	_slide(h, dt)
	var base := ValleyMap.height(h.p.x, h.p.z)
	var riding := _on_turtle(h)
	h.swim = base < -0.9 and h.p.y < -0.35 and not riding
	if h.swim:
		_swim(h, dt, jump, base)
		return
	h.under = false
	h.air = minf(AIR, h.air + dt * 8.0)
	h.glide = h.input.a and not h.ground and h.v.y < 0.0 and h.carry != "fruit"
	h.v.y -= GRAVITY * dt
	if h.glide:
		h.v.y = maxf(h.v.y, -2.6)
	if h.ground and jump:
		h.v.y = JUMP
		h.ground = false
		events.append(["jump", h.p])
	var before := h.p.y
	h.p.y += h.v.y * dt
	var fl := ValleyMap.floor_at(h.p.x, h.p.z, before)
	var low: float = fl[0]
	if riding:
		low = maxf(low, 1.5)
	if h.p.y <= low or (h.ground and h.v.y <= 0.0 and h.p.y - low < 0.4):
		var landed := not h.ground
		h.p.y = low
		if fl[1] == "bounce" and landed:
			h.v.y = BOUNCE
			h.sprung = true
			events.append(["bounce", h.p])
			return
		h.v.y = 0.0
		h.ground = true
		h.sprung = false
		if landed:
			events.append(["land", h.p])
			if fl[1] == "pad":
				_step_pad(h)
	else:
		h.ground = false
	if h.p.y < -20.0 or (step == Step.GUARDIAN and h.p.y < 24.0):
		_bubble(h)
	elif act and h.cool <= 0.0:
		_cast(h)

func _cast(h: Hero) -> void:
	h.cool = 0.4
	var dir := Vector3(h.face.x, 0, h.face.y)
	var best := 13.0
	var from := h.p + Vector3(0, 1.0, 0)
	for t in _targets():  # ayuda a apuntar
		var d: Vector3 = t - from
		if d.length() < best and Vector2(d.x, d.z).normalized().dot(h.face) > 0.55:
			best = d.length()
			dir = d.normalized()
	shots.append([from + dir * 0.7, dir * 21.0, 0.75, h])
	events.append(["cast", from, h.color])

func _targets() -> Array:
	var out := []
	for s in shadows:
		if step == Step.LANTERNS and s.away <= 0.0:
			out.append(Vector3(s.p.x, ValleyMap.height(s.p.x, s.p.y) + 0.8, s.p.y))
	if step == Step.GUARDIAN and boss_mode == "stuck":
		out.append(crystal())
	return out

func _slide(h: Hero, dt: float) -> void:
	var q := Vector2(h.p.x + h.v.x * dt, h.p.z + h.v.z * dt)
	if step == Step.GUARDIAN:
		var d := q - ValleyMap.ARENA
		if d.length() > ValleyMap.ARENA_R - 1.0:
			q = ValleyMap.ARENA + d.limit_length(ValleyMap.ARENA_R - 1.0)
		var b := q - (ValleyMap.ARENA + Vector2(0, -11))
		if b.length() < 5.5:
			q = ValleyMap.ARENA + Vector2(0, -11) + b.normalized() * 5.5
	else:
		q.x = clampf(q.x, -20.0, minf(wall() - 1.6, 402.0))
		q.y = clampf(q.y, -ValleyMap.HALF, ValleyMap.HALF)
	for s in ValleyMap.near(q.x):
		if s[3] == "trunk" or ValleyMap.top_of(s) > h.p.y + 0.55:
			var d: Vector2 = q - s[0]
			var r: float = s[1] + (0.45 if s[3] == "trunk" else 0.1)
			if d.length_squared() < r * r:
				q = s[0] + d.normalized() * r
	# pared: una subida demasiado empinada no se camina
	if h.ground and ValleyMap.height(q.x, q.y) > h.p.y + 0.5:
		return
	h.p.x = q.x
	h.p.z = q.y
	var low := ValleyMap.height(q.x, q.y)
	if h.p.y < low and not h.swim:
		h.p.y = low

func _swim(h: Hero, dt: float, jump: bool, base: float) -> void:
	h.ground = false
	h.glide = false
	if h.carry == "flame":
		_drop(h)
	var top := -0.75
	h.under = h.p.y < top - 0.5
	var want := 1.6 if h.p.y < top - 0.1 else 0.0
	if h.input.b:
		want = -4.6
	elif h.input.a and h.under:
		want = 5.0
	h.v.y = lerpf(h.v.y, want, 1.0 - exp(-6.0 * dt))
	if jump and not h.under:
		h.v.y = JUMP * 0.95
		h.p.y = -0.3
		events.append(["splash", h.p])
	h.p.y = maxf(h.p.y + h.v.y * dt, base + 0.1)
	if h.p.y > top and h.v.y < 3.0:
		h.p.y = top
	if h.under:
		h.air -= dt
		if h.air <= 0.0:
			_bubble(h)
	else:
		h.air = minf(AIR, h.air + dt * 8.0)

## Quienes están en el mismo lugar se corren suavemente, así se ve a cada persona.
func _apart(dt: float) -> void:
	for i in heroes.size():
		for j in range(i + 1, heroes.size()):
			var a: Hero = heroes[i]
			var b: Hero = heroes[j]
			var d := Vector2(a.p.x - b.p.x, a.p.z - b.p.z)
			if a.bubble > 0.0 or b.bubble > 0.0 or absf(a.p.y - b.p.y) > 1.5 or d.length() >= 1.15:
				continue
			var push := (d.normalized() if d.length() > 0.01 else Vector2.from_angle(i * 2.4 + j)) * (1.15 - d.length()) * minf(0.5, 7.0 * dt)
			for q in [[a, push], [b, -push]]:
				var keep: Vector3 = q[0].v
				q[0].v = Vector3(q[1].x, 0, q[1].y)
				_slide(q[0], 1.0)  # con los mismos límites que al caminar
				q[0].v = keep

func _group() -> void:
	var mid := Vector3.ZERO
	var m := 0
	for h in heroes:
		if h.bubble <= 0.0 and not h.auto:
			mid += h.p
			m += 1
	if m == 0:  # todos en burbuja, o sólo pilotos automáticos
		for h in heroes:
			if h.bubble <= 0.0:
				mid += h.p
				m += 1
	if m > 0:
		center = mid / m
	for h in heroes:
		if h.bubble <= 0.0 and Vector2(h.p.x - center.x, h.p.z - center.z).length() > LEASH and step != Step.GUARDIAN:
			_bubble(h)

func _bubble(h: Hero) -> void:
	_drop(h)
	h.bubble = BUBBLE
	events.append(["bubble", h.p, h.name])

func _drop(h: Hero) -> void:
	if h.carry == "fruit":
		for i in got:
			if got[i] is Hero and got[i] == h:
				got.erase(i)
				break
	if h.carry != "":
		events.append(["drop", h.p, h.carry])
	h.carry = ""

func hurt(h: Hero, from: Vector2) -> void:
	if h.safe > 0.0 or h.bubble > 0.0:
		return
	h.hearts -= 1
	h.hits += 1
	h.safe = 1.6
	var d := (Vector2(h.p.x, h.p.z) - from).normalized() * 9.0
	h.v = Vector3(d.x, 5.0 if not h.swim else 1.0, d.y)
	h.ground = false
	events.append(["ouch", h.p, h.color])
	if h.carry == "flame":
		_drop(h)
	if h.hearts <= 0:
		_bubble(h)

# ---------------------------------------------------------------- criaturas y magia

func _shadows(dt: float) -> void:
	if step != Step.LANTERNS:
		return
	for s in shadows:
		s.t += dt
		if s.away > 0.0:
			s.away -= dt
			if s.away <= 0.0:
				s.p = s.home
			continue
		var goto: Vector2 = s.home + Vector2(cos(s.t * 0.5), sin(s.t * 0.7)) * 5.0
		var speed := 2.2
		var best := 9.0
		for h in heroes:
			var d := Vector2(h.p.x, h.p.z).distance_to(s.p)
			if h.bubble <= 0.0 and d < best and h.p.y < ValleyMap.height(s.p.x, s.p.y) + 2.2:
				best = d
				goto = Vector2(h.p.x, h.p.z)
				speed = 4.3
				if d < 1.2:
					hurt(h, s.p)
		if Vector2(s.p - ValleyMap.FIRE).length() < 7.0:  # la fogata las espanta
			goto = s.home
		s.p += (goto - s.p).limit_length(1.0) * speed * dt

func _shoot(dt: float) -> void:
	for i in range(shots.size() - 1, -1, -1):
		var q: Array = shots[i]
		q[0] += q[1] * dt
		q[2] -= dt
		var hit := false
		if step == Step.LANTERNS:
			for s in shadows:
				if s.away <= 0.0 and Vector2(q[0].x, q[0].z).distance_to(s.p) < 1.4:
					s.away = 16.0
					hit = true
					q[3].helped += 1
					events.append(["butterfly", q[0]])
					break
		if not hit and step == Step.GUARDIAN and boss_mode == "stuck" and q[0].distance_to(crystal()) < 2.0:
			hit = true
			boss_hp -= 1.0
			q[3].helped += 1
			events.append(["crack", q[0]])
		if hit or q[2] <= 0.0:
			shots.remove_at(i)

func _stars() -> void:
	for i in stars.size():
		if star_got.has(i):
			continue
		for h in heroes:
			if h.bubble <= 0.0 and (h.p + Vector3(0, 0.8, 0)).distance_to(stars[i]) < 1.7:
				star_got[i] = true
				h.stars += 1
				events.append(["star", stars[i]])
				break

# ---------------------------------------------------------------- misiones

func spot(list: Array, i: int) -> Vector3:
	var q: Vector2 = list[i]
	return Vector3(q.x, ValleyMap.floor_at(q.x, q.y, 90.0)[0] + 0.9, q.y)

func _collect(list: Array, reach: float, what: String) -> void:
	for i in list.size():
		if got.has(i):
			continue
		var at := spot(list, i)
		for h in heroes:
			if h.bubble <= 0.0 and (h.p + Vector3(0, 0.8, 0)).distance_to(at) < reach:
				got[i] = true
				h.helped += 1
				events.append(["got", at, what, got.size()])
				break
	if got.size() == list.size():
		_next()

func _lanterns(dt: float) -> void:
	for h in heroes:
		if h.bubble > 0.0:
			continue
		var q := Vector2(h.p.x, h.p.z)
		if h.carry == "" and q.distance_to(ValleyMap.FIRE) < 2.6:
			h.carry = "flame"
			h.carry_t = FLAME
			events.append(["flame", h.p])
		if h.carry != "flame":
			continue
		h.carry_t -= dt
		if q.distance_to(ValleyMap.FIRE) < 2.6:
			h.carry_t = FLAME
		if h.carry_t <= 0.0:
			_drop(h)
			continue
		for i in ValleyMap.LANTERNS.size():
			var at := spot(ValleyMap.LANTERNS, i)
			if not got.has(i) and (h.p + Vector3(0, 0.9, 0)).distance_to(at) < 2.4:
				got[i] = true
				h.helped += 2
				h.carry = ""
				events.append(["got", at + Vector3(0, 1.6, 0), "lantern", got.size()])
				break
	if got.size() == ValleyMap.LANTERNS.size():
		_next()

func _new_song() -> void:
	song = []
	for i in 3 + song_round:
		var k := rng.randi() % 5
		while i > 0 and k == song[-1]:
			k = rng.randi() % 5
		song.append(k)
	song_done = 0
	song_at = 0
	song_t = -1.6

func _song(dt: float) -> void:
	if song_at < 0:
		return
	var before := song_t
	song_t += dt
	if before < 0.0 and song_t >= 0.0:
		events.append(["note", song[song_at], false])
	if song_t >= 0.85:
		song_t = 0.0
		song_at += 1
		if song_at >= song.size():
			song_at = -1
			events.append(["your_turn"])
		else:
			events.append(["note", song[song_at], false])

func _step_pad(h: Hero) -> void:
	if step != Step.SONG or song_at >= 0:
		return
	for i in 5:
		if Vector2(h.p.x, h.p.z).distance_to(ValleyMap.PADS[i]) > 1.75:
			continue
		if i != song[song_done]:
			events.append(["wrong", h.p])
			song_done = 0
			song_at = 0
			song_t = -1.8
			return
		events.append(["note", i, true])
		h.helped += 1
		song_done += 1
		if song_done == song.size():
			song_round += 1
			events.append(["got", h.p + Vector3.UP, "song", song_round])
			if song_round >= SONGS:
				_next()
			else:
				_new_song()
		return

func jelly(i: int) -> Vector3:  # medusas: suben y bajan
	var q := ValleyMap.LAKE + Vector2.from_angle(i * 2.4) * Vector2(9.0 + i * 3.1, 5.0 + i * 1.5)
	var low := ValleyMap.height(q.x, q.y) + 1.2
	return Vector3(q.x + sin(time * 0.4 + i) * 2.0, lerpf(low, -1.6, 0.5 + 0.5 * sin(time * 0.6 + i * 1.7)), q.y)

const JELLIES := 9

func _on_turtle(h: Hero) -> bool:
	return turtle_up and step == Step.TURTLE and Vector2(h.p.x, h.p.z).distance_to(turtle) < 5.4 and h.p.y > 0.6

func _turtle(dt: float) -> void:
	var here := heroes.filter(func(h): return h.bubble <= 0.0)
	var on := here.filter(func(h): return _on_turtle(h) and h.ground)
	if not turtle_go:
		if not on.is_empty():
			turtle_wait += dt
		if not here.is_empty() and (on.size() == here.size() or turtle_wait > 15.0):
			turtle_go = true
			for h in heroes:
				if not on.has(h):  # los rezagados suben en burbuja
					h.bubble = minf(BUBBLE, 1.2)
			events.append(["turtle"])
		return
	var to := ValleyMap.LANDING + Vector2(-10.5, 0)
	var way := to - turtle
	var go := way.limit_length(5.2 * dt)
	turtle += go
	for h in heroes:
		if _on_turtle(h) or h.bubble > 0.0:
			h.p += Vector3(go.x, 0, go.y)
	if way.length() < 0.3:
		_next()

func _fruits() -> void:
	for h in heroes:
		if h.bubble > 0.0:
			continue
		if h.carry == "":
			for i in ValleyMap.FRUITS.size():
				if not got.has(i) and (h.p + Vector3(0, 0.8, 0)).distance_to(spot(ValleyMap.FRUITS, i)) < 1.8:
					got[i] = h  # la lleva alguien
					h.carry = "fruit"
					events.append(["fruit", h.p])
					break
		elif Vector2(h.p.x, h.p.z).distance_to(ValleyMap.NEST) < 5.0:
			for i in got:
				if got[i] is Hero and got[i] == h:
					got[i] = true
			h.carry = ""
			h.helped += 2
			events.append(["got", h.p + Vector3.UP, "fruit", fed()])
	if fed() == ValleyMap.FRUITS.size():
		_next()

func fed() -> int:
	return got.values().filter(func(q): return q is bool).size()

# ---------------------------------------------------------------- vuelo en dragón

func _make_flight() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 77
	var d := 140.0
	var at := Vector2.ZERO
	while d < FLY_LENGTH - 160.0:
		var t := d / FLY_LENGTH
		at = (at + Vector2(r.randf_range(-9, 9), r.randf_range(-4.5, 4.5))).clamp(-FLY_BOX * 0.75, FLY_BOX * 0.75)
		rings.append([d, at, false])
		if t > 0.33 and t < 0.68 and r.randf() < 0.75:  # cañón de cristal
			var side := -1.0 if at.x > 0.0 else 1.0
			pillars.append([d + 32.0, side * r.randf_range(2.0, 13.0), r.randf_range(2.0, 3.4)])
		if t > 0.16 and r.randf() < (0.35 if t < 0.68 else 0.8):
			foes.append([d + 48.0, Vector2(r.randf_range(-12, 12), r.randf_range(-5, 6)), true, r.randf() * TAU])
		if t > 0.7 and r.randf() < 0.7:
			bolts.append([d + 20.0, r.randf_range(-14, 14), 0.0])
		d += lerpf(70.0, 58.0, t)

func _fly(dt: float) -> void:
	dist += FLY_SPEED * dt
	for h in heroes:
		if h.auto:
			_think_fly(h)
		h.safe = maxf(0.0, h.safe - dt)
		h.cool = maxf(0.0, h.cool - dt)
		h.roll = maxf(0.0, h.roll - dt)
		var stick := Vector2(h.input.x, -h.input.y).limit_length(1.0)
		if h.input.a and not h.a_was and h.roll <= 0.0:
			h.roll = 0.7
			h.fv += (stick if stick.length() > 0.3 else Vector2(0, 1)) * 16.0
			events.append(["flap", h.f, h.color])
		h.a_was = h.input.a
		h.fv = h.fv.lerp(stick * Vector2(15, 11), 1.0 - exp(-4.5 * dt))
		h.f = (h.f + h.fv * dt).clamp(-FLY_BOX, FLY_BOX)
		if h.input.b and h.cool <= 0.0:
			h.cool = 0.28
			shots.append([Vector3(h.f.x, h.f.y, dist + 3.0), Vector3(h.fv.x * 0.15, h.fv.y * 0.15, FLY_SPEED + 62.0), 1.1, h])
			events.append(["fire", h.f, h.color])
	for i in range(heroes.size()):  # no se pisan entre sí
		for j in range(i + 1, heroes.size()):
			var d: Vector2 = heroes[i].f - heroes[j].f
			if d.length() < 2.6:
				var push := (d.normalized() if d.length() > 0.01 else Vector2.RIGHT) * (2.6 - d.length()) * 3.0 * dt
				heroes[i].f += push
				heroes[j].f -= push
	for q in rings:
		if q[0] <= dist and q[0] > dist - FLY_SPEED * dt:  # justo ahora
			for h in heroes:
				if h.f.distance_to(q[1]) < 3.7 * ring_size():
					if not q[2]:
						events.append(["ring", q[1]])
					q[2] = true
					h.stars += 1
	for q in pillars:
		if absf(q[0] - dist) < 1.4:
			for h in heroes:
				if absf(h.f.x - q[1]) < q[2] + 0.6:
					_bump(h, signf(h.f.x - q[1]))
	for q in foes:
		q[3] += dt
		if q[2] and absf(q[0] - dist) < 1.3:
			for h in heroes:
				if h.f.distance_to(foe_at(q)) < 2.1:
					_bump(h, signf(h.f.x - q[1].x))
	for q in bolts:
		if q[2] <= 0.0 and q[0] - dist < 46.0:
			q[2] = 0.001
			events.append(["warn_bolt", q[1], q[0]])
		elif q[2] > 0.0 and absf(q[0] - dist) < 1.4:
			for h in heroes:
				if absf(h.f.x - q[1]) < 1.7:
					_bump(h, signf(h.f.x - q[1]))
	for i in range(shots.size() - 1, -1, -1):
		var s: Array = shots[i]
		s[0] += s[1] * dt
		s[2] -= dt
		var hit := false
		for q in foes:
			if q[2] and absf(q[0] - s[0].z) < 3.0 and foe_at(q).distance_to(Vector2(s[0].x, s[0].y)) < 2.5:
				q[2] = false
				hit = true
				s[3].helped += 1
				events.append(["poof", foe_at(q), q[0]])
				break
		if hit or s[2] <= 0.0:
			shots.remove_at(i)
	if dist >= FLY_LENGTH:
		shots.clear()
		_next()

## Con más gente los aros son más grandes: así pasan varios a la vez.
func ring_size() -> float:
	return 1.0 + 0.07 * (heroes.size() - 1)

func foe_at(q: Array) -> Vector2:
	return q[1] + Vector2(sin(q[3] * 0.9) * 3.0, cos(q[3] * 1.3) * 1.2)

## En el vuelo un golpe no elimina: te corre y perdés una estrella.
func _bump(h: Hero, side: float) -> void:
	if h.safe > 0.0 or h.roll > 0.25:
		return
	h.safe = 1.4
	h.hits += 1
	h.stars = maxi(0, h.stars - 1)
	h.fv += Vector2((side if side != 0.0 else 1.0) * 17.0, 3.0)
	events.append(["bump", h.f, h.color])

# ---------------------------------------------------------------- el guardián de piedra

func crystal() -> Vector3:
	return Vector3(boss_hand.x, 30.0 + 1.6, boss_hand.y)

func _boss_crystal() -> void:
	boss_max = 8.0 + 6.0 * heroes.size() + 3.0 * boss_phase
	boss_hp = boss_max

func _boss_enter(m: String) -> void:
	boss_mode = m
	boss_t = 0.0
	events.append(["boss", m])
	if m == "raise":
		var up := heroes.filter(func(h): return h.bubble <= 0.0)
		var h: Hero = up[rng.randi() % up.size()] if not up.is_empty() else heroes[0]
		var d := Vector2(h.p.x, h.p.z) - ValleyMap.ARENA
		boss_hand = ValleyMap.ARENA + d.limit_length(12.0)
		if boss_hand.distance_to(ValleyMap.ARENA + Vector2(0, -11)) < 7.0:
			boss_hand = ValleyMap.ARENA + Vector2(0, -3)

func _guardian(dt: float) -> void:
	boss_t += dt
	var hurry := 1.0 - 0.16 * boss_phase
	match boss_mode:
		"wake":
			if boss_t > 4.0:
				_boss_enter("raise")
		"raise":  # levanta el puño: la marca avisa dónde cae
			if boss_t > 1.7 * hurry:
				for h in heroes:
					if h.bubble <= 0.0 and Vector2(h.p.x, h.p.z).distance_to(boss_hand) < 3.6:
						hurt(h, boss_hand)
				waves.append([boss_hand, 2.0])
				if boss_phase == 2:
					waves.append([boss_hand, -4.0])
				_boss_enter("stuck")
		"stuck":  # el puño quedó clavado: el cristal está al alcance
			if boss_hp <= 0.0:
				boss_phase += 1
				events.append(["got", crystal(), "crystal", boss_phase])
				if boss_phase >= 3:
					waves.clear()
					rocks.clear()
					_next()
					return
				_boss_crystal()
				_boss_enter("rain")
			elif boss_t > 5.0:
				_boss_enter("rain")
		"rain":  # piedras que caen; las sombras avisan
			var count := 3 + boss_phase * 2 + heroes.size() / 2
			if fmod(boss_t, 0.42) < dt and rocks.size() < count and boss_t < 2.6:
				var h: Hero = heroes[rng.randi() % heroes.size()]
				var at := Vector2(h.p.x, h.p.z) + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, 5.0)
				at = ValleyMap.ARENA + (at - ValleyMap.ARENA).limit_length(ValleyMap.ARENA_R - 2.0)
				rocks.append([at, 1.5])
				events.append(["warn_rock", at])
			if boss_t > 4.4 * hurry:
				_boss_enter("raise")
	for i in range(waves.size() - 1, -1, -1):
		var w: Array = waves[i]
		w[1] += 10.5 * dt
		if w[1] > 36.0:
			waves.remove_at(i)
			continue
		for h in heroes:
			if h.bubble <= 0.0 and w[1] > 0.0 and absf(Vector2(h.p.x, h.p.z).distance_to(w[0]) - w[1]) < 0.7 and h.p.y < 30.75:
				hurt(h, w[0])
	for i in range(rocks.size() - 1, -1, -1):
		rocks[i][1] -= dt
		if rocks[i][1] <= 0.0:
			for h in heroes:
				if h.bubble <= 0.0 and Vector2(h.p.x, h.p.z).distance_to(rocks[i][0]) < 2.1:
					hurt(h, rocks[i][0])
			events.append(["rock", rocks[i][0]])
			rocks.remove_at(i)
	if heroes.all(func(h): return h.bubble > 0.0) and boss_hp < boss_max:
		boss_hp = boss_max  # se recompone si cayó todo el grupo
		events.append(["boss_heal"])

func results() -> Array:
	var out := heroes.map(func(h): return {"id": h.id, "name": h.name, "kind": h.kind, "color": h.color, "stars": h.stars, "helped": h.helped, "score": h.stars * 10 + h.helped * 5})
	out.sort_custom(func(a, b): return a.score > b.score)
	for i in out.size():
		out[i].place = 1 if i == 0 else (out[i - 1].place if out[i].score == out[i - 1].score else i + 1)
	return out

# ---------------------------------------------------------------- piloto automático

func _think(h: Hero, dt: float) -> void:
	var to := center
	var me := Vector2(h.p.x, h.p.z)
	var a := false
	var b := false
	var turn := heroes.find(h)
	match step:
		Step.LIGHTS: to = _aim(h, ValleyMap.LIGHTS, turn)
		Step.LANTERNS:
			to = Vector3(ValleyMap.FIRE.x, 0, ValleyMap.FIRE.y) if h.carry == "" else _aim(h, ValleyMap.LANTERNS, turn)
			for s in shadows:
				if s.away <= 0.0 and s.p.distance_to(me) < 7.0 and h.cool <= 0.0:
					h.face = (s.p - me).normalized()
					b = not h.b_was
		Step.SONG:
			if song_at < 0 and turn == 0:
				var q: Vector2 = ValleyMap.PADS[song[song_done]]
				to = Vector3(q.x, 0, q.y)
				if me.distance_to(q) < 0.8:
					a = h.ground and not h.a_was
				elif me.distance_to(ValleyMap.PADS[2]) < 9.0:  # por atrás, sin pisar las otras
					pass
			else:
				to = Vector3(177, 0, 2 + turn)
		Step.PEARLS:
			to = _aim(h, ValleyMap.PEARLS, turn)
			b = h.swim and h.air > 4.0 and me.distance_to(Vector2(to.x, to.z)) < 7.0 and h.p.y > to.y - 0.8
			if h.swim and h.air < 4.0:
				a = h.under
				h.stuck = 1.2
			elif h.stuck > 0.0:
				h.stuck -= dt
				b = false
		Step.TURTLE:
			to = Vector3(turtle.x, 0, turtle.y)
			a = h.swim and not h.a_was or (h.ground and h.p.y < 1.4 and me.distance_to(turtle) < 8.0 and not h.a_was)
			if _on_turtle(h):
				a = false
		Step.FRUITS:
			to = Vector3(ValleyMap.NEST.x, 0, ValleyMap.NEST.y) if h.carry == "fruit" or got.size() == ValleyMap.FRUITS.size() else _aim(h, ValleyMap.FRUITS, turn)
		Step.GUARDIAN:
			to = Vector3(ValleyMap.ARENA.x + turn * 1.5 - 4.0, 0, ValleyMap.ARENA.y + 9.0)
			if boss_mode == "stuck":
				to = Vector3(boss_hand.x, 0, boss_hand.y) + Vector3(sin(turn * 1.3), 0, 1.0).normalized() * 6.0
				if me.distance_to(boss_hand) < 11.0:
					h.face = (boss_hand - me).normalized()
					b = not h.b_was and h.cool <= 0.0
			elif boss_mode == "raise" and me.distance_to(boss_hand) < 5.0:
				var off := me + (me - boss_hand + Vector2(0.1, 0.1)).normalized() * 6.0
				to = Vector3(off.x, 0, off.y)
			for r in rocks:
				if r[0].distance_to(me) < 3.0:
					var off: Vector2 = me + (me - r[0] + Vector2(0.1, 0)).normalized() * 5.0
					to = Vector3(off.x, 0, off.y)
			for w in waves:
				var gap := me.distance_to(w[0]) - float(w[1])
				a = a or (gap > 0.0 and gap < 2.6)
	var d := Vector2(to.x, to.z) - me
	if step in [Step.LIGHTS, Step.LANTERNS, Step.FRUITS] and h.ground and d.length() < 4.6 and to.y - h.p.y > 1.3 and not h.a_was:
		a = true  # escalón bajo: se sube de un salto
	# trabado contra algo: rodea y salta
	if step != Step.GUARDIAN and step != Step.PEARLS:
		h.stuck = h.stuck + dt if d.length() > 1.5 and Vector2(h.v.x, h.v.z).length() < 2.0 else maxf(0.0, h.stuck - dt * 0.5)
		if h.stuck > 0.4:
			d = d.rotated(1.25 if (turn + int(time / 3.0)) % 2 == 0 else -1.25)
			a = a or (step != Step.SONG and h.ground and not h.a_was)
	var fix := h.face
	h.input = {"x": 0.0, "y": 0.0, "a": a, "b": b}
	if d.length() > 0.35:
		d = d.limit_length(1.0) if b and step == Step.GUARDIAN else d.normalized() * minf(1.0, 0.35 + d.length())
		h.input.x = d.x
		h.input.y = d.y
	if b and not h.swim:
		h.face = fix
		h.input.x = fix.x * 0.2
		h.input.y = fix.y * 0.2

## Próximo objetivo sin resolver; si está alto, primero va al hongo que lo alcanza.
func _aim(h: Hero, list: Array, turn: int) -> Vector3:
	var best := 1e9
	var pick := -1
	for i in list.size():
		if not got.has(i):
			var d: float = Vector2(h.p.x, h.p.z).distance_to(list[i]) + (i * 7 + turn * 13) % 11
			if d < best:
				best = d
				pick = i
	if pick < 0:
		return center
	var at := spot(list, pick)
	if h.sprung:  # en el aire: espera arriba del hongo hasta pasar el borde
		return at if h.p.y > at.y - 1.6 else Vector3(h.p.x, 0, h.p.z)
	if at.y - h.p.y > 2.4 and not h.swim and at.y > 0.0:
		for q in ValleyMap.near(at.x) + ValleyMap.near(at.x - 6.0):
			if q[3] == "bounce" and q[0].distance_to(list[pick]) < 8.0:
				if h.ground and Vector2(h.p.x, h.p.z).distance_to(q[0]) < 2.4:
					h.v.y = JUMP
					h.ground = false
				return Vector3(q[0].x, 0, q[0].y)
	return at

func _think_fly(h: Hero) -> void:
	var to := Vector2((heroes.find(h) - (heroes.size() - 1) * 0.5) * 3.0, 0)
	for q in rings:
		if q[0] > dist and not q[2]:
			to = q[1] + Vector2(heroes.find(h) * 2.8, 0) * (1.0 if heroes.find(h) % 2 == 0 else -1.0)
			break
	for q in pillars:
		if q[0] > dist - 2.0 and q[0] - dist < 26.0 and absf(h.f.x - q[1]) < q[2] + 2.0:
			to.x = q[1] + (q[2] + 4.0) * (signf(h.f.x - q[1]) if absf(h.f.x - q[1]) > 0.1 else 1.0)
	var fire := false
	for q in foes:
		if q[2] and q[0] - dist > 4.0 and q[0] - dist < 70.0 and foe_at(q).distance_to(h.f) < 3.0:
			fire = true
	var d := (to - h.f).limit_length(3.0) / 3.0
	h.input = {"x": d.x, "y": -d.y, "a": false, "b": fire}

## Lo próximo que hay que alcanzar (para la flecha). Vector3.INF = nada que señalar.
func target(from: Vector3) -> Vector3:
	var list: Array = {0: ValleyMap.LIGHTS, 1: ValleyMap.LANTERNS, 3: ValleyMap.PEARLS, 5: ValleyMap.FRUITS}.get(step, [])
	if step == Step.LANTERNS and not heroes.any(func(h): return h.carry == "flame"):
		return Vector3(ValleyMap.FIRE.x, 2.5, ValleyMap.FIRE.y)
	if step == Step.FRUITS and (got.size() == list.size() or heroes.all(func(h): return h.carry == "fruit")):
		return Vector3(ValleyMap.NEST.x, 15.0, ValleyMap.NEST.y)
	if step == Step.SONG:
		return Vector3(ValleyMap.PADS[2].x, 2.5, ValleyMap.PADS[2].y)
	if step == Step.TURTLE and not turtle_go:
		return Vector3(turtle.x, 2.0, turtle.y)
	var best := Vector3.INF
	for i in list.size():
		if not got.has(i):
			var at := spot(list, i)
			if best == Vector3.INF or at.distance_squared_to(from) < best.distance_squared_to(from):
				best = at
	return best
