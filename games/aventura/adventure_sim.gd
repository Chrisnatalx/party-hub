## Reglas del capítulo 1, El Valle Dormido (sin dibujo): caminar, saltar, planear, nadar y sus
## misiones. Nadie pierde del todo: quien se queda sin corazones viaja unos segundos en
## una burbuja y vuelve con el grupo. Lo que pasa se avisa en `events`; la vista los vacía.
class_name AdventureSim
extends AdventureBase

enum Step { LIGHTS, LANTERNS, SONG, PEARLS, TURTLE, FRUITS, FLIGHT, GUARDIAN, DONE }

const BOUNCE := 16.0
const FLAME := 24.0  # segundos que dura el fuego en la mano
const SONGS := 4
const TWIN_TIME := 9.0  # segundos que un farol doble espera la segunda llama
const TWIN_TRIES := 2  # si no llegó nadie estas veces, alcanza con una llama
const CHORD_TRIES := 3
## Frutas del nido: cada dragón pide la suya con un acertijo.
const FRUIT_CLUES := [
	["Del color de lo que late en el pecho", "Del color de una frutilla madura", "Del color de un camión de bomberos"],
	["Del color del mar profundo", "Del color del cielo sin nubes", "Del color de un arándano"],
	["Del color de un limón", "Del color de un pollito", "Del color de una banana"],
]
const FRUIT_NAMES := ["la frutilla", "el mar", "el limón"]
const SHADOWS := [Vector2(108, -4), Vector2(118, 6), Vector2(126, -15), Vector2(132, 12), Vector2(140, -2), Vector2(147, -10)]
class Shadow:
	var home := Vector2.ZERO
	var p := Vector2.ZERO
	var away := 0.0  # > 0: disuelta, vuelve después
	var t := 0.0

var shadows: Array = []
var twins: Array = []  # faroles que piden dos llamas
var half := {}  # farol doble -> segundos que le quedan a la primera llama
var _late := {}  # farol doble -> veces que se apagó esperando
var fruit_kind: Array = []  # color de cada fruta
var wishes: Array = []  # lo que pide cada dragón: [color, acertijo]
var riddle_t := 0.0
var song: Array = []
var song2: Array = []  # segunda flor de cada nota, o -1: esas se tocan de a dos
var _touch: Array = []  # primera flor de un acorde: [quién, flor, cuándo]
var _played := {}  # flor -> cuándo sonó: rebotar enseguida sobre ella no cuenta
var _solo := 0
var song_round := 0
var song_at := -1  # nota que se está mostrando; -1 = toca la gente
var song_t := 0.0
var song_done := 0
# tortuga
var turtle := Vector2(217, 6)
var turtle_up := false
var turtle_go := false
var turtle_wait := 0.0
var boss_mode := "sleep"
var boss_t := 0.0
var boss_phase := 0
var boss_hp := 0.0
var boss_max := 1.0
var boss_hand := Vector2.ZERO
var waves: Array = []  # [centro, radio]
var rocks: Array = []  # [punto, falta]
func begin(at: int = 0) -> void:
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
		Step.LANTERNS:
			twins = [] if heroes.size() < 2 else ([2, 5] if heroes.size() < 5 else [0, 2, 3, 5])
			half = {}
			_late = {}
		Step.FRUITS: _make_wishes()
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

func leash() -> float:
	return 32.0 if step == Step.FRUITS else LEASH  # la fruta y el nido pueden quedar lejos

func flying() -> bool:
	return step == Step.FLIGHT

func last_step() -> int:
	return Step.DONE

func in_arena() -> bool:
	return step == Step.GUARDIAN

func shown_count() -> int:
	return fed() if step == Step.FRUITS else done_count()

func buttons(h: Hero) -> Array:
	if flying():
		return ["Pirueta", "Fuego"]
	return ["Subir", "Bucear"] if h.swim else ["Saltar", "Magia"]

func boss_bar() -> Array:
	return [boss_hp / boss_max, boss_mode == "stuck"] if step == Step.GUARDIAN and boss_mode != "wake" else []

func hint() -> Array:
	if step == Step.LANTERNS and twins.any(func(i): return not got.has(i)):
		return ["¡Rápido, otra llama!", Color("ffd27a")] if not half.is_empty() else ["Los faroles violetas piden dos llamas casi juntas", Color("d9b0ff")]
	if step == Step.FRUITS:
		var w := wish()
		return [] if w.is_empty() else ["“%s”   %d / 2" % [w[1], fed() % 2], Color("ffe0a0")]
	if step != Step.SONG:
		return []
	if chord():
		return ["¡De a dos!   Dos flores a la vez   %d / %d" % [song_done, song.size()], Color("d9b0ff")]
	return ["Escuchen…", Color("9fd0ff")] if song_at >= 0 else ["¡Ahora ustedes!   %d / %d" % [song_done, song.size()], Color("9dffb0")]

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
		Step.FRUITS: _fruits(dt)
		Step.GUARDIAN: _guardian(dt)

