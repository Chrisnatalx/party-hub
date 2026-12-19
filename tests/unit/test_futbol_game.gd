## Tests de integración del Fútbol con física real.
extends TestCase

const Futbol := preload("res://games/futbol/futbol.gd")

var sent := []

func _game(humans: Array) -> PartyGame:
	var g: PartyGame = Futbol.new()
	add_child(g)
	g.send = func(id: int, msg: Dictionary) -> void: sent.append([id, msg])
	g.rng.seed = 1
	g.start(humans)
	return g

func _h(id: int) -> Dictionary:
	return {"id": id, "name": "J%d" % id, "color": "#ffffff"}

func _wait(frames: int) -> void:
	for i in frames:
		await get_tree().physics_frame

## Adelanta el saque inicial: los tests no necesitan esperar KICKOFF_TIME reales.
func _to_play(g) -> void:
	g.phase_time = g.KICKOFF_TIME
	for i in 60 * 4:
		await get_tree().physics_frame
		if g.phase == g.Phase.PLAY:
			return

func _find(g, team: String, role: String) -> Footballer:
	for f in g.footballers.values():
		if f.team == team and f.role == role:
			return f
	return null

func _last_labels(id: int) -> Dictionary:
	var out := {}
	for s in sent:
		if s[0] == id and s[1].t == "labels":
			out = s[1]
	return out

func test_arranca_con_10_futbolistas_y_manda_team_y_labels() -> void:
	var g = _game([_h(1), _h(2)])
	assert_eq(g.footballers.size(), 10)
	assert_eq(g.controller_layout(), "joystick_2buttons")
	assert_false(sent.any(func(s): return s[1].t == "team"), "start() no manda team (lo borraría el layout)")
	g.on_controller_ready(1)
	g.on_controller_ready(2)
	assert_true(sent.any(func(s): return s[0] == 1 and s[1].t == "team"))
	assert_true(sent.any(func(s): return s[0] == 2 and s[1].t == "labels"))
	var team_msg: Dictionary = sent.filter(func(s): return s[0] == 2 and s[1].t == "team")[0][1]
	assert_eq(team_msg.name, "Azul")
	assert_eq(_last_labels(1).a, "–", "en el saque inicial no hay control")

func test_saque_inicial_rivales_lejos_y_delantero_con_la_pelota() -> void:
	var g = _game([_h(1)])
	await _wait(2)
	var kicker: Footballer = g.footballers[g.human_slot[1]]
	assert_eq(g.ball.owner_player, kicker, "Rojo saca con su delantero (el humano)")
	for f in g.footballers.values():
		var d: float = f.plane_pos().length()
		if f.team == "blue":
			assert_true(d >= g.RIVAL_DIST - 0.01, "rival a %.2f m" % d)
		assert_true(f.global_position.x * FutbolRules.attack_sign(f.team) <= 0.01, "cada uno en su mitad")

func test_labels_cambian_con_la_posesion() -> void:
	var g = _game([_h(1)])
	g.on_controller_ready(1)
	await _to_play(g)
	await _wait(1)
	assert_eq(_last_labels(1).a, "Pase")
	assert_eq(_last_labels(1).b, "Tiro")
	var n := sent.size()
	await _wait(3)
	assert_eq(sent.slice(n).filter(func(s): return s[1].t == "labels").size(), 0, "no repite labels iguales")
	var me: Footballer = g.footballers[g.human_slot[1]]
	g.ball.release()
	g.ball.place(Vector3(0, 0, 10))
	me.place_at(Vector2(-5, -5))
	await _wait(1)
	assert_eq(_last_labels(1).a, "Quitar")
	assert_eq(_last_labels(1).b, "Barrida")

func test_tiro_al_arco_es_gol() -> void:
	var g = _game([_h(1)])
	await _to_play(g)
	var me: Footballer = g.footballers[g.human_slot[1]]
	var gk: Footballer = _find(g, "blue", "gk")
	gk.global_position = Vector3(19.2, gk.global_position.y, 8.0)  # arquero fuera de juego
	# Adaptado: el defensor azul arranca en su base (x = 12), a 2 m del tirador,
	# y le quita la pelota antes de que termine la carga de 0,5 s (la IA hace su
	# trabajo). Se lo saca de la jugada, igual que al arquero.
	_find(g, "blue", "def").place_at(Vector2(0, -12))
	me.global_position = Vector3(10, me.global_position.y, 0)
	g.ball.take(me)
	g.on_input(1, {"x": 0.0, "y": 0.0, "a": false, "b": true})
	await _wait(30)
	g.on_input(1, {"x": 0.0, "y": 0.0, "a": false, "b": false})
	for i in 120:
		await get_tree().physics_frame
		if g.rules.score.red == 1:
			break
	assert_eq(g.rules.score.red, 1)
	assert_eq(g.phase, g.Phase.GOAL)

