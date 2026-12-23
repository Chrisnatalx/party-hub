## Reglas del capítulo 4, Montaña de la Aurora (sin dibujo): frío y calor, brasas, huellas,
## bloques que resbalan, campanas a compás, el trineo, los lobos y el coloso de escarcha.
class_name AuroraSim
extends AdventureBase

enum Step { EMBERS, TRACKS, BLOCKS, BELLS, SLED, PACK, RIDE, GUARDIAN, DONE }

const FLAME := AdventureSim.FLAME  # cuánto dura la llama en la mano
const HUG := 2.7  # tan cerca se dan calor
const WARM_R := 7.0  # hasta dónde abriga un fuego
const COLD := 30.0  # segundos hasta congelarse, a solas y lejos del fuego
const PUFF := 0.20  # cuánto aviva cada soplido
const PATIENCE := 6  # intentos de una sola persona: después cede igual
const ROOM_TIME := 110.0  # segundos con una sala de bloques: después se acomoda sola
const SLIDE := 11.0  # velocidad del bloque
const NOTES := [5, 6, 7]  # por ronda y por persona que hace falta
const WINDOW := 0.55  # margen antes y después de que llega la luz
const HOP := 13.0
const RAMP := 19.5
const SEATS := [Vector2(1.5, 0.45), Vector2(1.5, -0.45), Vector2(0.4, 0.55), Vector2(0.4, -0.55), Vector2(-0.7, 0.55), Vector2(-0.7, -0.55), Vector2(-1.8, 0.4), Vector2(-1.8, -0.4)]

class Imp:  # escarchita: bola de hielo con patas; corre a quien pasa cerca
	var p := Vector2.ZERO
	var home := Vector2.ZERO
	var v := Vector2.ZERO
	var away := 0.0
	var t := 0.0

var imps: Array = []
# aldea
var embers := PackedFloat32Array()  # por brasero: 0 apagado, 1 prendido
var pairs: Array = []  # braseros violetas
var _puffs := {}  # brasero -> [quién sopló, cuándo, soplidos a solas]
# huellas
var stage := 0
var dens: Array = []  # madrigueras de esta etapa: [lugar, tipo de huella, golpes que faltan]
var from := Vector2.ZERO  # de dónde salen los rastros
var walked: Array = []  # rastros ya resueltos: [desde, hasta]
var lid := false  # la última madriguera está helada: de a dos
var cub := Vector2.INF  # el lobezno, cuando aparece
var cub_v := Vector2.ZERO
# bloques
var blocks: Array = []  # por sala: [{at (casilla), p (mundo), to, set (trabado), t}]
var heavy: Array = []  # por sala: cuáles se empujan de a dos
var room_t := 0.0
var melt := 0.0  # se arruinó: falta esto para que vuelva a empezar
var _shove := {}  # [sala, bloque] -> [quién, cuándo, a solas, dirección]
var _plan := {}  # [sala, estado] -> lista de empujones
# campanas
var round_ := 0
var notes := 0
var lights: Array = []  # luces en viaje: [de qué campana, a cuál, ya sonó]
var beat_t := 0.0
var beat_long := 3.5
var chord := false  # este compás es de a dos
var ease := 0  # cuántas veces se aflojó el compás
var _missed := 0
var _hum := PackedFloat32Array()  # campana aturdida por tocarla antes
# trineo
var sled := 0.0
var sled_v := 0.0
var sled_z := 0.0
var sled_mode := "push"  # push, board, ride
var pushing := 0
var drifts := PackedFloat32Array()
var balls: Array = []  # bolas de nieve: [Vector2 pos, velocidad z, radio, vida]
var _next_ball := 2.0
var wait := 0.0
# manada
var howled := {}
var pack_t := -1.0  # desde que contestan los lobos
var ramps: Array = []
# coloso
var boss_mode := "sleep"  # wake, hunt, open
var boss_t := 0.0
var boss_phase := 0
var boss_hp := 0.0
var boss_max := 1.0
var ice := 1.0  # armadura que falta derretir, 0..1
var ice_max := 1.0
var boss_x := 0.0
var waves: Array = []  # pisotones: [centro, radio]
var slams: Array = []  # carámbanos: [punto, falta]
var breath := {}  # soplo: {a, t, who}
var out := PackedFloat32Array([0, 0, 0, 0])  # cuencos apagados: segundos
var frozen := {}  # persona -> segundos que le faltan
var _next_attack := 0.0
var _attacks := 0
var _since_hit := 0.0
var _healing := false
var _seen := {}  # del piloto automático: dónde estaba y si algo lo frena

func begin(at: int = 0) -> void:
	stars = AuroraMap.stars()
	var many := heroes.size()
	pairs = AuroraMap.BOWL_PAIRS[0 if many < 2 else (1 if many < 5 else 2)]
	embers.resize(AuroraMap.BOWLS.size())
	embers.fill(0.0 if at == 0 else 1.0)
	heavy = [[], [], []]
	if many >= 2:
		heavy = [[0], [0], [1]] if many < 5 else [[0], [0, 1], [0, 1]]
	blocks = []
	for i in AuroraMap.ROOMS.size():
		_reset_room(i)
	_make_ride()
	if at > Step.TRACKS:
		cub = AuroraMap.PACK
	_gather([AuroraMap.START, AuroraMap.TRAIL, Vector2(178, 0), Vector2(274, 0), Vector2(339, 0), AuroraMap.PACK - Vector2(14, 0), AuroraMap.PACK, AuroraMap.ARENA + Vector2(0, 12), AuroraMap.ARENA + Vector2(0, 12)][at])
	if cub != Vector2.INF:
		cub = Vector2(center.x, center.z) - Vector2(2.5, 1.5)
	_enter(at)

func _gather(to: Vector2) -> void:
	for i in heroes.size():
		var h: Hero = heroes[i]
		var q := to + (Vector2.from_angle(TAU * i / heroes.size()) * 2.2 if heroes.size() > 1 else Vector2.ZERO)
		h.p = AuroraMap.ground(q)
		h.v = Vector3.ZERO
		h.bubble = 0.0
		h.carry = ""
		h.air = AIR
	center = AuroraMap.ground(to)

func _enter(s: int) -> void:
	step = s
	step_time = 0.0
	got = {}
	shots.clear()
	imps = []
	frozen = {}
	for h in heroes:
		h.carry = ""
		h.air = AIR
	match s:
		Step.EMBERS:
			for q in [Vector2(50, -8), Vector2(56, 12), Vector2(73, -5)]:
				_imp(q)
		Step.TRACKS:
			embers.fill(1.0)
			stage = 0
			walked = []
			from = AuroraMap.TRAIL
			_new_stage()
		Step.BLOCKS: room_t = 0.0
		Step.BELLS:
			round_ = 0
			ease = 0
			_hum.resize(AuroraMap.BELLS)
			_hum.fill(0.0)
			lights = []
			_new_round()
		Step.SLED:
			sled = AuroraMap.SLED_FROM
			sled_v = 0.0
			sled_z = AuroraMap.path_z(sled)
			sled_mode = "push"
			drifts = PackedFloat32Array()
			for q in AuroraMap.DRIFTS:
				drifts.append(3.0 + 1.6 * heroes.size())
			balls = []
			wait = 0.0
		Step.PACK:
			wait = 0.0
			howled = {}
			pack_t = -1.0
		Step.RIDE:
			dist = 0.0
			for i in heroes.size():
				heroes[i].f = Vector2((i - (heroes.size() - 1) * 0.5) * 4.0, 0)
				heroes[i].fv = Vector2.ZERO
				heroes[i].hearts = HEARTS
				heroes[i].bubble = 0.0
		Step.GUARDIAN:
			_gather(AuroraMap.ARENA + Vector2(0, 12))
			for h in heroes:
				h.hearts = HEARTS
			boss_phase = 0
			_boss_enter("wake")
	events.append(["step", s])

func _imp(p: Vector2) -> void:
	var b := Imp.new()
	b.p = p
	b.home = p
	b.t = rng.randf() * TAU
	imps.append(b)

func flying() -> bool: return step == Step.RIDE
func last_step() -> int: return Step.DONE
func in_arena() -> bool: return step >= Step.GUARDIAN
func leash() -> float:
	return [26.0, 28.0, 26.0, 40.0, 22.0, 24.0, 20.0, 20.0, 20.0][step]

