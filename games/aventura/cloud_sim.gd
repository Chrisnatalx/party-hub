## Reglas del capítulo 6, Ciudad de las Nubes (sin dibujo): saltos largos entre islas, puentes
## que existen mientras alguien pisa su losa, los astros, los recuerdos, el camino que se borra,
## el vuelo y el Olvido, que no se vence a golpes sino devolviéndole lo que borró.
class_name CloudSim
extends AdventureBase

enum Step { BANNERS, BRIDGES, STARS, MEMORIES, ERASED, WAIT, FLIGHT, OBLIVION, DONE }

const LIGHTNESS := 9.5  # gravedad de acá arriba
const LEAP := 9.6
const GLIDE := 2.6
const FALL := 10.0  # cuánto se cae antes de que la burbuja te levante
const BLOT_AWAY := 9.0
const HOLD := 8.5  # cuánto dura el puente al bajarse de la losa, cuando nadie puede quedarse
const BLINK := 0.45
const PATIENCE := 6  # empujones de una sola persona: después cede igual
const PATIENCE_T := 70.0  # segundos en un precipicio: después el puente dura aunque no se quede nadie
const DIAL_T := 150.0  # segundos en un cielo: después los astros se acomodan solos
const TEETH := 6  # posiciones de cada anillo

## Cada palanca mueve los anillos [adentro, medio, afuera]. Un juego de palancas por cielo.
const GEARS := [
	[[1, 0, 0], [0, 1, 0], [0, 0, 1], [1, 1, 0]],
	[[1, 1, 0], [0, 1, 1], [1, 0, 0], [0, 0, -1]],
	[[1, 1, 0], [0, 1, 1], [1, 0, 1], [-1, 0, 0]],
]
const DEPTH := [3, 4, 5]  # empujones que hacen falta como mínimo
const HEAVY := [[3, 0], [0, 1], [1, 2]]  # palancas de a dos: una si son 2 o más, dos si son 5 o más

## Lo que quedó de cada capítulo: [nombre, acertijo].
const KEEPSAKES := [
	["farol", "Mostraba el camino en el bosque de noche, si alguien le traía fuego"],
	["caracola", "Todavía tiene el ruido del mar adentro"],
	["barrilete", "Volaba sobre la arena, atado de un hilo"],
	["campana de hielo", "Canta sola cuando la toca el viento helado"],
	["bellota", "Es chiquita, y adentro duerme un árbol gigante"],
]

const INK_SPEED := 3.7
const SECTORS := 6
const FADE_WARN := 2.6
const FADE_GONE := 5.0
const WAVE_SPEED := 11.0
const LINK_TIME := 3.0

class Blot:  # borrón: una gota de tinta con ojos
	var p := Vector2.ZERO
	var home := Vector2.ZERO
	var v := Vector2.ZERO
	var y := 0.0
	var away := 0.0  # deshecho por la magia
	var t := 0.0

var blots: Array = []
var haven := Vector3.ZERO  # último piso firme del grupo: ahí vuelve la burbuja
var _on := {}  # en qué plataforma pisó cada persona por última vez
# puentes
var span_t := PackedFloat32Array([0, 0, 0])  # segundos que le quedan a cada puente
var fixed := [false, false, false]  # ya quedó para siempre
var chasm_t := 0.0
var _across := 0.0
# astros
var rings3 := [0, 0, 0]
var round_ := 0
var round_t := 0.0
var dial_rest := 0.0
var heavy: Array = []
var _pair := {}
var _alone := {}
var _maps: Array = []  # por cielo: estado -> empujones que faltan
# recuerdos
var memories: Array = []  # [pos, quién o null, puesto]
var asks: Array = []  # orden en que los piden los altares
var weighty: Array = []  # los que pesan: de a dos
var _was := {}  # dónde estaba cada piloto: para notar que algo lo frena
var _shun := {}  # quien soltó algo no lo levanta enseguida
var ask_t := 0.0
# el camino que se borra
var ink := 340.0
var stall := 0.0
var lamps := PackedFloat32Array([0, 0, 0])
var wait := 0.0
# el Olvido
var boss_mode := "sleep"  # wake, hunt, open
var boss_t := 0.0
var boss_phase := 0
var boss_x := 0.0
var need := 1
var left := 1
var link := 0.0
var motes: Array = []  # [pos, quién o null, cuál]
var gifts: Array = []  # [pos, cuál, tiempo]
var fade := PackedFloat32Array([0, 0, 0, 0, 0, 0])  # >0 avisa · <0 borrado
var drops: Array = []  # [punto, falta]
var wave_r := -1.0
var _next_attack := 0.0
var _attacks := 0
var _healing := false

func begin(at: int = 0) -> void:
	stars = CloudMap.stars()
	for g in GEARS:
		_maps.append(_distances(g))
	for q in HEAVY:
		heavy.append([] if heroes.size() < 2 else q.slice(0, 1 if heroes.size() < 5 else 2))
	_make_flight(606, Vector2(0.30, 0.60), 0.66)
	for i in 3:
		fixed[i] = at > Step.BRIDGES
	_gather([CloudMap.START, Vector2(102, 0), Vector2(271, 0), Vector2(320, 3), Vector2(371, 0), Vector2(478, 0), CloudMap.NEST, CloudMap.ARENA + Vector2(0, 8), CloudMap.ARENA + Vector2(0, 8)][at])
	_enter(at)

func _gather(to: Vector2) -> void:
	for i in heroes.size():
		var h: Hero = heroes[i]
		var q := to + (Vector2.from_angle(TAU * i / heroes.size()) * 2.2 if heroes.size() > 1 else Vector2.ZERO)
		h.p = CloudMap.ground(q)
		h.v = Vector3.ZERO
		h.bubble = 0.0
		h.carry = ""
	center = CloudMap.ground(to)
	haven = center