func test_pelota_afuera_por_costado_es_lateral_del_otro_equipo() -> void:
	var g = _game([_h(1)])
	await _to_play(g)
	var me: Footballer = g.footballers[g.human_slot[1]]
	g.ball.take(me)
	g.ball.kick(Vector3(0, 0, 15), me)
	for i in 120:
		await get_tree().physics_frame
		if g.phase == g.Phase.RESTART:
			break
	assert_eq(g.restart.kind, "throw_in")
	assert_eq(g.restart.team, "blue")

func test_fondo_tocado_por_defensor_es_corner() -> void:
	var g = _game([_h(1)])
	await _to_play(g)
	var def: Footballer = _find(g, "blue", "def")
	def.global_position = Vector3(17, def.global_position.y, 6)
	g.ball.place(Vector3(18, 0, 6))
	g.ball.release()
	g.ball.kick(Vector3(15, 0, 0), def)
	for i in 120:
		await get_tree().physics_frame
		if g.phase == g.Phase.RESTART:
			break
	assert_eq(g.restart.kind, "corner")
	assert_eq(g.restart.team, "red")

func test_barrida_al_rival_sin_tocar_pelota_es_falta() -> void:
	var g = _game([_h(1)])
	await _to_play(g)
	var me: Footballer = g.footballers[g.human_slot[1]]
	var rival: Footballer = _find(g, "blue", "mid")
	me.global_position = Vector3(0, me.global_position.y, 0)
	rival.global_position = Vector3(2, rival.global_position.y, 0)
	g.ball.place(Vector3(0, 0, 10))
	g.ball.release()
	g.on_input(1, {"x": 1.0, "y": 0.0, "a": false, "b": true})
	for i in 60:
		await get_tree().physics_frame
		if g.phase == g.Phase.RESTART:
			break
	assert_eq(g.restart.kind, "free_kick")
	assert_eq(g.restart.team, "blue")

func test_tiro_maximo_no_atraviesa_el_arco() -> void:
	var g = _game([_h(1)])
	await _to_play(g)
	var me: Footballer = g.footballers[g.human_slot[1]]
	g.ball.place(Vector3(15, 0, 0))
	g.ball.release()
	g.ball.kick(Vector3(40, 0.5, 0), me)
	await _wait(60)
	assert_true(g.ball.global_position.x < FutbolField.HALF_L + FutbolField.GOAL_DEPTH + 0.5, "quedó en la red")

func test_humano_desconectado_lo_maneja_la_ia() -> void:
	var g = _game([_h(1)])
	g.on_player_disconnected(1)
	assert_true(g.footballers[g.human_slot[1]].is_ai())
	g.on_player_reconnected(1)
	assert_false(g.footballers[g.human_slot[1]].is_ai())

## Apretar y soltar A antes del próximo frame de física igual pasa.
func test_toque_rapido_no_se_pierde() -> void:
	var g = _game([_h(1)])
	await _to_play(g)
	var me: Footballer = g.footballers[g.human_slot[1]]
	assert_eq(g.ball.owner_player, me)
	g.on_input(1, {"x": 0.0, "y": 0.0, "a": true, "b": false})
	g.on_input(1, {"x": 0.0, "y": 0.0, "a": false, "b": false})
	await _wait(2)
	assert_true(g.ball.owner_player != me, "la pelota salió")
	assert_eq(g.ball.last_touch_slot, me.slot)
	assert_true(g.ball.get_velocity().length() > 5.0, "pase en movimiento")

## Mientras dura KICKOFF las intenciones se ignoran.
func test_en_el_saque_inicial_no_se_puede_pasar() -> void:
	var g = _game([_h(1)])
	await _wait(2)
	var me: Footballer = g.footballers[g.human_slot[1]]
	g.on_input(1, {"x": 0.0, "y": 0.0, "a": true, "b": false})
	g.on_input(1, {"x": 0.0, "y": 0.0, "a": false, "b": false})
	await _wait(3)
	assert_eq(g.ball.owner_player, me)

## El arquero IA retiene la pelota 1 s antes de pasarla.
func test_arquero_retiene_un_segundo() -> void:
	var g = _game([_h(1)])
	await _to_play(g)
	var gk: Footballer = _find(g, "blue", "gk")
	g.ball.take(gk)
	await _wait(45)
	assert_eq(g.ball.owner_player, gk, "a los 0,75 s la sigue teniendo")
	for i in 40:
		await get_tree().physics_frame
		if g.ball.owner_player != gk:
			break
	assert_true(g.ball.owner_player != gk, "después de 1 s la pasó")
	assert_eq(g.ball.last_touch_slot, gk.slot)