func goal() -> int:
	return [AuroraMap.BOWLS.size(), AuroraMap.DENS.size(), AuroraMap.ROOMS.size(), NOTES.size(), 1, 1, 1, 3, 1][step]

func done_count() -> int:
	match step:
		Step.BELLS: return round_
		Step.GUARDIAN: return boss_phase
	return got.size()

func wall() -> float:
	return AuroraMap.GATES[step] if step <= Step.BELLS else 1e9

func boss_bar() -> Array:
	if step != Step.GUARDIAN or boss_mode == "wake":
		return []
	return [boss_hp / boss_max, true] if boss_mode == "open" else [ice / ice_max, false]

func buttons(h: Hero) -> Array:
	if flying():
		return ["Saltar", "Magia"]
	if frozen.has(h):
		return ["Romper el hielo", "Romper el hielo"]
	match step:
		Step.EMBERS:
			if _bowl_near(h) >= 0 and embers[_bowl_near(h)] > 0.0:
				return ["Saltar", "Soplar de a 2" if pairs.has(_bowl_near(h)) else "Soplar"]
		Step.TRACKS:
			if _den_near(h) >= 0:
				return ["Saltar", "Romper de a 2" if lid_on() else "Escarbar"]
		Step.BLOCKS:
			var q := block_near(h)
			if not q.is_empty():
				return ["Saltar", "Empujar de a 2" if heavy[q[0]].has(q[1]) else "Empujar"]
		Step.BELLS:
			if bell_near(h) >= 0:
				return ["Saltar", "Tocar"]
		Step.SLED:
			if sled_mode == "ride":
				return ["—", "—"]
		Step.PACK:
			if wait > 0.0 and pack_t < 0.0:
				return ["Saltar", "Aullar"]
		Step.GUARDIAN:
			if h.carry == "flame":
				return ["Saltar", "Tirar fuego"]
	return ["Saltar", "Magia"]

func hint() -> Array:
	match step:
		Step.EMBERS:
			for i in _puffs:
				if embers[i] > 0.0 and embers[i] < 1.0 and time - _puffs[i][1] < PAIR_TIME:
					return ["¡Este es grande!   Soplen dos personas a la vez", Color("d0a0ff")]
			if heroes.any(func(h): return h.air < AIR * 0.35):
				return ["¡Qué frío!   Júntense o vuelvan al fuego", Color("9fdcff")]
			for i in embers.size():
				if embers[i] > 0.0 and embers[i] < 1.0:
					return ["¡Soplen la brasa antes de que se apague!", Color("ffb05a")]
		Step.TRACKS:
			if lid_on() and stage == AuroraMap.DENS.size() - 1 and heroes.any(func(h): return _den_near(h) >= 0):
				return ["Está helada: rómpanla de a dos", Color("d0a0ff")]
			return ["El lobezno renguea: tres pisadas y una raya", Color("ffe27a")]
		Step.BLOCKS:
			if melt > 0.0:
				return ["Así no sale: la sala vuelve a empezar", Color("9fdcff")]
			for q in _shove:
				if time - _shove[q][1] < PAIR_TIME:
					return ["¡Ese pesa!   Dos personas, para el mismo lado", Color("d0a0ff")]
		Step.BELLS:
			var many: int = NOTES[mini(round_, 2)] * lights_for()
			return ["%s   %d de %d" % ["¡Las violetas, a la vez!" if chord else "Toquen cuando llega la luz", mini(notes, many), many], Color("d0a0ff") if chord else Color("9affc0")]
		Step.SLED:
			if sled_mode == "push":
				if drift_ahead() >= 0:
					return ["¡Magia a la nieve que tapa el camino!", Color("ffb05a")]
				if steep():
					return ["¡El último empujón, entre todos!", Color("d0a0ff")]
				return ["Empujen desde atrás.   Cerca del brasero no hace frío", Color("ffe27a")]
			return ["¡Suban al trineo!" if sled_mode == "board" else "¡Inclínense todos para el mismo lado!", Color("9affc0")]
		Step.PACK:
			if pack_t >= 0.0:
				return ["¡Ahí vienen!", Color("9affc0")]
			if wait > 0.0:
				return ["B = aullar, todos juntos", Color("ffe27a")]
		Step.GUARDIAN:
			if not frozen.is_empty():
				return ["¡Hay alguien congelado!   Tóquenlo para soltarlo", Color("9fdcff")]
			if boss_mode == "open":
				return ["¡Ahora!   Magia al corazón", Color("ff9ae0")]
			if boss_mode == "hunt":
				return ["Saquen fuego de los cuencos y tírenlo al hielo", Color("ffb05a")]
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
		if step == Step.SLED and sled_mode == "ride":
			_sit(h, dt)
		else:
			_move(h, dt)
	if not (step == Step.SLED and sled_mode == "ride"):
		_apart(dt)
	_group()
	_stars()
	_cold(dt)
	_imps(dt)
	_shoot(dt)
	_follow(dt)
	match step:
		Step.EMBERS: _light(dt)
		Step.BLOCKS: _slide_blocks(dt)
		Step.BELLS: _bells(dt)
		Step.SLED: _sled(dt)
		Step.PACK: _pack(dt)
		Step.GUARDIAN: _guardian(dt)

# ---------------------------------------------------------------- caminar por la nieve

func floor_y(x: float, z: float, y: float) -> float:
	return AuroraMap.floor_at(x, z, y)

func _move(h: Hero, dt: float) -> void:
	h.safe = maxf(0.0, h.safe - dt)
	h.cool = maxf(0.0, h.cool - dt)
	if h.bubble > 0.0:
		frozen.erase(h)
		h.bubble -= dt
		h.p = h.p.lerp(center + Vector3(0, 3.0, 0), 1.0 - exp(-2.6 * dt))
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
	if frozen.has(h):  # apretar rápido ayuda a salir
		frozen[h] -= dt + (0.35 if jump or act else 0.0)
		if frozen[h] <= 0.0:
			_thaw(h)
		stick = Vector2.ZERO
		jump = false
		act = false
	if stick != Vector2.ZERO:
		h.face = stick.normalized()
	var ice_ := AuroraMap.icy(h.p.x, h.p.z)
	var want := stick * SPEED * (1.06 if ice_ else 1.0)
	_drive(h, want, (3.6 if ice_ else 12.0) if h.ground else 7.0, dt)
	_slide(h, dt)
	h.glide = h.input.a and not h.ground and h.v.y < 0.0 and not frozen.has(h)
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
	var low := AuroraMap.floor_at(h.p.x, h.p.z, before)
	if h.p.y <= low or (h.ground and h.v.y <= 0.0 and h.p.y - low < 0.5):
		if not h.ground:
			events.append(["land", h.p])
		h.p.y = low
		h.v.y = 0.0
		h.ground = true
	else:
		h.ground = false
	if act and h.cool <= 0.0:
		_act(h)

func _slide(h: Hero, dt: float) -> void:
	var q := Vector2(h.p.x + h.v.x * dt, h.p.z + h.v.z * dt)
	if in_arena():
		q = AuroraMap.ARENA + (q - AuroraMap.ARENA).limit_length(AuroraMap.ARENA_R - 1.0)
		q = _push(q, boss_at(), 6.2)
		for m in AuroraMap.FIRES:
			q = _push(q, AuroraMap.ARENA + m, 1.3)
	else:
		q.x = clampf(q.x, -18.0, minf(wall() - 1.4, 482.0))
		q.y = clampf(q.y, -AuroraMap.HALF, AuroraMap.HALF)
		if step == Step.BLOCKS:
			for i in blocks.size():
				for b in blocks[i]:
					q = _push_box(q, b.p, 1.75)
		if step == Step.SLED:
			q = _push_box(q, Vector2(sled, sled_z), 1.5)
			for i in drifts.size():
				if drifts[i] > 0.0 and h.p.x < AuroraMap.DRIFTS[i] and h.p.x > AuroraMap.DRIFTS[i] - 6.0:
					q.x = minf(q.x, AuroraMap.DRIFTS[i] - 1.6)
		if step <= Step.EMBERS or q.x < 95.0:
			for m in AuroraMap.BOWLS:
				q = _push(q, m, 1.0)
			q = _push(q, AuroraMap.FIRE, 1.5)
		for s in AuroraMap.near(q.x):
			if not AuroraMap.climbs(s) or AuroraMap.top_of(s) > h.p.y + 0.55:
				q = _push(q, s[0], s[1] + (0.1 if AuroraMap.climbs(s) else 0.4))
	h.p.x = q.x
	h.p.z = q.y
	h.p.y = maxf(h.p.y, AuroraMap.height(q.x, q.y))