func _enter(s: int) -> void:
	step = s
	step_time = 0.0
	got = {}
	shots.clear()
	blots = []
	for h in heroes:
		h.carry = ""
	match s:
		Step.BRIDGES:
			chasm_t = 0.0
			_across = 0.0
			for q in [Vector2(152, -4), Vector2(203, 5), Vector2(252, 5)]:
				_blot(q)
		Step.STARS:
			round_ = 0
			_new_sky()
		Step.MEMORIES:
			memories = []
			for i in KEEPSAKES.size():
				memories.append([CloudMap.ground(CloudMap.shrine(i), 0.9), null, false])
			asks = range(KEEPSAKES.size())
			for i in range(asks.size() - 1, 0, -1):
				var j := rng.randi() % (i + 1)
				var keep: int = asks[i]
				asks[i] = asks[j]
				asks[j] = keep
			weighty = [] if heroes.size() < 2 else asks.slice(1, 3 if heroes.size() < 5 else 4)
			ask_t = 0.0
			for q in [Vector2(336, 7), Vector2(322, -5), Vector2(349, 22), Vector2(351, -14)].slice(0, 2 + heroes.size() / 2):
				_blot(q)
		Step.ERASED:
			ink = 338.0
			stall = 5.0
			lamps.fill(0.0)
		Step.WAIT: wait = 0.0
		Step.FLIGHT:
			dist = 0.0
			for i in heroes.size():
				heroes[i].f = Vector2((i - (heroes.size() - 1) * 0.5) * 4.0, 0)
				heroes[i].fv = Vector2.ZERO
				heroes[i].bubble = 0.0
		Step.OBLIVION:
			_gather(CloudMap.ARENA + Vector2(0, 8))
			for h in heroes:
				h.hearts = HEARTS
			boss_phase = 0
			_boss_enter("wake")
	events.append(["step", s])

func flying() -> bool: return step == Step.FLIGHT
func last_step() -> int: return Step.DONE
func in_arena() -> bool: return step >= Step.OBLIVION

func leash() -> float:
	match step:
		Step.BANNERS, Step.MEMORIES: return 36.0
		Step.BRIDGES: return 60.0
	return 44.0

func goal() -> int:
	return [CloudMap.BANNERS.size(), CloudMap.CHASMS.size(), GEARS.size(), KEEPSAKES.size(), 1, 1, 1, 3, 1][step]

func done_count() -> int:
	match step:
		Step.STARS: return round_
		Step.OBLIVION: return boss_phase
	return got.size()

func wall() -> float:
	return CloudMap.GATES[step] if step <= Step.ERASED else 494.0

func buttons(h: Hero) -> Array:
	if flying():
		return ["Pirueta", "Fuego"]
	if step == Step.STARS and lever_near(h) >= 0:
		return ["Saltar", "Mover de a 2" if heavy[round_].has(lever_near(h)) else "Mover"]
	if h.carry == "memory":
		return ["Saltar", "Soltar"]
	if h.carry == "mote":
		return ["Saltar", "¡Devolver!"]
	if step == Step.ERASED and lamp_near(h) >= 0:
		return ["Saltar", "Prender"]
	return ["Saltar", "Magia"]

func boss_bar() -> Array:
	if step != Step.OBLIVION or boss_mode == "wake":
		return []
	return [1.0 - link, true] if boss_mode == "open" else [left / float(need), false]

func hint() -> Array:
	match step:
		Step.BRIDGES:
			var c := got.size()
			if c >= 3:
				return []
			if timed():
				return ["Pisen la losa y crucen: el puente dura un ratito" if heroes.size() > 1 else "Pisá la losa y cruzá: el puente dura un ratito", Color("ffe27a")]
			var side := 1 if heroes.any(func(h): return h.bubble <= 0.0 and h.p.x > CloudMap.CHASMS[c][2] - 1.0) else 0
			var k := plates_needed(c)
			return ["¡Ahora sostengan el puente desde el otro lado!" if side == 1 else ("Alguien sostiene el puente, los demás cruzan" if k == 1 else "Hacen falta %d personas en las losas a la vez" % k), Color("ffe27a")]
		Step.STARS:
			for m in _pair:
				if time - _pair[m][1] < PAIR_TIME:
					return ["¡Esa pesa!   Dos personas, a la vez", Color("d0a0ff")]
			return ["Lleven los tres astros hasta la luz.   Cada palanca mueve lo suyo", Color("ffe27a")]
		Step.MEMORIES:
			for i in memories.size():
				if memories[i][1] != null and weighty.has(i) and not helped_by(memories[i][1]):
					return ["¡Ese recuerdo pesa!   Llévenlo de a dos, juntos", Color("d0a0ff")]
			var open := asking()
			return [] if open.is_empty() else ["“%s”" % KEEPSAKES[open[int(ask_t / 5.0) % open.size()]][1], Color("ffe6b0")]
		Step.ERASED:
			if stall > 0.0 and step_time > 6.0:
				return ["¡La luz lo frena!   Sigan", Color("9affc0")]
			return ["¡El Olvido borra el camino!   Corran", Color("c8a0ff")]
		Step.OBLIVION:
			if boss_mode == "open":
				return ["¡Entre todos!   Cada uno en una luz" if heroes.size() > 1 else "¡Ahora!   Parate en la luz", Color("ffe27a")]
			if boss_mode == "hunt":
				if heroes.any(func(h): return h.carry == "mote"):
					return ["¡Devuélvanle el recuerdo!   B cerca del Olvido", Color("9affe0")]
				return ["Junten los recuerdos que se le caen", Color("9affe0")]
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
	_find_haven()
	_stars()
	_blots(dt)
	_shoot(dt)
	match step:
		Step.BANNERS: _banners()
		Step.BRIDGES: _bridges(dt)
		Step.STARS: _sky3(dt)
		Step.MEMORIES: _memories(dt)
		Step.ERASED: _erased(dt)
		Step.WAIT: _wait(dt)
		Step.OBLIVION: _oblivion(dt)

# ---------------------------------------------------------------- moverse con poca gravedad

func beam_on(i: int) -> bool:
	return fixed[i] or span_t[i] > 0.0

## Piso bajo los pies contando los puentes de luz y lo que el Olvido borró.
func floor_at(x: float, z: float, y: float) -> float:
	if in_arena():
		return CloudMap.VOID if erased(Vector2(x, z)) else CloudMap.floor_at(x, z, y)
	var best := CloudMap.floor_at(x, z, y)
	for i in 3:
		if beam_on(i) and CloudMap.inside(CloudMap.beam(i), Vector2(x, z)):
			var t := CloudMap.top(CloudMap.beam(i), Vector2(x, z))
			if t <= y + 0.55:
				best = maxf(best, t)
	return best

func floor_y(x: float, z: float, y: float) -> float:
	return floor_at(x, z, y)

