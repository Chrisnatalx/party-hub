## Juego Fútbol: 5 contra 5 (1 arquero IA + 4 de campo por lado), humanos y IA.
## Orquesta las fases (saque inicial, juego, gol, reanudación, final), ejecuta
## las intenciones (pass, shoot, tackle, slide) que producen igual los humanos
## (Footballer.read_input) y la IA (AiBrain.decide), más "call" (un humano pide
## el pase a un compañero IA), la posesión, los saques, las faltas y los
## mensajes a los celulares. Ayudas a los humanos: imán de la pelota, protección
## al recibir, quite de la IA más corto contra ellos y la IA de campo más lenta.
## HUD y cámara: futbol_hud.gd.
extends PartyGame

enum Phase { KICKOFF, PLAY, GOAL, RESTART, FINISHED }

const KICKOFF_TIME := 2.0
const GOAL_TIME := 3.0
const RESTART_SETUP := 1.0       # reloj parado, ubicando
const RESTART_TIMEOUT := 5.0     # si nadie saca, saca la IA
const STUCK_TIME := 8.0
const FINISH_TIME := 4.0
const RIVAL_DIST := 4.0
const STEAL_DIST := 1.2
const STEAL_ANGLE := 60.0
## Quite de la IA contra un humano (ajustes 2.3): más cerca y más de frente.
const AI_STEAL_DIST_VS_HUMAN := 0.9
const AI_STEAL_ANGLE_VS_HUMAN := 45.0
const SLIDE_HIT_DIST := 1.0
const SLIDE_KICK_SPEED := 8.0
const LOST_BALL_TACKLE_CD := 0.6  # el que pierde la pelota en un quite no puede devolverlo enseguida
const FORWARD_PASS_SPEED := 12.0  # pase sin receptor
const PASS_LEAD := 1.0            # el pase va hasta esto adelante del receptor...
const PASS_LEAD_FULL_AT := 10.0   # ...si está a esta distancia o más (cerca, a los pies)
const GK_HOLD := 1.0              # el arquero IA retiene la pelota antes de pasar
const GK_SAVE_RADIUS := 1.6
const GK_SAFE_SPEED := 24.0       # más rápido: ataja con GK_FAST_SAVE_CHANCE
const GK_FAST_SAVE_CHANCE := 0.5
## Los futbolistas de campo de la IA corren a esto de la velocidad humana
## (normal y sprint); el arquero no cambia (ajustes 2.4).
const AI_SPEED_MULT := 0.88
## Imán (ajustes 2.1): una pelota suelta, lenta y por delante de un humano
## cercano recibe una aceleración hacia él. Solo humanos.
const MAGNET_RADIUS := 2.5
const MAGNET_MAX_SPEED := 8.0
const MAGNET_ANGLE := 70.0        # respecto de facing o de la dirección del joystick
const MAGNET_ACCEL := 10.0        # m/s²
const MAGNET_KICKER_TIME := 1.0   # el que la pateó no la atrae (su propio pase)
const TAKE_MAX_Y := 1.0           # más alta no se controla
## Variación del tiro de la IA (si no, todos los tiros son iguales).
const AI_SHOT_CHARGE_MIN := 0.6
const AI_SHOT_CHARGE_MAX := 0.85
const AI_NEAR_POST_CHANCE := 0.25
const CLEAR_SPEED := 16.0         # despeje de la IA: horizontal
const CLEAR_UP := 6.0             # y hacia arriba (~1,2 s de vuelo)
const CLEAR_WING := 0.8           # cuánto se abre a la banda
const KICKOFF_DIST := 0.7         # el que saca, detrás de la pelota (no encima)
const LABELS_PLAY_BALL := ["Pase", "Tiro"]
const LABELS_PLAY_NO_BALL := ["Quitar", "Barrida"]
const LABELS_CALL := ["Pedí", "Barrida"]  # un compañero IA tiene la pelota
const CALL_GRACE := 0.4           # "Pedí" sigue valiendo esto después de dejar de valer
const LABELS_NONE := ["–", "–"]
const RESTART_NAMES := {"throw_in": "Lateral", "corner": "Córner", "goal_kick": "Saque de arco", "free_kick": "Falta"}