static func _push(q: Vector2, at: Vector2, r: float) -> Vector2:
	var d := q - at
	return q if d.length_squared() >= r * r else at + (d.normalized() if d.length() > 0.001 else Vector2.RIGHT) * r

static func _push_box(q: Vector2, at: Vector2, r: float) -> Vector2:
	var d := q - at
	if absf(d.x) >= r or absf(d.y) >= r:
		return q
	if absf(d.x) > absf(d.y):
		return Vector2(at.x + r * (1.0 if d.x >= 0.0 else -1.0), q.y)
	return Vector2(q.x, at.y + r * (1.0 if d.y >= 0.0 else -1.0))

func _drop(h: Hero) -> void:
	if h.carry != "":
		events.append(["drop", h.p, h.carry])
	h.carry = ""
	frozen.erase(h)

func _flat(h: Hero) -> Vector2:
	return Vector2(h.p.x, h.p.z)

# ---------------------------------------------------------------- frío y calor

func chilly() -> bool:
	return step == Step.EMBERS or (step == Step.SLED and sled_mode == "push")

## Cuántas personas tiene pegadas: juntarse abriga.
func hugging(h: Hero) -> int:
	return heroes.filter(func(o): return o != h and o.bubble <= 0.0 and o.p.distance_to(h.p) < HUG).size()

func by_fire(p: Vector2) -> bool:
	if step == Step.SLED:
		return p.distance_to(Vector2(sled, sled_z)) < 5.5
	if p.distance_to(AuroraMap.FIRE) < WARM_R + 1.5:
		return true
	for i in embers.size():
		if embers[i] >= 1.0 and p.distance_to(AuroraMap.BOWLS[i]) < WARM_R:
			return true
	return false

## El abrigo de cada persona viaja en `air`: el mismo anillo del cartel que el aire bajo el agua.
func _cold(dt: float) -> void:
	for h in heroes:
		if h.carry == "flame":
			h.carry_t -= dt * (0.4 if hugging(h) > 0 and step == Step.EMBERS else 1.0)
			if h.carry_t <= 0.0:
				_drop(h)
		if not chilly() or h.bubble > 0.0:
			h.air = minf(AIR, h.air + AIR * dt)
			continue
		if by_fire(_flat(h)):
			h.air = minf(AIR, h.air + AIR * 0.55 * dt)
		elif h.carry == "flame":
			h.air = minf(AIR, h.air + AIR * 0.05 * dt)
		else:
			h.air -= AIR / COLD * dt * (0.25 if hugging(h) > 0 else 1.0)
			if h.air <= 0.0:
				h.air = AIR * 0.6
				h.safe = 0.0
				events.append(["chill", h.p])
				hurt(h, _flat(h) + h.face)

# ---------------------------------------------------------------- magia y manos

func _act(h: Hero) -> void:
	match step:
		Step.EMBERS:
			var i := _bowl_near(h)
			if i >= 0 and embers[i] > 0.0:
				_blow(i, h)
				return
		Step.TRACKS:
			var i := _den_near(h)
			if i >= 0:
				_dig(i, h)
				return
		Step.BLOCKS:
			var q := block_near(h)
			if not q.is_empty():
				_shove_block(q[0], q[1], h)
				return
		Step.BELLS:
			var i := bell_near(h)
			if i >= 0:
				_ring(i, h)
				return
		Step.PACK:
			if wait > 0.0 and pack_t < 0.0:
				h.cool = 1.2
				if not howled.has(h):
					h.helped += 1
				howled[h] = time
				events.append(["howl", h.p])
				return
		Step.GUARDIAN:
			for o in frozen:
				if o != h and o.p.distance_to(h.p) < 3.2:
					h.cool = 0.4
					h.helped += 2
					_thaw(o)
					return
			if h.carry == "flame":
				h.carry = ""
				h.cool = 0.45
				var at := h.p + Vector3(0, 1.4, 0)
				var to := heart() + Vector3(rng.randf_range(-1.6, 1.6), rng.randf_range(0.0, 2.0), 0)
				shots.append([at, (to - at).normalized() * 24.0, 1.6, h, true])
				events.append(["throw", at])
				return
	h.cool = 0.4
	var dir := Vector3(h.face.x, 0, h.face.y)
	var at := h.p + Vector3(0, 1.0, 0)
	var best := 14.0
	for t in _targets():
		var d: Vector3 = t - at
		if d.length() < best and Vector2(d.x, d.z).normalized().dot(h.face) > 0.5:
			best = d.length()
			dir = d.normalized()
	shots.append([at + dir * 0.7, dir * 21.0, 0.8, h])
	events.append(["cast", at, h.color])

func _targets() -> Array:
	var list := []
	for b in imps:
		if b.away <= 0.0:
			list.append(AuroraMap.ground(b.p, 0.6))
	for b in balls:
		list.append(AuroraMap.ground(b[0], b[2]))
	if step == Step.SLED and drift_ahead() >= 0:
		list.append(AuroraMap.ground(Vector2(AuroraMap.DRIFTS[drift_ahead()], AuroraMap.path_z(AuroraMap.DRIFTS[drift_ahead()])), 1.0))
	if step == Step.GUARDIAN and boss_mode == "open":
		list.append(heart())
	return list

func _shoot(dt: float) -> void:
	for i in range(shots.size() - 1, -1, -1):
		var q: Array = shots[i]
		q[0] += q[1] * dt
		q[2] -= dt
		var hit := false
		var p := Vector2(q[0].x, q[0].z)
		for b in imps:
			if b.away <= 0.0 and q[0].distance_to(AuroraMap.ground(b.p, 0.6)) < 1.5:
				b.away = 9.0
				hit = true
				q[3].helped += 1
				events.append(["shatter", AuroraMap.ground(b.p, 0.6)])
				break
		for j in range(balls.size() - 1, -1, -1):
			if not hit and p.distance_to(balls[j][0]) < balls[j][2] + 0.7:
				hit = true
				q[3].helped += 1
				events.append(["snowburst", AuroraMap.ground(balls[j][0], 1.0)])
				balls.remove_at(j)
		if not hit and step == Step.SLED:
			var j := drift_ahead()
			if j >= 0 and absf(p.x - AuroraMap.DRIFTS[j]) < 1.6 and absf(p.y - AuroraMap.path_z(p.x)) < 7.0:
				hit = true
				drifts[j] = maxf(0.0, drifts[j] - 1.0)
				q[3].helped += 1
				events.append(["thaw", q[0], drifts[j] <= 0.0])
		if not hit and step == Step.GUARDIAN and q[0].distance_to(heart()) < 4.6:
			if q.size() > 4 and boss_mode == "hunt":
				hit = true
				ice -= 1.0
				_since_hit = 0.0
				q[3].helped += 1
				events.append(["melt", q[0]])
			elif q.size() == 4 and boss_mode == "open" and q[0].distance_to(heart()) < 2.8:
				hit = true
				boss_hp -= 1.0
				q[3].helped += 1
				events.append(["crack", q[0]])
		if hit or q[2] <= 0.0:
			shots.remove_at(i)

func _imps(dt: float) -> void:
	for b in imps:
		b.t += dt
		if b.away > 0.0:
			b.away -= dt
			b.v = Vector2.ZERO
			continue
		var to: Vector2 = b.home + Vector2(cos(b.t * 0.7), sin(b.t * 0.7)) * 4.0
		var speed := 3.0
		var best := 7.5
		for h in heroes:
			var d := _flat(h).distance_to(b.p)
			if h.bubble > 0.0 or h.safe > 0.0:
				continue
			if d < best and b.p.distance_to(b.home) < 12.0:
				best = d
				to = _flat(h)
				speed = 4.6
			if d < 1.2 and h.p.y < AuroraMap.height(b.p.x, b.p.y) + 1.1:
				hurt(h, b.p)
		b.v = b.v.lerp((to - b.p).limit_length(1.0) * speed, 1.0 - exp(-3.0 * dt))
		b.p += b.v * dt
		for s in AuroraMap.near(b.p.x):
			b.p = _push(b.p, s[0], s[1] + 0.7)

