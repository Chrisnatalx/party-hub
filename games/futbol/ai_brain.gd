## IA del Fútbol: funciones puras sobre un snapshot de la cancha (lo arma futbol.gd
## cada frame). Solo se llama para futbolistas manejados por la IA: a los humanos
## nunca los mueve.
## Snapshot: {ball: Vector2, owner_slot: int (-1 suelta),
##   players: [{slot, team, role, pos: Vector2, facing: Vector2, human: bool}],
##   restart: {} | {taker_slot, kind?, ...}}.
## Devuelve {move: Vector2, sprint: bool, intent: {} | {kind:"pass", target: slot}
##   | {kind:"shoot", charge, stick: Vector2} | {kind:"tackle"}}.
## Nunca barre (la barrida es una herramienta de los humanos). Retener la pelota
## 1 s antes del pase del arquero es tarea de futbol.gd, no de acá.
class_name AiBrain
extends RefCounted

const SHOOT_RANGE := 14.0
## Ángulo mínimo con que se ve la boca del arco (entre los dos palos) para tirar.
const SHOOT_MIN_ANGLE_DEG := 12.0
const SHOOT_CHARGE := 0.7         # < PassLogic.OVERCHARGE_FROM: tiro sin error, a ras
const CLEAR_CHARGE := 0.5         # despeje de un saque sin compañeros a tiro
const PRESSURE_DIST := 3.0
const TACKLE_DIST := 1.2
const MIN_PASS_DIST := 3.0        # no pasarla a uno pegado
const FREE_SPACE := 3.0           # un compañero está "libre" sin rivales a menos de esto
const HUMAN_BONUS := 6.0          # preferencia por humanos libres
const LANE_WIDTH := 1.0           # rival a menos de esto de la línea del pase la tapa
const LANE_PENALTY := 3.0
const CHASE_SPRINT_DIST := 4.0
## Margen del arquero al palo. 0,35 y no 0,3: Vector2 es float32 y 2,2 redondea
## a 2,2000000477, que se pasaría del límite de 0,3 que piden los tests.
const GK_POST_MARGIN := 0.35
const SUPPORT_FORWARD := 3.0      # con la pelota en el equipo, la base se adelanta
## Bases por rol en el sentido de ataque (x) y lado (z). Los dos medios se
## separan por paridad del slot (FutbolTeams da slots consecutivos).
const BASE_X := {"def": -12.0, "mid": -4.0, "fwd": 4.0}
const BASE_Z := {"def": 0.0, "mid": 5.0, "fwd": 0.0}
const BASE_FOLLOW_X := 0.5        # cuánto sigue la base a la pelota en X
const BASE_FOLLOW_Z := 0.3

static func decide(me: Dictionary, s: Dictionary) -> Dictionary:
	var out := {"move": Vector2.ZERO, "sprint": false, "intent": {}}
	var my_slot: int = me.slot
	var my_team: String = me.team
	var my_pos: Vector2 = me.pos
	var ball: Vector2 = s.ball
	var owner_slot: int = s.owner_slot
	var restart: Dictionary = s.get("restart", {})
	if not restart.is_empty():
		if int(restart.get("taker_slot", -1)) != my_slot:
			return out  # en un saque solo actúa el que saca
		if owner_slot != my_slot:
			out.move = _dir(my_pos, ball)
			return out
		return _take_restart(me, s, out, String(restart.get("kind", "")))
	if me.role == "gk":
		return _goalkeeper(me, s, out)
	if owner_slot == my_slot:
		return _with_ball(me, s, out)
	var owner := _find(s.players, owner_slot)
	if owner.is_empty():
		# Pelota suelta: va la IA más cercana del equipo, salvo que haya un humano
		# del equipo más cerca (ese la busca solo).
		var chaser := _nearest(s.players, ball, my_team, false)
		var nearest_any := _nearest(s.players, ball, my_team, true)
		if chaser.get("slot", -2) == my_slot and nearest_any.get("slot", -2) == my_slot:
			out.move = _dir(my_pos, ball)
			out.sprint = my_pos.distance_to(ball) > CHASE_SPRINT_DIST
			return out
		out.move = _dir_soft(my_pos, base_pos(me, ball))
		return out
	var owner_pos: Vector2 = owner.pos
	if owner.team != my_team:
		# Defendiendo: presiona la IA más cercana al poseedor (un humano del equipo
		# presiona por su cuenta y no cuenta acá); el resto vuelve a su base.
		var presser := _nearest(s.players, owner_pos, my_team, false)
		if presser.get("slot", -2) == my_slot:
			out.move = _dir(my_pos, owner_pos)
			out.sprint = true
			if my_pos.distance_to(owner_pos) <= TACKLE_DIST:
				out.intent = {"kind": "tackle"}
			return out
		out.move = _dir_soft(my_pos, base_pos(me, ball))
		return out
	# Mi equipo tiene la pelota: acompaño un poco más adelante.
	out.move = _dir_soft(my_pos, base_pos(me, ball, SUPPORT_FORWARD))
	return out

