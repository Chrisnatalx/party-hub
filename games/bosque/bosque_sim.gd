## Reglas de Bosque encantado, sin nada de dibujo: la luz que viaja, los personajes, los bichos,
## los disparos y el jefe. El juego llama a tick(dt) y la vista lee el estado y la lista `events`.
## Todo pasa en el plano: Vector2(x, z) en metros. Los bichos van en arreglos paralelos porque
## llegan a ser cientos; un bicho muerto se saca al final del tick (sweep), nunca en el medio.
class_name BosqueSim
extends RefCounted

enum Bug { BEETLE, SPIDER, MOTH, SNAIL, BOSS }
enum State { PLAY, WON, LOST }

const BUGS := [
	{"hp": 9.0, "speed": 2.7, "dmg": 5.0, "r": 0.45, "pts": 1},
	{"hp": 15.0, "speed": 4.3, "dmg": 6.0, "r": 0.5, "pts": 2},
	{"hp": 13.0, "speed": 3.0, "dmg": 5.0, "r": 0.45, "pts": 2},
	{"hp": 120.0, "speed": 1.5, "dmg": 13.0, "r": 0.95, "pts": 6},
	{"hp": 3300.0, "speed": 2.0, "dmg": 18.0, "r": 2.5, "pts": 80},
]
const MAX_BUGS := 420
const LIGHT_R := 12.0
const LIGHT_SPEED := 0.95
const STOPS := [0.24, 0.50, 0.76]  # fracción del camino donde la luz se frena y viene una oleada
const STOP_TIME := 22.0
const HERO_SPEED := 6.2
const HERO_HP := 100.0
const DARK_DMG := 11.0  # vida por segundo afuera de la luz
const REVIVE_TIME := 2.6
const REVIVE_R := 2.4
const DASH_TIME := 0.24
const DASH_SPEED := 19.0
const DASH_WAIT := 1.6
const CELL := 1.5
const GRID := 48

## Personaje y arma. `every` = segundos entre ataques; `reach` = alcance en metros.
const KINDS := [
	{"id": "zorro", "name": "Zorro", "weapon": "Farol de fuego", "color": Color("ff8a3c"), "every": 0.1, "reach": 5.4, "dmg": 3.8, "armor": 0.25},
	{"id": "buho", "name": "Búho", "weapon": "Cetro de hielo", "color": Color("6fd0ff"), "every": 0.5, "reach": 11.0, "dmg": 15.0},
	{"id": "ardilla", "name": "Ardilla", "weapon": "Ametralladora de nueces", "color": Color("d99a52"), "every": 0.13, "reach": 10.0, "dmg": 6.0},
	{"id": "erizo", "name": "Erizo", "weapon": "Rayo saltarín", "color": Color("ffe45c"), "every": 0.85, "reach": 9.0, "dmg": 12.0},
	{"id": "oso", "name": "Oso", "weapon": "Martillo sísmico", "color": Color("c98a6a"), "every": 0.8, "reach": 4.3, "dmg": 30.0, "armor": 0.45},
	{"id": "conejo", "name": "Conejo", "weapon": "Luna bumerán", "color": Color("e7c6ff"), "every": 1.0, "reach": 9.0, "dmg": 13.0},
	{"id": "sapo", "name": "Sapo", "weapon": "Bombas de esporas", "color": Color("86e36a"), "every": 1.0, "reach": 9.5, "dmg": 30.0},
	{"id": "ciervo", "name": "Ciervo", "weapon": "Hojas que giran", "color": Color("ff7fb0"), "every": 0.0, "reach": 3.2, "dmg": 15.0, "armor": 0.45},
]

class Hero:
	var id := 0
	var name := ""
	var kind := 0
	var color := Color.WHITE
	var p := Vector2.ZERO
	var v := Vector2.ZERO
	var face := Vector2(0, 1)  # hacia dónde mira (y apunta)
	var hp := HERO_HP
	var down := false
	var revive := 0.0  # 0..1
	var input := {"x": 0.0, "y": 0.0, "a": false, "b": false}
	var was := {"a": false, "b": false}
	var auto := false
	var cool := 0.0
	var dash := 0.0
	var dash_wait := 0.0
	var dash_dir := Vector2.ZERO
	var charge := 0.0  # poder especial, 0..1
	var special := 0.0  # segundos que le quedan al especial activo
	var hurt := 0.0
	var safe := 0.0  # inmune
	var swing := 0.0  # para animar el ataque: 1 al atacar y baja
	var spin := 0.0
	var spare := 0  # veces que se levanta sin ayuda (sólo si juegan 1 o 2)
	var kills := 0
	var score := 0
	var saves := 0
	var dealt := 0.0