# ---------------------------------------------------------------- 1 · los braseros

func _bowl_near(h: Hero) -> int:
	for i in AuroraMap.BOWLS.size():
		if embers[i] < 1.0 and _flat(h).distance_to(AuroraMap.BOWLS[i]) < 3.0:
			return i
	return -1

## Avivar la brasa. En los violetas sólo sirve si otra persona sopló recién.
func _blow(i: int, h: Hero) -> void:
	h.cool = 0.24
	events.append(["puff", h.p, AuroraMap.BOWLS[i]])
	if pairs.has(i):
		var last: Array = _puffs.get(i, [null, -9.0, 0])
		var together: bool = last[0] != null and last[0] != h and time - last[1] < PAIR_TIME
		_puffs[i] = [h, time, last[2] if together else last[2] + 1]
		if not together and last[2] < PATIENCE:
			embers[i] = maxf(embers[i], 0.3)  # al menos no se apaga
			return
	embers[i] = minf(1.0, embers[i] + PUFF)
	h.helped += 1

func _light(dt: float) -> void:
	for i in embers.size():
		var at: Vector2 = AuroraMap.BOWLS[i]
		if embers[i] >= 1.0:
			if not got.has(i):
				got[i] = true
				_puffs.erase(i)
				events.append(["got", AuroraMap.ground(at, 1.6), "ember", got.size()])
			continue
		if embers[i] > 0.0:
			embers[i] = maxf(0.0, embers[i] - 0.055 * dt)
			if embers[i] <= 0.0:
				events.append(["fade", AuroraMap.ground(at, 1.2)])
		else:
			for h in heroes:
				if h.carry == "flame" and h.bubble <= 0.0 and _flat(h).distance_to(at) < 2.6:
					h.carry = ""
					h.helped += 1
					embers[i] = 0.35
					events.append(["ember", AuroraMap.ground(at, 1.3)])
					break
	for h in heroes:  # tomar fuego de la hoguera o de un brasero que ya arde
		if h.carry != "" or h.bubble > 0.0 or _bowl_near(h) >= 0:
			continue
		var close := _flat(h).distance_to(AuroraMap.FIRE) < 3.0
		for i in embers.size():
			close = close or (embers[i] >= 1.0 and _flat(h).distance_to(AuroraMap.BOWLS[i]) < 2.4)
		if close:
			h.carry = "flame"
			h.carry_t = FLAME
			events.append(["take", h.p])
	if got.size() == AuroraMap.BOWLS.size():
		_next()

# ---------------------------------------------------------------- 2 · las huellas del lobezno

## Tipos de huella: 0 lobezno (renguea) · 1 liebre · 2 ciervo · 3 pájaro · 4 oso.
func _new_stage() -> void:
	dens = []
	var many := 3 if heroes.size() < 3 else (4 if heroes.size() < 5 else 5)
	var right := rng.randi() % many
	var other := [1, 2, 3, 4]
	for i in range(3, 0, -1):
		var j := rng.randi() % (i + 1)
		var keep: int = other[i]
		other[i] = other[j]
		other[j] = keep
	for i in many:
		dens.append([AuroraMap.DENS[stage][i], 0 if i == right else other.pop_back(), 2])
	lid = stage == AuroraMap.DENS.size() - 1 and heroes.size() > 1
	_puffs = {}
	step_time = 0.0

func right_den() -> int:
	for i in dens.size():
		if dens[i][1] == 0:
			return i
	return -1

func lid_on() -> bool:
	return lid and stage == AuroraMap.DENS.size() - 1

func _den_near(h: Hero) -> int:
	if step != Step.TRACKS:
		return -1
	for i in dens.size():
		if dens[i][2] > 0 and _flat(h).distance_to(dens[i][0]) < 2.9:
			return i
	return -1

func _dig(i: int, h: Hero) -> void:
	var q: Array = dens[i]
	h.cool = 0.35
	var at := AuroraMap.ground(q[0])
	events.append(["dig", at])
	if lid_on():
		var last: Array = _puffs.get(i, [null, -9.0, 0])
		var together: bool = last[0] != null and last[0] != h and time - last[1] < PAIR_TIME
		_puffs[i] = [h, time, last[2] + 1]
		if not together and last[2] < PATIENCE:
			events.append(["push", at])
			return
	q[2] -= 1
	if q[2] > 0:
		return
	h.helped += 1
	if q[1] != 0:
		events.append(["wrong_den", at, q[1]])
		_imp(q[0])
		imps[-1].away = 1.2
		return
	got[stage] = true
	walked.append([from, q[0]])
	from = q[0]
	stage += 1
	imps = []
	events.append(["got", at + Vector3(0, 0.8, 0), "den", stage])
	if stage == AuroraMap.DENS.size():
		cub = q[0]
		events.append(["cub", at])
		_next()
	else:
		_new_stage()

## El lobezno trota detrás de quien tenga más cerca.
func _follow(dt: float) -> void:
	if cub == Vector2.INF or in_arena():
		return
	var to := Vector2(center.x, center.z)
	var best := INF
	for h in heroes:
		if h.bubble <= 0.0 and _flat(h).distance_to(cub) < best:
			best = _flat(h).distance_to(cub)
			to = _flat(h)
	if step == Step.SLED and sled_mode == "ride":
		cub = Vector2(sled + 2.4, sled_z)
		cub_v = Vector2(sled_v, 0)
		return
	if step == Step.PACK and wait > 0.0:
		to = AuroraMap.PACK + Vector2(3.5, -2.0)
		best = to.distance_to(cub) + 2.0
	var gap := to - cub
	var want := gap.normalized() * clampf((best - 2.1) * 3.0, 0.0, 8.5) if best > 2.1 else Vector2.ZERO
	cub_v = cub_v.lerp(want, 1.0 - exp(-5.0 * dt))
	cub += cub_v * dt
	if gap.length() > 40.0:
		cub = to
	for s in AuroraMap.near(cub.x):
		cub = _push(cub, s[0], s[1] + 0.5)
	if step == Step.BLOCKS:
		for row in blocks:
			for b in row:
				cub = _push_box(cub, b.p, 1.8)

# ---------------------------------------------------------------- 3 · los bloques de hielo

func _reset_room(i: int) -> void:
	var row := []
	for q in AuroraMap.cells(i, "B"):
		row.append({"at": q, "p": AuroraMap.cell(i, q), "to": q, "set": false, "t": 0.0})
	if blocks.size() <= i:
		blocks.append(row)
	else:
		blocks[i] = row

func room_state(i: int) -> Array:
	return blocks[i].map(func(b): return b.to)

## Hasta dónde resbala el bloque `j` si se lo empuja para `d`; la misma casilla si no se mueve.
static func glide_to(room: int, state: Array, j: int, d: Vector2i) -> Vector2i:
	var rows: Array = AuroraMap.ROOMS[room].rows
	var at: Vector2i = state[j]
	if rows[at.y][at.x] == "o":
		return at
	var back := at - d
	if back.y >= 0 and back.y < rows.size() and back.x >= 0 and back.x < rows[0].length() and (rows[back.y][back.x] == "#" or state.has(back)):
		return at  # no hay lugar para pararse a empujar
	while true:
		var q := at + d
		if q.x < 0 or q.y < 0 or q.y >= rows.size() or q.x >= rows[0].length() or rows[q.y][q.x] == "#" or state.has(q):
			return at
		at = q
		if rows[q.y][q.x] == "o":
			return at
	return at

static func room_done(room: int, state: Array) -> bool:
	return AuroraMap.cells(room, "o").all(func(q): return state.has(q))

const WAYS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

## Camino más corto para resolver la sala desde este estado: [[bloque, dirección], ...]. null = no tiene.
func solve(room: int, state: Array) -> Variant:
	var key := [room, state]
	if _plan.has(key):
		return _plan[key]
	var seen := {state: null}
	var queue := [state]
	var i := 0
	var end: Variant = null
	while i < queue.size():
		var s: Array = queue[i]
		i += 1
		if room_done(room, s):
			end = s
			break
		for j in s.size():
			for d in WAYS:
				var to := glide_to(room, s, j, d)
				if to == s[j]:
					continue
				var t := s.duplicate()
				t[j] = to
				if not seen.has(t):
					seen[t] = [s, j, d]
					queue.append(t)
	var out_: Variant = null
	if end != null:
		out_ = []
		var s: Array = end
		while seen[s] != null:
			var q: Array = seen[s]
			out_.push_front([q[1], q[2]])
			_plan[[room, s]] = out_.slice(1)
			s = q[0]
	_plan[key] = out_
	return out_

