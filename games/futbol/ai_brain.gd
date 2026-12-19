## IA del Fútbol: funciones puras sobre un snapshot de la cancha (lo arma futbol.gd
## cada frame). Solo se llama para futbolistas manejados por la IA: a los humanos
## nunca los mueve.
## Snapshot: {ball: Vector2, owner_slot: int (-1 suelta),
##   players: [{slot, team, role, pos: Vector2, facing: Vector2, human: bool}],
##   restart: {} | {kind, team, taker_slot, point},
##   ball_vel: Vector2, last_kick_slot: int (-1 nadie), kick_age: float (s desde
##   esa patada), pass_target: int (-1 ninguno), owner_time: float (s que el
##   dueño actual lleva con la pelota), pass_request: {} | {slot, age} (un
##   humano del equipo del poseedor pidió el pase con A hace `age` s)}.
## `human` = humano conectado. En `restart`, `kind` hace falta para que la IA tire
## en córner y falta; sin él, el que saca siempre pasa. `restart` y todos los
## campos que le siguen son opcionales (se leen con .get):
## - sin `ball_vel`, `last_kick_slot`, `kick_age` y `pass_target` la IA funciona,
##   pero el que patea puede volver a perseguir su propio pase y el destinatario
##   no sale a cortarlo;
## - sin `owner_time` se asume que la tiene hace rato (puede pasar presionado y
##   quitarle a un humano que recién la recibió);
## - sin `pass_request` nadie pidió.
## Devuelve {move: Vector2, sprint: bool, intent: {} | {kind:"pass", target: slot}
##   | {kind:"shoot", charge, stick: Vector2} | {kind:"clear", stick: Vector2}
##   | {kind:"tackle"}}. "clear" = despeje (futbol.gd lo patea por arriba hacia la
##   banda del signo de stick.y), distinto de un tiro al arco.
## Nunca barre (la barrida es una herramienta de los humanos). Retener la pelota
## 1 s antes del pase del arquero es tarea de futbol.gd, no de acá.
class_name AiBrain
extends RefCounted

const SHOOT_RANGE := 14.0
## Ángulo mínimo con que se ve la boca del arco (entre los dos palos) para tirar.
const SHOOT_MIN_ANGLE_DEG := 12.0
const SHOT_LANE_WIDTH := 1.0     # rival a menos de esto de la línea de tiro la tapa
const SHOOT_CHARGE := 0.7         # < PassLogic.OVERCHARGE_FROM: tiro sin error, a ras
const GK_PRESSURE_DIST := 6.0     # arquero con un rival a esto o menos: despeja por arriba
## Presión para pasar: un rival a ≤ HEAVY_PRESSURE_DIST en cualquier dirección,
## o a ≤ PRESSURE_DIST adelante (hacia el arco rival). Uno que viene de atrás a
## 3 m no alcanza: mejor seguir conduciendo.
const PRESSURE_DIST := 3.0
const HEAVY_PRESSURE_DIST := 1.5
const DRIBBLE_SPRINT_CLEAR := 5.0 # sprint conduciendo si no hay rivales adelante a menos de esto
const FORWARD_WEIGHT := 0.35      # puntos por metro hacia el arco rival al elegir pase
const BACK_PASS_PENALTY := 4.0    # pase hacia atrás, salvo con un rival encima
const KICKER_NO_CHASE := 0.5      # el que pateó no persigue la pelota suelta por este tiempo
## Primer toque: recién recibida, la conduce un poco antes de pasar presionado
## (si no, dos IA pegadas se la devuelven en ping-pong cada frame).
const FIRST_TOUCH := 0.3
const PASS_TARGET_TIME := 2.0     # el destinatario del pase la busca durante este tiempo
const INTERCEPT_SPEED := 7.0      # t de intercepción = distancia / esto
const TACKLE_DIST := 1.2
## Contra un humano la IA quita más cerca (= futbol.gd AI_STEAL_DIST_VS_HUMAN) y
## no lo intenta mientras dura su protección (Footballer.HUMAN_SHIELD_TIME).
const TACKLE_DIST_HUMAN := 0.9
## Un pedido de pase ("Pedí") vale esto; la IA con la pelota se la da a ese
## humano si está a tiro de pase, o conduce hacia él.
const PASS_REQUEST_TIME := 1.5
const MIN_PASS_DIST := 3.0        # no pasarla a uno pegado
const HUMAN_FREE_SPACE := 2.0     # un humano está "libre" sin rivales a menos de esto
const HUMAN_BONUS := 12.0         # preferencia por humanos libres (ajustes 2.6; antes 6 con 3 m)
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
		return _loose_ball(me, s, out)
	var owner_pos: Vector2 = owner.pos
	if owner.team != my_team:
		# Defendiendo: presiona la IA más cercana al poseedor (un humano del equipo
		# presiona por su cuenta y no cuenta acá; supuesto a confirmar). Al arquero
		# rival con la pelota no se lo presiona: todos a su base. El resto, a su base.
		var presser := {} if owner.role == "gk" else _nearest(s.players, owner_pos, my_team, false)
		if presser.get("slot", -2) == my_slot:
			out.move = _dir(my_pos, owner_pos)
			out.sprint = true
			if _can_tackle(my_pos, owner, s):
				out.intent = {"kind": "tackle"}
			return out
		out.move = _dir_soft(my_pos, base_pos(me, ball))
		return out
	# Mi equipo tiene la pelota: acompaño un poco más adelante.
	out.move = _dir_soft(my_pos, base_pos(me, ball, SUPPORT_FORWARD))
	return out