# ---------------------------------------------------------------- moverse

func floor_y(x: float, z: float, y: float) -> float:
	return ValleyMap.floor_at(x, z, y)[0]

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
	_drive(h, stick * fast, 13.0 if h.ground else (6.5 if h.swim else 7.5), dt)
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
	_short_hop(h, GRAVITY, dt)
	if h.glide:
		h.v.y = maxf(h.v.y, -2.6)
	if _leaps(h, jump, dt):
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

func _drop(h: Hero) -> void:
	if h.carry == "fruit":
		for i in got:
			if got[i] is Hero and got[i] == h:
				got.erase(i)
				break
	if h.carry != "":
		events.append(["drop", h.p, h.carry])
	h.carry = ""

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
				h.carry = ""
				h.helped += 1
				if twins.has(i) and not half.has(i) and _late.get(i, 0) < TWIN_TRIES:
					half[i] = TWIN_TIME
					events.append(["half", at + Vector3(0, 1.6, 0)])
					break
				half.erase(i)
				got[i] = true
				h.helped += 1
				events.append(["got", at + Vector3(0, 1.6, 0), "lantern", got.size()])
				break
	for i in half.keys():
		half[i] -= dt
		if half[i] <= 0.0:
			half.erase(i)
			_late[i] = _late.get(i, 0) + 1
			events.append(["fade", spot(ValleyMap.LANTERNS, i) + Vector3(0, 1.6, 0)])
	if got.size() == ValleyMap.LANTERNS.size():
		_next()

func _new_song() -> void:
	song = []
	song2 = []
	_touch = []
	_solo = 0
	for i in 3 + song_round:
		var k := rng.randi() % 5
		while i > 0 and (k == song[-1] or k == song2[-1]):
			k = rng.randi() % 5
		song.append(k)
		song2.append(-1)
		if i >= song_round + 3 - chords():  # los acordes van al final
			var other := rng.randi() % 5
			while other == k or (i > 0 and (other == song[-2] or other == song2[-2])):
				other = rng.randi() % 5
			song2[i] = other
	song_done = 0
	song_at = 0
	song_t = -1.6

## Cuántas notas de esta vuelta se tocan de a dos.
func chords() -> int:
	if heroes.size() < 2:
		return 0
	return (song_round + 1) / 2 + (1 if heroes.size() >= 5 else 0)

## Le toca a la gente y la nota que sigue es de a dos.
func chord() -> bool:
	return step == Step.SONG and song_at < 0 and song_done < song.size() and song2[song_done] >= 0 and _solo < CHORD_TRIES

func _sound(i: int, human: bool) -> void:
	events.append(["note", song[i], human])
	if song2[i] >= 0:
		events.append(["note", song2[i], human])

func _song(dt: float) -> void:
	if not _touch.is_empty() and time - _touch[2] > PAIR_TIME:
		_touch = []
		_solo += 1
	if song_at < 0:
		return
	var before := song_t
	song_t += dt
	if before < 0.0 and song_t >= 0.0:
		_sound(song_at, false)
	if song_t >= 0.85:
		song_t = 0.0
		song_at += 1
		if song_at >= song.size():
			song_at = -1
			events.append(["your_turn"])
		else:
			_sound(song_at, false)

func _step_pad(h: Hero) -> void:
	if step != Step.SONG or song_at >= 0:
		return
	for i in 5:
		if Vector2(h.p.x, h.p.z).distance_to(ValleyMap.PADS[i]) > 1.75:
			continue
		if time - _played.get(i, -9.0) < 0.9:  # todavía está sonando
			return
		var pair: int = song2[song_done]
		if i != song[song_done] and i != pair:
			_touch = []
			events.append(["wrong", h.p])
			song_done = 0
			song_at = 0
			song_t = -1.8
			return
		if chord() and (_touch.is_empty() or _touch[0] == h or _touch[1] == i):
			_touch = [h, i, time]
			events.append(["note", i, true])
			return
		if _touch.is_empty():
			_sound(song_done, true)
		else:
			events.append(["note", i, true])
			_touch[0].helped += 1
		_touch = []
		_solo = 0
		_played[song[song_done]] = time
		_played[pair] = time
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

## Dos frutas de cada color, repartidas al azar, y el orden en que las piden los dragones.
func _make_wishes() -> void:
	fruit_kind = [0, 0, 1, 1, 2, 2]
	var order := [0, 1, 2]
	for list in [fruit_kind, order]:
		for i in range(list.size() - 1, 0, -1):
			var j := rng.randi() % (i + 1)
			var keep: int = list[i]
			list[i] = list[j]
			list[j] = keep
	wishes = []
	for i in 3:
		var c: int = order[i]
		var clue: String = FRUIT_CLUES[c][rng.randi() % 3]
		if i == 1:  # el segundo lo dice al revés
			clue = "Ni como %s ni como %s" % [FRUIT_NAMES[order[0]], FRUIT_NAMES[order[2]]]
		wishes.append([c, clue])
	riddle_t = 0.0