class Shot:
	var p := Vector2.ZERO
	var v := Vector2.ZERO
	var from := Vector2.ZERO
	var to := Vector2.ZERO
	var kind := 0  # el personaje que la tiró; -1 = de un bicho
	var life := 0.0
	var span := 1.0
	var dmg := 0.0
	var r := 0.4
	var owner: Hero
	var seen := {}

var rng := RandomNumberGenerator.new()
var state := State.PLAY
var time := 0.0
var heroes: Array[Hero] = []
var route := PackedVector2Array()  # un punto por metro
var travelled := 0.0
var stop_left := 0.0
var stops_done := 0
var light := Vector2.ZERO
var power := 1.0
var level := 1
var xp := 0.0
var shots: Array[Shot] = []
var orbs: Array = []  # [pos, tipo(0 luz, 1 corazón), edad]
var events: Array = []  # lo que la vista convierte en chispas, sacudones y carteles
var boss_on := false
var boss_mode := "walk"  # walk, aim, charge, cast
var boss_t := 0.0
var boss_dir := Vector2.ZERO
var boss_next := 0
var boss_max := 1.0

var n := 0
var px := PackedFloat32Array()
var pz := PackedFloat32Array()
var vx := PackedFloat32Array()
var vz := PackedFloat32Array()
var hp := PackedFloat32Array()
var kind := PackedInt32Array()
var slow := PackedFloat32Array()
var flash := PackedFloat32Array()
var phase := PackedFloat32Array()
var cool := PackedFloat32Array()
var aim := PackedInt32Array()  # a qué personaje sigue
var _next := PackedInt32Array()
var _head := PackedInt32Array()
var _frame := 0
var _budget := 0.0

static func make_route() -> PackedVector2Array:
	var pts := [Vector2(0, 0), Vector2(26, -3), Vector2(50, 9), Vector2(76, 13), Vector2(100, 0), Vector2(126, -13), Vector2(152, -9), Vector2(178, 4), Vector2(206, 2)]
	var c := Curve2D.new()
	for i in pts.size():
		var a: Vector2 = pts[maxi(i - 1, 0)]
		var b: Vector2 = pts[mini(i + 1, pts.size() - 1)]
		var t := (b - a) / 6.0
		c.add_point(pts[i], -t, t)
	var out := PackedVector2Array()
	var len := c.get_baked_length()
	for i in int(len) + 1:
		out.append(c.sample_baked(i))
	return out

func _init(seed_value := 0) -> void:
	rng.seed = seed_value
	if seed_value == 0:
		rng.randomize()
	route = make_route()
	for arr in ["px", "pz", "vx", "vz", "hp", "slow", "flash", "phase", "cool"]:
		var a := PackedFloat32Array()
		a.resize(MAX_BUGS)
		set(arr, a)
	kind.resize(MAX_BUGS)
	aim.resize(MAX_BUGS)
	_next.resize(MAX_BUGS)
	_head.resize(GRID * GRID)
	_head.fill(-1)
	light = route[0]

func add_hero(id: int, p_name: String, p_kind: int, color: Color, auto := false) -> Hero:
	var h := Hero.new()
	h.id = id
	h.name = p_name
	h.kind = p_kind
	h.color = color
	h.auto = auto
	heroes.append(h)
	return h

## Todos arrancan en ronda en el medio de la luz.
func begin() -> void:
	for i in heroes.size():
		var a := TAU * i / heroes.size() + PI * 0.5
		heroes[i].p = light + Vector2.from_angle(a) * (0.0 if heroes.size() == 1 else 2.6)
		heroes[i].face = Vector2.from_angle(a)
	for h in heroes:  # con poca gente no siempre hay quien ayude
		h.spare = maxi(0, 3 - heroes.size())

func progress() -> float:
	return travelled / (route.size() - 1)

func standing() -> Array:
	return heroes.filter(func(h): return not h.down)

func _crowd() -> float:  # cuánto más duro con más gente
	return 0.62 + 0.38 * heroes.size()

