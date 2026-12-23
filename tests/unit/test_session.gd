## Tests de Session: lobby, host, inicio, inputs, desconexiones y fin de partida.
extends TestCase

const FakeGame := preload("res://tests/fakes/fake_game.gd")

var session: Session
var sent: Array = []  # [[peer_id, msg]]
var game: PartyGame

func _init() -> void:
	session = Session.new()
	add_child(session)  # el runner libera el TestCase y con él a sus hijos
	session.send_peer = func(peer_id: int, msg: Dictionary) -> void: sent.append([peer_id, msg])
	session.register_game("fake", "Falso", func() -> PartyGame:
		game = FakeGame.new()
		add_child(game)
		return game)

func _msgs(peer_id: int, t: String) -> Array:
	var out := []
	for s in sent:
		if s[0] == peer_id and s[1].t == t:
			out.append(s[1])
	return out

func _join(peer_id: int, name: String, token := "") -> void:
	session.handle_message(peer_id, {"t": "join", "name": name, "token": token})

func test_join_envia_welcome_y_lobby_con_host() -> void:
	_join(10, "Ana")
	var w: Dictionary = _msgs(10, "welcome")[0]
	assert_eq(w.id, 1)
	assert_eq(w.name, "Ana")
	var lobby: Dictionary = _msgs(10, "lobby").back()
	assert_true(lobby.host)
	assert_eq(lobby.games, [{"id": "fake", "name": "Falso"}])
	assert_eq(lobby.players.size(), 1)

func test_segundo_no_es_host_y_todos_reciben_lobby() -> void:
	_join(10, "Ana")
	_join(11, "Beto")
	assert_false(_msgs(11, "lobby").back().host)
	assert_eq(_msgs(10, "lobby").back().players.size(), 2)

func test_noveno_recibe_full() -> void:
	for i in 8:
		_join(10 + i, "J%d" % i)
	_join(99, "Nueve")
	assert_eq(_msgs(99, "full").size(), 1)

func test_start_solo_del_host() -> void:
	_join(10, "Ana")
	_join(11, "Beto")
	session.handle_message(11, {"t": "start", "game": "fake"})
	assert_eq(session.state, Session.State.LOBBY)
	session.handle_message(10, {"t": "start", "game": "fake"})
	assert_eq(session.state, Session.State.PLAYING)
	assert_eq(_msgs(10, "layout")[0].name, "joystick_button")
	assert_eq(_msgs(11, "layout").size(), 1)
	assert_eq(game.players.size(), 2)

func test_juego_desconocido_no_arranca() -> void:
	_join(10, "Ana")
	assert_false(session.start_game("nope"))
	assert_eq(session.state, Session.State.LOBBY)

func test_input_llega_al_juego_con_id_de_jugador() -> void:
	_join(10, "Ana")
	session.start_game("fake")
	session.handle_message(10, {"t": "input", "x": 0.5, "y": -1.0, "a": true})
	assert_eq(game.inputs, [[1, {"x": 0.5, "y": -1.0, "a": true, "b": false}]])

func test_input_reenvia_boton_b() -> void:
	_join(10, "Ana")
	session.start_game("fake")
	session.handle_message(10, {"t": "input", "x": 0.0, "y": 0.0, "a": false, "b": true})
	assert_eq(game.inputs, [[1, {"x": 0.0, "y": 0.0, "a": false, "b": true}]])

func test_quien_entra_en_partida_espera_y_su_input_se_ignora() -> void:
	_join(10, "Ana")
	session.start_game("fake")
	_join(11, "Tarde")
	assert_eq(_msgs(11, "wait_next").size(), 1)
	session.handle_message(11, {"t": "input", "x": 1.0, "y": 0.0, "a": false})
	assert_eq(game.inputs.size(), 0)