## Quite exitoso: el que la perdió queda con recarga de quite y sin tiro cargado.
func test_quite_le_saca_la_pelota_y_deja_recarga() -> void:
	var g = _game([_h(1)])
	await _to_play(g)
	var me: Footballer = g.footballers[g.human_slot[1]]
	var rival: Footballer = _find(g, "blue", "mid")
	me.place_at(Vector2(1, 0))
	rival.place_at(Vector2(2, 0))
	g.ball.release()
	g.ball.take(rival)
	rival.charging = true
	g.on_input(1, {"x": 1.0, "y": 0.0, "a": true, "b": false})
	await _wait(1)
	assert_eq(g.ball.owner_player, me, "le robó la pelota")
	assert_true(rival.tackle_cd > 0.5, "recarga de quite al que la perdió")
	assert_false(rival.charging, "se le cancela la carga")

## El quite de espaldas al poseedor no roba.
func test_quite_fuera_de_angulo_no_roba() -> void:
	var g = _game([_h(1)])
	await _to_play(g)
	var me: Footballer = g.footballers[g.human_slot[1]]
	var rival: Footballer = _find(g, "blue", "mid")
	me.place_at(Vector2(1, 0))
	rival.place_at(Vector2(2, 0))
	g.ball.release()
	g.ball.take(rival)
	g.on_input(1, {"x": -1.0, "y": 0.0, "a": true, "b": false})
	await _wait(1)
	assert_eq(g.ball.owner_player, rival)

## Una pelota que entra al arco sin cruzar la línea entre los palos no es gol.
func test_pelota_que_entra_por_la_red_lateral_no_es_gol() -> void:
	var g = _game([_h(1)])
	await _to_play(g)
	g.ball.release()
	g.ball.place(Vector3(19.9, 0, 2.8))
	await _wait(1)
	g.ball.place(Vector3(20.6, 0, 2.0))
	for i in 5:
		await get_tree().physics_frame
		if g.phase != g.Phase.PLAY:
			break
	assert_eq(g.rules.score.red, 0)
	assert_eq(g.phase, g.Phase.RESTART)

## Si el humano que saca no lo hace en RESTART_TIMEOUT, saca la IA por él.
func test_si_el_humano_no_saca_saca_la_ia() -> void:
	var g = _game([_h(1)])
	await _to_play(g)
	var me: Footballer = g.footballers[g.human_slot[1]]
	g.ball.release()
	me.place_at(Vector2(5, 10))
	g.begin_restart("throw_in", "red", Vector3(5, 0, 12.7))
	assert_eq(g.restart.taker_slot, me.slot, "saca el humano cercano")
	assert_eq(g.ball.owner_player, me)
	# Se adelanta el reloj de la fase (el tiempo real no agrega nada al test).
	g.phase_time = g.RESTART_SETUP + g.RESTART_TIMEOUT - 0.3
	await _wait(6)
	assert_eq(g.phase, g.Phase.RESTART, "todavía espera al humano")
	var decided: Dictionary = AiBrain.decide(g._me(me), g._snapshot()).intent
	assert_eq(decided.get("kind", ""), "pass", "la IA elige un pase (hay compañeros libres)")
	for i in 60:
		await get_tree().physics_frame
		if g.phase == g.Phase.PLAY:
			break
	assert_eq(g.phase, g.Phase.PLAY, "sacó la IA")
	assert_true(g.ball.owner_player != me)
	assert_eq(g._last_kick_slot, me.slot)
	assert_eq(g._pass_target, int(decided.get("target", -2)), "usa el destinatario que eligió la IA")

## Si el reloj termina mientras se espera un saque, el partido termina igual.
func test_fin_del_reloj_durante_un_saque_termina() -> void:
	var g = _game([_h(1)])
	await _to_play(g)
	g.rules.score.red = 1
	g.rules.elapsed = FutbolRules.MATCH_SECONDS - 0.1
	var me: Footballer = g.footballers[g.human_slot[1]]
	g.ball.release()
	me.place_at(Vector2(5, 10))
	g.begin_restart("throw_in", "red", Vector3(5, 0, 12.7))  # el humano saca y no hace nada
	await _wait(int((g.RESTART_SETUP + 0.3) * 60))
	assert_true(g.rules.over)
	assert_eq(g.phase, g.Phase.FINISHED)