func room_now() -> int:
	for i in blocks.size():
		if not got.has(i):
			return i
	return -1

## [sala, bloque] que esta persona puede empujar, o vacío.
func block_near(h: Hero) -> Array:
	if step != Step.BLOCKS or melt > 0.0:
		return []
	var best := 3.0
	var pick := []
	for i in blocks.size():
		if got.has(i):
			continue
		for j in blocks[i].size():
			var b: Dictionary = blocks[i][j]
			var d := _flat(h).distance_to(b.p)
			if d < best and not b.set and b.at == b.to:
				best = d
				pick = [i, j]
	return pick

func _shove_block(i: int, j: int, h: Hero) -> void:
	h.cool = 0.4
	var b: Dictionary = blocks[i][j]
	var d: Vector2 = b.p - _flat(h)
	var way := Vector2i(int(signf(d.x)), 0) if absf(d.x) > absf(d.y) else Vector2i(0, int(signf(d.y)))
	var to := glide_to(i, room_state(i), j, way)
	if to == b.at:
		events.append(["stuck", b.p])
		return
	if heavy[i].has(j):
		var key := [i, j]
		var last: Array = _shove.get(key, [null, -9.0, 0, way])
		var together: bool = last[0] != null and last[0] != h and time - last[1] < PAIR_TIME and last[3] == way
		if not together:
			_shove[key] = [h, time, last[2] + 1, way]
			if last[2] + 1 < PATIENCE:
				events.append(["push", AuroraMap.ground(b.p)])
				return
		else:
			last[0].helped += 1
		_shove.erase(key)
	h.helped += 1
	b.to = to
	b.t = 0.0
	events.append(["shove", b.p, way])

func _slide_blocks(dt: float) -> void:
	room_t += dt
	var moving := false
	for i in blocks.size():
		for b in blocks[i]:
			if b.at == b.to:
				continue
			moving = true
			b.t += dt
			var end := AuroraMap.cell(i, b.to)
			b.p = b.p.move_toward(end, minf(SLIDE, 2.5 + 26.0 * b.t) * dt)
			for h in heroes:  # aparta a quien se cruza
				var q := _push_box(_flat(h), b.p, 1.75)
				h.p.x = q.x
				h.p.z = q.y
			if b.p == end:
				b.at = b.to
				b.set = AuroraMap.ROOMS[i].rows[b.at.y][b.at.x] == "o"
				events.append(["lock" if b.set else "bump_ice", AuroraMap.ground(b.p, 1.0)])
	if moving:
		return
	var i := room_now()
	if i < 0:
		_next()
		return
	if melt > 0.0:
		melt -= dt
		if melt <= 0.0:
			_reset_room(i)
			events.append(["reform", i])
		return
	if room_done(i, room_state(i)):
		got[i] = true
		room_t = 0.0
		for h in heroes:
			h.helped += 1
		events.append(["got", Vector3(center.x, AuroraMap.FLOOR + 1.5, center.z), "room", got.size()])
		if got.size() == blocks.size():
			_next()
		return
	var plan: Variant = solve(i, room_state(i))
	if plan == null:
		melt = 2.6
		events.append(["melting", i])
	elif room_t > ROOM_TIME and fmod(room_t, 2.0) < dt:  # nadie queda trabado: el hielo se acomoda solo
		var b: Dictionary = blocks[i][plan[0][0]]
		b.to = glide_to(i, room_state(i), plan[0][0], plan[0][1])
		b.t = 0.0
		events.append(["shove", b.p, plan[0][1]])

# ---------------------------------------------------------------- 4 · las campanas de hielo

## Cuántas luces viajan a la vez.
func lights_for() -> int:
	var many := heroes.size()
	return 1 if many == 1 else (2 if many <= 3 else (3 if many <= 6 else 4))

func window() -> float:
	return WINDOW + 0.12 * ease

func _new_round() -> void:
	notes = 0
	_missed = 0
	_new_beat(true)

func _new_beat(first := false) -> void:
	var old := lights.map(func(q): return q[1])
	lights = []
	beat_t = 0.0
	beat_long = (3.9 if first else 3.5 - 0.3 * round_) + 0.4 * ease
	var many := lights_for()
	chord = many > 1 and (round_ > 0 or notes >= 4) and rng.randf() < 0.6
	for i in many:
		var a: int = old[i] if i < old.size() else (i * 2) % AuroraMap.BELLS
		var list := []
		for d in [-2, -1, 1, 2]:  # cerca de donde estaba: se llega caminando
			var b := posmod(a + d, AuroraMap.BELLS)
			if not lights.any(func(q): return q[1] == b):
				list.append(b)
		if list.is_empty():
			list = range(AuroraMap.BELLS).filter(func(b): return not lights.any(func(q): return q[1] == b))
		lights.append([a, list[rng.randi() % list.size()], false])
	events.append(["beat"])

func bell_near(h: Hero) -> int:
	for i in AuroraMap.BELLS:
		if _flat(h).distance_to(AuroraMap.bell(i)) < 3.1:
			return i
	return -1

## Falta (negativo) o sobra (positivo) para que la luz llegue justo.
func off_beat() -> float:
	return beat_t - beat_long

func _ring(i: int, h: Hero) -> void:
	h.cool = 0.3
	if _hum[i] > 0.0:
		events.append(["ring_low", i])
		return
	for q in lights:
		if q[1] == i and not q[2]:
			if absf(off_beat()) <= window():
				q[2] = true
				q.append(h)
				events.append(["ring_ok", i])
			else:
				_hum[i] = 0.7  # tocar antes la aturde: apretar sin mirar no sirve
				events.append(["ring_low", i])
			return
	events.append(["ring_low", i])

func _bells(dt: float) -> void:
	for i in _hum.size():
		_hum[i] = maxf(0.0, _hum[i] - dt)
	beat_t += dt
	var all := lights.all(func(q): return q[2])
	if off_beat() <= window() and not (all and off_beat() > 0.15):
		return
	var hit := lights.filter(func(q): return q[2])
	if chord and hit.size() < 2 and ease < 2:  # las primeras dos violetas suenan juntas o no suenan
		hit = []
	for q in hit:
		notes += 1
		q[3].helped += 1
	if hit.is_empty():
		_missed += 1
		events.append(["miss"])
		if _missed >= 3:
			_missed = 0
			ease = mini(ease + 1, 4)
	else:
		events.append(["notes", notes])
	if ease >= 4:
		notes += 1  # ya tan aflojado, la canción avanza sola
	if notes >= NOTES[round_] * lights_for():
		round_ += 1
		events.append(["got", AuroraMap.ground(AuroraMap.LAKE, 2.0), "bells", round_])
		if round_ >= NOTES.size():
			lights = []
			_next()
		else:
			_new_round()
	else:
		_new_beat()

# ---------------------------------------------------------------- 5 · el trineo

func drift_ahead() -> int:
	if step != Step.SLED:
		return -1
	for i in drifts.size():
		if drifts[i] > 0.0 and AuroraMap.DRIFTS[i] - sled < 9.0 and AuroraMap.DRIFTS[i] > sled:
			return i
	return -1

func steep() -> bool:
	return sled_mode == "push" and sled > AuroraMap.STEEP - 2.5

## Quién está empujando: pegado al trineo, del lado de atrás o de costado, y con el palito hacia adelante.
func pushes(h: Hero) -> bool:
	return h.bubble <= 0.0 and Vector2(h.input.x, h.input.y).dot(Vector2(1, 0)) > 0.3 and h.p.x < sled + 0.6 and _flat(h).distance_to(Vector2(sled, sled_z)) < 3.4