func tick(dt: float) -> void:
	if state != State.PLAY:
		return
	time += dt
	_frame += 1
	_move_light(dt)
	_index()  # antes que nada: los poderes ya buscan bichos cerca
	for h in heroes:
		_move_hero(h, dt)
	for h in heroes:
		if not h.down:
			_attack(h, dt)
	_move_bugs(dt)
	if boss_on:
		_move_boss(dt)
	_move_shots(dt)
	_take_orbs(dt)
	_sweep()
	if not boss_on:
		_spawn(dt)
	elif n < 20 + heroes.size() * 9:
		_budget += dt * 2.6 * _crowd()
		while _budget >= 1.0:
			_budget -= 1.0
			_add_near(Bug.BEETLE if rng.randf() < 0.7 else Bug.SPIDER)
	if standing().is_empty() and not heroes.any(func(h): return h.spare > 0):
		state = State.LOST

# ---------------------------------------------------------------- la luz

func _move_light(dt: float) -> void:
	if boss_on:
		return
	if stop_left > 0.0:
		stop_left -= dt
		if stop_left <= 0.0:
			events.append(["go"])
		return
	travelled = minf(travelled + LIGHT_SPEED * dt, route.size() - 1.0)
	var i := mini(int(travelled), route.size() - 2)
	light = route[i].lerp(route[i + 1], travelled - i)
	if stops_done < STOPS.size() and progress() >= STOPS[stops_done]:
		stops_done += 1
		stop_left = STOP_TIME
		events.append(["wave", stops_done])
	elif progress() >= 1.0:
		_start_boss()

func _start_boss() -> void:
	boss_on = true
	add_bug(Bug.BOSS, light + Vector2(LIGHT_R + 6.0, 0))
	var b := n - 1
	hp[b] = BUGS[Bug.BOSS].hp * _crowd() * power
	boss_max = hp[b]
	boss_mode = "walk"
	boss_t = 3.0
	events.append(["boss"])

func boss_index() -> int:
	for i in n:
		if kind[i] == Bug.BOSS:
			return i
	return -1

# ---------------------------------------------------------------- personajes

func _move_hero(h: Hero, dt: float) -> void:
	h.hurt = maxf(0.0, h.hurt - dt * 3.0)
	h.safe = maxf(0.0, h.safe - dt)
	h.swing = maxf(0.0, h.swing - dt * 4.0)
	h.dash_wait = maxf(0.0, h.dash_wait - dt)
	if h.down:
		_lie(h, dt)
		return
	if h.auto:
		_think(h)
	var d := Vector2(h.input.x, h.input.y).limit_length(1.0)
	if d.length() < 0.15:
		d = Vector2.ZERO
	if h.input.a and not h.was.a and h.dash_wait <= 0.0:
		h.dash = DASH_TIME
		h.dash_wait = DASH_WAIT
		h.safe = maxf(h.safe, DASH_TIME + 0.1)
		h.dash_dir = d.normalized() if d != Vector2.ZERO else h.face
		events.append(["dash", h.p, h.dash_dir, h.color])
	if h.input.b and not h.was.b and h.charge >= 1.0:
		_special(h)
	h.was = {"a": h.input.a, "b": h.input.b}
	if h.dash > 0.0:
		h.dash -= dt
		h.v = h.dash_dir * DASH_SPEED
	else:
		h.v = h.v.lerp(d * HERO_SPEED, 1.0 - exp(-14.0 * dt))
	h.p += h.v * dt
	h.p = light + (h.p - light).limit_length(LIGHT_R + 7.0)
	if d != Vector2.ZERO and h.swing <= 0.0:
		h.face = h.face.lerp(d.normalized(), 1.0 - exp(-12.0 * dt)).normalized()
	if h.p.distance_to(light) > LIGHT_R:
		h.hp -= DARK_DMG * dt
		_check_down(h)

## En el piso: la luz lo arrastra, y se levanta si alguien se queda al lado.
func _lie(h: Hero, dt: float) -> void:
	h.v = Vector2.ZERO
	h.p = light + (h.p - light).limit_length(LIGHT_R - 2.5)
	var helper: Hero = null
	for o in heroes:
		if not o.down and o.p.distance_to(h.p) < REVIVE_R:
			helper = o
	if helper != null or h.spare > 0:
		h.revive += dt / REVIVE_TIME
	else:
		h.revive = maxf(0.0, h.revive - dt * 0.25)
	if h.revive >= 1.0:
		h.down = false
		h.revive = 0.0
		h.hp = HERO_HP * 0.6
		h.safe = 2.0
		if helper != null:
			helper.saves += 1
			helper.score += 10
		else:
			h.spare -= 1
		_push_all(h.p, 5.0, 9.0)
		events.append(["up", h.p, h.color])