## Falta entre dos humanos: no cae el que la recibió, saca él y no se mueve con la pelota.
func test_falta_entre_humanos_saca_la_victima_sin_moverse() -> void:
	var g = _game([_h(1), _h(2)])
	await _to_play(g)
	var me: Footballer = g.footballers[g.human_slot[1]]
	var victim: Footballer = g.footballers[g.human_slot[2]]
	g.ball.release()
	g.ball.place(Vector3(0, 0, 10))
	g.ball.release()
	me.place_at(Vector2(0, 0))
	victim.place_at(Vector2(2, 0))
	g.on_input(1, {"x": 1.0, "y": 0.0, "a": false, "b": true})
	for i in 60:
		await get_tree().physics_frame
		if g.phase == g.Phase.RESTART:
			break
	assert_eq(g.restart.kind, "free_kick")
	assert_eq(g.restart.taker_slot, victim.slot, "saca la víctima (humano cercano)")
	assert_true(victim.state != Footballer.State.DOWN, "la víctima no cae")
	assert_eq(me.state, Footballer.State.DOWN, "el que barrió queda caído")
	var start: Vector2 = victim.plane_pos()
	g.on_input(2, {"x": 1.0, "y": 0.5, "a": false, "b": false})
	await _wait(90)
	assert_eq(g.phase, g.Phase.RESTART, "todavía no sacó")
	assert_true(victim.plane_pos().distance_to(start) < 0.05, "no se movió con la pelota")
	assert_eq(g.ball.owner_player, victim)
	g.on_input(2, {"x": 1.0, "y": 0.5, "a": true, "b": false})
	await _wait(2)
	assert_eq(g.phase, g.Phase.PLAY, "sacó con A")

## Un tiro que rebota en el cuerpo de un defensor y sale por el fondo es córner.
func test_tiro_desviado_por_defensor_al_fondo_es_corner() -> void:
	var g = _game([_h(1)])
	await _to_play(g)
	var me: Footballer = g.footballers[g.human_slot[1]]
	var def: Footballer = _find(g, "blue", "def")
	def.place_at(Vector2(17, 3.5))
	def.freeze_for_restart(true)  # quieto, como una pared
	me.place_at(Vector2(12, 4))
	g.ball.place(Vector3(12.7, 0, 4))
	g.ball.take(me)
	g.ball.kick(Vector3(20, 0, 0), me)
	for i in 120:
		await get_tree().physics_frame
		if g.phase != g.Phase.PLAY:
			break
	assert_eq(g.phase, g.Phase.RESTART)
	assert_eq(g.restart.kind, "corner")
	assert_eq(g.restart.team, "red")

## El despeje de la IA sale por arriba y hacia una banda (no al medio).
func test_despeje_de_la_ia_va_por_arriba_y_a_la_banda() -> void:
	var g = _game([_h(1)])
	await _to_play(g)
	var ai: Footballer = _find(g, "blue", "def")  # el arquero además retiene 1 s
	ai.place_at(Vector2(16, 0))
	g.ball.release()
	g.ball.place(Vector3(15.3, 0, 0))
	g.ball.take(ai)
	g._exec(ai, {"kind": "clear", "stick": Vector2(0, 1)}, true)
	var v: Vector3 = g.ball.get_velocity()
	assert_true(v.y > 3.0, "por arriba")
	assert_true(v.x < -5.0, "hacia adelante (Azul ataca a -X)")
	assert_true(v.z > 3.0, "hacia la banda pedida")

## Un pase corto llega al compañero (la anticipación no lo manda de largo).
func test_pase_corto_llega_al_companero() -> void:
	var g = _game([_h(1)])
	await _to_play(g)
	var me: Footballer = g.footballers[g.human_slot[1]]
	var mate: Footballer = _find(g, "red", "def")
	me.place_at(Vector2(-10, 8))
	mate.place_at(Vector2(-8, 8))
	mate.facing = Vector2(0, -1)  # mira de costado: la anticipación lo desviaría
	g.ball.place(Vector3(-9.3, 0, 8))
	g.ball.take(me)
	g.on_input(1, {"x": 1.0, "y": 0.0, "a": true, "b": false})
	g.on_input(1, {"x": 0.0, "y": 0.0, "a": false, "b": false})
	for i in 60:
		await get_tree().physics_frame
		if g.ball.owner_player == mate:
			break
	assert_eq(g.ball.owner_player, mate)

## Un gol en el mismo frame en que termina el reloj no cuenta: termina el partido.
func test_gol_cuando_termina_el_reloj_no_cuenta() -> void:
	var g = _game([_h(1)])
	await _to_play(g)
	g.rules.score.blue = 1
	g.ball.release()
	g.ball.place(Vector3(20.2, 0, 0))
	await _wait(1)
	g.rules.elapsed = FutbolRules.MATCH_SECONDS - 0.001
	g.ball.place(Vector3(20.6, 0, 0))
	await _wait(2)
	assert_eq(g.rules.score.red, 0, "no suma")
	assert_eq(g.phase, g.Phase.FINISHED)