func _sled(dt: float) -> void:
	match sled_mode:
		"push":
			pushing = heroes.filter(pushes).size()
			var here := heroes.filter(func(h): return h.bubble <= 0.0).size()
			var need := 1
			if steep() and heroes.size() > 1:
				wait += dt
				need = maxi(2, ceili(heroes.size() * 0.6)) if wait < 14.0 else 1
			var want := 0.0
			if pushing >= need:
				want = 2.5 * sqrt(float(pushing) / maxi(1, here)) + 0.25
			elif pushing > 0:
				want = 0.12
			elif sled > AuroraMap.SLED_FROM:
				want = -0.6
			var stop := 1e9
			for i in drifts.size():
				if drifts[i] > 0.0 and AuroraMap.DRIFTS[i] > sled:
					stop = minf(stop, AuroraMap.DRIFTS[i] - 3.4)
			sled_v = lerpf(sled_v, want, 1.0 - exp(-4.0 * dt))
			sled = clampf(sled + sled_v * dt, AuroraMap.SLED_FROM, minf(stop, AuroraMap.SLED_TOP))
			sled_z = AuroraMap.path_z(sled)
			_roll_balls(dt)
			if sled >= AuroraMap.SLED_TOP - 0.05:
				sled_mode = "board"
				wait = 0.0
				balls = []
				events.append(["top", AuroraMap.ground(Vector2(sled, sled_z), 1.5)])
		"board":
			wait += dt
			var here := heroes.filter(func(h): return h.bubble <= 0.0)
			if not here.is_empty() and wait > 0.8 and (wait > 9.0 or here.all(func(h): return _flat(h).distance_to(Vector2(sled, sled_z)) < 4.5)):
				sled_mode = "ride"
				sled_v = 1.0
				for h in heroes:
					h.bubble = 0.0
				events.append(["sledding", AuroraMap.ground(Vector2(sled, sled_z))])
		"ride":
			var lean := 0.0
			for h in heroes:
				lean += h.input.y / heroes.size()
			sled_v = minf(sled_v + 5.0 * dt, 12.5)
			sled += sled_v * dt
			sled_z = clampf(lerpf(sled_z, AuroraMap.path_z(sled), 1.0 - exp(-1.6 * dt)) + lean * 7.0 * dt, AuroraMap.path_z(sled) - 5.0, AuroraMap.path_z(sled) + 5.0)
			if sled >= AuroraMap.SLED_END:
				for h in heroes:
					h.helped += 2
					h.v = Vector3(6, 4, 0)
					h.ground = false
				events.append(["got", AuroraMap.ground(Vector2(sled, sled_z), 1.5), "sled", 1])
				_next()

func _sit(h: Hero, dt: float) -> void:
	h.safe = 0.5
	var i := heroes.find(h)
	var at: Variant = Vector2(sled, sled_z) + SEATS[i % SEATS.size()]
	h.p = h.p.lerp(AuroraMap.ground(at, 0.55), 1.0 - exp(-14.0 * dt))
	h.v = Vector3.ZERO
	h.ground = true
	h.face = Vector2(1, clampf(h.input.y * 0.4, -0.4, 0.4)).normalized()

## Bolas que bajan rodando de la ladera y cruzan el camino.
func _roll_balls(dt: float) -> void:
	_next_ball -= dt
	if _next_ball <= 0.0 and sled > AuroraMap.SLED_FROM + 3.0 and sled < AuroraMap.SLED_TOP - 3.0:
		_next_ball = rng.randf_range(2.2, 3.4) * (1.0 if heroes.size() > 2 else 1.5)
		var x := sled + rng.randf_range(-4.0, 9.0)
		balls.append([Vector2(x, -30), rng.randf_range(6.0, 8.0), rng.randf_range(0.9, 1.4), 9.0])
		events.append(["ball", AuroraMap.ground(Vector2(x, AuroraMap.path_z(x)))])
	for i in range(balls.size() - 1, -1, -1):
		var b: Array = balls[i]
		b[0].y += b[1] * dt
		b[3] -= dt
		var gone: bool = b[3] <= 0.0 or b[0].y > 30.0
		for h in heroes:
			if h.bubble <= 0.0 and _flat(h).distance_to(b[0]) < b[2] + 0.5 and h.p.y < AuroraMap.height(b[0].x, b[0].y) + b[2] * 1.5:
				hurt(h, b[0] - Vector2(0, 1))
		if b[0].distance_to(Vector2(sled, sled_z)) < b[2] + 1.6:
			gone = true
			sled = maxf(AuroraMap.SLED_FROM, sled - 0.8)
			sled_v = -1.0
			events.append(["snowburst", AuroraMap.ground(b[0], 1.0)])
		if gone:
			balls.remove_at(i)

# ---------------------------------------------------------------- 6 · la manada

func _pack(dt: float) -> void:
	if pack_t >= 0.0:
		pack_t += dt
		if pack_t > 4.6:
			_next()
		return
	var here := heroes.filter(func(h): return h.bubble <= 0.0)
	var on := here.filter(func(h): return _flat(h).distance_to(AuroraMap.PACK) < 7.5)
	if wait > 0.0 or (not here.is_empty() and on.size() == here.size()):
		wait += dt
	elif not on.is_empty():
		pushing += 1  # cuenta cuadros: a los 12 s no se espera más
		if pushing * dt > 12.0:
			wait = dt
	if wait > 0.0 and (heroes.all(func(h): return howled.has(h) and time - howled[h] < 4.0) or wait > 10.0):
		pack_t = 0.0
		events.append(["pack", AuroraMap.ground(AuroraMap.PACK)])

# ---------------------------------------------------------------- 7 · la gran bajada

## f.x = carril, f.y = alto sobre la nieve.
func _make_ride() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 404
	var d := 130.0
	var x := 0.0
	var i := 0
	while d < fly_length - 170.0:
		var t := d / fly_length
		x = clampf(x + r.randf_range(-9.5, 9.5), -12.5, 12.5)
		if i % 3 == 2:
			ramps.append([d, x])
			rings.append([d + 19.0, Vector2(x, 7.4), false])
		else:
			rings.append([d, Vector2(x, 1.6), false])
		if t > 0.10 and r.randf() < 0.5 + 0.3 * t:  # rocas y troncos
			var side := -1.0 if x > 0.0 else 1.0
			pillars.append([d + 40.0, side * r.randf_range(1.0, 13.0), r.randf_range(1.7, 2.7)])
		if t > 0.18 and i % 3 != 2 and r.randf() < 0.5:  # bolas que ruedan
			foes.append([d + 52.0, Vector2(r.randf_range(-11, 11), 0.9), true, r.randf() * TAU])
		if t > 0.62 and r.randf() < 0.6:  # púas de hielo que brotan
			bolts.append([d + 26.0, r.randf_range(-13, 13), 0.0])
		d += lerpf(72.0, 58.0, t)
		i += 1

func foe_at(q: Array) -> Vector2:
	return q[1] + Vector2(sin(q[3] * 1.2) * 3.4, 0)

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
		var on: bool = h.f.y <= 0.01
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
			if absf(d.y) < 1.5 and absf(d.x) < 2.5:
				var push := (signf(d.x) if d.x != 0.0 else 1.0) * (2.5 - absf(d.x)) * 0.5 * minf(1.0, 14.0 * dt)  # los lobos no se enciman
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
				if absf(h.f.x - q[1]) < q[2] + 0.5 and h.f.y < 3.6:
					_bump(h, signf(h.f.x - q[1]))
	for q in foes:
		q[3] += dt
		if q[2] and absf(q[0] - dist) < 1.3:
			for h in heroes:
				if absf(h.f.x - foe_at(q).x) < 1.8 and h.f.y < 1.7:
					_bump(h, signf(h.f.x - foe_at(q).x))
	for q in bolts:
		if q[2] <= 0.0 and q[0] - dist < 70.0:
			q[2] = 0.001
			events.append(["warn_bolt", q[1], q[0]])
		elif q[2] > 0.0:
			q[2] += dt
			if absf(q[0] - dist) < 1.4:
				for h in heroes:
					if absf(h.f.x - q[1]) < 1.9 and h.f.y < 4.0:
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
			to = q[1].x + (turn - (heroes.size() - 1) * 0.5) * minf(2.6, 15.0 / heroes.size())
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

# ---------------------------------------------------------------- 8 · el coloso de escarcha

const INHALE := 1.7
const BLOW := 1.5
const CONE := 0.30  # medio ángulo del soplo

func boss_at() -> Vector2:
	return AuroraMap.ARENA + Vector2(boss_x, -11)