var rules: FutbolRules
var field: FutbolField
var ball: FutbolBall
var hud: FutbolHud
var teams := {}                  # FutbolTeams.build
var footballers := {}            # slot -> Footballer
var human_slot := {}             # human player id -> slot
var phase := Phase.KICKOFF
var phase_time := 0.0
var restart := {}                # {kind, team, taker_slot, point} durante RESTART
var rng := RandomNumberGenerator.new()  # seed fija en tests: rng.seed = 1

var _queued := {}                # slot -> [intenciones de on_input]
var _owner_slot := -1
var _owner_time := 0.0
var _last_kick_slot := -1
var _kick_age := INF
var _kick_id := 0                # cada patada; el arquero tira la moneda una vez por patada
var _save_tried := {}            # slot del arquero -> _kick_id ya evaluado
var _pass_target := -1
var _untouched := 0.0
var _prev_ball := Vector3.ZERO
var _kickoff_team := "red"
var _slide := {}                 # slot -> {touched: bool, fouled: bool} durante la barrida
var _labels_sent := {}           # id -> [a, b]
var _was_golden := false
var _last_scorer := ""
var _finished_emitted := false
var _overlap_excepted := {}      # slot -> true: la pelota no choca con él hasta separarse
var _pass_request := {}          # equipo -> {slot, t}: un humano pidió el pase con A
var _clock := 0.0                # tiempo de juego acumulado (para la edad de los pedidos)
var _call_seen := {}             # slot -> _clock de la última vez que "Pedí" valía
var magnet_accel := MAGNET_ACCEL # variable para que los tests puedan apagar el imán

func _init() -> void:
	team_game = true

func controller_layout() -> String:
	return "joystick_2buttons"

func start(p_players: Array) -> void:
	super.start(p_players)
	rules = FutbolRules.new()
	teams = FutbolTeams.build(players)
	FutbolHud.build_world(self)
	field = FutbolField.new()
	field.name = "Cancha"
	add_child(field)
	field.build()
	for key in ["red", "blue"]:
		for s in teams[key]:
			var f := Footballer.new()
			f.setup(s)
			# Posición ANTES de add_child: si no, pasa un paso en el origen.
			f.position = Vector3(-FutbolRules.attack_sign(key) * 10.0, Footballer.HEIGHT_Y, float(s.slot % 5) * 2.0 - 4.0)
			add_child(f)
			footballers[s.slot] = f
			_apply_speed(f)
			_queued[s.slot] = []
			if s.human_id != -1:
				human_slot[s.human_id] = s.slot
	ball = FutbolBall.new()
	add_child(ball)
	ball.setup()
	# Rebotes en el cuerpo de un futbolista también son "último toque" (un tiro
	# tapado por un defensor que sale por el fondo es córner).
	ball.contact_monitor = true
	ball.max_contacts_reported = 4
	ball.body_entered.connect(_on_ball_contact)
	hud = FutbolHud.new()
	add_child(hud)
	hud.build(self)
	hud.track(ball, footballers.values())  # cámara e indicadores
	_kickoff("red")

func on_input(player_id: int, input: Dictionary) -> void:
	if not human_slot.has(player_id):
		return
	var f: Footballer = footballers[human_slot[player_id]]
	# Ya: un toque corto (apretar y soltar entre dos frames) no se pierde.
	_queued[f.slot].append_array(f.read_input(input, ball.owner_player == f, _can_call(f)))

func on_controller_ready(player_id: int) -> void:
	if not human_slot.has(player_id):
		return
	var team: String = footballers[human_slot[player_id]].team
	send_to_player(player_id, {"t": "team", "color": FutbolTeams.TEAM_COLORS[team], "name": FutbolTeams.TEAM_NAMES[team]})
	# Solo a este jugador: a los demás todavía puede no haberles llegado su layout.
	_labels_sent.erase(player_id)
	_send_labels(player_id)

func on_player_disconnected(player_id: int) -> void:
	if not human_slot.has(player_id):
		return
	var f: Footballer = footballers[human_slot[player_id]]
	f.human_connected = false  # la IA lo maneja; aro gris
	f.prev_a = false
	f.prev_b = false
	f.cancel_charge()
	_queued[f.slot].clear()
	_apply_speed(f)
	if _pass_request.get(f.team, {}).get("slot", -1) == f.slot:
		_pass_request.erase(f.team)  # la IA no le pasa a un desconectado

func on_player_reconnected(player_id: int) -> void:
	if human_slot.has(player_id):
		var f: Footballer = footballers[human_slot[player_id]]
		f.human_connected = true
		f.set_move(Vector2.ZERO, false)
		_apply_speed(f)

