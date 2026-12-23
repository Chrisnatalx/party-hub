## Punto de entrada: conecta red (HTTP + WebSocket), Session, lobby y juegos.
## Teclas: 1 = Arena · 2 = Fútbol · 3 = Carreras · Enter = empezar el elegido · Esc = cortar partida · Tab = otra IP · F11 / Alt+Enter = pantalla completa.
extends Node

const HTTP_PORT := 8080
const WS_PORT := 8081
const ArenaGame := preload("res://games/arena/arena.gd")
const FutbolGame := preload("res://games/futbol/futbol.gd")
const CarrerasGame := preload("res://games/carreras/carreras.gd")
const BosqueGame := preload("res://games/bosque/bosque.gd")
const AventuraGame := preload("res://games/aventura/aventura.gd")
const CineGame := preload("res://games/cine/cine.gd")
## Juego que arranca Enter: el último elegido con las teclas 1 a 6 o arrancado desde el celular.
const GAME_KEYS := {KEY_1: "arena", KEY_KP_1: "arena", KEY_2: "futbol", KEY_KP_2: "futbol", KEY_3: "carreras", KEY_KP_3: "carreras",
	KEY_4: "bosque", KEY_KP_4: "bosque", KEY_5: "aventura", KEY_KP_5: "aventura", KEY_6: "cine", KEY_KP_6: "cine"}

var http := HttpServer.new()
var ws := WsServer.new()
var session := Session.new()
var lobby := LobbyView.new()
var intro := Intro.new()
var selected_game := "arena"
var _ips: Array = []
var _ip_index := 0

func _ready() -> void:
	add_child(http)
	add_child(ws)
	add_child(session)
	var ui := CanvasLayer.new()
	add_child(ui)
	ui.add_child(lobby)
	ui.add_child(intro)
	session.game_started.connect(func(_g): if is_instance_valid(intro): intro.queue_free())

	session.send_peer = ws.send
	ws.message_received.connect(session.handle_message)
	ws.peer_disconnected.connect(session.handle_disconnect)
	session.lobby_changed.connect(_refresh_lobby)
	session.game_started.connect(_on_game_started)
	session.game_finished.connect(_on_game_finished)
	register_games()
	select_game(selected_game)

	var errors := []
	if http.listen(HTTP_PORT) != OK:
		errors.append("No pude abrir el puerto %d. ¿Hay otro programa usándolo?" % HTTP_PORT)
	if ws.listen(WS_PORT) != OK:
		errors.append("No pude abrir el puerto %d. ¿Hay otro programa usándolo?" % WS_PORT)
	lobby.show_error("\n".join(errors))

	_ips = NetInfo.candidates(IP.get_local_addresses())
	_update_url()
	_refresh_lobby()
	if errors.is_empty():
		print("Party Hub listo en ", NetInfo.controller_url(_ips[0], HTTP_PORT))
	else:
		printerr("Party Hub NO arrancó bien: ", " | ".join(errors))

func register_games() -> void:
	session.register_game("arena", "Arena", func() -> PartyGame: return ArenaGame.new())
	session.register_game("futbol", "Fútbol", func() -> PartyGame: return FutbolGame.new())
	session.register_game("carreras", "Carreras", func() -> PartyGame: return CarrerasGame.new())
	session.register_game("bosque", "Bosque encantado", func() -> PartyGame: return BosqueGame.new())
	session.register_game("aventura", "La magia dormida", func() -> PartyGame: return AventuraGame.new())
	session.register_game("cine", "Bosque de cine", func() -> PartyGame: return CineGame.new())

## Elige el juego que arranca Enter y actualiza la ayuda del lobby.
func select_game(id: String) -> void:
	selected_game = id
	lobby.set_selected_game(session.game_name(id))

func _update_url() -> void:
	lobby.set_url(NetInfo.controller_url(_ips[_ip_index], HTTP_PORT), _ips.size() > 1)

func _refresh_lobby() -> void:
	lobby.set_players(session.registry.all(), session.registry.host_id())

func _on_game_started(game: PartyGame) -> void:
	# También si lo eligió el anfitrión desde el celular: Enter repite el último juego.
	select_game(session.current_game_id)
	lobby.visible = false
	add_child(game)

func _on_game_finished(_results: Array) -> void:
	for child in get_children():
		if child is PartyGame:
			child.queue_free()
	lobby.visible = true

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.keycode:
		KEY_ENTER, KEY_KP_ENTER:
			if event.alt_pressed:
				_toggle_fullscreen()
			elif session.state == Session.State.LOBBY:
				session.start_game(selected_game)
		KEY_1, KEY_KP_1, KEY_2, KEY_KP_2, KEY_3, KEY_KP_3, KEY_4, KEY_KP_4, KEY_5, KEY_KP_5, KEY_6, KEY_KP_6:
			select_game(GAME_KEYS[event.keycode])
		KEY_ESCAPE:
			session.abort_game()
		KEY_TAB:
			_ip_index = (_ip_index + 1) % _ips.size()
			_update_url()
		KEY_F11:
			_toggle_fullscreen()

func _toggle_fullscreen() -> void:
	var fs := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if fs else DisplayServer.WINDOW_MODE_FULLSCREEN)