## El pecho: ahí pega el fuego y, sin hielo, late el corazón.
func heart() -> Vector3:
	return Vector3(boss_at().x, 3.0 if boss_mode == "open" else 4.4, boss_at().y + 5.2)

func fire_at(i: int) -> Vector2:
	return AuroraMap.ARENA + AuroraMap.FIRES[i]

func _toughness() -> float:
	return 8.0 + 2.0 * boss_phase if heroes.size() < 2 else 3.0 + 10.0 * heroes.size() + 2.5 * boss_phase

func _armor() -> float:
	return 3.0 + boss_phase if heroes.size() < 2 else 2.0 + 4.0 * heroes.size() + 1.5 * boss_phase

func _boss_enter(m: String) -> void:
	boss_mode = m
	boss_t = 0.0
	breath = {}
	events.append(["boss", m])
	match m:
		"wake":
			slams = []
			waves = []
			boss_x = 0.0
			boss_max = _toughness()
			boss_hp = boss_max
			ice_max = _armor()
			ice = ice_max
			out.fill(0.0)
		"hunt": _next_attack = 2.0
		"open":
			slams = []
			for h in heroes:
				h.carry = ""

func _thaw(h: Hero) -> void:
	frozen.erase(h)
	h.safe = maxf(h.safe, 1.2)
	events.append(["free", h.p])

func _guardian(dt: float) -> void:
	boss_t += dt
	_since_hit += dt
	var hurry := 1.0 - 0.13 * boss_phase
	for i in out.size():
		if out[i] > 0.0:
			out[i] -= dt
			if out[i] <= 0.0:
				events.append(["relight", i])
	if Array(out).all(func(q): return q > 0.0):  # nunca se quedan sin fuego
		out[rng.randi() % out.size()] = 0.01
	for h in heroes:
		if h.carry == "" and h.bubble <= 0.0 and not frozen.has(h) and h.cool <= 0.0 and boss_mode == "hunt":
			for i in out.size():
				if out[i] <= 0.0 and _flat(h).distance_to(fire_at(i)) < 2.6:
					h.carry = "flame"
					h.carry_t = FLAME
					events.append(["take", h.p])
					break
	match boss_mode:
		"wake":
			if boss_t > 4.5:
				_boss_enter("hunt")
		"hunt":
			if breath.is_empty():
				boss_x = move_toward(boss_x, 4.5 * sin(boss_t * 0.4), 1.6 * dt)
			if _since_hit > 4.0:  # sin fuego se vuelve a helar, despacio
				ice = minf(ice_max, ice + 0.05 * ice_max * dt)
			if ice <= 0.0:
				events.append(["armor", boss_phase])
				_boss_enter("open")
			elif not breath.is_empty():
				_breathe(dt, hurry)
			else:
				_next_attack -= dt
				if _next_attack <= 0.0:
					_attacks += 1
					match _attacks % 3:
						1:
							waves.append([boss_at() + Vector2(0, 3), 5.0])
							if boss_phase > 0:
								waves.append([boss_at() + Vector2(0, 3), 0.0])
							events.append(["stomp", AuroraMap.ground(boss_at() + Vector2(0, 5))])
							_next_attack = 2.6 * hurry
						2:
							var who := heroes.filter(func(h): return h.bubble <= 0.0)
							if not who.is_empty():
								var h: Hero = who[rng.randi() % who.size()]
								breath = {"who": h, "a": (_flat(h) - boss_at()).angle(), "t": 0.0}
								events.append(["inhale"])
						_:
							_icicles()
							_next_attack = 3.0 * hurry
		"open":
			if boss_hp <= 0.0:
				boss_phase += 1
				events.append(["got", heart(), "heart", boss_phase])
				if boss_phase >= 3:
					waves.clear()
					slams.clear()
					frozen.clear()
					_next()
					return
				boss_max = _toughness()
				boss_hp = boss_max
				ice_max = _armor()
				ice = ice_max
				_boss_enter("hunt")
			elif boss_t > 8.5:
				ice = ice_max * 0.55
				_boss_enter("hunt")
	for i in range(waves.size() - 1, -1, -1):
		waves[i][1] += (8.5 + boss_phase) * dt
		for h in heroes:
			if h.bubble <= 0.0 and absf(_flat(h).distance_to(waves[i][0]) - waves[i][1]) < 0.6 and h.p.y < AuroraMap.height(h.p.x, h.p.z) + 0.6:
				hurt(h, waves[i][0])
		if waves[i][1] > 34.0:
			waves.remove_at(i)
	for i in range(slams.size() - 1, -1, -1):
		slams[i][1] -= dt
		if slams[i][1] <= 0.0:
			for h in heroes:
				if h.bubble <= 0.0 and _flat(h).distance_to(slams[i][0]) < 2.4:
					hurt(h, slams[i][0])
			events.append(["slam", slams[i][0]])
			slams.remove_at(i)
	if heroes.all(func(h): return h.bubble > 0.0):
		boss_hp = minf(boss_max, boss_hp + boss_max * 0.5 / BUBBLE * dt)
		ice = minf(ice_max, ice + ice_max * 0.3 / BUBBLE * dt)
		if not _healing:
			events.append(["boss_heal"])
		_healing = true
	else:
		_healing = false

func _icicles() -> void:
	for i in 2 + boss_phase + heroes.size() / 3:
		var h: Hero = heroes[rng.randi() % heroes.size()]
		var at := _flat(h) + (Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(3.5, 8.0) if i > 0 else Vector2.ZERO)
		at = AuroraMap.ARENA + (at - AuroraMap.ARENA).limit_length(AuroraMap.ARENA_R - 2.0)
		slams.append([at, 1.4 + 0.25 * i])
		events.append(["warn_slam", at, 1.4 + 0.25 * i])

## El soplo: junta aire, y después congela lo que tenga adelante y apaga los cuencos.
func _breathe(dt: float, hurry: float) -> void:
	breath.t += dt
	var long := INHALE * hurry
	if breath.t < long - 0.5 and breath.who.bubble <= 0.0:
		breath.a = lerp_angle(breath.a, (_flat(breath.who) - boss_at()).angle(), 1.0 - exp(-4.0 * dt))
	if breath.t < long:
		return
	if breath.t - dt < long:
		events.append(["exhale"])
	for h in heroes:
		if h.bubble <= 0.0 and h.safe <= 0.0 and not frozen.has(h) and in_breath(_flat(h)):
			hurt(h, boss_at())
			if h.bubble <= 0.0:
				h.v = Vector3.ZERO
				h.carry = ""
				frozen[h] = 3.4
				events.append(["freeze", h.p])
	for i in out.size():
		if out[i] <= 0.0 and in_breath(fire_at(i)):
			out[i] = 7.0
			events.append(["snuff", i])
	if breath.t > long + BLOW:
		breath = {}
		_next_attack = 2.2 * hurry

func blowing() -> bool:
	return not breath.is_empty() and breath.t >= INHALE * (1.0 - 0.13 * boss_phase)

func in_breath(p: Vector2) -> bool:
	return absf(angle_difference(breath.a, (p - boss_at()).angle())) < CONE

# ---------------------------------------------------------------- flecha y piloto automático

func target(at: Vector3) -> Vector3:
	match step:
		Step.EMBERS:
			if heroes.any(func(h): return h.carry == "flame"):
				var cold := range(embers.size()).filter(func(i): return embers[i] <= 0.0)
				if not cold.is_empty():
					return ReefSim._closest(at, cold.map(func(i): return AuroraMap.ground(AuroraMap.BOWLS[i], 1.0)))
			return AuroraMap.ground(AuroraMap.FIRE, 1.0)
		Step.TRACKS:
			if step_time > THINK_TIME and right_den() >= 0:
				return AuroraMap.ground(dens[right_den()][0], 0.5)
		Step.BLOCKS:
			var i := room_now()
			if i < 0:
				return Vector3.INF
			if room_t > THINK_TIME and melt <= 0.0:
				var plan: Variant = solve(i, room_state(i))
				if plan != null and not plan.is_empty():
					var b: Vector2 = blocks[i][plan[0][0]].p
					return AuroraMap.ground(b - Vector2(plan[0][1]) * 2.4, 0.5)
			var mid := AuroraMap.cell(i, Vector2i(2, 2))
			return AuroraMap.ground(mid, 1.0) if Vector2(at.x, at.z).distance_to(mid) > 14.0 else Vector3.INF
		Step.SLED:
			return AuroraMap.ground(Vector2(sled, sled_z), 1.5)
		Step.PACK: return AuroraMap.ground(AuroraMap.PACK, 1.0)
	return Vector3.INF