## La IA de campo corre a AI_SPEED_MULT; humanos conectados y arqueros, normal.
func _apply_speed(f: Footballer) -> void:
	f.speed_mult = AI_SPEED_MULT if f.is_ai() and f.role != "gk" else 1.0

## ¿La pelota la tiene un compañero manejado por la IA? (A = "Pedí")
func _mate_ai_has_ball(f: Footballer) -> bool:
	var o := ball.owner_player as Footballer
	return is_instance_valid(o) and o != f and o.team == f.team and o.is_ai()

## ¿A es "Pedí" para f? Si la tiene un compañero IA, si va un pase entre
## compañeros IA (todavía hacia el receptor) o hasta CALL_GRACE después de que
## eso dejó de valer (el humano reacciona tarde; el label no parpadea).
func _can_call(f: Footballer) -> bool:
	return _call_now(f) or _clock - float(_call_seen.get(f.slot, -INF)) <= CALL_GRACE

func _call_now(f: Footballer) -> bool:
	if _mate_ai_has_ball(f):
		return true
	if is_instance_valid(ball.owner_player) or not footballers.has(_pass_target) or not footballers.has(_last_kick_slot):
		return false
	var r: Footballer = footballers[_pass_target]
	var k: Footballer = footballers[_last_kick_slot]
	if r == f or r.team != f.team or k.team != f.team or not r.is_ai() or not k.is_ai():
		return false
	var bv := ball.get_velocity()
	return Vector2(bv.x, bv.z).dot(r.plane_pos() - _ball2()) > 0.0

## Empieza una reanudación (también la usan los tests). point en el piso.
func begin_restart(kind: String, team: String, point: Vector3) -> void:
	_set_phase(Phase.RESTART)
	var p2 := Vector2(point.x, point.z)
	var taker := FutbolPlacement.pick_taker(kind, team, p2, footballers.values())
	restart = {"kind": kind, "team": team, "taker_slot": taker.slot, "point": point}
	_slide.clear()
	_pass_request.clear()
	for f in footballers.values():
		f.set_move(Vector2.ZERO, false)
		f.cancel_charge()
		_queued[f.slot].clear()
		if f.state != Footballer.State.DOWN:
			f.freeze_for_restart(true)
	# El que saca, CARRY_DIST detrás de la pelota mirando hacia adentro.
	var face := FutbolPlacement.restart_facing(kind, team, p2)
	var placed: Array = [p2]
	for f in footballers.values():
		if f == taker:
			continue
		var d: float = f.plane_pos().distance_to(p2)
		var min_d := RIVAL_DIST + 0.2 if f.team != team else FutbolPlacement.MATE_DIST
		if d < min_d:
			f.place_at(FutbolPlacement.free_spot(p2, f.plane_pos() - p2, min_d, placed))
		placed.append(f.plane_pos())
	taker.place_at(p2 - face * FutbolBall.CARRY_DIST)
	taker.facing = face
	ball.place(point)
	ball.take(taker)
	hud.show_message(RESTART_NAMES.get(kind, ""), 1.5)

func _physics_process(delta: float) -> void:
	if rules == null:
		return
	phase_time += delta
	_clock += delta
	# Única compuerta del reloj: corre en juego y
	# durante el saque, no en festejos ni mientras se prepara un saque (spec 4.5).
	if phase == Phase.PLAY or (phase == Phase.RESTART and phase_time >= RESTART_SETUP):
		rules.tick(delta)
	_track_ball(delta)
	var snap := _snapshot()
	_run_intents(snap)
	_update_slides()
	for f in footballers.values():
		f.step(delta)
	ball.carry_step(delta)
	_guard_overlaps()
	if phase == Phase.RESTART:
		_tick_restart()
	if phase == Phase.PLAY:
		_check_out()  # antes de la posesión: el arquero no ataja una pelota ya adentro
	if phase == Phase.PLAY:
		_update_possession()
		_apply_magnet()
		_check_stuck(delta)
	_prev_ball = ball.global_position
	_tick_phase()
	_sync_labels()
	_update_hud(delta)

# --- Estado de la pelota y snapshot ---