## `finished` se emite una sola vez, con los resultados de los humanos.
func test_finished_se_emite_una_vez() -> void:
	var g = _game([_h(1), _h(2)])
	var got := []
	g.finished.connect(func(r): got.append(r))
	await _to_play(g)
	g.rules.score.red = 2
	g.rules.elapsed = FutbolRules.MATCH_SECONDS
	await _wait(2)
	assert_eq(g.phase, g.Phase.FINISHED)
	g.phase_time = g.FINISH_TIME
	await _wait(5)
	assert_eq(got.size(), 1, "una sola vez")
	if got.size() == 1:
		assert_eq(got[0], [{"id": 1, "place": 1}, {"id": 2, "place": 2}])

## Si el humano que tiene que sacar se desconecta, saca la IA por él.
func test_humano_que_saca_se_desconecta_saca_la_ia() -> void:
	var g = _game([_h(1)])
	await _to_play(g)
	var me: Footballer = g.footballers[g.human_slot[1]]
	g.ball.release()
	me.place_at(Vector2(5, 10))
	g.begin_restart("throw_in", "red", Vector3(5, 0, 12.7))
	g.phase_time = g.RESTART_SETUP
	g.on_player_disconnected(1)
	for i in 10:
		await get_tree().physics_frame
		if g.phase == g.Phase.PLAY:
			break
	assert_eq(g.phase, g.Phase.PLAY)

func test_es_juego_por_equipos() -> void:
	var g: PartyGame = Futbol.new()
	add_child(g)
	assert_true(g.team_game)

## Con Session real: nadie recibe labels antes de su propio layout (el layout los
## resetea en el celular) y on_controller_ready solo le manda a ese jugador.
func test_labels_de_cada_jugador_llegan_despues_de_su_layout() -> void:
	var log := []  # [peer, t]
	var s := Session.new()
	add_child(s)
	s.send_peer = func(peer: int, msg: Dictionary) -> void: log.append([peer, msg.t])
	s.register_game("futbol", "Fútbol", func() -> PartyGame:
		var g: PartyGame = Futbol.new()
		add_child(g)
		return g)
	for i in 3:
		s.handle_message(10 + i, {"t": "join", "name": "J%d" % i, "token": ""})
	assert_true(s.start_game("futbol"))
	for peer in [10, 11, 12]:
		var layout_at := -1
		var first_labels := -1
		var labels_count := 0
		for i in log.size():
			if log[i][0] != peer:
				continue
			if log[i][1] == "layout" and layout_at == -1:
				layout_at = i
			if log[i][1] == "labels":
				labels_count += 1
				if first_labels == -1:
					first_labels = i
		assert_true(layout_at >= 0 and first_labels > layout_at, "peer %d: labels después de su layout" % peer)
		assert_eq(labels_count, 1, "peer %d: un solo labels al arrancar" % peer)
	s.abort_game()

## El reloj no corre en el festejo del gol ni mientras se prepara un saque.
func test_reloj_parado_en_gol_y_preparando_saque() -> void:
	var g = _game([_h(1)])
	await _to_play(g)
	g._score_goal("red")
	var t: float = g.rules.elapsed
	await _wait(30)
	assert_eq(g.phase, g.Phase.GOAL)
	assert_eq(g.rules.elapsed, t, "parado en el festejo")
	g.ball.release()
	g.begin_restart("throw_in", "red", Vector3(5, 0, 12.7))
	await _wait(int(g.RESTART_SETUP * 60) - 10)
	assert_eq(g.rules.elapsed, t, "parado preparando el saque")

# --- Ajustes de jugabilidad (spec 2026-12-19, sección 2) ---

## Congela a todos menos a `keep`: quedan como paredes y no toman la pelota.
func _solo(g, keep: Array) -> void:
	for f in g.footballers.values():
		if not keep.has(f):
			f.freeze_for_restart(true)

## Pelota suelta y quieta en p (en el piso, ya sin recarga de toque).
func _loose_ball_at(g, p: Vector2) -> void:
	g.ball.release()
	g.ball.place(Vector3(p.x, 0, p.y))
	g.ball.release()