func _move(h: Hero, dt: float) -> void:
	h.safe = maxf(0.0, h.safe - dt)
	h.cool = maxf(0.0, h.cool - dt)
	if h.bubble > 0.0:
		h.bubble -= dt
		h.p = h.p.lerp(haven + Vector3(0, 2.6, 0), 1.0 - exp(-2.6 * dt))
		h.v = Vector3.ZERO
		h.ground = false
		if h.bubble <= 0.0:
			h.p = haven + Vector3(0, 0.05, 0)  # parado: así nadie sale volando al vacío sin querer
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
	var want := stick * SPEED * pace(h)
	_drive(h, want, 12.0 if h.ground else 6.5, dt)
	_slide(h, dt)
	h.glide = h.input.a and not h.ground and h.v.y < 0.0
	h.v.y -= LIGHTNESS * dt
	if h.glide:
		h.v.y = maxf(h.v.y, -GLIDE)
	if _leaps(h, jump, dt):
		h.v.y = LEAP
		h.ground = false
		events.append(["jump", h.p])
	var before := h.p.y
	h.p.y += h.v.y * dt
	var low := floor_at(h.p.x, h.p.z, before)
	if low > CloudMap.VOID and (h.p.y <= low or (h.ground and h.v.y <= 0.0 and h.p.y - low < 0.5)):
		if not h.ground:
			events.append(["land", h.p])
		h.p.y = low
		h.v.y = 0.0
		h.ground = true
		_on[h] = _under(h.p)
	else:
		h.ground = false
		if h.p.y < haven.y - FALL:
			events.append(["fell", h.p])
			_bubble(h)
			return
	if act and h.cool <= 0.0:
		_act(h)

## Un recuerdo pesado frena a quien lo lleva solo.
func pace(h: Hero) -> float:
	if h.carry == "memory":
		return 0.92 if not weighty.has(h.carry_kind) or helped_by(h) else 0.58
	return 1.0

func _under(p: Vector3) -> int:
	var at := Vector2(p.x, p.z)
	for i in 3:
		if beam_on(i) and CloudMap.inside(CloudMap.beam(i), at) and not in_arena():
			return CloudMap.beam(i)
	for i in CloudMap.around(p.x):
		if not CloudMap.is_beam(i) and CloudMap.inside(i, at) and absf(CloudMap.top(i, at) - p.y) < 0.7:
			return i
	return _on.get(null, 0)

func _slide(h: Hero, dt: float) -> void:
	var q := Vector2(h.p.x + h.v.x * dt, h.p.z + h.v.z * dt)
	if in_arena():
		q = CloudMap.ARENA + (q - CloudMap.ARENA).limit_length(CloudMap.ARENA_R - 0.9)
		q = _push(q, boss_at(), 3.6)
	else:
		q.x = clampf(q.x, -11.5, wall() - 1.2)
		q.y = clampf(q.y, -44.0, 44.0)
		for i in CloudMap.around(q.x):
			if CloudMap.is_beam(i) or not CloudMap.inside(i, q, 0.35):
				continue
			var top := CloudMap.top(i, q)
			if h.p.y < top - 0.55 and h.p.y > top - (6.0 if i < CloudMap.ISLES.size() else 1.4):
				if h.p.y > top - 1.7 and h.v.y < 4.0 and (h.v.x * h.v.x + h.v.z * h.v.z) > 1.0:  # se agarra del borde y sube
					h.v.y = 6.2
				if i < CloudMap.ISLES.size():
					var from: Vector2 = CloudMap.ISLES[i][0]
					q = _push(q, from, CloudMap.rim(i, (q - from).angle()) + 0.35)
		for s in CloudMap.near(q.x):
			if h.p.y < s[4] + s[2] and h.p.y > s[4] - 1.0:
				q = _push(q, s[0], s[1] + 0.45)
	h.p.x = q.x
	h.p.z = q.y

static func _push(q: Vector2, from: Vector2, r: float) -> Vector2:
	var d := q - from
	return q if d.length_squared() >= r * r else from + (d.normalized() if d.length() > 0.001 else Vector2.RIGHT) * r

## Adónde vuelve la burbuja: el piso firme de quien esté mejor parado (nunca un puente de luz).
func _find_haven() -> void:
	if in_arena():
		haven = CloudMap.ground(CloudMap.ARENA + Vector2(0, 2.5))
		return
	var best := INF
	for h in heroes:
		if h.bubble > 0.0 or not h.ground or CloudMap.floor_at(h.p.x, h.p.z, h.p.y) < h.p.y - 0.3:
			continue
		var d: float = -h.p.x if step == Step.ERASED else Vector2(h.p.x - center.x, h.p.z - center.z).length() + (40.0 if h.auto else 0.0)
		if d < best:
			best = d
			haven = h.p

func _drop(h: Hero) -> void:
	for i in memories.size():
		if memories[i][1] is Hero and memories[i][1] == h:
			memories[i][1] = null
			var y := CloudMap.floor_at(h.p.x, h.p.z, h.p.y + 0.5)
			memories[i][0] = Vector3(h.p.x, y + 0.9, h.p.z) if y > CloudMap.VOID else CloudMap.ground(CloudMap.shrine(i), 0.9)
			events.append(["drop", h.p, "memory"])
	for q in motes:
		if q[1] is Hero and q[1] == h:
			q[1] = null
			q[0] = _firm(Vector2(h.p.x, h.p.z))
	h.carry = ""

# ---------------------------------------------------------------- magia y borrones

func _act(h: Hero) -> void:
	if step == Step.STARS:
		var l := lever_near(h)
		if l >= 0:
			_lever(l, h)
			return
	if step == Step.ERASED and lamp_near(h) >= 0:
		_light(lamp_near(h), h)
		return
	if h.carry == "memory":
		h.cool = 0.5
		_shun[h] = [h.carry_kind, time + 2.5]
		_drop(h)
		return
	if h.carry == "mote":
		_give(h)
		return
	h.cool = 0.4
	var dir := Vector3(h.face.x, 0, h.face.y)
	var from := h.p + Vector3(0, 1.0, 0)
	var best := 14.0
	for b in blots:
		var d: Vector3 = Vector3(b.p.x, b.y + 0.7, b.p.y) - from
		if b.away <= 0.0 and d.length() < best and Vector2(d.x, d.z).normalized().dot(h.face) > 0.5:
			best = d.length()
			dir = d.normalized()
	shots.append([from + dir * 0.7, dir * 21.0, 0.8, h])
	events.append(["cast", from, h.color])