func _track_ball(delta: float) -> void:
	_kick_age += delta
	var cur := -1
	if is_instance_valid(ball.owner_player):
		cur = ball.owner_player.slot
	if cur != _owner_slot:
		_owner_slot = cur
		_owner_time = 0.0
		if cur != -1:
			_pass_target = -1
			# El pedido vale mientras la pelota pase entre IA de ese equipo.
			var o: Footballer = footballers[cur]
			for team in _pass_request.keys():
				if o.team != team or not o.is_ai():
					_pass_request.erase(team)
	elif cur != -1:
		_owner_time += delta
	if cur != -1:
		_untouched = 0.0
	for id in human_slot:
		var h: Footballer = footballers[human_slot[id]]
		if phase == Phase.PLAY and _call_now(h):
			_call_seen[h.slot] = _clock

func _snapshot() -> Dictionary:
	var list := []
	for f in footballers.values():
		list.append(_me(f))
	var bv := ball.get_velocity()
	return {"ball": _ball2(), "owner_slot": _owner_slot, "players": list,
		"restart": restart if phase == Phase.RESTART else {},
		"ball_vel": Vector2(bv.x, bv.z), "last_kick_slot": _last_kick_slot, "kick_age": _kick_age,
		"pass_target": _pass_target, "owner_time": _owner_time, "pass_request": _request_for_owner()}

## El pedido de pase del equipo del poseedor: {slot, age} o {}.
func _request_for_owner() -> Dictionary:
	if _owner_slot == -1:
		return {}
	var req: Dictionary = _pass_request.get(footballers[_owner_slot].team, {})
	if req.is_empty():
		return {}
	return {"slot": req.slot, "age": _clock - float(req.t)}

func _me(f: Footballer) -> Dictionary:
	return {"slot": f.slot, "team": f.team, "role": f.role, "pos": f.plane_pos(), "facing": f.facing, "human": not f.is_ai()}

func _ball2() -> Vector2:
	return Vector2(ball.global_position.x, ball.global_position.z)

# --- Intenciones ---

func _accepts_intents() -> bool:
	return phase == Phase.PLAY or (phase == Phase.RESTART and phase_time >= RESTART_SETUP)

func _run_intents(snap: Dictionary) -> void:
	var active := _accepts_intents()
	for f in footballers.values():
		var queued: Array = _queued[f.slot]
		_queued[f.slot] = []
		if not active:
			if f.is_ai():
				f.set_move(Vector2.ZERO, false)
			continue
		var taker: bool = phase == Phase.RESTART and f.slot == int(restart.taker_slot)
		if phase == Phase.RESTART and not taker:
			continue
		var intents := queued
		var timed_out: bool = taker and phase_time >= RESTART_SETUP + RESTART_TIMEOUT
		# La IA maneja a los IA, a los humanos desconectados y al humano que no sacó.
		var ai_driven: bool = f.is_ai() or timed_out
		if ai_driven:
			var d := AiBrain.decide(_me(f), snap)
			f.set_move(d.move, d.sprint)
			intents = [] if d.intent.is_empty() else [d.intent]
		for it in intents:
			_exec(f, it, ai_driven)

## ai: la intención viene de AiBrain (pase con `target`, tiro con variación).
func _exec(f: Footballer, it: Dictionary, ai: bool) -> void:
	match String(it.get("kind", "")):
		"pass":
			_do_pass(f, it, ai)
		"shoot":
			_do_shoot(f, it, ai)
		"clear":
			if ball.owner_player == f and not _gk_holding(f):
				_clear(f, (it.get("stick", Vector2.ZERO) as Vector2).y)
		"tackle":
			_do_tackle(f)
		"call":
			if _can_call(f):
				_pass_request[f.team] = {"slot": f.slot, "t": _clock}
		"slide":
			if f.state == Footballer.State.NORMAL and ball.owner_player != f:
				_face_move(f)
				f.start_slide()
				_slide[f.slot] = {"touched": false, "fouled": false}