## Pelota suelta.
## - Si es un pase reciente (< PASS_TARGET_TIME) de mi equipo: el destinatario
##   corre a cortarla donde va a estar; el resto de mi equipo no se la roba.
## - Si no: va la IA más cercana del equipo, salvo que haya un humano del equipo
##   más cerca (ese la busca solo). El que la pateó hace < KICKER_NO_CHASE no
##   cuenta, así no persigue su propio pase.
static func _loose_ball(me: Dictionary, s: Dictionary, out: Dictionary) -> Dictionary:
	var my_slot: int = me.slot
	var my_team: String = me.team
	var my_pos: Vector2 = me.pos
	var ball: Vector2 = s.ball
	var ball_vel: Vector2 = s.get("ball_vel", Vector2.ZERO)
	var kick_age: float = float(s.get("kick_age", INF))
	var pass_target: int = int(s.get("pass_target", -1))
	if pass_target >= 0 and kick_age < PASS_TARGET_TIME:
		var receiver := _find(s.players, pass_target)
		# Solo mientras la pelota todavía va hacia el destinatario: si rebotó o se
		# desvió, vuelve a ser una pelota suelta cualquiera.
		var heading := not receiver.is_empty() and ball_vel.dot((receiver.pos as Vector2) - ball) > 0.0
		if heading and receiver.team == my_team:
			if pass_target == my_slot:
				var t := my_pos.distance_to(ball) / INTERCEPT_SPEED
				out.move = _dir(my_pos, _clamp_field(ball + ball_vel * t))
				out.sprint = true
				return out
			out.move = _dir_soft(my_pos, base_pos(me, ball, SUPPORT_FORWARD))
			return out
	var excluded: int = int(s.get("last_kick_slot", -1)) if kick_age < KICKER_NO_CHASE else -1
	var chaser := _nearest(s.players, ball, my_team, false, excluded)
	var nearest_any := _nearest(s.players, ball, my_team, true, excluded)
	if chaser.get("slot", -2) == my_slot and nearest_any.get("slot", -2) == my_slot:
		out.move = _dir(my_pos, ball)
		out.sprint = my_pos.distance_to(ball) > CHASE_SPRINT_DIST
		return out
	out.move = _dir_soft(my_pos, base_pos(me, ball))
	return out

## El que saca ya tiene la pelota: córner y falta van al arco si hay tiro;
## si no (y en lateral, saque de arco o sin `kind`), pase al más libre, primero
## sin los pegados y si no hay otro, a cualquiera. Sin compañeros a tiro,
## despeje hacia el arco rival: un saque nunca queda colgado.
static func _take_restart(me: Dictionary, s: Dictionary, out: Dictionary, kind: String) -> Dictionary:
	var ball: Vector2 = s.ball
	if kind in ["corner", "free_kick"] and can_shoot(me.team, ball):
		out.intent = _shot(me, s)
		return out
	out.intent = _pass_or_clear(me, s)
	return out

## Pase al más libre (sin pegados; si no hay, cualquiera) o despeje.
static func _pass_or_clear(me: Dictionary, s: Dictionary) -> Dictionary:
	var mate := _most_open_mate(me, s, MIN_PASS_DIST)
	if mate == -1:
		mate = _most_open_mate(me, s, 0.0)
	if mate != -1:
		return {"kind": "pass", "target": mate}
	return {"kind": "clear", "stick": Vector2.ZERO}