func _shoot(dt: float) -> void:
	for i in range(shots.size() - 1, -1, -1):
		var q: Array = shots[i]
		q[0] += q[1] * dt
		q[2] -= dt
		var hit := false
		for b in blots:
			if b.away <= 0.0 and q[0].distance_to(Vector3(b.p.x, b.y + 0.7, b.p.y)) < 1.5:
				b.away = BLOT_AWAY
				hit = true
				q[3].helped += 1
				events.append(["splash", Vector3(b.p.x, b.y + 0.7, b.p.y)])
				break
		if hit or q[2] <= 0.0:
			shots.remove_at(i)

func _blot(p: Vector2) -> void:
	var b := Blot.new()
	b.p = p
	b.home = p
	b.y = CloudMap.ground(p).y
	b.t = rng.randf() * TAU
	blots.append(b)

func _blots(dt: float) -> void:
	for b in blots:
		b.t += dt
		if b.away > 0.0:
			b.away -= dt
			b.v = Vector2.ZERO
			continue
		var to: Vector2 = b.home + Vector2(cos(b.t * 0.7), sin(b.t * 0.9)) * 2.4
		var speed := 2.6
		var best := 7.5
		for h in heroes:
			var me := Vector2(h.p.x, h.p.z)
			var d := me.distance_to(b.p)
			if h.bubble > 0.0 or h.safe > 0.0 or absf(h.p.y - b.y) > 2.0:
				continue
			if d < best:
				best = d
				to = me
				speed = 3.9
			if d < 1.15 and h.p.y < b.y + 1.0:
				hurt(h, b.p)
				if h.carry != "":
					_drop(h)
		b.v = b.v.lerp((to - b.p).limit_length(1.0) * speed, 1.0 - exp(-3.0 * dt))
		var next: Vector2 = b.p + b.v * dt
		if CloudMap.floor_at(next.x, next.y, b.y + 0.4) < b.y - 0.7 or (in_arena() and erased(next)):  # no se tira al vacío
			b.v = -b.v * 0.4
			next = b.p
		for s in CloudMap.near(next.x):
			if not in_arena():
				next = _push(next, s[0], s[1] + 0.6)
		b.p = next
		b.y = lerpf(b.y, CloudMap.ground(b.p).y, 1.0 - exp(-12.0 * dt))

# ---------------------------------------------------------------- 1 · las banderas

func _banners() -> void:
	for i in CloudMap.BANNERS.size():
		if got.has(i):
			continue
		var at := CloudMap.ground(CloudMap.BANNERS[i])
		for h in heroes:
			if h.bubble <= 0.0 and Vector2(h.p.x - at.x, h.p.z - at.z).length() < 2.3 and absf(h.p.y - at.y) < 3.5:
				got[i] = true
				h.helped += 1
				events.append(["got", at + Vector3(0, 3.0, 0), "banner", got.size()])
				break
	if got.size() == CloudMap.BANNERS.size():
		_next()

# ---------------------------------------------------------------- 2 · los puentes de luz

## Losas que hay que pisar a la vez. Siempre alcanza para sostener de un lado y del otro.
func plates_needed(i: int) -> int:
	var n := heroes.size()
	return 1 if n < 4 else ([1, 2, 2] if n < 6 else [2, 2, 3])[i]

## El puente dura solo: cuando juega una persona, o si pasó mucho tiempo.
func timed() -> bool:
	return heroes.size() == 1 or chasm_t > PATIENCE_T

## Cuántas losas de ese lado están pisadas.
func pressed(i: int, side: int) -> int:
	var on := 0
	for k in plates_needed(i):
		on += 1 if plate_down(i, side, k) else 0
	return on

func plate_down(i: int, side: int, k: int) -> bool:
	var at: Vector2 = CloudMap.plates(i, side)[k]
	return heroes.any(func(h): return h.bubble <= 0.0 and h.ground and Vector2(h.p.x, h.p.z).distance_to(at) < 1.7)

func _bridges(dt: float) -> void:
	var c := got.size()
	var q: Array = CloudMap.CHASMS[c]
	chasm_t += dt
	var was := span_t[c]
	span_t[c] = maxf(0.0, was - dt)
	var k := plates_needed(c) if not timed() else 1
	if maxi(pressed(c, 0), pressed(c, 1)) >= k:
		span_t[c] = HOLD if timed() else BLINK
		if was <= 0.0:
			events.append(["span", c])
	elif was > 0.0 and span_t[c] <= 0.0:
		events.append(["unspan", c])
	var here := heroes.filter(func(h): return h.bubble <= 0.0)
	var over := here.filter(func(h): return h.p.x > q[2] - 0.5)
	_across = _across + dt if not over.is_empty() else 0.0
	if not over.is_empty() and (over.size() == here.size() or _across > 25.0):
		fixed[c] = true
		got[c] = true
		chasm_t = 0.0
		_across = 0.0
		for h in heroes:
			h.helped += 2
		events.append(["got", Vector3(q[2], q[3] + 1.5, 0), "bridge", got.size()])
		if got.size() == CloudMap.CHASMS.size():
			_next()

# ---------------------------------------------------------------- 3 · los astros

static func _key(r: Array) -> int:
	return posmod(r[0], TEETH) + posmod(r[1], TEETH) * TEETH + posmod(r[2], TEETH) * TEETH * TEETH

## Cuántos empujones faltan desde cada posición, con estas palancas.
static func _distances(gears: Array) -> Dictionary:
	var out := {0: 0}
	var line := [[0, 0, 0]]
	while not line.is_empty():
		var r: Array = line.pop_front()
		for g in gears:
			var b := [posmod(r[0] - g[0], TEETH), posmod(r[1] - g[1], TEETH), posmod(r[2] - g[2], TEETH)]
			if not out.has(_key(b)):
				out[_key(b)] = out[_key(r)] + 1
				line.append(b)
	return out

func _new_sky() -> void:
	round_t = 0.0
	dial_rest = 1.6
	_pair.clear()
	_alone.clear()
	var pick := []
	for k in _maps[round_]:
		var r := [k % TEETH, k / TEETH % TEETH, k / TEETH / TEETH]
		if _maps[round_][k] == DEPTH[round_] and not r.has(0):  # ninguno viene ya puesto
			pick.append(r)
	rings3 = pick[rng.randi() % pick.size()].duplicate() if not pick.is_empty() else [1, 2, 3]