func _do_pass(f: Footballer, it: Dictionary, ai: bool) -> void:
	if ball.owner_player != f or _gk_holding(f):
		return
	var from := _ball2()
	var target := -1
	if ai:
		target = int(it.get("target", -1))
	else:
		var mates := []
		for m in footballers.values():
			if m.team == f.team and m != f:
				mates.append({"id": m.slot, "pos": m.plane_pos()})
		var dir: Vector2 = it.get("dir", Vector2.ZERO)
		target = PassLogic.pick_receiver(f.plane_pos(), dir, FutbolPlacement.attack_dir(f.team), mates)
	var v: Vector2
	if target >= 0 and footballers.has(target):
		var r: Footballer = footballers[target]
		var lead := PASS_LEAD * clampf(from.distance_to(r.plane_pos()) / PASS_LEAD_FULL_AT, 0.0, 1.0)
		var aim := r.plane_pos() + r.facing * lead
		v = (aim - from).normalized() * PassLogic.pass_speed(from.distance_to(aim))
	else:
		target = -1
		v = FutbolPlacement.attack_dir(f.team) * FORWARD_PASS_SPEED
	_kick(f, Vector3(v.x, 0.0, v.y), target)

func _do_shoot(f: Footballer, it: Dictionary, ai: bool) -> void:
	if ball.owner_player != f or _gk_holding(f):
		return
	var charge: float = float(it.get("charge", 0.0))
	var stick: Vector2 = it.get("stick", Vector2.ZERO)
	if ai:
		charge = rng.randf_range(AI_SHOT_CHARGE_MIN, AI_SHOT_CHARGE_MAX)
		if absf(stick.y) > 0.3 and rng.randf() < AI_NEAR_POST_CHANCE:
			stick.y = -stick.y
	var goal_x := FutbolRules.attack_sign(f.team) * FutbolField.HALF_L
	var target := PassLogic.shot_target(goal_x, stick.y, charge, rng.randf())
	var dir := (target - ball.global_position).normalized()
	_kick(f, dir * PassLogic.shot_speed(charge), -1)

## Despeje de la IA: por arriba (pasa sobre los que están cerca) hacia adelante
## y hacia la banda side (signo de z; 0 = la del lado de la pelota).
func _clear(f: Footballer, side: float) -> void:
	if absf(side) < 0.3:
		side = 1.0 if ball.global_position.z >= 0.0 else -1.0
	var dir := (FutbolPlacement.attack_dir(f.team) + Vector2(0.0, signf(side) * CLEAR_WING)).normalized()
	_kick(f, Vector3(dir.x, 0.0, dir.y) * CLEAR_SPEED + Vector3.UP * CLEAR_UP, -1)

## El arquero IA no suelta la pelota antes de GK_HOLD.
func _gk_holding(f: Footballer) -> bool:
	return f.role == "gk" and f.is_ai() and _owner_time < GK_HOLD

func _do_tackle(f: Footballer) -> void:
	if f.state != Footballer.State.NORMAL or ball.owner_player == f:
		return
	f.start_tackle()
	if f.state != Footballer.State.TACKLING:
		return  # con recarga: no pasa nada
	var owner = ball.owner_player
	if f.is_ai() and is_instance_valid(owner):
		var to: Vector2 = owner.plane_pos() - f.plane_pos()
		if to.length() > 0.01:
			f.facing = to.normalized()
	else:
		_face_move(f)  # facing se actualiza recién en step()
	if not is_instance_valid(owner) or owner.team == f.team:
		return
	if f.is_ai() and owner.is_ai() and _owner_time < AiBrain.FIRST_TOUCH:
		return  # IA contra IA: recién recibida no se la sacan (sin esto, más goles)
	var max_d := STEAL_DIST
	# Hoy el ángulo no tiene efecto en un quite de la IA: arriba se la gira hacia el dueño.
	var max_a := STEAL_ANGLE
	if not owner.is_ai():
		if _owner_time < Footballer.HUMAN_SHIELD_TIME:
			return  # protección al recibir (ajustes 2.2), contra cualquiera
		if f.is_ai():
			max_d = AI_STEAL_DIST_VS_HUMAN
			max_a = AI_STEAL_ANGLE_VS_HUMAN
	var rel: Vector2 = owner.plane_pos() - f.plane_pos()
	if rel.length() > max_d or rad_to_deg(absf(f.facing.angle_to(rel))) > max_a:
		return
	owner.cancel_charge()
	owner.tackle_cd = LOST_BALL_TACKLE_CD
	ball.take(f)

func _face_move(f: Footballer) -> void:
	if f.move_dir.length() > 0.1:
		f.facing = f.move_dir.normalized()

func _on_ball_contact(body: Node) -> void:
	if body is Footballer and not is_instance_valid(ball.owner_player):
		ball.last_touch_team = body.team
		ball.last_touch_slot = body.slot
		if body.slot != _pass_target:
			_pass_target = -1
		_untouched = 0.0