## 2.1: radio de captura 1,2 m. La pelota queda detrás (fuera del imán).
func test_humano_toma_la_pelota_suelta_a_1_1m() -> void:
	var g = _game([_h(1)])
	await _to_play(g)
	var me: Footballer = g.footballers[g.human_slot[1]]
	_solo(g, [me])
	me.place_at(Vector2(-6, 8))
	me.facing = Vector2(1, 0)
	_loose_ball_at(g, Vector2(-7.1, 8))
	await _wait(30)
	assert_eq(g.ball.owner_player, me)

## Humano caminando (3 m/s) hacia +X; la pelota quieta a 2 m, por delante y a
## 1,5 m de costado de su camino. magnet: si es false, sin imán.
func _pasa_al_lado(magnet: bool) -> Array:
	var g = _game([_h(1)])
	await _to_play(g)
	var me: Footballer = g.footballers[g.human_slot[1]]
	_solo(g, [me])
	if not magnet:
		g.magnet_accel = 0.0
	me.place_at(Vector2(-8, 8))
	me.facing = Vector2(1, 0)
	_loose_ball_at(g, Vector2(-8 + 1.32, 9.5))
	g.on_input(1, {"x": 0.5, "y": 0.0, "a": false, "b": false})
	var got := false
	for i in 90:
		await get_tree().physics_frame
		if g.ball.owner_player == me:
			got = true
			break
	return [got, me.global_position.x]

## 2.1, imán: pasando al lado (1,5 m) la toma.
func test_iman_humano_que_pasa_al_lado_la_toma() -> void:
	var r: Array = await _pasa_al_lado(true)
	assert_true(r[0], "la tomó")

## Control del anterior: sin imán, la misma jugada no la toma.
func test_sin_iman_pasando_al_lado_no_la_toma() -> void:
	var r: Array = await _pasa_al_lado(false)
	assert_false(r[0], "sin imán pasa de largo")
	assert_true(r[1] > -4.0, "el humano pasó de largo de verdad (x=%.1f)" % r[1])

## El imán es solo para humanos: la misma pelota delante de un futbolista de la
## IA (el humano desconectado) no se mueve; delante del humano conectado, sí.
func test_iman_no_atrae_la_pelota_hacia_la_ia() -> void:
	var g = _game([_h(1)])
	await _to_play(g)
	var me: Footballer = g.footballers[g.human_slot[1]]
	_solo(g, [me])
	me.place_at(Vector2(-8, 8))
	me.facing = Vector2(1, 0)
	g.on_player_disconnected(1)
	_loose_ball_at(g, Vector2(-6, 8))
	await _wait(5)
	assert_true(g.ball.get_velocity().length() < 0.05, "hacia la IA no se mueve (%.2f)" % g.ball.get_velocity().length())
	g.on_player_reconnected(1)
	me.place_at(Vector2(-8, 8))
	me.facing = Vector2(1, 0)
	_loose_ball_at(g, Vector2(-6, 8))
	await _wait(5)
	assert_true(g.ball.get_velocity().x < -0.1, "hacia el humano sí (%.2f)" % g.ball.get_velocity().x)

## 2.2: protección. Un rival de la IA pegado que quita a los 0,3 s falla; a los 1,0 s roba.
func test_humano_recien_con_la_pelota_esta_protegido() -> void:
	var g = _game([_h(1)])
	await _to_play(g)
	var me: Footballer = g.footballers[g.human_slot[1]]
	var rival: Footballer = _find(g, "blue", "mid")
	g.ball.release()
	_solo(g, [])
	me.place_at(Vector2(0, 8))
	me.facing = Vector2(1, 0)
	rival.place_at(Vector2(0.6, 8.6))  # a 0,85 m, adelante al costado
	g.ball.take(me)
	await _wait(18)
	rival.freeze_for_restart(false)
	rival.tackle_cd = 0.0
	g._do_tackle(rival)
	assert_eq(g.ball.owner_player, me, "a los 0,3 s no se la saca")
	rival.freeze_for_restart(true)
	await _wait(42)
	rival.freeze_for_restart(false)
	rival.tackle_cd = 0.0
	g._do_tackle(rival)
	assert_eq(g.ball.owner_player, rival, "a los 1,0 s sí")

