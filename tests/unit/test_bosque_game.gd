## Tests del juego Bosque encantado: elección de personaje, etapas, desconexiones y final.
extends TestCase

const Bosque := preload("res://games/bosque/bosque.gd")

var sent: Array = []
var results: Array = []

func _game(n: int, begin := true) -> PartyGame:
	sent.clear()
	results.clear()
	var g = Bosque.new()
	g.send = func(id: int, msg: Dictionary) -> void: sent.append([id, msg])
	add_child(g)
	g.finished.connect(func(r): results.append(r))
	g.start(range(n).map(func(i): return {"id": i + 1, "name": "P%d" % (i + 1), "color": "#e5393%d" % i}))
	g.set_physics_process(false)
	if begin:
		var c := {}
		for i in n:
			c[i + 1] = i
		g.begin(c)
	return g

func _step(g, seconds: float) -> void:
	for i in int(round(seconds * 60.0)):
		g._physics_process(1.0 / 60.0)

func _press(g, id: int, x: float, y: float, a := false, b := false) -> void:
	g.on_input(id, {"x": x, "y": y, "a": a, "b": b})
	g.on_input(id, {"x": 0.0, "y": 0.0, "a": false, "b": false})

func test_cada_quien_elige_y_no_se_repite() -> void:
	var g = _game(3, false)
	g.on_controller_ready(1)
	assert_eq(sent[-1][1].a, "Elegir")
	_press(g, 1, 0.0, 0.0, true)
	_press(g, 2, -1.0, 0.0)
	_press(g, 2, 0.0, 0.0, true)  # el de P1: no puede
	assert_false(g.pick._who[2].locked)
	_press(g, 2, 0.0, 1.0)
	_press(g, 2, 0.0, 0.0, true)
	_press(g, 3, 0.0, 0.0, true)
	_step(g, 2.4)
	assert_eq(g.phase, g.Phase.READY)
	assert_eq(g.sim.heroes.map(func(h): return h.kind), [0, 4, 2])
	assert_eq(sent[-1][1], {"t": "team", "color": "#e53932", "name": "Ardilla"})

func test_si_te_ganan_el_personaje_pasas_al_proximo_libre() -> void:
	var g = _game(2, false)
	_press(g, 2, -1.0, 0.0)  # P2 mira el mismo que P1
	_press(g, 1, 0.0, 0.0, true)
	assert_eq(g.pick._who[2].at, 1)
	_press(g, 2, 0.0, 0.0, true)
	assert_true(g.pick._who[2].locked)

func test_quien_no_elige_recibe_uno_libre() -> void:
	var g = _game(8, false)
	for id in range(1, 9):
		_press(g, id, 0.0, 1.0)
	_press(g, 8, 0.0, 0.0, true)
	_step(g, g.pick.TIME + 1.4)
	assert_eq(g.phase, g.Phase.READY)
	var kinds: Array = g.sim.heroes.map(func(h): return h.kind)
	kinds.sort()
	assert_eq(kinds, [0, 1, 2, 3, 4, 5, 6, 7])

func test_arma_el_bosque_en_menos_de_3_segundos() -> void:
	var t0 := Time.get_ticks_msec()
	_game(8)
	assert_true(Time.get_ticks_msec() - t0 < 3000, "%d ms" % (Time.get_ticks_msec() - t0))

func test_quien_se_va_lo_maneja_la_pc_y_vuelve() -> void:
	var g = _game(2)
	_step(g, g.READY_TIME + 0.1)
	g.on_player_disconnected(1)
	assert_true(g._heroes[1].auto)
	g.on_player_reconnected(1)
	assert_false(g._heroes[1].auto)

func test_termina_una_sola_vez_con_los_puestos() -> void:
	var g = _game(3)
	_step(g, g.READY_TIME + 0.2)
	g._heroes[2].score = 50
	for h in g.sim.heroes:
		g.sim.hurt(h, 1000.0)
	_step(g, g.DONE_TIME + 3.0)
	assert_eq(results.size(), 1)
	assert_eq(results[0][0], {"id": 2, "place": 1})
	assert_eq(results[0].size(), 3)

func test_dibuja_todo_sin_errores() -> void:
	var g = _game(8)
	for h in g.sim.heroes:
		h.auto = true
		h.charge = 1.0
	for q in 3:
		g.set_quality(q)
	for i in 60 * 20:
		g._physics_process(1.0 / 60.0)
		if i % 3 == 0:
			g._process(1.0 / 20.0)
	for i in 6:
		g.sim._add_near(BosqueSim.Bug.SNAIL)
	g.sim._start_boss()
	for i in 60 * 12:
		g._physics_process(1.0 / 60.0)
		g._process(1.0 / 60.0)
	g.sim.hurt(g.sim.heroes[0], 1000.0)
	g._process(0.1)
	if g.sim.boss_index() >= 0:
		g.sim.hit(g.sim.boss_index(), 1e7, g.sim.heroes[1], Vector2.ZERO)
	_step(g, 2.0)
	g._process(0.1)
	assert_true(g.hud.final.size() == 8)