func _kick(f: Footballer, v: Vector3, target: int) -> void:
	ball.kick(v, f)
	f.cancel_charge()
	f.model.play("kick")
	_last_kick_slot = f.slot
	_kick_age = 0.0
	_kick_id += 1
	_pass_target = target
	if target != -1 and _pass_request.get(f.team, {}).get("slot", -1) == target:
		_pass_request.erase(f.team)  # pedido cumplido
	_untouched = 0.0

## Barridas en curso: tocar la pelota primero la saca; tocar a un rival sin haber
## tocado la pelota es falta (una sola vez por barrida).
func _update_slides() -> void:
	for slot in _slide.keys():
		var f: Footballer = footballers[slot]
		var st: Dictionary = _slide[slot]
		if f.state != Footballer.State.SLIDING or phase != Phase.PLAY:
			_slide.erase(slot)
			continue
		var owner = ball.owner_player
		var ball_d := f.plane_pos().distance_to(_ball2())
		if not st.touched and ball_d <= SLIDE_HIT_DIST and ball.global_position.y < TAKE_MAX_Y \
				and (not is_instance_valid(owner) or owner.team != f.team):
			if is_instance_valid(owner):
				owner.cancel_charge()
			st.touched = true
			_kick(f, Vector3(f.facing.x, 0.0, f.facing.y) * SLIDE_KICK_SPEED, -1)
		if st.touched or st.fouled:
			continue
		for r in footballers.values():
			if r.team != f.team and r.plane_pos().distance_to(f.plane_pos()) <= SLIDE_HIT_DIST:
				st.fouled = true
				_foul(f, r)
				return

## Falta: el que barrió queda caído 1 s más (spec 4.4). La víctima sigue en
## pie (puede ser la que saca).
func _foul(by: Footballer, victim: Footballer) -> void:
	by.knock_down(1.0)
	var point := FutbolField.restart_point("free_kick", victim.global_position)
	begin_restart("free_kick", victim.team, point)

## La pelota llevada puede quedar dentro de la cápsula de OTRO futbolista (el
## dueño se la pone adelante y ahí hay alguien). Al soltarse, la física la expulsa
## hacia abajo y atraviesa el piso (medido: quite seguido de pase). Mientras se
## superponen (y la pelota está llevada), no choca con él; vuelve a chocar al
## separarse.
const OVERLAP_IN := 0.6           # < radio de la cápsula + radio de la pelota (0,65)
const OVERLAP_OUT := 0.9

func _guard_overlaps() -> void:
	var bp := _ball2()
	for f in footballers.values():
		var d: float = f.plane_pos().distance_to(bp)
		if _overlap_excepted.has(f.slot):
			if d > OVERLAP_OUT:
				_overlap_excepted.erase(f.slot)
				if ball.last_touch_slot != f.slot or ball.cooldown <= 0.0:
					ball.remove_collision_exception_with(f)
		elif d < OVERLAP_IN and is_instance_valid(ball.owner_player) and f != ball.owner_player \
				and ball.global_position.y < Footballer.HEIGHT:
			# Solo con la pelota llevada: una pelota suelta que llega rápido se mete
			# un poco en la cápsula antes de rebotar y eso es un choque de verdad.
			_overlap_excepted[f.slot] = true
			ball.add_collision_exception_with(f)

# --- Posesión, saques y fases ---

func _update_possession() -> void:
	var bp := _ball2()
	if ball.global_position.y > TAKE_MAX_Y + 1.5 or is_instance_valid(ball.owner_player):
		return
	# Arquero: ataja dentro de su radio aunque la pelota venga rápida (spec 4.3).
	for f in footballers.values():
		if f.role != "gk" or f.state != Footballer.State.NORMAL or ball.global_position.y > FutbolField.GOAL_H + 0.3:
			continue
		if f.plane_pos().distance_to(bp) > GK_SAVE_RADIUS:
			continue
		if _last_kick_slot == f.slot and ball.cooldown > 0.0:
			continue  # su propio pase
		if ball.get_velocity().length() < GK_SAFE_SPEED:
			# La de un rival la ataja aunque recién la hayan pateado; la de un
			# compañero, pasada la recarga.
			if ball.cooldown <= 0.0 or ball.last_touch_team != f.team:
				ball.take(f)
				return
		elif _save_tried.get(f.slot, -1) != _kick_id:
			_save_tried[f.slot] = _kick_id
			if rng.randf() < GK_FAST_SAVE_CHANCE:
				ball.take(f)
				return
	if not ball.can_be_taken() or ball.global_position.y > TAKE_MAX_Y:
		return
	var best: Footballer = null
	var best_d := Footballer.TAKE_RADIUS
	for f in footballers.values():
		if f.state != Footballer.State.NORMAL:
			continue
		var d: float = f.plane_pos().distance_to(bp)
		if d <= best_d:
			best = f
			best_d = d
	if best != null:
		ball.take(best)