static func _goalkeeper(me: Dictionary, s: Dictionary, out: Dictionary) -> Dictionary:
	var my_pos: Vector2 = me.pos
	if s.owner_slot == me.slot:
		out.intent = _gk_distribute(me, s)
		return out
	out.move = _dir_soft(my_pos, gk_target(me, s.ball))
	return out

## Arquero con la pelota: con un rival a ≤ GK_PRESSURE_DIST despeja hacia el lado
## contrario a ese rival; si no, pasa al más libre con la línea de pase libre; sin
## ninguno, despeja. (Medido: con pase corto obligado, el delantero rival parado
## al lado del arquero lo cortaba y tiraba en un ciclo sin fin.)
static func _gk_distribute(me: Dictionary, s: Dictionary) -> Dictionary:
	var my_pos: Vector2 = me.pos
	var opp := {}
	var opp_d := INF
	for p in s.players:
		if p.team != me.team and my_pos.distance_to(p.pos) < opp_d:
			opp = p
			opp_d = my_pos.distance_to(p.pos)
	var side := 1.0
	if not opp.is_empty() and absf((opp.pos as Vector2).y - my_pos.y) > 0.05:
		side = -signf((opp.pos as Vector2).y - my_pos.y)
	if opp_d > GK_PRESSURE_DIST:
		# Al que pidió, solo con la línea libre (como su pase normal).
		var req := _requester(me, s)
		if not req.is_empty() and my_pos.distance_to(req.pos) <= PassLogic.MAX_PASS_DIST \
				and _lane_clear(me, s, req.pos):
			return {"kind": "pass", "target": req.slot}
		var mate := _most_open_mate(me, s, MIN_PASS_DIST, true)
		if mate == -1:
			mate = _most_open_mate(me, s, 0.0, true)
		if mate != -1:
			return {"kind": "pass", "target": mate}
	return {"kind": "clear", "stick": Vector2(0.0, side)}

## Sobre su línea, siguiendo la Z de la pelota dentro del ancho del arco.
static func gk_target(me: Dictionary, ball: Vector2) -> Vector2:
	var own_x := -FutbolRules.attack_sign(me.team) * (FutbolField.HALF_L - 0.8)
	var lim := FutbolField.GOAL_HALF_W - GK_POST_MARGIN
	return Vector2(own_x, clampf(ball.y, -lim, lim))

## Distancia de quite: más corta contra un humano, y nada durante su protección.
static func _can_tackle(my_pos: Vector2, owner: Dictionary, s: Dictionary) -> bool:
	var d := my_pos.distance_to(owner.pos)
	if not owner.get("human", false):
		return d <= TACKLE_DIST
	return d <= TACKLE_DIST_HUMAN and float(s.get("owner_time", INF)) >= Footballer.HUMAN_SHIELD_TIME

## El humano de mi equipo que pidió el pase hace ≤ PASS_REQUEST_TIME, o {}.
static func _requester(me: Dictionary, s: Dictionary) -> Dictionary:
	var req: Dictionary = s.get("pass_request", {})
	if req.is_empty() or float(req.get("age", INF)) > PASS_REQUEST_TIME:
		return {}
	var p := _find(s.players, int(req.get("slot", -1)))
	if p.is_empty() or p.team != me.team or p.slot == me.slot or not p.get("human", false):
		return {}
	return p