func hurt(h: Hero, dmg: float) -> void:
	if h.down or h.safe > 0.0:
		return
	h.hp -= dmg * (1.0 - KINDS[h.kind].get("armor", 0.0))  # los de cerca aguantan más
	h.hurt = 1.0
	h.safe = 0.45
	events.append(["ouch", h.p, h.color])
	_check_down(h)

func _check_down(h: Hero) -> void:
	if h.hp > 0.0 or h.down:
		return
	h.hp = 0.0
	h.down = true
	h.revive = 0.0
	h.special = 0.0
	h.dash = 0.0
	events.append(["down", h.p, h.color, h.name])

## Piloto automático: para quien se desconectó y para las pruebas de equilibrio.
func _think(h: Hero) -> void:
	var go := (light - h.p) * 0.16
	var friend: Hero = null
	for o in heroes:
		if o.down and o != h and (friend == null or o.p.distance_to(h.p) < friend.p.distance_to(h.p)):
			friend = o
	if friend != null:
		go += (friend.p - h.p).limit_length(1.6)
		if friend.p.distance_to(h.p) < REVIVE_R * 0.6:
			go = Vector2.ZERO
	var near := 0
	var keep: float = 1.8 if KINDS[h.kind].reach < 4.0 else 3.6
	for i in n:
		var d := h.p - Vector2(px[i], pz[i])
		var l: float = d.length() - BUGS[kind[i]].r
		if l < keep:
			near += 1
			go += d.normalized() * (keep - l) * 0.55
	for o in heroes:
		if o != h and not o.down and o.p.distance_to(h.p) < 3.6:
			go += (h.p - o.p) * 0.2
	go = go.limit_length(1.0)
	h.input = {"x": go.x, "y": go.y, "a": near > 5 and h.hp < 60.0 and _frame % 20 == 0, "b": h.charge >= 1.0 and (near > 4 or boss_on) and _frame % 20 == 0}

# ---------------------------------------------------------------- armas

func _nearest(p: Vector2, reach: float) -> int:
	var best := -1
	var bd := reach
	for i in n:
		if hp[i] <= 0.0:
			continue
		var d: float = sqrt((px[i] - p.x) * (px[i] - p.x) + (pz[i] - p.y) * (pz[i] - p.y)) - (2.3 if kind[i] == Bug.BOSS else 0.0)
		if d < bd:
			bd = d
			best = i
	return best

func at(i: int) -> Vector2:
	return Vector2(px[i], pz[i])

func _attack(h: Hero, dt: float) -> void:
	var k: Dictionary = KINDS[h.kind]
	h.cool -= dt * (1.0 + 0.035 * (level - 1))
	h.special = maxf(0.0, h.special - dt)
	h.charge = minf(1.0, h.charge + dt / 45.0)
	if h.kind == 7:
		_blades(h, dt)
		return
	if h.cool > 0.0:
		return
	var i := _nearest(h.p, k.reach)
	if i < 0:
		return
	h.cool = k.every
	var d := (at(i) - h.p).normalized()
	h.face = d
	h.swing = 1.0
	var dmg: float = k.dmg * power
	match h.kind:
		0:
			for j in within(h.p, k.reach):
				var to := at(j) - h.p
				if to.normalized().dot(d) > 0.80:
					hit(j, dmg, h, to.normalized() * 0.8)
			events.append(["fire", h.p, d])
		1:
			_shoot(h, d, 15.0, 0.85, dmg, 0.55)
		2:
			_shoot(h, d.rotated(rng.randf_range(-0.10, 0.10)), 22.0, 0.5, dmg, 0.3)
		3:
			_chain(h, i, dmg, 6)
		4:
			for j in within(h.p, k.reach):
				hit(j, dmg, h, (at(j) - h.p).normalized() * 10.0)
			events.append(["slam", h.p, k.reach])
		5:
			var s := _shoot(h, d, 14.0, 1.5, dmg, 0.85)
			s.from = h.p
		6:
			_lob(h, at(i) + Vector2(vx[i], vz[i]) * 0.5, dmg)

func _shoot(h: Hero, d: Vector2, speed: float, life: float, dmg: float, r: float) -> Shot:
	var s := Shot.new()
	s.owner = h
	s.kind = h.kind if h != null else -1
	s.p = (h.p + d * 0.7) if h != null else Vector2.ZERO
	s.v = d * speed
	s.life = life
	s.span = life
	s.dmg = dmg
	s.r = r
	shots.append(s)
	return s

