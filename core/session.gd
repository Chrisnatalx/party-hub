## Cerebro de la sala: jugadores, lobby y partida actual.
## No sabe nada de red: recibe mensajes ya validados (handle_message) y
## responde por `send_peer`. Por eso se testea sin sockets.
class_name Session
extends Node

signal lobby_changed
signal game_started(game: PartyGame)  # main lo agrega al árbol
signal game_finished(results: Array)  # main lo libera
signal menu_asked(what: String, player_name: String)  # "pause", "resume", "restart" o "leave", desde un celular

enum State { LOBBY, PLAYING }

var registry := PlayerRegistry.new()
var state := State.LOBBY
var current_game: PartyGame = null
var current_game_id := ""  # id registrado del juego en curso ("" en el lobby)
var paused := false  # con la partida en pausa los celulares no manejan nada
var send_peer: Callable = Callable()  # (peer_id: int, msg: Dictionary) -> void
var _games := {}  # id -> {name: String, factory: Callable}
var _game_order: Array = []

func register_game(id: String, display_name: String, factory: Callable) -> void:
	_games[id] = {"name": display_name, "factory": factory}
	_game_order.append(id)

## Nombre visible de un juego registrado ("" si no existe).
func game_name(id: String) -> String:
	return _games[id].name if _games.has(id) else ""

func handle_message(peer_id: int, msg: Dictionary) -> void:
	match msg.t:
		"join":
			_on_join(peer_id, msg)
		"start":
			var p := registry.get_by_peer(peer_id)
			if not p.is_empty() and p.id == registry.host_id():
				start_game(msg.game)
		"input":
			var p := registry.get_by_peer(peer_id)
			if state == State.PLAYING and not paused and not p.is_empty() and p.in_match:
				current_game.on_input(p.id, {"x": msg.x, "y": msg.y, "a": msg.a, "b": msg.get("b", false)})
		"pause", "menu":
			var p := registry.get_by_peer(peer_id)
			if state == State.PLAYING and not p.is_empty() and p.in_match and paused == (msg.t == "menu"):
				menu_asked.emit(msg.get("do", "pause"), p.name)
		"ping":
			_send(peer_id, {"t": "pong"})

func handle_disconnect(peer_id: int) -> void:
	var id := registry.disconnect_peer(peer_id)
	if id == -1:
		return
	if state == State.PLAYING and registry.get_player(id).in_match:
		current_game.on_player_disconnected(id)
	_broadcast_lobby()
	lobby_changed.emit()

func start_game(game_id: String) -> bool:
	if state != State.LOBBY or not _games.has(game_id):
		return false
	var match_players := []
	for p in registry.all():
		p.in_match = p.connected
		if p.connected:
			match_players.append({"id": p.id, "name": p.name, "color": p.color})
	if match_players.is_empty():
		return false
	var game: PartyGame = _games[game_id].factory.call()
	game.send = send_to_player
	game.finished.connect(_on_game_finished)
	current_game = game
	current_game_id = game_id
	state = State.PLAYING
	game_started.emit(game)
	game.start(match_players)
	if state != State.PLAYING:
		return false  # el juego terminó dentro de start()
	var layout := game.controller_layout()
	for p in registry.all():
		if p.in_match:
			_send(p.peer_id, {"t": "layout", "name": layout, "game": game_id})
			game.on_controller_ready(p.id)
			if state != State.PLAYING:
				return false  # el juego terminó dentro de on_controller_ready()
	return state == State.PLAYING

## Congela o reanuda los mandos. Al pausar suelta todo: nadie sale corriendo solo al volver.
func set_paused(on: bool) -> void:
	if state != State.PLAYING or paused == on:
		return
	paused = on
	for p in registry.all():
		if p.in_match:
			if on:
				current_game.on_input(p.id, {"x": 0.0, "y": 0.0, "a": false, "b": false})
			send_to_player(p.id, {"t": "pause", "on": on})

func abort_game() -> void:
	if state == State.PLAYING:
		_end_game([])

func send_to_player(player_id: int, msg: Dictionary) -> void:
	var p := registry.get_player(player_id)
	if not p.is_empty() and p.connected:
		_send(p.peer_id, msg)

func _on_join(peer_id: int, msg: Dictionary) -> void:
	# ¿Ese jugador ya figuraba conectado? (mismo socket que repite join, o socket viejo sin cerrar)
	var was_connected := not registry.get_by_peer(peer_id).is_empty()
	if not was_connected and not msg.token.is_empty():
		for q in registry.all():
			if q.token == msg.token:
				was_connected = q.connected
	var r := registry.join(peer_id, msg.name, msg.token)
	if r.status == "full":
		_send(peer_id, {"t": "full"})
		return
	var p: Dictionary = r.player
	_send(peer_id, {"t": "welcome", "id": p.id, "token": p.token, "color": p.color, "name": p.name})
	if state == State.PLAYING:
		if p.in_match:
			_send(peer_id, {"t": "layout", "name": current_game.controller_layout(), "game": current_game_id})
			# Orden: on_player_reconnected (solo si de verdad se reconecta) y luego on_controller_ready.
			if not was_connected:
				current_game.on_player_reconnected(p.id)
			if state == State.PLAYING:  # el juego pudo terminar dentro de on_player_reconnected()
				current_game.on_controller_ready(p.id)
				if paused:
					_send(peer_id, {"t": "pause", "on": true})
		else:
			_send(peer_id, {"t": "wait_next"})
	_broadcast_lobby()
	lobby_changed.emit()

func _on_game_finished(results: Array) -> void:
	var valid := []
	for r in results:
		if not r is Dictionary:
			continue
		var p := registry.get_player(int(r.get("id", -1)))
		if not p.is_empty() and p.in_match:
			valid.append({"id": p.id, "place": int(r.get("place", 0))})
	for r in valid:
		var msg := {"t": "result", "place": r.place, "of": valid.size()}
		if current_game != null and current_game.team_game:
			msg.team = true
		send_to_player(r.id, msg)
	_end_game(results)

func _end_game(results: Array) -> void:
	var game := current_game
	if game.finished.is_connected(_on_game_finished):
		game.finished.disconnect(_on_game_finished)
	current_game = null
	current_game_id = ""
	paused = false
	state = State.LOBBY
	for p in registry.all():
		p.in_match = false
	registry.prune_disconnected()
	game_finished.emit(results)
	_broadcast_lobby()
	lobby_changed.emit()

func _broadcast_lobby() -> void:
	if state != State.LOBBY:
		return
	var host := registry.host_id()
	var games := []
	for id in _game_order:
		games.append({"id": id, "name": _games[id].name})
	var players := []
	for p in registry.all():
		players.append({"id": p.id, "name": p.name, "color": p.color, "connected": p.connected})
	for p in registry.all():
		if p.connected:
			_send(p.peer_id, {"t": "lobby", "host": p.id == host, "games": games, "players": players})

func _send(peer_id: int, msg: Dictionary) -> void:
	if send_peer.is_valid():
		send_peer.call(peer_id, msg)
