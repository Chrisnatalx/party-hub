## Tests de main.gd sin abrir puertos: teclas 1/2 para elegir el juego, Enter arranca
## el elegido y la ayuda del lobby dice cuál es. main no se agrega al árbol (su _ready
## abriría los puertos 8080/8081); sus piezas sí, como hijas del TestCase.
extends TestCase

const Main := preload("res://main.gd")
const FakeGame := preload("res://tests/fakes/fake_game.gd")

var m: Node
var started := []

func _make() -> void:
	m = Main.new()
	add_child(m.session)
	add_child(m.lobby)
	for id in ["arena", "futbol", "carreras", "bosque", "aventura", "cine"]:
		m.session.register_game(id, {"arena": "Arena", "futbol": "Fútbol", "carreras": "Carreras", "bosque": "Bosque encantado", "aventura": "La magia dormida", "cine": "Bosque de cine"}[id], func() -> PartyGame:
			started.append(id)
			var g := FakeGame.new()
			add_child(g)
			return g)
	m.select_game(m.selected_game)

func _free_main() -> void:
	if m == null:
		return
	m.http.free()
	m.ws.free()
	m.intro.free()
	m.menu.free()
	m._tip.free()
	m.free()
	m = null

## Si un test se corta antes de _free_main, main y sus piezas fuera del árbol no se pierden.
func _exit_tree() -> void:
	_free_main()

func _key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	m._unhandled_input(ev)

func test_por_defecto_arena_y_la_ayuda_lo_dice() -> void:
	_make()
	assert_eq(m.selected_game, "arena")
	assert_true(m.lobby.help_text().contains("1 = Arena  2 = Fútbol  3 = Carreras  4 = Bosque encantado  5 = La magia dormida  6 = Bosque de cine"), m.lobby.help_text())
	assert_true(m.lobby.help_text().ends_with("Enter = empezar (Arena)"), m.lobby.help_text())
	_free_main()

func test_tecla_2_elige_futbol_y_1_vuelve_a_arena() -> void:
	_make()
	_key(KEY_2)
	assert_eq(m.selected_game, "futbol")
	assert_true(m.lobby.help_text().ends_with("Enter = empezar (Fútbol)"), m.lobby.help_text())
	_key(KEY_1)
	assert_eq(m.selected_game, "arena")
	assert_true(m.lobby.help_text().ends_with("Enter = empezar (Arena)"), m.lobby.help_text())
	_free_main()

func test_tecla_3_elige_carreras() -> void:
	_make()
	_key(KEY_3)
	assert_eq(m.selected_game, "carreras")
	assert_true(m.lobby.help_text().ends_with("Enter = empezar (Carreras)"), m.lobby.help_text())
	_free_main()

func test_tecla_4_elige_bosque() -> void:
	_make()
	_key(KEY_4)
	assert_eq(m.selected_game, "bosque")
	assert_true(m.lobby.help_text().ends_with("Enter = empezar (Bosque encantado)"), m.lobby.help_text())
	_free_main()

func test_tecla_5_elige_la_aventura() -> void:
	_make()
	_key(KEY_5)
	assert_eq(m.selected_game, "aventura")
	assert_true(m.lobby.help_text().ends_with("Enter = empezar (La magia dormida)"), m.lobby.help_text())
	_free_main()

func test_tecla_6_elige_el_bosque_de_cine() -> void:
	_make()
	_key(KEY_6)
	assert_eq(m.selected_game, "cine")
	_free_main()

func test_enter_arranca_el_juego_elegido() -> void:
	_make()
	m.session.handle_message(10, {"t": "join", "name": "Ana", "token": ""})
	_key(KEY_2)
	_key(KEY_ENTER)
	assert_eq(started, ["futbol"])
	assert_eq(m.session.state, Session.State.PLAYING)
	m.session.abort_game()
	_free_main()

func test_main_registra_arena_y_futbol() -> void:
	m = Main.new()
	add_child(m.session)
	add_child(m.lobby)
	m.register_games()
	assert_eq(m.session.game_name("arena"), "Arena")
	assert_eq(m.session.game_name("futbol"), "Fútbol")
	assert_eq(m.session.game_name("carreras"), "Carreras")
	assert_eq(m.session.game_name("bosque"), "Bosque encantado")
	assert_eq(m.session.game_name("aventura"), "La magia dormida")
	assert_eq(m.session.game_name("cine"), "Bosque de cine")
	var g: PartyGame = m.session._games["futbol"].factory.call()
	assert_eq(g.controller_layout(), "joystick_2buttons")
	g.free()
	_free_main()

func test_juego_arrancado_desde_el_celular_queda_elegido() -> void:
	m = Main.new()
	add_child(m.session)
	add_child(m.lobby)
	# Como en _ready: main agrega el juego (queda hijo de m, que se libera con él).
	m.session.game_started.connect(m._on_game_started)
	for id in ["arena", "futbol", "carreras"]:
		m.session.register_game(id, {"arena": "Arena", "futbol": "Fútbol", "carreras": "Carreras"}[id], func() -> PartyGame:
			started.append(id)
			return FakeGame.new())
	m.select_game(m.selected_game)
	m.session.handle_message(10, {"t": "join", "name": "Ana", "token": ""})
	m.session.handle_message(10, {"t": "start", "game": "futbol"})
	assert_eq(started, ["futbol"])
	assert_eq(m.selected_game, "futbol", "Enter repite el último juego")
	assert_true(m.lobby.help_text().ends_with("Enter = empezar (Fútbol)"), m.lobby.help_text())
	m.session.abort_game()
	assert_eq(m.session.current_game_id, "")
	_free_main()

func _playing() -> void:
	_make()
	m.session.handle_message(10, {"t": "join", "name": "Ana", "token": ""})
	_key(KEY_2)
	_key(KEY_ENTER)

func test_escape_pausa_en_vez_de_cortar_y_escape_otra_vez_sigue() -> void:
	_playing()
	_key(KEY_ESCAPE)
	assert_true(m.menu.is_open())
	assert_true(m.session.paused)
	assert_eq(m.session.state, Session.State.PLAYING, "la partida sigue ahí")
	m.menu.chosen.connect(m._on_menu)
	_key(KEY_ESCAPE)
	assert_false(m.menu.is_open())
	assert_false(m.session.paused)
	assert_eq(m.session.state, Session.State.PLAYING)
	m.session.abort_game()
	_free_main()

func test_volver_al_inicio_pide_confirmacion() -> void:
	_playing()
	m.menu.chosen.connect(m._on_menu)
	_key(KEY_ESCAPE)
	_key(KEY_DOWN)
	_key(KEY_DOWN)
	_key(KEY_ENTER)
	assert_eq(m.session.state, Session.State.PLAYING, "la primera vez sólo pregunta")
	_key(KEY_ENTER)
	assert_eq(m.session.state, Session.State.LOBBY)
	assert_false(m.menu.is_open())
	_free_main()

func test_escape_en_el_inicio_ofrece_salir() -> void:
	_make()
	var got := []
	m.menu.chosen.connect(func(w): got.append(w))
	_key(KEY_ESCAPE)
	assert_true(m.menu.is_open())
	_key(KEY_2)
	assert_eq(m.selected_game, "arena", "con el menú abierto las otras teclas no hacen nada")
	_key(KEY_DOWN)
	_key(KEY_ENTER)
	assert_eq(got, ["quit"])
	_free_main()
