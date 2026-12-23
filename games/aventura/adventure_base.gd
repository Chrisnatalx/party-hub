## Lo común a todos los capítulos (sin dibujo): personas, corazones, burbujas, estrellas, el
## vuelo por aros y la tabla final. Cada capítulo agrega su mapa y sus misiones.
class_name AdventureBase
extends RefCounted

const SPEED := 7.2
const GRAVITY := 22.0
const JUMP := 9.2
const LEASH := 20.0  # más lejos que esto del grupo: burbuja
const HEARTS := 3
const AIR := 15.0
const BUBBLE := 4.0
const PAIR_TIME := 1.6  # margen para hacer algo de a dos "a la vez"
const THINK_TIME := 45.0  # segundos con un acertijo: después la flecha muestra la respuesta
const FLY_SPEED := 27.0
const FLY_LENGTH := 5600.0
const FLY_BOX := Vector2(17, 8.5)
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
	var carry_kind := 0  # color de la fruta que lleva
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
	var wish := 0.0  # apretó saltar hace poquito: salta apenas toque el piso
	var edge := 0.0  # recién se quedó sin piso: todavía puede saltar
	var rising := false  # viene subiendo de un salto propio

var heroes: Array = []
var shots: Array = []  # [Vector3 pos, Vector3 vel, vida, Hero]
var events: Array = []
var rng := RandomNumberGenerator.new()
var step := 0  # misión actual
var step_time := 0.0
var time := 0.0
var got := {}  # índices ya resueltos de la misión actual
var stars: Array = []
var star_got := {}
var center := Vector3.ZERO
# canción

var dist := 0.0
var fly_length := FLY_LENGTH
var rings: Array = []  # [distancia, Vector2, agarrado]
var pillars: Array = []  # [distancia, x, radio]
var foes: Array = []  # [distancia, Vector2, vivo, fase]
var bolts: Array = []  # rayos de la tormenta: [distancia, x, tiempo]
# guardián

func add_hero(id: int, name: String, kind: int, color: Color, auto := false) -> Hero:
	var h := Hero.new()
	h.id = id
	h.name = name
	h.kind = kind
	h.color = color
	h.auto = auto
	heroes.append(h)
	return h

## Cuánto se puede alejar alguien del grupo: más cuando la misión pide repartirse.
func leash() -> float:
	return LEASH

## true en la misión que se juega volando (o montando) hacia adelante.
func flying() -> bool:
	return false

func _next() -> void:
	for h in heroes:
		h.hearts = HEARTS
	_enter(step + 1)

# ---------------------------------------------------------------- cómo responde al mando

const LATE := 0.10  # segundos después de salir de un borde en los que todavía se salta
const EARLY := 0.12  # segundos antes de tocar el piso en los que el salto queda guardado
const SHORT := 0.42  # gravedad de más al soltar el botón mientras sube

## Andar: arranca con ganas y pega la vuelta rápido. `grip` = cuánto agarra el piso; con poco
## agarre (hielo, aire) no hay ayuda.
func _drive(h: Hero, want: Vector2, grip: float, dt: float) -> void:
	var flat := Vector2(h.v.x, h.v.z)
	if grip > 8.0 and want != Vector2.ZERO:
		if flat.dot(want) < 0.0:
			grip *= 1.5
		elif flat.length() < want.length() * 0.6:
			grip *= 1.3
	flat = flat.lerp(want, 1.0 - exp(-grip * dt))
	h.v.x = flat.x
	h.v.z = flat.y

## ¿Salta en este paso? El que aprieta en el piso salta ya mismo; se perdona apretar apenas
## antes de caer o apenas después de pasar el borde.
func _leaps(h: Hero, jump: bool, dt: float) -> bool:
	h.wish = EARLY if jump else maxf(0.0, h.wish - dt)
	h.edge = LATE if h.ground else maxf(0.0, h.edge - dt)
	if h.wish <= 0.0 or h.edge <= 0.0 or (not h.ground and h.v.y > 0.5):
		return false
	h.wish = 0.0
	h.edge = 0.0
	h.rising = true
	return true