static func _with_ball(me: Dictionary, s: Dictionary, out: Dictionary) -> Dictionary:
	var my_pos: Vector2 = me.pos
	var ball: Vector2 = s.ball
	# Un humano pidió el pase: gana sobre todo lo demás (tiro incluido). A tiro de
	# pase se la da pasado el primer toque; si está lejos, conduce hacia él.
	var req := _requester(me, s)
	if not req.is_empty():
		var req_pos: Vector2 = req.pos
		out.move = _dir(my_pos, req_pos)
		if my_pos.distance_to(req_pos) > PassLogic.MAX_PASS_DIST:
			out.sprint = true
		elif float(s.get("owner_time", INF)) >= FIRST_TOUCH:
			out.move = Vector2.ZERO
			out.intent = {"kind": "pass", "target": req.slot}
		return out
	if can_shoot(me.team, ball):
		# Con un rival de campo tapando la línea al palo elegido prueba el otro;
		# si los dos están tapados no tira (el tiro rebotaría en él: córner).
		var shot := _shot(me, s)
		var side: float = (shot.stick as Vector2).y
		for z in [side, -side]:
			if _shot_lane_clear(me, s, z):
				shot.stick = Vector2(0.0, z)
				out.intent = shot
				return out
	if _under_pressure(me, s) and float(s.get("owner_time", INF)) >= FIRST_TOUCH:
		var mate := _most_open_mate(me, s, MIN_PASS_DIST)
		if mate != -1:
			out.intent = {"kind": "pass", "target": mate}
			return out
	# Avanza hacia un punto frente al arco, desde donde el tiro tiene ángulo; con
	# sprint si no hay rivales adelante cerca.
	var att := FutbolRules.attack_sign(me.team)
	out.move = _dir(my_pos, Vector2(att * (FutbolField.HALF_L - 5.0), 0.0))
	out.sprint = true
	for p in s.players:
		var rel: Vector2 = (p.pos as Vector2) - my_pos
		if p.team != me.team and rel.x * att > 0.0 and rel.length() <= DRIBBLE_SPRINT_CLEAR:
			out.sprint = false
	return out

## Rival a ≤ HEAVY_PRESSURE_DIST, o a ≤ PRESSURE_DIST adelante (hacia el ataque).
static func _under_pressure(me: Dictionary, s: Dictionary) -> bool:
	var my_pos: Vector2 = me.pos
	var att := FutbolRules.attack_sign(me.team)
	for p in s.players:
		if p.team == me.team:
			continue
		var rel: Vector2 = (p.pos as Vector2) - my_pos
		if rel.length() <= HEAVY_PRESSURE_DIST or (rel.length() <= PRESSURE_DIST and rel.x * att > 0.0):
			return true
	return false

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

## ¿Ningún rival de campo a menos de SHOT_LANE_WIDTH de la línea entre la pelota
## y el palo `side` (signo de z; 0 = centro)? El arquero no cuenta: para eso tira.
static func _shot_lane_clear(me: Dictionary, s: Dictionary, side: float) -> bool:
	var ball: Vector2 = s.ball
	var target := Vector2(FutbolRules.attack_sign(me.team) * FutbolField.HALF_L, side * PassLogic.SHOT_SIDE_Z)
	for p in s.players:
		if p.team != me.team and p.role != "gk" and _dist_to_segment(p.pos, ball, target) < SHOT_LANE_WIDTH:
			return false
	return true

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
## bonus, los marcados no. Premia avanzar (FORWARD_WEIGHT por metro), castiga el
## pase hacia atrás salvo con un rival encima, y las líneas de pase tapadas.
## -1 si no hay.
## clear_lane: descarta (no solo castiga) las líneas de pase tapadas.
static func _most_open_mate(me: Dictionary, s: Dictionary, min_dist: float, clear_lane := false) -> int:
	var my_pos: Vector2 = me.pos
	var att := FutbolRules.attack_sign(me.team)
	var heavy := _nearest_opponent_dist(me, s) <= HEAVY_PRESSURE_DIST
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
		var gain := (pos.x - my_pos.x) * att
		var score := minf(space, 10.0) + gain * FORWARD_WEIGHT
		if gain < 0.0 and not heavy:
			score -= BACK_PASS_PENALTY
		if p.human and space >= HUMAN_FREE_SPACE:
			score += HUMAN_BONUS
		if lane_blocked:
			if clear_lane:
				continue
			score -= LANE_PENALTY
		if score > best_score:
			best_score = score
			best = p.slot
	return best

## ¿Ningún rival a menos de LANE_WIDTH de la línea de pase de me a `to`?
static func _lane_clear(me: Dictionary, s: Dictionary, to: Vector2) -> bool:
	for q in s.players:
		if q.team != me.team and _dist_to_segment(q.pos, me.pos, to) < LANE_WIDTH:
			return false
	return true

static func _clamp_field(p: Vector2) -> Vector2:
	return Vector2(clampf(p.x, -FutbolField.HALF_L, FutbolField.HALF_L), clampf(p.y, -FutbolField.HALF_W, FutbolField.HALF_W))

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

## Más cercano a `to` del equipo `team` (sin arqueros ni `exclude`).
## include_humans=false: solo IA.
static func _nearest(players: Array, to: Vector2, team: String, include_humans: bool, exclude := -1) -> Dictionary:
	var best := {}
	var bd := INF
	for p in players:
		if p.team != team or p.role == "gk" or p.slot == exclude or (not include_humans and p.human):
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