func lever_near(h: Hero) -> int:
	if round_ >= GEARS.size():
		return -1
	for i in CloudMap.LEVERS.size():
		if Vector2(h.p.x, h.p.z).distance_to(CloudMap.LEVERS[i]) < 2.6:
			return i
	return -1

func lever_pushing(i: int) -> bool:
	return _pair.has(i) and time - _pair[i][1] < PAIR_TIME

func _lever(l: int, h: Hero) -> void:
	h.cool = 0.35
	if dial_rest > 0.0:
		return
	if heavy[round_].has(l):
		var first: Array = _pair.get(l, [null, -9.0])
		if first[0] == null or first[0] == h or time - first[1] > PAIR_TIME:
			_pair[l] = [h, time]
			_alone[l] = _alone.get(l, 0) + 1
			if _alone[l] < PATIENCE:
				events.append(["push", l])
				return
		else:
			first[0].helped += 1
			first[0].cool = 1.0
		_pair.erase(l)
		_alone.erase(l)
	h.helped += 1
	_turn(l)

func _turn(l: int) -> void:
	for i in 3:
		rings3[i] = posmod(rings3[i] + GEARS[round_][l][i], TEETH)
	dial_rest = 0.6
	events.append(["turn", l])

## Palanca que acerca a la solución.
func right_lever() -> int:
	var now_: int = _maps[round_][_key(rings3)]
	for l in GEARS[round_].size():
		var g: Array = GEARS[round_][l]
		if _maps[round_][_key([rings3[0] + g[0], rings3[1] + g[1], rings3[2] + g[2]])] < now_:
			return l
	return -1

func _sky3(dt: float) -> void:
	round_t += dt
	dial_rest = maxf(0.0, dial_rest - dt)
	if dial_rest > 0.0:
		return
	if rings3 == [0, 0, 0]:
		round_ += 1
		for h in heroes:
			h.helped += 2
		events.append(["got", CloudMap.ground(CloudMap.DIAL, 6.0), "sky", round_])
		if round_ == GEARS.size():
			_next()
		else:
			_new_sky()
	elif round_t > DIAL_T:
		_turn(right_lever())

# ---------------------------------------------------------------- 4 · los recuerdos

## Los recuerdos que piden ahora: de a uno; de a dos cuando son cuatro o más.
func asking() -> Array:
	return asks.filter(func(i): return not memories[i][2]).slice(0, 2 if heroes.size() >= 4 else 1)

func helped_by(h: Hero) -> bool:
	return heroes.any(func(o): return o != h and o.bubble <= 0.0 and o.p.distance_to(h.p) < 4.8)

func _memories(dt: float) -> void:
	ask_t += dt
	for i in memories.size():
		var q: Array = memories[i]
		if q[2]:
			continue
		if q[1] == null:
			for h in heroes:
				var no: Array = _shun.get(h, [-1, 0.0])
				if h.bubble <= 0.0 and h.carry == "" and h.p.distance_to(q[0]) < 1.9 and not (no[0] == i and time < no[1]):
					q[1] = h
					h.carry = "memory"
					h.carry_kind = i
					events.append(["pick", q[0]])
					break
			continue
		var who: Hero = q[1]
		q[0] = who.p + Vector3(0, 2.5, 0)
		for k in asking():
			if Vector2(who.p.x, who.p.z).distance_to(CloudMap.altar(asks.find(k))) > 2.6:
				continue
			if k == i:
				q[1] = null
				q[2] = true
				q[0] = CloudMap.ground(CloudMap.altar(asks.find(k)), 1.6)
				who.carry = ""
				who.helped += 2
				got[i] = true
				ask_t = 0.0
				events.append(["got", q[0], "memory", got.size()])
			elif not asking().has(i) or Vector2(who.p.x, who.p.z).distance_to(CloudMap.altar(asks.find(k))) < 1.7:
				q[1] = null
				who.carry = ""
				q[0] = CloudMap.ground(CloudMap.shrine(i), 0.9)
				events.append(["nope", who.p])
			break
	if got.size() == memories.size():
		_next()

# ---------------------------------------------------------------- 5 · el camino que se borra

func lamp_near(h: Hero) -> int:
	for i in CloudMap.LAMPS.size():
		if lamps[i] <= 0.0 and Vector2(h.p.x, h.p.z).distance_to(CloudMap.LAMPS[i]) < 3.0:
			return i
	return -1

func _light(i: int, h: Hero) -> void:
	h.cool = 0.4
	h.helped += 2
	lamps[i] = 1.0
	ink = maxf(330.0, ink - 9.0)
	stall = 4.5
	events.append(["got", CloudMap.ground(CloudMap.LAMPS[i], 4.0), "lamp", i])

func _erased(dt: float) -> void:
	var here := heroes.filter(func(h): return h.bubble <= 0.0)
	stall = maxf(0.0, stall - dt)
	if stall <= 0.0:
		var speed := INK_SPEED * (1.0 if here.size() == heroes.size() else 0.45)
		ink = minf(ink + speed * dt, 466.0)
		if not here.is_empty():  # siempre cerca, nunca encima de quien viene bien
			ink = maxf(ink, here.map(func(h): return h.p.x).min() - 30.0)
	for h in here:
		if h.p.x < ink:
			events.append(["inked", h.p])
			_bubble(h)
	if haven.x < ink + 9.0:  # quien vuelve de la burbuja tiene lugar para correr
		haven = CloudMap.ground(CloudMap.ISLES[24][0]) if ink < 372.0 else haven
		ink = minf(ink, haven.x - 9.0)
	var on := here.filter(func(h): return h.p.x > 472.0 and h.ground)
	if not on.is_empty():
		wait += dt
	if not here.is_empty() and (on.size() == heroes.size() or wait > 12.0):
		for h in heroes:
			h.helped += 2
		events.append(["got", CloudMap.ground(CloudMap.NEST, 2.0), "path", 1])
		_next()

func _wait(dt: float) -> void:
	var here := heroes.filter(func(h): return h.bubble <= 0.0)
	var on := here.filter(func(h): return Vector2(h.p.x, h.p.z).distance_to(CloudMap.NEST) < 7.0)
	if not on.is_empty():
		wait += dt
	if not here.is_empty() and step_time > 7.0 and (on.size() == here.size() or wait > 12.0):
		_next()

# ---------------------------------------------------------------- 8 · el Olvido