## 2.3: la IA a 1,1 m de frente no le roba a un humano; a otra IA sí.
func test_quite_de_la_ia_a_1_1m_humano_no_ia_si() -> void:
	var g = _game([_h(1)])
	await _to_play(g)
	var me: Footballer = g.footballers[g.human_slot[1]]
	var mate: Footballer = _find(g, "red", "mid")
	var rival: Footballer = _find(g, "blue", "mid")
	g.ball.release()
	_solo(g, [])
	me.place_at(Vector2(0, 8))
	me.facing = Vector2(1, 0)
	rival.place_at(Vector2(1.1, 8))
	g.ball.take(me)
	await _wait(60)  # pasada la protección
	rival.freeze_for_restart(false)
	rival.tackle_cd = 0.0
	g._do_tackle(rival)
	assert_eq(g.ball.owner_player, me, "al humano no")
	rival.freeze_for_restart(true)
	me.place_at(Vector2(-10, -8))
	mate.place_at(Vector2(0, 8))
	mate.facing = Vector2(1, 0)
	g.ball.take(mate)
	await _wait(2)
	# IA contra IA hay que esperar el primer toque; esperarlo de verdad le da
	# tiempo a la IA (congelada pero con cerebro) de pasarla.
	g._owner_time = AiBrain.FIRST_TOUCH
	rival.freeze_for_restart(false)
	rival.tackle_cd = 0.0
	g._do_tackle(rival)
	assert_eq(g.ball.owner_player, rival, "a la IA sí")

## 2.4: la IA de campo al 88 %, el arquero y los humanos al 100 %; cambia al
## desconectarse y reconectarse.
func test_velocidad_de_la_ia_y_reconexion() -> void:
	var g = _game([_h(1)])
	var me: Footballer = g.footballers[g.human_slot[1]]
	assert_eq(me.speed_mult, 1.0)
	assert_eq(_find(g, "red", "def").speed_mult, g.AI_SPEED_MULT)
	assert_eq(_find(g, "blue", "fwd").speed_mult, g.AI_SPEED_MULT)
	assert_eq(_find(g, "blue", "gk").speed_mult, 1.0)
	assert_true(g.AI_SPEED_MULT < 1.0)
	g.on_player_disconnected(1)
	assert_eq(me.speed_mult, g.AI_SPEED_MULT)
	g.on_player_reconnected(1)
	assert_eq(me.speed_mult, 1.0)

## Compañero IA con la pelota, sin rivales cerca (sin pedido seguiría conduciendo).
func _mate_with_ball(g) -> Footballer:
	var me: Footballer = g.footballers[g.human_slot[1]]
	var mate: Footballer = _find(g, "red", "mid")
	g.ball.release()
	var corner := [Vector2(18, 12), Vector2(18, 10), Vector2(16, 12), Vector2(16, 10)]
	for f in g.footballers.values():
		if f.team == "blue" and f.role != "gk":
			f.place_at(corner.pop_back())
			f.freeze_for_restart(true)
	mate.place_at(Vector2(-12, 0))
	mate.facing = Vector2(1, 0)
	me.place_at(Vector2(4, -8))
	g.ball.take(mate)
	return mate

## 2.5: A con un compañero IA con la pelota pide el pase y llega en ≤ 0,5 s.
func test_pedir_el_pase_con_A() -> void:
	var g = _game([_h(1)])
	await _to_play(g)
	var me: Footballer = g.footballers[g.human_slot[1]]
	var mate := _mate_with_ball(g)
	await _wait(30)
	assert_eq(g.ball.owner_player, mate, "sin pedido la sigue llevando")
	assert_true(g._owner_time >= AiBrain.FIRST_TOUCH, "ya pasó el primer toque")
	g.on_input(1, {"x": 0.0, "y": 0.0, "a": true, "b": false})
	g.on_input(1, {"x": 0.0, "y": 0.0, "a": false, "b": false})
	var passed := false
	for i in 18:  # spec: en ≤ 0,3 s
		await get_tree().physics_frame
		if g._last_kick_slot == mate.slot and g._pass_target == me.slot:
			passed = true
			break
	assert_true(passed, "le pasó al que pidió en ≤ 0,3 s")
	assert_true(g.ball.owner_player != mate)

## 2.5: el label de A dice "Pedí" mientras un compañero IA tiene la pelota.
func test_label_pedi_aparece_y_desaparece() -> void:
	var g = _game([_h(1)])
	g.on_controller_ready(1)
	await _to_play(g)
	await _wait(1)
	assert_eq(_last_labels(1).a, "Pase")
	_mate_with_ball(g)
	await _wait(1)
	assert_eq(_last_labels(1).a, "Pedí")
	assert_eq(_last_labels(1).b, "Barrida")
	_loose_ball_at(g, Vector2(0, 12))
	await _wait(1)
	assert_eq(_last_labels(1).a, "Pedí", "dura un poco más (CALL_GRACE)")
	await _wait(int(g.CALL_GRACE * 60) + 2)
	assert_eq(_last_labels(1).a, "Quitar")