func _lob(h: Hero, to: Vector2, dmg: float) -> void:
	var s := _shoot(h, Vector2.ZERO, 0.0, 0.6, dmg, 2.9)
	s.from = h.p
	s.to = to

func _chain(h: Hero, first: int, dmg: float, jumps: int) -> void:
	var from := h.p
	var used := {}
	var i := first
	while i >= 0 and jumps > 0:
		used[i] = true
		events.append(["zap", from, at(i)])
		from = at(i)
		hit(i, dmg, h, Vector2.ZERO)
		dmg *= 0.9
		jumps -= 1
		i = -1
		var best := 4.5
		for j in within(from, 4.5):
			if not used.has(j) and at(j).distance_to(from) < best:
				best = at(j).distance_to(from)
				i = j

## Hojas del ciervo: siempre girando; cada bicho las siente cada 0,3 s.
func _blades(h: Hero, dt: float) -> void:
	var big := h.special > 0.0
	h.spin += dt * (5.5 if big else 4.2)
	if h.cool > 0.0:
		return
	h.cool = 0.3
	var reach: float = KINDS[7].reach * (1.9 if big else 1.0)
	for j in within(h.p, reach):
		hit(j, KINDS[7].dmg * power * (1.8 if big else 1.0), h, (at(j) - h.p).normalized() * 3.0)

func _special(h: Hero) -> void:
	h.charge = 0.0
	h.safe = maxf(h.safe, 0.6)
	var dmg: float = 45.0 * power
	events.append(["special", h.p, KINDS[h.kind].color, h.kind])
	match h.kind:
		0, 4:
			for j in within(h.p, 8.5):
				hit(j, dmg * (1.6 if h.kind == 0 else 1.2), h, (at(j) - h.p).normalized() * (6.0 if h.kind == 0 else 16.0))
		1:
			for j in within(light, LIGHT_R + 3.0):
				slow[j] = 4.0
				hit(j, dmg * 0.5, h, Vector2.ZERO)
		2:
			for q in 60:
				_shoot(h, Vector2.from_angle(TAU * q / 20.0 + q * 0.05), 13.0 + 4.0 * (q % 3), 0.9, 12.0 * power, 0.4)
		3:
			for q in 9:
				var i := _nearest(light + Vector2.from_angle(rng.randf() * TAU) * rng.randf() * 11.0, 30.0)
				if i >= 0:
					_chain(h, i, dmg * 0.6, 4)
		5:
			for q in 10:
				_shoot(h, Vector2.from_angle(TAU * q / 10.0), 14.0, 1.8, 24.0 * power, 1.0).from = h.p
		6:  # cura a todo el equipo cerca y estalla alrededor
			for o in heroes:
				if not o.down and o.p.distance_to(h.p) < 9.0:
					o.hp = minf(HERO_HP, o.hp + 50.0)
				elif o.down and o.p.distance_to(h.p) < 9.0:
					o.revive = maxf(o.revive, 0.99)
			for q in 8:
				_lob(h, h.p + Vector2.from_angle(TAU * q / 8.0) * 5.0, dmg * 0.7)
		7:
			h.special = 6.0

func hit(i: int, dmg: float, h: Hero, push: Vector2) -> void:
	if i >= n or hp[i] <= 0.0:
		return
	var real := minf(dmg, hp[i])
	hp[i] -= dmg
	flash[i] = 1.0
	var weight: float = [1.0, 0.9, 1.2, 0.25, 0.0][kind[i]]
	vx[i] += push.x * weight
	vz[i] += push.y * weight
	if h != null:
		h.dealt += real
		h.charge = minf(1.0, h.charge + real / (900.0 * power))
		if hp[i] <= 0.0:
			h.kills += 1
			h.score += BUGS[kind[i]].pts

func _push_all(p: Vector2, r: float, force: float) -> void:
	for j in within(p, r):
		hit(j, 0.0, null, (at(j) - p).normalized() * force)

# ---------------------------------------------------------------- bichos

func add_bug(k: int, p: Vector2) -> void:
	if n >= MAX_BUGS:
		return
	px[n] = p.x
	pz[n] = p.y
	vx[n] = 0.0
	vz[n] = 0.0
	hp[n] = BUGS[k].hp * (1.0 + 1.5 * progress()) if k != Bug.BOSS else BUGS[k].hp
	kind[n] = k
	slow[n] = 0.0
	flash[n] = 0.0
	phase[n] = rng.randf()
	cool[n] = rng.randf_range(1.0, 3.0)
	aim[n] = rng.randi() % maxi(1, heroes.size())
	n += 1