func boss_at() -> Vector2:
	return CloudMap.ARENA + Vector2(boss_x, -14.5)

static func sector(p: Vector2) -> int:
	return int(floorf(fposmod((p - CloudMap.ARENA).angle(), TAU) / TAU * SECTORS)) % SECTORS

func erased(p: Vector2) -> bool:
	return p.distance_to(CloudMap.ARENA) > CloudMap.HEART_R and fade[sector(p)] < 0.0

func posts() -> Array:
	var m := clampi(heroes.size(), 1, 4)
	return range(m).map(func(i): return CloudMap.ARENA + Vector2.from_angle(PI * 0.5 + TAU * i / m) * 4.0)

func post_down(i: int) -> bool:
	var at: Vector2 = posts()[i]
	return heroes.any(func(h): return h.bubble <= 0.0 and Vector2(h.p.x, h.p.z).distance_to(at) < 1.6)

func _boss_enter(m: String) -> void:
	boss_mode = m
	boss_t = 0.0
	events.append(["boss", m])
	match m:
		"wake":
			boss_x = 0.0
			motes = []
			gifts = []
			drops = []
			fade.fill(0.0)
			wave_r = -1.0
			link = 0.0
			need = 1
			left = 1
		"hunt": _next_attack = 2.2
		"open":
			drops = []
			wave_r = -1.0
			for i in SECTORS:
				fade[i] = minf(fade[i], 0.0)

func _demand() -> int:
	return 2 + boss_phase + (heroes.size() - 1) / 2

## Un punto de la arena que no esté borrado, lo más cerca posible de `p`.
func _firm(p: Vector2) -> Vector3:
	var d := (p - CloudMap.ARENA).limit_length(CloudMap.ARENA_R - 3.0)
	for i in SECTORS:
		var q := CloudMap.ARENA + d.rotated(TAU / SECTORS * (i / 2 + i % 2) * (1.0 if i % 2 == 0 else -1.0))
		if d.length() < CloudMap.HEART_R or fade[sector(q)] == 0.0:
			return CloudMap.ground(q, 1.0)
	return CloudMap.ground(CloudMap.ARENA, 1.0)

func _oblivion(dt: float) -> void:
	boss_t += dt
	var hurry := 1.0 - 0.13 * boss_phase
	for i in SECTORS:
		if fade[i] > 0.0:
			fade[i] -= dt
			if fade[i] <= 0.0:
				fade[i] = -FADE_GONE
				events.append(["erase", i])
		elif fade[i] < 0.0:
			fade[i] = minf(0.0, fade[i] + dt)
			if fade[i] == 0.0:
				events.append(["redraw", i])
	for i in range(drops.size() - 1, -1, -1):
		drops[i][1] -= dt
		if drops[i][1] <= 0.0:
			for h in heroes:
				if h.bubble <= 0.0 and Vector2(h.p.x, h.p.z).distance_to(drops[i][0]) < 2.5 and h.p.y < 2.0:
					hurt(h, drops[i][0])
			events.append(["ink_drop", drops[i][0]])
			drops.remove_at(i)
	if wave_r >= 0.0:
		wave_r += WAVE_SPEED * dt
		for h in heroes:
			if h.bubble <= 0.0 and h.p.y < 0.7 and absf(Vector2(h.p.x, h.p.z).distance_to(boss_at()) - wave_r) < 0.6:
				hurt(h, boss_at())
		if wave_r > 40.0:
			wave_r = -1.0
	for i in range(gifts.size() - 1, -1, -1):
		gifts[i][2] += dt
		if gifts[i][2] > 0.9:
			events.append(["remember", gifts[i][1]])
			gifts.remove_at(i)
			left = maxi(0, left - 1)
	match boss_mode:
		"wake":
			if boss_t > 5.0:
				need = _demand()
				left = need
				_boss_enter("hunt")
		"hunt": _hunt(dt, hurry)
		"open": _open(dt)
	if heroes.all(func(h): return h.bubble > 0.0) and boss_mode == "hunt":
		if not _healing:
			left = mini(need, left + 1)  # se olvida de uno
			events.append(["boss_heal"])
		_healing = true
	else:
		_healing = false

func _hunt(dt: float, hurry: float) -> void:
	boss_x = move_toward(boss_x, 8.0 * sin(boss_t * 0.4), 2.4 * dt)
	for q in motes:
		if q[1] == null:
			if erased(Vector2(q[0].x, q[0].z)):
				q[0] = _firm(Vector2(q[0].x, q[0].z))
			for h in heroes:
				if h.bubble <= 0.0 and h.carry == "" and h.cool <= 0.0 and h.p.distance_to(q[0]) < 2.0:
					q[1] = h
					h.carry = "mote"
					h.carry_kind = q[2]
					events.append(["pick", q[0]])
					break
		else:
			q[0] = q[1].p + Vector3(0, 2.4, 0)
	var most := mini(left - gifts.size(), 1 + heroes.size() / 2)
	if motes.size() < most and int(boss_t * 60.0) % 50 == 0 and boss_t > 1.0:
		var at := _firm(CloudMap.ARENA + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(7.0, 15.0))
		motes.append([at, null, rng.randi() % KEEPSAKES.size()])
		events.append(["mote", at])
	if left <= 0 and gifts.is_empty():
		for q in motes:
			if q[1] != null:
				q[1].carry = ""
		motes = []
		_boss_enter("open")
		return
	_next_attack -= dt
	if _next_attack > 0.0:
		return
	_attacks += 1
	match _attacks % (2 if boss_phase == 0 else (3 if boss_phase == 1 else 4)):
		0: _drops()
		1: _erase()
		2:
			while blots.size() < boss_phase + heroes.size() / 4:
				_blot(boss_at() + Vector2(rng.randf_range(-5, 5), 6))
				events.append(["splash", CloudMap.ground(blots[-1].p, 0.7)])
			_drops()
		3:
			wave_r = 0.0
			events.append(["wave", boss_at()])
	_next_attack = (4.4 if heroes.size() > 1 else 5.0) * hurry

func _erase() -> void:
	var busy := {}
	for h in heroes:
		if h.bubble <= 0.0:
			busy[sector(Vector2(h.p.x, h.p.z))] = true
	var list := busy.keys()
	for i in 1 + (1 if boss_phase > 0 else 0) + (1 if boss_phase > 1 and heroes.size() > 3 else 0):
		var s: int = list[rng.randi() % list.size()] if i == 0 and not list.is_empty() else rng.randi() % SECTORS
		if fade[s] == 0.0:
			fade[s] = FADE_WARN
			events.append(["warn_erase", s])