## Imán: la pelota suelta, lenta, baja y por delante (±MAGNET_ANGLE de facing o
## del joystick) de un humano a menos de MAGNET_RADIUS acelera hacia el más
## cercano. Nunca hacia la IA ni hacia el que la acaba de patear.
func _apply_magnet() -> void:
	var f := _magnet_target()
	if f == null:
		return
	var to := f.plane_pos() - _ball2()
	var dir := to.normalized()
	ball.apply_central_force(Vector3(dir.x, 0.0, dir.y) * magnet_accel * ball.mass)

func _magnet_target() -> Footballer:
	if magnet_accel <= 0.0 or is_instance_valid(ball.owner_player) or ball.freeze:
		return null
	if ball.global_position.y > TAKE_MAX_Y or ball.get_velocity().length() > MAGNET_MAX_SPEED:
		return null
	var bp := _ball2()
	var best: Footballer = null
	var best_d := MAGNET_RADIUS
	for f in footballers.values():
		if f.is_ai() or f.state != Footballer.State.NORMAL:
			continue
		if f.slot == _last_kick_slot and _kick_age < MAGNET_KICKER_TIME:
			continue
		var to: Vector2 = bp - f.plane_pos()
		var d := to.length()
		if d >= best_d or d < 0.01:
			continue
		var ahead := rad_to_deg(absf(f.facing.angle_to(to))) <= MAGNET_ANGLE
		if not ahead and f.move_dir.length() > 0.1:
			ahead = rad_to_deg(absf(f.move_dir.angle_to(to))) <= MAGNET_ANGLE
		if ahead:
			best = f
			best_d = d
	return best

func _check_out() -> void:
	var pos := ball.global_position
	var c := FutbolField.classify(pos)
	var kind: String = c.kind
	if kind == "in":
		return
	if kind == "goal":
		# Solo si cruzó la línea entre los palos (no si entró por la red lateral).
		if absf(_prev_ball.x) <= FutbolField.HALF_L + FutbolField.BALL_MARGIN and absf(_prev_ball.z) < FutbolField.GOAL_HALF_W:
			_score_goal(c.team)
			return
		kind = "end"
	var last := ball.last_touch_team if ball.last_touch_team != "" else _kickoff_team
	var r := FutbolRules.restart_for_exit(kind, int(c.x_sign), last)
	begin_restart(r.kind, r.team, FutbolField.restart_point(r.kind, pos))

func _score_goal(team: String) -> void:
	if rules.over:
		_finish()  # el reloj terminó en este mismo frame: no cuenta
		return
	rules.goal(team)
	_last_scorer = team
	var who := ""
	if footballers.has(ball.last_touch_slot):
		who = footballers[ball.last_touch_slot].display_name
	var text := "¡Gol en contra!" if ball.last_touch_team != "" and ball.last_touch_team != team else "¡GOL de %s!" % who
	hud.show_message(text, GOAL_TIME)
	broadcast({"t": "state", "text": text, "vibrate": true})
	_set_phase(Phase.GOAL)
	_freeze_all(true)

## Pelota trabada, bajo el piso o fuera de las paredes: se deja caer adentro.
func _check_stuck(delta: float) -> void:
	_untouched += delta
	var p := ball.global_position
	var lost := p.y < -2.0 or absf(p.x) > FutbolField.HALF_L + 6.0 or absf(p.z) > FutbolField.HALF_W + 6.0
	if _untouched < STUCK_TIME and not lost:
		return
	_untouched = 0.0
	ball.place(Vector3(clampf(p.x, -FutbolField.HALF_L + 1.0, FutbolField.HALF_L - 1.0), 0.0,
		clampf(p.z, -FutbolField.HALF_W + 1.0, FutbolField.HALF_W - 1.0)))
	ball.release()