func wish() -> Array:
	return wishes[fed() / 2] if step == Step.FRUITS and fed() < 6 else []

func _fruits(dt: float) -> void:
	riddle_t += dt
	for h in heroes:
		if h.bubble > 0.0:
			continue
		if h.carry == "":
			for i in ValleyMap.FRUITS.size():
				if not got.has(i) and (h.p + Vector3(0, 0.8, 0)).distance_to(spot(ValleyMap.FRUITS, i)) < 1.8:
					got[i] = h  # la lleva alguien
					h.carry = "fruit"
					h.carry_kind = fruit_kind[i]
					events.append(["fruit", h.p])
					break
		elif Vector2(h.p.x, h.p.z).distance_to(ValleyMap.NEST) < 5.0:
			if h.carry_kind != wish()[0]:  # no era esa: estornudo, y vuelve a su árbol
				_drop(h)
				events.append(["sneeze", h.p + Vector3.UP])
				continue
			for i in got:
				if got[i] is Hero and got[i] == h:
					got[i] = true
			h.carry = ""
			if fed() % 2 == 0:
				riddle_t = 0.0
			h.helped += 2
			events.append(["got", h.p + Vector3.UP, "fruit", fed()])
	if fed() == ValleyMap.FRUITS.size():
		_next()

func fed() -> int:
	return got.values().filter(func(q): return q is bool).size()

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
			to = Vector3(ValleyMap.FIRE.x, 0, ValleyMap.FIRE.y) if h.carry == "" else _aim(h, ValleyMap.LANTERNS, turn, _easy_lanterns())
			for s in shadows:
				if s.away <= 0.0 and s.p.distance_to(me) < 7.0 and h.cool <= 0.0:
					h.face = (s.p - me).normalized()
					b = not h.b_was
		Step.SONG:
			if song_at < 0 and (turn == 0 or (turn == 1 and chord())):
				var q: Vector2 = ValleyMap.PADS[song[song_done] if turn == 0 else song2[song_done]]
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
			to = Vector3(ValleyMap.NEST.x, 0, ValleyMap.NEST.y) if h.carry == "fruit" or got.size() == ValleyMap.FRUITS.size() else _aim(h, ValleyMap.FRUITS, turn, _wished())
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

## Faroles por orden: el que ya tiene una llama, los simples y al final uno doble, todos juntos.
func _easy_lanterns() -> Array:
	if not half.is_empty():
		return half.keys()
	var left := range(ValleyMap.LANTERNS.size()).filter(func(i): return not got.has(i))
	var easy := left.filter(func(i): return not twins.has(i))
	return easy if not easy.is_empty() else left.slice(0, 1)

## Frutas libres del color que se pide.
func _wished() -> Array:
	var w := wish()
	return range(ValleyMap.FRUITS.size()).filter(func(i): return not w.is_empty() and fruit_kind[i] == w[0] and not got.has(i))

## Próximo objetivo sin resolver; si está alto, primero va al hongo que lo alcanza.
func _aim(h: Hero, list: Array, turn: int, only: Array = range(99)) -> Vector3:
	var best := 1e9
	var pick := -1
	for i in list.size():
		if not got.has(i) and only.has(i):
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

## Lo próximo que hay que alcanzar (para la flecha). Vector3.INF = nada que señalar.
func target(from: Vector3) -> Vector3:
	var list: Array = {0: ValleyMap.LIGHTS, 1: ValleyMap.LANTERNS, 3: ValleyMap.PEARLS, 5: ValleyMap.FRUITS}.get(step, [])
	if step == Step.LANTERNS and not heroes.any(func(h): return h.carry == "flame"):
		return Vector3(ValleyMap.FIRE.x, 2.5, ValleyMap.FIRE.y)
	if step == Step.FRUITS:
		if _wished().is_empty() or heroes.all(func(h): return h.carry == "fruit"):
			return Vector3(ValleyMap.NEST.x, 15.0, ValleyMap.NEST.y)
		if riddle_t < THINK_TIME:  # no se sopla la respuesta: sólo dónde está la huerta
			return Vector3(350, 6, 0) if from.x < 326.0 else Vector3.INF
	if step == Step.SONG:
		return Vector3(ValleyMap.PADS[2].x, 2.5, ValleyMap.PADS[2].y)
	if step == Step.TURTLE and not turtle_go:
		return Vector3(turtle.x, 2.0, turtle.y)
	var best := Vector3.INF
	for i in list.size():
		if not got.has(i) and (step != Step.FRUITS or _wished().has(i)):
			var at := spot(list, i)
			if best == Vector3.INF or at.distance_squared_to(from) < best.distance_squared_to(from):
				best = at
	return best