func _drops() -> void:
	for i in 2 + boss_phase + heroes.size() / 3:
		var h: Hero = heroes[rng.randi() % heroes.size()]
		var at := Vector2(h.p.x, h.p.z) + (Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(3.5, 8.0) if i > 0 else Vector2.ZERO)
		at = CloudMap.ARENA + (at - CloudMap.ARENA).limit_length(CloudMap.ARENA_R - 2.0)
		drops.append([at, 1.5 + 0.22 * i])
		events.append(["warn_drop", at, 1.5 + 0.22 * i])

const REACH := 14.0
func _give(h: Hero) -> void:
	h.cool = 0.5
	if Vector2(h.p.x, h.p.z).distance_to(boss_at()) > REACH:
		events.append(["far", h.p])
		return
	for i in motes.size():
		if motes[i][1] is Hero and motes[i][1] == h:
			gifts.append([motes[i][0], motes[i][2], 0.0])
			motes.remove_at(i)
			break
	h.carry = ""
	h.helped += 2
	events.append(["cast", h.p + Vector3(0, 1, 0), h.color])

func _open(dt: float) -> void:
	var on := 0
	for i in posts().size():
		on += 1 if post_down(i) else 0
	link += dt * on / posts().size() / LINK_TIME
	if link >= 1.0:
		boss_phase += 1
		for h in heroes:
			h.helped += 3
		events.append(["got", Vector3(boss_at().x, 5.0, boss_at().y), "heart", boss_phase])
		link = 0.0
		if boss_phase >= 3:
			blots.clear()
			fade.fill(0.0)
			_next()
			return
		need = _demand()
		left = need
		_boss_enter("hunt")
	elif boss_t > 15.0:  # no llegaron: alcanza con un recuerdo más
		link *= 0.5
		left = 1
		_boss_enter("hunt")

# ---------------------------------------------------------------- flecha y piloto automático

func target(from: Vector3) -> Vector3:
	match step:
		Step.BANNERS:
			var list := range(CloudMap.BANNERS.size()).filter(func(i): return not got.has(i))
			return ReefSim._closest(from, list.map(func(i): return CloudMap.ground(CloudMap.BANNERS[i], 1.0)))
		Step.BRIDGES:
			var c := mini(got.size(), 2)
			return CloudMap.ground(CloudMap.plates(c, 0)[0] if from.x < CloudMap.CHASMS[c][0] + 4.0 else CloudMap.plates(c, 1)[0], 0.5)
		Step.STARS:
			if round_t > THINK_TIME and round_ < 3 and right_lever() >= 0:
				return CloudMap.ground(CloudMap.LEVERS[right_lever()], 1.0)
			return CloudMap.ground(CloudMap.DIAL, 1.0) if from.x < 268.0 else Vector3.INF
		Step.MEMORIES:
			var open := asking()
			for h in heroes:
				if h.carry == "memory" and not open.is_empty():
					return CloudMap.ground(CloudMap.altar(asks.find(open[0])), 1.0)
			if ask_t > THINK_TIME and not open.is_empty():  # recién ahí se sopla la respuesta
				return memories[open[0]][0]
		Step.ERASED: return CloudMap.ground(CloudMap.NEST, 1.0)
		Step.WAIT: return CloudMap.ground(CloudMap.NEST, 1.0)
	return Vector3.INF

## Camina, salta y planea hasta `to` pasando de isla en isla. [dirección, A]
func _route(h: Hero, to: Vector2) -> Array:
	var me := Vector2(h.p.x, h.p.z)
	var i: int = _on.get(h, 0)
	var j := CloudMap.isle_at(to)
	var aim := to
	var next := -1
	if j >= 0 and i != j:
		next = CloudMap.hop(i, j)
		if next >= 0 and next != j and h.ground and CloudMap.inside(next, me) and absf(CloudMap.top(next, me) - h.p.y) < 0.7:
			i = next
			next = CloudMap.hop(i, j)
		if next >= 0:
			aim = CloudMap.nearest(next, me)
			if CloudMap.is_beam(next):
				if not beam_on(next - CloudMap.beam(0)):
					aim = CloudMap.nearest(i, aim, 2.5)
					next = -1
				elif absf(me.y) > 1.2 and not CloudMap.inside(next, me):  # primero se pone derecho
					aim = CloudMap.nearest(i, Vector2(aim.x, 0), 1.0)
			elif CloudMap.is_beam(i) and h.ground:
				aim = Vector2(aim.x, 0)
	var d := aim - me
	var a := false
	if h.ground and d.length() > 0.5:
		var ahead := me + d.normalized() * 1.0
		var low := floor_at(ahead.x, ahead.y, h.p.y)
		var up := next >= 0 and CloudMap.top(next, aim) > h.p.y + 0.5 and d.length() < 4.0
		a = (low < h.p.y - 1.0 or up) and not h.a_was
	elif not h.ground:
		var over := next if next >= 0 else j
		a = h.v.y < 0.0 and not (over >= 0 and CloudMap.inside(over, me, -0.7) and h.p.y < CloudMap.top(over, me) + 2.5)
		if h.v.y >= 0.0:
			a = false
	return [d, a]