func _think(h: Hero) -> void:
	var turn := heroes.find(h)
	var me := _flat(h)
	var c := Vector2(center.x, center.z)
	var to := c + Vector2.from_angle(turn * 1.3) * 2.5
	var a := false
	var b := false
	match step:
		Step.EMBERS:
			var order := []  # primero las brasas que hay que avivar
			for i in embers.size():
				if embers[i] < 1.0:
					order.append(i)
			order.sort_custom(func(p, q): return (AuroraMap.BOWLS[p].distance_to(AuroraMap.FIRE) - 60.0 * embers[p]) < (AuroraMap.BOWLS[q].distance_to(AuroraMap.FIRE) - 60.0 * embers[q]))
			if not order.is_empty():
				var glow := order.filter(func(i): return embers[i] > 0.0)
				var i: int = order[0]
				if h.carry == "flame":
					var cold := order.filter(func(q): return embers[q] <= 0.0)
					if not cold.is_empty():
						i = cold[(turn / 2) % cold.size()] if heroes.size() < 5 else cold[(turn / 2) % mini(2, cold.size())]
						to = AuroraMap.BOWLS[i]
				elif not glow.is_empty() and (AuroraMap.BOWLS[glow[0]].distance_to(me) < 22.0 or turn % 2 == 0):
					i = glow[0]
					to = AuroraMap.BOWLS[i] + (me - AuroraMap.BOWLS[i]).normalized() * 1.8
					b = _bowl_near(h) == i and not h.b_was and h.cool <= 0.0
				else:
					to = AuroraMap.FIRE
					for q in embers.size():
						if embers[q] >= 1.0 and AuroraMap.BOWLS[q].distance_to(me) < to.distance_to(me):
							to = AuroraMap.BOWLS[q]
		Step.TRACKS:
			var i := right_den()
			if turn % 3 == 1 and step_time < 12.0 and stage < 3:  # alguien revisa otra
				i = (i + 1) % dens.size()
				if dens[i][2] <= 0:
					i = right_den()
			to = dens[i][0] + (me - dens[i][0]).normalized() * 1.6
			b = _den_near(h) == i and not h.b_was and h.cool <= 0.0
		Step.BLOCKS:
			var i := room_now()
			if i >= 0:
				var plan: Variant = solve(i, room_state(i))
				if plan != null and not plan.is_empty():
					var j: int = plan[0][0]
					var way := Vector2(plan[0][1])
					var at: Vector2 = blocks[i][j].p
					var spot := at - way * 2.3 + way.orthogonal() * ((turn % 2) * 1.4 - 0.7 if heroes.size() > 1 else 0.0)
					if turn >= 2:
						spot = at - way * (4.5 + turn * 0.6) + way.orthogonal() * ((turn % 3 - 1) * 1.6)
					var rel := me - at
					if rel.normalized().dot(-way) < 0.55 and rel.length() < 5.0:  # primero rodea el bloque
						var side := way.orthogonal()
						spot = at + side * (3.2 if rel.dot(side) >= 0.0 else -3.2) - way * 2.6
						if absf(rel.dot(side)) < 2.4 and rel.dot(way) > 0.0:
							spot = at + side * (3.4 if rel.dot(side) >= 0.0 else -3.4) + way * 2.0
					to = spot
					b = block_near(h) == [i, j] and turn < 2 and rel.normalized().dot(-way) > 0.8 and not h.b_was and h.cool <= 0.0
		Step.BELLS:
			if turn < lights.size():
				var i: int = lights[turn][1]
				to = AuroraMap.bell(i) + (AuroraMap.LAKE - AuroraMap.bell(i)).normalized() * 1.6
				b = bell_near(h) == i and off_beat() > -0.2 and not lights[turn][2] and not h.b_was
			else:
				to = AuroraMap.LAKE + Vector2.from_angle(turn * 1.1) * 4.0
		Step.SLED:
			var at := Vector2(sled, sled_z)
			if sled_mode == "push":
				to = at + Vector2(-2.0, (turn % 4 - 1.5) * 1.2)
				if me.distance_to(to) < 1.3 or (h.p.x < sled - 0.8 and me.distance_to(at) < 3.0):
					to = me + Vector2(3, 0)
				if drift_ahead() >= 0 and at.x > AuroraMap.DRIFTS[drift_ahead()] - 5.0:
					var snow := Vector2(AuroraMap.DRIFTS[drift_ahead()], AuroraMap.path_z(AuroraMap.DRIFTS[drift_ahead()]))
					to = me + (snow - me).normalized() if me.distance_to(snow) < 10.0 else at + Vector2(-2.4, 0)
					b = me.distance_to(snow) < 10.0 and not h.b_was
			else:
				to = at + Vector2(-2.5, (turn % 3 - 1) * 1.5)
			for q in balls:
				if q[0].distance_to(me) < 7.0 and q[0].y < me.y and absf(q[0].x - sled) < 3.5:
					h.face = (q[0] - me).normalized()
					b = not h.b_was
					to = me + h.face
		Step.PACK:
			to = AuroraMap.PACK + Vector2.from_angle(turn * 0.9) * 3.0
			b = wait > 0.6 and not h.b_was
		Step.GUARDIAN: 
			to = _think_boss(h, turn, me)
			if boss_mode == "open":
				b = not h.b_was and h.p.distance_to(heart()) < 13.0
			elif h.carry == "flame":
				b = not h.b_was
			for o in frozen:
				if o != h and o.p.distance_to(h.p) < 9.0:
					to = _flat(o)
					b = o.p.distance_to(h.p) < 3.0 and not h.b_was
			for w in waves:
				var gap: float = me.distance_to(w[0]) - w[1]
				if gap > 0.2 and gap < 2.6 and h.ground:
					a = true
	for q in imps:
		if q.away <= 0.0 and q.p.distance_to(me) < 6.0:
			h.face = (q.p - me).normalized()
			b = b or not h.b_was
			if q.p.distance_to(me) < 3.0:
				to = me + (me - q.p).normalized() * 3.0
	var d := (to - me)
	d = d.limit_length(1.0) if d.length() > 0.5 else Vector2.ZERO
	var last: Array = _seen.get(h, [me, time, 0.0])
	if time - last[1] > 0.4:
		var held := d.length() > 0.6 and me.distance_to(last[0]) < 0.7 and not (step == Step.SLED and sled_mode == "push" and me.distance_to(Vector2(sled, sled_z)) < 4.0)
		last = [me, time, (1.3 if held else maxf(0.0, last[2] - 0.4)), -last[3] if held and last.size() > 3 and rng.randf() < 0.4 else (last[3] if last.size() > 3 else (1.0 if turn % 2 == 0 else -1.0))]
	_seen[h] = last
	if last[2] > 0.0:  # algo lo frena: lo rodea
		d = d.rotated(1.45 * last[3])
	h.input = {"x": d.x, "y": d.y, "a": a, "b": b}

func _think_boss(_h: Hero, turn: int, me: Vector2) -> Vector2:
	var h: Hero = heroes[turn]
	var to := AuroraMap.ARENA + Vector2((turn - (heroes.size() - 1) * 0.5) * 3.0, 8)
	if boss_mode == "open":
		to = Vector2(heart().x, heart().z) + Vector2(sin(turn * 1.3) * 4.0, 5.0)
	elif h.carry == "":
		var best := INF
		for i in out.size():
			var d := me.distance_to(fire_at(i)) + (4.0 if (i + turn) % 2 == 0 else 0.0)
			if out[i] <= 0.0 and d < best:
				best = d
				to = fire_at(i)
	if not breath.is_empty() and absf(angle_difference(breath.a, (me - boss_at()).angle())) < CONE + 0.14:
		var side := signf(angle_difference(breath.a, (me - boss_at()).angle()))
		to = me + (me - boss_at()).normalized().orthogonal() * -(side if side != 0.0 else 1.0) * -5.0
	for q in slams:
		if q[0].distance_to(me) < 3.4:
			to = me + (me - q[0] + Vector2(0.1, 0.05)).normalized() * 5.0
	return to