func _tick_restart() -> void:
	# Todos quietos durante el saque, también el que saca (solo pasa o tira) y
	# los que se levantan.
	for f in footballers.values():
		if f.state == Footballer.State.NORMAL:
			f.freeze_for_restart(true)
	if phase_time >= RESTART_SETUP and ball.owner_player != footballers[int(restart.taker_slot)]:
		# Sacó: sigue el juego.
		_set_phase(Phase.PLAY)
		restart = {}
		_freeze_all(false)

func _tick_phase() -> void:
	match phase:
		Phase.KICKOFF:
			if phase_time >= KICKOFF_TIME:
				_set_phase(Phase.PLAY)
				_freeze_all(false)
				hud.show_message("¡A jugar!", 1.0)
				broadcast({"t": "state", "text": ""})
		Phase.PLAY, Phase.RESTART:
			# El reloj también corre durante el saque: puede terminar ahí.
			if rules.golden_goal and not _was_golden:
				_was_golden = true
				hud.show_message("GOL DE ORO", 2.0)
			if rules.over:
				_finish()
		Phase.GOAL:
			if phase_time >= GOAL_TIME:
				if rules.over:
					_finish()
				else:
					_kickoff(FutbolTeams.other(_last_scorer))  # saca el que lo recibió
		Phase.FINISHED:
			if phase_time >= FINISH_TIME and not _finished_emitted:
				_finished_emitted = true
				finished.emit(rules.results(FutbolTeams.human_ids_by_team(teams)))

func _finish() -> void:
	_set_phase(Phase.FINISHED)
	_freeze_all(true)
	var w := rules.winner()
	hud.show_message("¡Final! Ganó %s" % FutbolTeams.TEAM_NAMES[w] if w != "" else "¡Final!", 0.0)

func _kickoff(team: String) -> void:
	_set_phase(Phase.KICKOFF)
	_kickoff_team = team
	restart = {}
	_slide.clear()
	_pass_request.clear()
	var placed: Array = [Vector2.ZERO]
	var kicker: Footballer = null
	for f in footballers.values():
		f.set_move(Vector2.ZERO, false)
		f.cancel_charge()
		f.freeze_for_restart(true)
		_queued[f.slot].clear()
		var att := float(FutbolRules.attack_sign(f.team))
		f.facing = Vector2(att, 0)
		if f.team == team and f.role == "fwd":
			kicker = f
			f.place_at(Vector2(-att * KICKOFF_DIST, 0.0))
			continue
		var p := FutbolPlacement.kickoff_spot(_me(f), team, RIVAL_DIST + 0.2, placed)
		f.place_at(p)
		placed.append(p)
	ball.place(Vector3.ZERO)
	ball.take(kicker)
	_last_kick_slot = -1
	_kick_age = INF
	_pass_target = -1
	_untouched = 0.0
	_prev_ball = ball.global_position

func _freeze_all(on: bool) -> void:
	for f in footballers.values():
		if on:
			f.set_move(Vector2.ZERO, false)
		f.freeze_for_restart(on)

func _set_phase(p: Phase) -> void:
	phase = p
	phase_time = 0.0

# --- Mensajes, HUD y mundo ---

func _labels_for(f: Footballer) -> Array:
	match phase:
		Phase.PLAY:
			if ball.owner_player == f:
				return LABELS_PLAY_BALL
			return LABELS_CALL if _can_call(f) else LABELS_PLAY_NO_BALL
		Phase.RESTART:
			return LABELS_PLAY_BALL if f.slot == int(restart.get("taker_slot", -1)) else LABELS_NONE
	return LABELS_NONE

func _sync_labels() -> void:
	for id in human_slot:
		_send_labels(id)

## Manda los textos de los botones a un humano conectado si cambiaron.
func _send_labels(id: int) -> void:
	if not human_slot.has(id):
		return
	var f: Footballer = footballers[human_slot[id]]
	if not f.human_connected:
		return
	var want := _labels_for(f)
	if _labels_sent.get(id, []) != want:
		_labels_sent[id] = want
		send_to_player(id, {"t": "labels", "a": want[0], "b": want[1]})

func _update_hud(delta: float) -> void:
	var clock := "GOL DE ORO" if rules.golden_goal else "%d'" % rules.display_minute()
	hud.set_score(rules.score.red, rules.score.blue, clock)
	hud.update(delta, ball.global_position.x)