func _think(h: Hero) -> void:
	var turn := heroes.find(h)
	var me := Vector2(h.p.x, h.p.z)
	var to := Vector2(center.x, center.z)
	var b := false
	var a := false
	match step:
		Step.BANNERS:
			var list := range(CloudMap.BANNERS.size()).filter(func(i): return not got.has(i))
			if not list.is_empty():
				list.sort_custom(func(p, q): return CloudMap.BANNERS[p].distance_squared_to(to) < CloudMap.BANNERS[q].distance_squared_to(to))
				to = CloudMap.BANNERS[list[turn % mini(3, list.size())]]
		Step.BRIDGES: to = _think_bridge(h, turn)
		Step.STARS:
			var l := right_lever() if round_ < 3 else -1
			var hard: bool = l >= 0 and heavy[round_].has(l)
			if l >= 0 and turn < (2 if hard else 1):
				var out: Variant = (CloudMap.LEVERS[l] - CloudMap.DIAL).normalized()
				to = CloudMap.LEVERS[l] + out.rotated(0.9 if turn == 0 else -0.9) * 1.7
				b = lever_near(h) == l and dial_rest <= 0.0 and h.cool <= 0.0 and not h.b_was
			else:
				to = CloudMap.DIAL + Vector2.from_angle(1.2 + turn * 0.7) * 12.0
			var near_: Vector2 = Geometry2D.get_closest_point_to_segment(CloudMap.DIAL, me, to)
			if near_.distance_to(CloudMap.DIAL) < 3.4 and me.distance_to(CloudMap.DIAL) < 9.0:  # rodea la máquina
				var side := (me - CloudMap.DIAL).normalized()
				to = CloudMap.DIAL + side.rotated(0.7 * (1.0 if side.cross(to - CloudMap.DIAL) >= 0.0 else -1.0)) * 5.0
		Step.MEMORIES:
			var open := asking()
			if not open.is_empty():
				var k: int = open[turn % open.size()]
				var spot := CloudMap.altar(asks.find(k))
				if h.carry == "memory":
					to = spot
					b = not open.has(h.carry_kind) and not h.b_was
					if open.has(h.carry_kind):
						to = CloudMap.altar(asks.find(h.carry_kind))
					to += (CloudMap.HALL - to).normalized() * 1.9
				elif memories[k][1] == null:
					to = Vector2(memories[k][0].x, memories[k][0].z)
				else:
					var w: Hero = memories[k][1]
					to = Vector2(w.p.x, w.p.z) - w.face * 1.6 if weighty.has(k) else CloudMap.HALL + Vector2(3 + turn, 3)
		Step.ERASED:
			to = CloudMap.NEST + Vector2(-3, (turn % 5 - 2) * 1.8)
			b = lamp_near(h) >= 0 and not h.b_was and ink > h.p.x - 34.0
		Step.WAIT: to = CloudMap.NEST + Vector2.from_angle(turn * 1.1) * 3.0
		Step.OBLIVION:
			_think_boss(h, turn, me)
			return
	for q in blots:
		if q.away <= 0.0 and q.p.distance_to(me) < 6.0 and absf(q.y - h.p.y) < 2.0 and h.cool <= 0.0 and h.carry == "" and not b and h.ground:
			h.face = (q.p - me).normalized()
			h.input = {"x": h.face.x * 0.3, "y": h.face.y * 0.3, "a": false, "b": not h.b_was}
			return
	var way := _route(h, to)
	var d: Vector2 = way[0]
	a = way[1]
	h.stuck = h.stuck + 0.016 if h.ground and d.length() > 1.5 and me.distance_to(_was.get(h, Vector2.ZERO)) < 0.03 else maxf(0.0, h.stuck - 0.008)
	_was[h] = me
	if h.stuck > 0.5 and h.ground:
		d = d.rotated(1.2 if (turn + int(time / 3.0)) % 2 == 0 else -1.2)
		a = false
	d = d.limit_length(1.0) if d.length() > 0.3 else Vector2.ZERO
	h.input = {"x": d.x, "y": d.y, "a": a, "b": b}

## Unos sostienen de este lado, otros cruzan y sostienen desde el otro.
func _think_bridge(h: Hero, turn: int) -> Vector2:
	var c := mini(got.size(), 2)
	var q: Array = CloudMap.CHASMS[c]
	var k := plates_needed(c) if not timed() else 1
	var here := heroes.filter(func(o): return o.bubble <= 0.0 and o.p.x < q[0] + 1.0)
	var there := heroes.filter(func(o): return o.bubble <= 0.0 and o.p.x >= q[0] + 1.0)
	var past := Vector2(q[2] + 5.5, (turn % 3 - 1) * 1.0)
	if there.has(h):
		var i := there.find(h)
		return CloudMap.plates(c, 1)[i] if i < k and not here.is_empty() and h.p.x > q[2] + 0.5 else past
	if pressed(c, 1) >= k and span_t[c] > 0.0:
		return past
	var i: int = here.size() - 1 - here.find(h)
	if i < k:
		return past if timed() and span_t[c] > HOLD - 1.6 or (timed() and h.p.x > q[0] - 2.0 and span_t[c] > 5.0) else CloudMap.plates(c, 0)[i]
	return past if span_t[c] > 0.0 else Vector2(q[0] - 3.5, (turn % 3 - 1) * 1.5)

func _think_boss(h: Hero, turn: int, me: Vector2) -> void:
	var to := CloudMap.ARENA + Vector2((turn - (heroes.size() - 1) * 0.5) * 1.6, 3.5)
	var b := false
	if boss_mode == "open":
		to = posts()[turn % posts().size()]
	elif h.carry == "mote":
		to = CloudMap.ARENA + Vector2(boss_x * 0.4, -3.0)
		b = me.distance_to(boss_at()) < REACH - 0.5 and not h.b_was and h.cool <= 0.0
	else:
		var free := motes.filter(func(q): return q[1] == null)
		if not free.is_empty():
			var q: Array = free[turn % free.size()]
			to = Vector2(q[0].x, q[0].z)
	var out := me.distance_to(CloudMap.ARENA) > CloudMap.HEART_R - 0.6
	if (out and fade[sector(me)] != 0.0) or (to.distance_to(CloudMap.ARENA) > CloudMap.HEART_R and (fade[sector(to)] != 0.0 or (sector(to) != sector(me) and out))):
		to = CloudMap.ARENA + (to - CloudMap.ARENA).normalized() * 2.5  # por el centro, que nunca se borra
	for q in drops:
		if q[0].distance_to(me) < 3.4 and q[1] < 1.2:
			to = me + (me - q[0] + Vector2(0.1, 0.05)).normalized() * 5.0
	var a := false
	if wave_r >= 0.0:
		var gap := me.distance_to(boss_at()) - wave_r
		a = gap > 0.0 and gap < 4.0 and h.ground and not h.a_was
	for q in blots:
		if q.away <= 0.0 and q.p.distance_to(me) < 5.0 and h.cool <= 0.0 and h.carry == "" and not b:
			h.face = (q.p - me).normalized()
			h.input = {"x": h.face.x * 0.3, "y": h.face.y * 0.3, "a": a, "b": not h.b_was}
			return
	var d := to - me
	d = d.limit_length(1.0) if d.length() > 0.3 else Vector2.ZERO
	h.input = {"x": d.x, "y": d.y, "a": a, "b": b}
