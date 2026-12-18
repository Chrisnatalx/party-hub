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
	for id in ["arena", "futbol"]:
		m.session.register_game(id, {"arena": "Arena", "futbol": "Fútbol"}[id], func() -> PartyGame:
			started.append(id)
			var g := FakeGame.new()
			add_child(g)
			return g)
	m.select_game(m.selected_game)

func _free_main() -> void:
	m.http.free()
	m.ws.free()
	m.free()

func _key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	m._unhandled_input(ev)

func test_por_defecto_arena_y_la_ayuda_lo_dice() -> void:
	_make()
	assert_eq(m.selected_game, "arena")
	assert_true(m.lobby.help_text().contains("1 = Arena  2 = Fútbol"), m.lobby.help_text())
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
	var g: PartyGame = m.session._games["futbol"].factory.call()
	assert_eq(g.controller_layout(), "joystick_2buttons")
	g.free()
	_free_main()