func _add_near(k: int, around := -1.0) -> void:
	var a := rng.randf() * TAU if around < 0.0 else around
	add_bug(k, light + Vector2.from_angle(a) * rng.randf_range(LIGHT_R + 6.0, LIGHT_R + 10.0))

func _spawn(dt: float) -> void:
	var t := progress()
	var rate: float = (3.0 + 8.0 * t) * _crowd() * minf(1.0, 0.35 + time / 20.0)
	if stop_left > 0.0:
		rate *= 1.55
	_budget += rate * dt
	while _budget >= 1.0:
		var r := rng.randf()
		var k := Bug.BEETLE
		if t > 0.55 and r < 0.045 or t > 0.3 and r < 0.022:
			k = Bug.SNAIL
		elif t > 0.10 and r > 0.80:
			k = Bug.SPIDER
		elif t > 0.24 and r > 0.68:
			k = Bug.MOTH
		_budget -= [1.0, 1.3, 1.4, 5.0][k]
		if stop_left > 0.0 and k == Bug.BEETLE and rng.randf() < 0.12:  # montón que llega junto
			var a := rng.randf() * TAU
			for q in 5:
				_add_near(k, a + rng.randf_range(-0.2, 0.2))
			_budget -= 4.0
		else:
			_add_near(k)

func _index() -> void:
	_head.fill(-1)
	var ox := light.x - GRID * CELL * 0.5
	var oz := light.y - GRID * CELL * 0.5
	for i in n:
		var c := clampi(int((px[i] - ox) / CELL), 0, GRID - 1) + clampi(int((pz[i] - oz) / CELL), 0, GRID - 1) * GRID
		_next[i] = _head[c]
		_head[c] = i