## El que saca ya tiene la pelota: córner y falta van al arco si hay tiro;
## si no (y en lateral y saque de arco), pase al más libre. Sin compañeros a
## tiro, despeje hacia el arco rival: un saque nunca queda colgado.
static func _take_restart(me: Dictionary, s: Dictionary, out: Dictionary, kind: String) -> Dictionary:
	var ball: Vector2 = s.ball
	if kind in ["corner", "free_kick"] and can_shoot(me.team, ball):
		out.intent = _shot(me, s)
		return out
	var mate := _most_open_mate(me, s, 0.0)
	if mate != -1:
		out.intent = {"kind": "pass", "target": mate}
	else:
		out.intent = {"kind": "shoot", "charge": CLEAR_CHARGE, "stick": Vector2.ZERO}
	return out

static func _goalkeeper(me: Dictionary, s: Dictionary, out: Dictionary) -> Dictionary:
	var my_pos: Vector2 = me.pos
	if s.owner_slot == me.slot:
		var mate := _most_open_mate(me, s, MIN_PASS_DIST)
		if mate != -1:
			out.intent = {"kind": "pass", "target": mate}
		return out
	out.move = _dir_soft(my_pos, gk_target(me, s.ball))
	return out

## Sobre su línea, siguiendo la Z de la pelota dentro del ancho del arco.
static func gk_target(me: Dictionary, ball: Vector2) -> Vector2:
	var own_x := -FutbolRules.attack_sign(me.team) * (FutbolField.HALF_L - 0.8)
	var lim := FutbolField.GOAL_HALF_W - GK_POST_MARGIN
	return Vector2(own_x, clampf(ball.y, -lim, lim))

static func _with_ball(me: Dictionary, s: Dictionary, out: Dictionary) -> Dictionary:
	var my_pos: Vector2 = me.pos
	var ball: Vector2 = s.ball
	if can_shoot(me.team, ball):
		out.intent = _shot(me, s)
		return out
	if _nearest_opponent_dist(me, s) <= PRESSURE_DIST:
		var mate := _most_open_mate(me, s, MIN_PASS_DIST)
		if mate != -1:
			out.intent = {"kind": "pass", "target": mate}
			return out
	# Avanza hacia un punto frente al arco, desde donde el tiro tiene ángulo.
	var dx := FutbolRules.attack_sign(me.team) * (FutbolField.HALF_L - 5.0)
	out.move = _dir(my_pos, Vector2(dx, 0.0))
	return out

## Tira si está a ≤ SHOOT_RANGE del arco rival y ve la boca del arco con un
## ángulo de al menos SHOOT_MIN_ANGLE_DEG (desde muy abierto no tira).
static func can_shoot(team: String, from: Vector2) -> bool:
	var gx := FutbolRules.attack_sign(team) * FutbolField.HALF_L
	if from.distance_to(Vector2(gx, 0.0)) > SHOOT_RANGE:
		return false
	var a := Vector2(gx, -FutbolField.GOAL_HALF_W) - from
	var b := Vector2(gx, FutbolField.GOAL_HALF_W) - from
	if a.length() < 0.01 or b.length() < 0.01:
		return false
	return rad_to_deg(absf(a.angle_to(b))) >= SHOOT_MIN_ANGLE_DEG

