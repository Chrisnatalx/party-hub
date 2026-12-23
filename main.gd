## Punto de entrada: conecta red (HTTP + WebSocket), Session, lobby y juegos.
## Teclas: 1 = Arena · 2 = Fútbol · 3 = Carreras · Enter = empezar el elegido · Esc = pausa / salir · Tab = otra IP · F11 / Alt+Enter = pantalla completa.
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
var menu := PauseMenu.new()
var _tip := Label.new()  # recuerda la tecla al empezar cada juego
var selected_game := "arena"
var _ips: Array = []
var _ip_index := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # en pausa siguen vivos la red y el menú; el juego no
	var over := CanvasLayer.new()  # encima del HUD de cualquier juego
	over.layer = 120
	add_child(over)
	_tip.text = "Esc = pausa"
	_tip.add_theme_font_size_override("font_size", 26)
	_tip.add_theme_constant_override("outline_size", 8)
	_tip.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.09, 0.85))
	_tip.position = Vector2(28, 1032)
	_tip.modulate.a = 0.0
	over.add_child(_tip)
	over.add_child(menu)
	menu.chosen.connect(_on_menu)
	session.menu_asked.connect(_on_phone_menu)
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
	game.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(game)
	if is_inside_tree():
		var tw := _tip.create_tween()
		tw.tween_property(_tip, "modulate:a", 0.8, 0.5)
		tw.tween_interval(6.0)
		tw.tween_property(_tip, "modulate:a", 0.0, 1.0)

func _on_game_finished(_results: Array) -> void:
	_freeze(false)
	menu.close()
	for child in get_children():
		if child is PartyGame:
			child.queue_free()
	lobby.visible = true

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if menu.key(event.keycode):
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
			open_menu()
		KEY_TAB:
			_ip_index = (_ip_index + 1) % _ips.size()
			_update_url()
		KEY_F11:
			_toggle_fullscreen()

## Escape: durante un juego lo pausa; en el inicio pregunta si salir.
func open_menu(who := "") -> void:
	var playing := session.state == Session.State.PLAYING
	session.set_paused(true)
	_freeze(playing)
	menu.open(playing, session.game_name(session.current_game_id), who)

func _on_phone_menu(what: String, who: String) -> void:
	if what == "pause":
		open_menu(who)
	else:
		_on_menu(what)

func _on_menu(what: String) -> void:
	menu.close()
	_freeze(false)
	match what:
		"resume":
			session.set_paused(false)
		"restart":
			var id := session.current_game_id
			session.abort_game()
			await get_tree().process_frame  # que el juego viejo termine de irse antes de armar el nuevo
			await get_tree().process_frame
			session.start_game(id)
		"leave":
			session.abort_game()
		"quit":
			get_tree().quit()

func _freeze(on: bool) -> void:
	if is_inside_tree():  # en las pruebas main no está en el árbol
		get_tree().paused = on

func _toggle_fullscreen() -> void:
	var fs := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if fs else DisplayServer.WINDOW_MODE_FULLSCREEN)