func test_desconexion_y_reconexion_en_partida() -> void:
	_join(10, "Ana")
	var token: String = _msgs(10, "welcome")[0].token
	session.start_game("fake")
	session.handle_disconnect(10)
	assert_eq(game.disconnected, [1])
	_join(20, "Ana", token)
	assert_eq(game.reconnected, [1])
	assert_eq(_msgs(20, "welcome")[0].id, 1)
	assert_eq(_msgs(20, "layout").size(), 1)

func test_fin_de_partida_envia_resultados_y_vuelve_al_lobby() -> void:
	_join(10, "Ana")
	_join(11, "Beto")
	_join(12, "Caro")
	session.start_game("fake")
	session.handle_disconnect(12)
	var finished := []
	session.game_finished.connect(func(r): finished.append(r))
	game.finished.emit([{"id": 2, "place": 1}, {"id": 1, "place": 2}, {"id": 3, "place": 3}])
	assert_eq(_msgs(11, "result")[0], {"t": "result", "place": 1, "of": 3})
	assert_eq(_msgs(10, "result")[0], {"t": "result", "place": 2, "of": 3})
	assert_eq(session.state, Session.State.LOBBY)
	assert_eq(finished.size(), 1)
	assert_eq(session.registry.get_player(3), {}, "desconectado liberado al terminar")
	assert_eq(_msgs(10, "lobby").back().players.size(), 2)

func test_abortar_vuelve_al_lobby() -> void:
	_join(10, "Ana")
	session.start_game("fake")
	session.abort_game()
	assert_eq(session.state, Session.State.LOBBY)
	game.finished.emit([{"id": 1, "place": 1}])
	assert_eq(_msgs(10, "result").size(), 0, "el juego abortado ya no reporta")

func test_ping_pong() -> void:
	session.handle_message(10, {"t": "ping"})
	assert_eq(_msgs(10, "pong").size(), 1)

func test_si_el_host_se_va_el_siguiente_es_host() -> void:
	_join(10, "Ana")
	_join(11, "Beto")
	session.handle_disconnect(10)
	assert_true(_msgs(11, "lobby").back().host)

func test_resultado_malformado_no_deja_la_partida_colgada() -> void:
	_join(10, "Ana")
	session.start_game("fake")
	game.finished.emit([{"place": 1}])
	assert_eq(session.state, Session.State.LOBBY)
	assert_eq(_msgs(10, "result").size(), 0)

func test_of_cuenta_solo_jugadores_de_la_partida() -> void:
	_join(10, "Ana")
	_join(11, "Beto")
	session.start_game("fake")
	game.finished.emit([{"id": 2, "place": 1}, {"id": 99, "place": 2}, {"id": 1, "place": 3}])
	assert_eq(_msgs(11, "result")[0], {"t": "result", "place": 1, "of": 2})
	assert_eq(_msgs(10, "result")[0], {"t": "result", "place": 3, "of": 2})

func test_start_game_false_si_el_juego_termina_dentro_de_start() -> void:
	_join(10, "Ana")
	session.register_game("instant", "Instantáneo", func() -> PartyGame:
		var g := InstantGame.new()
		add_child(g)
		return g)
	assert_false(session.start_game("instant"))
	assert_eq(session.state, Session.State.LOBBY)

func test_join_repetido_del_mismo_socket_no_reconecta_al_juego() -> void:
	_join(10, "Ana")
	session.start_game("fake")
	_join(10, "Ana")
	assert_eq(game.reconnected, [])

func _idx(peer_id: int, t: String) -> int:
	for i in sent.size():
		if sent[i][0] == peer_id and sent[i][1].t == t:
			return i
	return -1

func test_controller_ready_una_vez_por_jugador_y_despues_del_layout() -> void:
	_join(10, "Ana")
	_join(11, "Beto")
	session.start_game("fake")
	assert_eq(game.controller_ready, [1, 2])
	assert_true(_idx(10, "layout") >= 0 and _idx(10, "layout") < _idx(10, "ready_probe"))
	assert_true(_idx(11, "layout") >= 0 and _idx(11, "layout") < _idx(11, "ready_probe"))