## Tiro al palo lejos del arquero rival (o lejos del tirador si el arquero está
## centrado o no hay). Carga sin sobrecarga: sale a ras y sin error.
static func _shot(me: Dictionary, s: Dictionary) -> Dictionary:
	var my_pos: Vector2 = me.pos
	var side := 0.0
	var gk := {}
	for p in s.players:
		if p.team != me.team and p.role == "gk":
			gk = p
	var gk_z: float = (gk.pos as Vector2).y if not gk.is_empty() else 0.0
	if absf(gk_z) > 0.3:
		side = -signf(gk_z)
	elif absf(my_pos.y) > 1.0:
		side = -signf(my_pos.y)
	else:
		side = 1.0 if int(me.slot) % 2 == 0 else -1.0
	return {"kind": "shoot", "charge": SHOOT_CHARGE, "stick": Vector2(0.0, side)}

## Base por rol, en coordenadas del equipo, desplazada hacia la pelota. `forward`
## la adelanta en el sentido de ataque. Siempre dentro de la cancha.
static func base_pos(me: Dictionary, ball: Vector2, forward := 0.0) -> Vector2:
	var att := FutbolRules.attack_sign(me.team)
	var role: String = me.role
	var side := 1.0 if int(me.slot) % 2 == 0 else -1.0
	var bx: float = float(BASE_X.get(role, 0.0)) * att + ball.x * BASE_FOLLOW_X + forward * att
	var bz: float = float(BASE_Z.get(role, 0.0)) * side + ball.y * BASE_FOLLOW_Z
	return Vector2(clampf(bx, -FutbolField.HALF_L + 2.0, FutbolField.HALF_L - 2.0),
		clampf(bz, -FutbolField.HALF_W + 1.0, FutbolField.HALF_W - 1.0))

## Compañero de campo más libre a distancia de pase; los humanos libres tienen
## bonus, los marcados no. Penaliza líneas de pase tapadas. -1 si no hay.
static func _most_open_mate(me: Dictionary, s: Dictionary, min_dist: float) -> int:
	var my_pos: Vector2 = me.pos
	var att := FutbolRules.attack_sign(me.team)
	var best := -1
	var best_score := -INF
	for p in s.players:
		if p.team != me.team or p.slot == me.slot or p.role == "gk":
			continue
		var pos: Vector2 = p.pos
		var d := my_pos.distance_to(pos)
		if d > PassLogic.MAX_PASS_DIST or d < min_dist:
			continue
		var space := INF
		var lane_blocked := false
		for q in s.players:
			if q.team == me.team:
				continue
			var qpos: Vector2 = q.pos
			space = minf(space, pos.distance_to(qpos))
			if _dist_to_segment(qpos, my_pos, pos) < LANE_WIDTH:
				lane_blocked = true
		var score := minf(space, 10.0) + pos.x * att * 0.1
		if p.human and space >= FREE_SPACE:
			score += HUMAN_BONUS
		if lane_blocked:
			score -= LANE_PENALTY
		if score > best_score:
			best_score = score
			best = p.slot
	return best

static func _dist_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
	return p.distance_to(a + ab * t)

static func _nearest_opponent_dist(me: Dictionary, s: Dictionary) -> float:
	var my_pos: Vector2 = me.pos
	var d := INF
	for p in s.players:
		if p.team != me.team:
			d = minf(d, my_pos.distance_to(p.pos))
	return d

## Más cercano a `to` del equipo `team` (sin arqueros). include_humans=false: solo IA.
static func _nearest(players: Array, to: Vector2, team: String, include_humans: bool) -> Dictionary:
	var best := {}
	var bd := INF
	for p in players:
		if p.team != team or p.role == "gk" or (not include_humans and p.human):
			continue
		var d: float = (p.pos as Vector2).distance_to(to)
		if d < bd:
			bd = d
			best = p
	return best

static func _find(players: Array, slot: int) -> Dictionary:
	if slot < 0:
		return {}
	for p in players:
		if p.slot == slot:
			return p
	return {}

static func _dir(from: Vector2, to: Vector2) -> Vector2:
	var v := to - from
	return v.normalized() if v.length() > 0.05 else Vector2.ZERO

## Como _dir pero frena al llegar (evita temblequeo en la posición base).
static func _dir_soft(from: Vector2, to: Vector2) -> Vector2:
	var v := to - from
	if v.length() < 0.5:
		return Vector2.ZERO
	return v.normalized() * clampf(v.length() / 3.0, 0.3, 1.0)