## Review: A apretado mientras va un pase entre dos IA del equipo es "Pedí", no
## quite; el label no pasa a "Quitar" y el receptor se la da después del primer toque.
func test_pedi_durante_un_pase_entre_ia() -> void:
	var g = _game([_h(1)])
	g.on_controller_ready(1)
	await _to_play(g)
	var me: Footballer = g.footballers[g.human_slot[1]]
	var mate := _mate_with_ball(g)
	var recv: Footballer = _find(g, "red", "def")
	recv.place_at(Vector2(-7, 0))
	await _wait(1)
	g._exec(mate, {"kind": "pass", "target": recv.slot}, true)
	await _wait(2)
	assert_true(g.ball.owner_player == null, "el pase va en el aire")
	assert_eq(_last_labels(1).a, "Pedí", "el label no cambia en pleno pase")
	g.on_input(1, {"x": 0.0, "y": 0.0, "a": true, "b": false})
	g.on_input(1, {"x": 0.0, "y": 0.0, "a": false, "b": false})
	await _wait(1)
	assert_true(me.state != Footballer.State.TACKLING, "no es un quite")
	assert_eq(g._pass_request.get("red", {}).get("slot", -1), me.slot, "quedó el pedido")
	var got_at := -1
	var passed := false
	for i in 90:
		await get_tree().physics_frame
		if got_at == -1 and g.ball.owner_player == recv:
			got_at = i
		if g._last_kick_slot == recv.slot and g._pass_target == me.slot:
			passed = true
			assert_true(i - got_at >= int(AiBrain.FIRST_TOUCH * 60) - 1, "después del primer toque (%d frames)" % (i - got_at))
			break
	assert_true(got_at >= 0, "el receptor la recibió")
	assert_true(passed, "el receptor le pasó al que pidió")

## Pedido hecho con un compañero IA con la pelota (sin esperar frames).
func _pedido(g) -> Footballer:
	var me: Footballer = g.footballers[g.human_slot[1]]
	_mate_with_ball(g)
	g._exec(me, {"kind": "call"}, false)
	assert_eq(g._pass_request.get("red", {}).get("slot", -1), me.slot)
	return me

func test_pedido_se_borra_si_la_toma_un_rival() -> void:
	var g = _game([_h(1)])
	await _to_play(g)
	_pedido(g)
	var rival: Footballer = _find(g, "blue", "mid")
	g.ball.take(rival)
	await _wait(1)
	assert_true(g._pass_request.is_empty())
	assert_eq(g._snapshot().pass_request, {})

func test_pedido_se_borra_en_un_saque() -> void:
	var g = _game([_h(1)])
	await _to_play(g)
	_pedido(g)
	g.ball.release()
	g.begin_restart("throw_in", "red", Vector3(5, 0, 12.7))
	assert_true(g._pass_request.is_empty())

func test_pedido_se_borra_si_se_desconecta() -> void:
	var g = _game([_h(1)])
	await _to_play(g)
	var me := _pedido(g)
	g.on_player_disconnected(1)
	assert_true(g._pass_request.is_empty())
	var snap: Dictionary = g._snapshot()
	assert_eq(snap.pass_request, {})
	for p in snap.players:
		if p.slot == me.slot:
			assert_false(p.human, "en el snapshot ya no es humano")

## El imán solo atrae lo que está por delante: una pelota a 110° del facing (y
## sin joystick) no se mueve.
func test_iman_no_atrae_una_pelota_de_atras() -> void:
	var g = _game([_h(1)])
	await _to_play(g)
	var me: Footballer = g.footballers[g.human_slot[1]]
	_solo(g, [me])
	me.place_at(Vector2(-8, 8))
	me.facing = Vector2(1, 0)
	var a := deg_to_rad(110.0)
	_loose_ball_at(g, Vector2(-8, 8) + Vector2(cos(a), sin(a)) * 2.0)
	await _wait(5)
	assert_true(g.ball.get_velocity().length() < 0.05, "no la atrae (%.2f)" % g.ball.get_velocity().length())

## Review de 729f6e4: IA contra IA, la recién recibida (< FIRST_TOUCH) no se roba.
func test_ia_no_le_roba_a_otra_ia_antes_del_primer_toque() -> void:
	var g = _game([_h(1)])
	await _to_play(g)
	var mate: Footballer = _find(g, "red", "mid")
	var rival: Footballer = _find(g, "blue", "mid")
	g.ball.release()
	_solo(g, [])
	mate.place_at(Vector2(0, 8))
	mate.facing = Vector2(1, 0)
	rival.place_at(Vector2(1.0, 8))
	g.ball.take(mate)
	await _wait(2)
	rival.freeze_for_restart(false)
	rival.tackle_cd = 0.0
	g._do_tackle(rival)
	assert_eq(g.ball.owner_player, mate, "recién recibida")