func test_controller_ready_en_join_repetido_con_socket_viejo() -> void:
	_join(10, "Ana")
	session.start_game("fake")
	_join(10, "Ana")
	assert_eq(game.reconnected, [])
	assert_eq(game.controller_ready, [1, 1])
	assert_eq(_msgs(10, "layout").size(), 2)

func test_controller_ready_en_reconexion_real() -> void:
	_join(10, "Ana")
	var token: String = _msgs(10, "welcome")[0].token
	session.start_game("fake")
	session.handle_disconnect(10)
	_join(20, "Ana", token)
	assert_eq(game.reconnected, [1])
	assert_eq(game.controller_ready, [1, 1])
	assert_true(_idx(20, "layout") < _idx(20, "ready_probe"))

func test_start_durante_partida_se_ignora() -> void:
	_join(10, "Ana")
	session.start_game("fake")
	var first := game
	session.handle_message(10, {"t": "start", "game": "fake"})
	assert_true(game == first)
	assert_eq(session.state, Session.State.PLAYING)

func test_host_se_va_en_partida_y_el_siguiente_es_host_al_terminar() -> void:
	_join(10, "Ana")
	_join(11, "Beto")
	session.start_game("fake")
	session.handle_disconnect(10)
	game.finished.emit([{"id": 2, "place": 1}, {"id": 1, "place": 2}])
	assert_true(_msgs(11, "lobby").back().host)

func test_desconexion_de_quien_entro_tarde_no_llega_al_juego() -> void:
	_join(10, "Ana")
	session.start_game("fake")
	_join(11, "Tarde")
	session.handle_disconnect(11)
	assert_eq(game.disconnected, [])

func test_juego_que_termina_en_on_controller_ready_no_arranca() -> void:
	_join(10, "Ana")
	_join(11, "Beto")
	var ended := []
	session.game_finished.connect(func(r): ended.append(r))
	session.register_game("ready_end", "Termina en ready", func() -> PartyGame:
		var g := EndOnReadyGame.new()
		add_child(g)
		return g)
	assert_false(session.start_game("ready_end"))
	assert_eq(session.state, Session.State.LOBBY)
	assert_true(session.current_game == null)
	assert_eq(ended.size(), 1, "game_finished una sola vez")
	assert_eq(_msgs(11, "layout").size(), 0, "no sigue mandando layouts después de terminar")
	assert_true(_msgs(10, "lobby").size() >= 2, "vuelve a mandar el lobby")

func test_juego_que_termina_en_on_player_reconnected_vuelve_al_lobby() -> void:
	_join(10, "Ana")
	var token: String = _msgs(10, "welcome")[0].token
	session.register_game("reconn_end", "Termina al reconectar", func() -> PartyGame:
		game = EndOnReconnectGame.new()
		add_child(game)
		return game)
	assert_true(session.start_game("reconn_end"))
	session.handle_disconnect(10)
	_join(20, "Ana", token)
	assert_eq(session.state, Session.State.LOBBY)
	assert_eq(game.reconnected, [1])
	assert_eq(game.controller_ready, [1], "no llama on_controller_ready después de terminar")
	assert_eq(_msgs(20, "welcome")[0].id, 1)
	assert_true(_msgs(20, "lobby").back().host, "recibe el lobby como host")