## Salto corto si se suelta el botón, entero si se mantiene. Los pilotos saltan siempre entero.
func _short_hop(h: Hero, weight: float, dt: float) -> void:
	h.rising = h.rising and h.v.y > 0.0 and not h.sprung
	if h.rising and not h.input.a and not h.auto:
		h.v.y -= weight * SHORT * dt

## Alto del piso en un punto, para apoyar los pies. `y` = desde qué altura se mira.
func floor_y(_x: float, _z: float, y: float) -> float:
	return y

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
		if h.bubble <= 0.0 and Vector2(h.p.x - center.x, h.p.z - center.z).length() > leash() and not in_arena():
			_bubble(h)

func _bubble(h: Hero) -> void:
	_drop(h)
	h.bubble = BUBBLE
	events.append(["bubble", h.p, h.name])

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

# ---------------------------------------------------------------- vuelo en dragón

## Arma el recorrido. Los números son tramos (0..1): dónde hay columnas y dónde rayos.
func _make_flight(seed_i := 77, columns := Vector2(0.33, 0.68), storm := 0.7) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = seed_i
	var d := 140.0
	var at := Vector2.ZERO
	while d < fly_length - 160.0:
		var t := d / fly_length
		at = (at + Vector2(r.randf_range(-9, 9), r.randf_range(-4.5, 4.5))).clamp(-FLY_BOX * 0.75, FLY_BOX * 0.75)
		rings.append([d, at, false])
		if t > columns.x and t < columns.y and r.randf() < 0.75:  # cañón de cristal
			var side := -1.0 if at.x > 0.0 else 1.0
			pillars.append([d + 32.0, side * r.randf_range(2.0, 13.0), r.randf_range(2.0, 3.4)])
		if t > 0.16 and r.randf() < (0.35 if t < columns.y else 0.8):
			foes.append([d + 48.0, Vector2(r.randf_range(-12, 12), r.randf_range(-5, 6)), true, r.randf() * TAU])
		if t > storm and r.randf() < 0.7:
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
	if dist >= fly_length:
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

func results() -> Array:
	var out := heroes.map(func(h): return {"id": h.id, "name": h.name, "kind": h.kind, "color": h.color, "stars": h.stars, "helped": h.helped, "score": h.stars * 10 + h.helped * 5})
	out.sort_custom(func(a, b): return a.score > b.score)
	for i in out.size():
		out[i].place = 1 if i == 0 else (out[i - 1].place if out[i].score == out[i - 1].score else i + 1)
	return out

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

# ---------------------------------------------------------------- lo que define cada capítulo

func begin(_at: int = 0) -> void: pass
func tick(_dt: float) -> void: pass
func _enter(_s: int) -> void: pass
func _drop(_h: Hero) -> void: pass
func _slide(_h: Hero, _dt: float) -> void: pass
## Cuántas partes tiene la misión actual y cuántas van.
func goal() -> int: return 1
func done_count() -> int: return got.size()
func shown_count() -> int: return done_count()
## Misión con la que se gana el capítulo.
func last_step() -> int: return 1
## En la pelea final la cámara no sigue a nadie: no hace falta la burbuja por alejarse.
func in_arena() -> bool: return false
## Lo próximo que hay que alcanzar (para la flecha). Vector3.INF = nada que señalar.
func target(_from: Vector3) -> Vector3: return Vector3.INF
## Barra del guardián: [cuánto queda 0..1, se le puede pegar ahora] o vacío.
func boss_bar() -> Array: return []
## Aviso corto debajo de la misión: [texto, color] o vacío.
func hint() -> Array: return []
## Qué hacen los botones para esta persona: [A, B].
func buttons(_h: Hero) -> Array: return ["Saltar", "Magia"]
func won() -> bool: return step == last_step()