## Índices de los bichos vivos que tocan el círculo.
func within(p: Vector2, r: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	var ox := light.x - GRID * CELL * 0.5
	var oz := light.y - GRID * CELL * 0.5
	var pad := r + 1.0
	for cz in range(clampi(int((p.y - pad - oz) / CELL), 0, GRID - 1), clampi(int((p.y + pad - oz) / CELL), 0, GRID - 1) + 1):
		for cx in range(clampi(int((p.x - pad - ox) / CELL), 0, GRID - 1), clampi(int((p.x + pad - ox) / CELL), 0, GRID - 1) + 1):
			var i := _head[cx + cz * GRID]
			while i >= 0:
				var rr := r + 0.45
				var dx := px[i] - p.x
				var dz := pz[i] - p.y
				if hp[i] > 0.0 and kind[i] != Bug.BOSS and dx * dx + dz * dz < rr * rr:
					out.append(i)
				i = _next[i]
	if boss_on:
		var b := boss_index()
		if b >= 0 and hp[b] > 0.0 and at(b).distance_to(p) < r + BUGS[Bug.BOSS].r:
			out.append(b)
	return out

func _target(i: int) -> Hero:
	var best := -1
	var bd := 1e9
	for j in heroes.size():
		var h := heroes[j]
		if h.down:
			continue
		var d := (h.p.x - px[i]) ** 2 + (h.p.y - pz[i]) ** 2
		if d < bd:
			bd = d
			best = j
	aim[i] = best
	return heroes[best] if best >= 0 else null

func _move_bugs(dt: float) -> void:
	var ease := 1.0 - exp(-6.0 * dt)
	for i in n:
		var k := kind[i]
		flash[i] = maxf(0.0, flash[i] - dt * 7.0)
		if k == Bug.BOSS:
			continue
		var h: Hero = heroes[aim[i]] if aim[i] >= 0 else null
		if h == null or h.down or (i + _frame) % 30 == 0:
			h = _target(i)
		var goal := h.p if h != null else light
		var dx := goal.x - px[i]
		var dz := goal.y - pz[i]
		var d := sqrt(dx * dx + dz * dz) + 0.001
		var s: float = BUGS[k].speed
		if slow[i] > 0.0:
			slow[i] -= dt
			s *= 0.25
		dx /= d
		dz /= d
		if k == Bug.MOTH:
			var w := sin(time * 3.0 + phase[i] * 40.0)
			if d < 5.5:
				dx = -dx
				dz = -dz
			var tx := dx - dz * w * 1.1
			dz = dz + dx * w * 1.1
			dx = tx
			cool[i] -= dt
			if cool[i] <= 0.0 and d < 11.0 and slow[i] <= 0.0 and h != null:
				cool[i] = rng.randf_range(2.6, 3.8)
				_spit(at(i), (goal - at(i)).normalized() * 6.0, BUGS[k].dmg)
		else:
			var w := sin(time * 4.0 + phase[i] * 40.0) * 0.35
			var tx := dx - dz * w
			dz = dz + dx * w
			dx = tx
		vx[i] += (dx * s - vx[i]) * ease
		vz[i] += (dz * s - vz[i]) * ease
		px[i] += vx[i] * dt
		pz[i] += vz[i] * dt
		if (i + _frame) % 3 == 0:
			_spread(i)
		if h != null and d < BUGS[k].r + 0.55 and k != Bug.MOTH:
			hurt(h, BUGS[k].dmg)
		if absf(px[i] - light.x) + absf(pz[i] - light.y) > 48.0:  # quedó atrás: vuelve por el borde
			var q := light + Vector2.from_angle(rng.randf() * TAU) * (LIGHT_R + 8.0)
			px[i] = q.x
			pz[i] = q.y

## Que no se encimen: se separan de los de su celda y las vecinas.
func _spread(i: int) -> void:
	var ox := light.x - GRID * CELL * 0.5
	var oz := light.y - GRID * CELL * 0.5
	var cx := clampi(int((px[i] - ox) / CELL), 0, GRID - 1)
	var cz := clampi(int((pz[i] - oz) / CELL), 0, GRID - 1)
	var ri: float = BUGS[kind[i]].r
	var left := 10
	for z in range(maxi(cz - 1, 0), mini(cz + 2, GRID)):
		for x in range(maxi(cx - 1, 0), mini(cx + 2, GRID)):
			var j := _head[x + z * GRID]
			while j >= 0 and left > 0:
				if j != i:
					var dx := px[i] - px[j]
					var dz := pz[i] - pz[j]
					var need: float = (ri + BUGS[kind[j]].r) * 0.95
					var q := dx * dx + dz * dz
					if q < need * need and q > 0.0001:
						q = sqrt(q)
						var f := (need - q) / q * 0.4
						px[i] += dx * f
						pz[i] += dz * f
						left -= 1
				j = _next[j]

func _spit(p: Vector2, v: Vector2, dmg: float) -> void:
	var s := _shoot(null, Vector2.ZERO, 0.0, 3.2, dmg, 0.35)
	s.p = p
	s.v = v

func _sweep() -> void:
	var i := 0
	while i < n:
		if hp[i] > 0.0:
			i += 1
			continue
		var p := at(i)
		var k := kind[i]
		events.append(["die", p, k])
		if k == Bug.BOSS:
			state = State.WON
		elif rng.randf() < 0.022:
			orbs.append([p, 1, 0.0])
		elif orbs.size() < 180 and rng.randf() < (0.4 if k != Bug.SNAIL else 1.0):
			orbs.append([p, 0, 0.0])
		n -= 1
		px[i] = px[n]; pz[i] = pz[n]; vx[i] = vx[n]; vz[i] = vz[n]; hp[i] = hp[n]
		slow[i] = slow[n]; flash[i] = flash[n]; phase[i] = phase[n]; cool[i] = cool[n]
		kind[i] = kind[n]; aim[i] = aim[n]

func _move_boss(dt: float) -> void:
	var b := boss_index()
	if b < 0:
		return
	var p := at(b)
	var rage := 1.0 + 0.6 * (1.0 - hp[b] / boss_max)
	boss_t -= dt * rage
	var h := _target(b)
	var to := ((h.p if h != null else light) - p)
	var speed: float = BUGS[Bug.BOSS].speed * (0.35 if slow[b] > 0.0 else 1.0)
	slow[b] = maxf(0.0, slow[b] - dt)
	match boss_mode:
		"walk":
			boss_dir = boss_dir.lerp(to.normalized(), 1.0 - exp(-3.0 * dt))
			p += boss_dir * speed * dt
			if boss_t <= 0.0:
				boss_next = (boss_next + 1) % 3
				boss_mode = "aim" if boss_next != 2 else "cast"
				boss_t = 1.0
				boss_dir = to.normalized()
				if boss_mode == "aim":
					events.append(["warn_line", p, boss_dir, 1.0 / rage])
				else:
					events.append(["warn_ring", p, 1.0 / rage])
		"aim":
			if boss_t <= 0.0:
				boss_mode = "charge"
				boss_t = 0.95
		"charge":
			p += boss_dir * 17.0 * dt
			if boss_t <= 0.0:
				boss_mode = "walk"
				boss_t = 2.6
				events.append(["slam", p, 4.0])
		"cast":
			if boss_t <= 0.0:
				boss_mode = "walk"
				boss_t = 3.0
				var m := 16 + heroes.size()
				for q in m:
					_spit(p + Vector2.from_angle(TAU * q / m) * 2.4, Vector2.from_angle(TAU * q / m) * 6.5, 8.0)
				for q in 5 + heroes.size():
					_add_near(Bug.BEETLE)
				events.append(["roar", p])
	p = light + (p - light).limit_length(LIGHT_R + 4.0)
	px[b] = p.x
	pz[b] = p.y
	vx[b] = boss_dir.x
	vz[b] = boss_dir.y
	for o in heroes:
		if not o.down and o.p.distance_to(p) < BUGS[Bug.BOSS].r + 0.5:
			hurt(o, BUGS[Bug.BOSS].dmg)

# ---------------------------------------------------------------- disparos y luces sueltas

func _move_shots(dt: float) -> void:
	var keep: Array[Shot] = []
	for s in shots:
		s.life -= dt
		if s.kind == 6:  # bomba en el aire
			s.p = s.from.lerp(s.to, 1.0 - s.life / s.span)
			if s.life <= 0.0:
				for j in within(s.to, s.r):
					hit(j, s.dmg, s.owner, (at(j) - s.to).normalized() * 5.0)
				events.append(["boom", s.to, s.r])
				continue
			keep.append(s)
			continue
		if s.kind == 5:  # luna: va y vuelve a la mano
			var back := s.span * 0.5 - s.life
			if back > 0.0:
				if s.v != Vector2.ZERO and back <= dt:
					s.seen = {}
				s.v = (s.owner.p - s.p).normalized() * 16.0
				if s.owner.p.distance_to(s.p) < 0.8:
					continue
		s.p += s.v * dt
		var dead := s.life <= 0.0
		if s.kind == -1:
			for h in heroes:
				if not h.down and h.p.distance_to(s.p) < s.r + 0.45:
					hurt(h, s.dmg)
					dead = true
		else:
			for j in within(s.p, s.r):
				if s.kind == 5:
					var key := int(phase[j] * 1e6)
					if s.seen.has(key):
						continue
					s.seen[key] = true
					hit(j, s.dmg, s.owner, s.v.normalized() * 2.0)
					continue
				hit(j, s.dmg, s.owner, s.v.normalized() * 2.5)
				dead = true
				if s.kind == 1:
					for q in within(s.p, 1.7):
						slow[q] = maxf(slow[q], 1.8)
						if q != j:
							hit(q, s.dmg * 0.5, s.owner, Vector2.ZERO)
				events.append(["pop", s.p, s.kind])
				break
		if not dead:
			keep.append(s)
	shots = keep

func _take_orbs(dt: float) -> void:
	var keep := []
	for o in orbs:
		o[2] += dt
		var got := false
		for h in heroes:
			if h.down:
				continue
			var d: float = h.p.distance_to(o[0])
			if d < 0.7:
				got = true
				if o[1] == 1:
					h.hp = minf(HERO_HP, h.hp + 30.0)
					events.append(["heal", h.p])
				else:
					xp += 1.0
				break
			if d < 3.4:
				o[0] += (h.p - o[0]).normalized() * dt * (11.0 - d * 2.0)
				break
		if not got and o[2] < 25.0:
			keep.append(o)
	orbs = keep
	if xp >= need():
		xp -= need()
		level += 1
		power *= 1.10
		for h in heroes:
			if not h.down:
				h.hp = minf(HERO_HP, h.hp + 20.0)
		events.append(["level", level])

func need() -> float:
	return (14.0 + 9.0 * level) * _crowd()

## [{id, place, name, score, kills, saves}] de más a menos puntos.
func results() -> Array:
	var order := heroes.duplicate()
	order.sort_custom(func(a, b): return a.score > b.score if a.score != b.score else a.dealt > b.dealt)
	var out := []
	for i in order.size():
		out.append({"id": order[i].id, "place": i + 1, "name": order[i].name, "score": order[i].score, "kills": order[i].kills, "saves": order[i].saves, "kind": order[i].kind, "color": order[i].color})
	return out