func test_join_con_token_desde_otro_socket_mientras_el_viejo_sigue_vivo() -> void:
	# Socket zombi: el celular reconecta (peer 20) antes de que se cierre el viejo (peer 10).
	_join(10, "Ana")
	var token: String = _msgs(10, "welcome")[0].token
	session.start_game("fake")
	_join(20, "Ana", token)
	assert_eq(game.reconnected, [], "nunca estuvo desconectado: no es reconexión")
	assert_eq(game.controller_ready, [1, 1])
	assert_eq(_msgs(20, "welcome")[0].id, 1)
	assert_eq(_msgs(20, "layout").size(), 1)
	assert_true(_idx(20, "layout") >= 0 and _idx(20, "layout") < _idx(20, "ready_probe"), "layout antes del ready_probe")
	# Cuando por fin se cierra el socket viejo, no desconecta al jugador.
	session.handle_disconnect(10)
	assert_eq(game.disconnected, [])
	assert_true(session.registry.get_player(1).connected)

func test_resultado_de_juego_por_equipos_lleva_team() -> void:
	_join(10, "Ana")
	session.register_game("teams", "Por equipos", func() -> PartyGame:
		game = FakeGame.new()
		game.team_game = true
		add_child(game)
		return game)
	session.start_game("teams")
	game.finished.emit([{"id": 1, "place": 2}])
	assert_eq(_msgs(10, "result")[0], {"t": "result", "place": 2, "of": 1, "team": true})

func test_resultado_de_juego_individual_no_lleva_team() -> void:
	_join(10, "Ana")
	session.start_game("fake")
	assert_false(game.team_game, "por defecto no es por equipos")
	game.finished.emit([{"id": 1, "place": 1}])
	assert_false(_msgs(10, "result")[0].has("team"))

class EndOnReadyGame extends PartyGame:
	func on_controller_ready(player_id: int) -> void:
		finished.emit([{"id": player_id, "place": 1}])

class EndOnReconnectGame extends FakeGame:
	func on_player_reconnected(player_id: int) -> void:
		super.on_player_reconnected(player_id)
		finished.emit([{"id": player_id, "place": 1}])

class InstantGame extends PartyGame:
	func start(p_players: Array) -> void:
		super.start(p_players)
		finished.emit([{"id": p_players[0].id, "place": 1}])

func test_en_pausa_los_mandos_no_llegan_y_se_sueltan() -> void:
	_join(10, "Ana")
	session.start_game("fake")
	session.handle_message(10, {"t": "input", "x": 1.0, "y": 0.0, "a": true})
	session.set_paused(true)
	assert_eq(game.inputs.back()[1], {"x": 0.0, "y": 0.0, "a": false, "b": false})
	var n: int = game.inputs.size()
	session.handle_message(10, {"t": "input", "x": 1.0, "y": 0.0, "a": true})
	assert_eq(game.inputs.size(), n)
	assert_eq(_msgs(10, "pause").back().on, true)
	session.handle_message(10, {"t": "join", "name": "Ana", "token": _msgs(10, "welcome")[0].token})
	assert_eq(_msgs(10, "pause").size(), 2, "quien se reconecta ve la pausa")
	session.set_paused(false)
	assert_eq(_msgs(10, "pause").back().on, false)
	session.handle_message(10, {"t": "input", "x": 1.0, "y": 0.0, "a": true})
	assert_eq(game.inputs.size(), n + 1)

func test_pausar_desde_el_celular_solo_quien_juega_y_en_su_momento() -> void:
	var asked := []
	session.menu_asked.connect(func(w, who): asked.append([w, who]))
	_join(10, "Ana")
	session.handle_message(10, {"t": "pause"})
	assert_eq(asked, [], "en el inicio no hay nada que pausar")
	session.start_game("fake")
	_join(11, "Beto")
	session.handle_message(11, {"t": "pause"})
	assert_eq(asked, [], "quien espera la próxima no pausa")
	session.handle_message(10, {"t": "menu", "do": "leave"})
	assert_eq(asked, [], "sin pausa no hay menú")
	session.handle_message(10, {"t": "pause"})
	session.set_paused(true)
	session.handle_message(10, {"t": "menu", "do": "resume"})
	assert_eq(asked, [["pause", "Ana"], ["resume", "Ana"]])
	session.abort_game()
	assert_false(session.paused)
