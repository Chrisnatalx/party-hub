## Tests de la carrera completa: grilla, pantallas, etapas, llegada y turnos.
extends TestCase

const Carreras := preload("res://games/carreras/carreras.gd")

var sent := []

func _game(n: int) -> PartyGame:
	Carreras._sat_out = []
	return _again(n)

func _again(n: int) -> PartyGame:
	var g: PartyGame = Carreras.new()
	add_child(g)
	g.send = func(id: int, msg: Dictionary) -> void: sent.append([id, msg])
	g.start(range(1, n + 1).map(func(i): return {"id": i, "name": "J%d" % i, "color": "#e53935"}))
	g.set_physics_process(false)  # los tests avanzan el tiempo a mano
	return g

func _step(g, seconds: float) -> void:
	for i in int(seconds * 60.0):
		g._physics_process(1.0 / 60.0)

func test_siempre_hay_6_karts_y_una_pantalla_por_persona() -> void:
	for n in [1, 2, 3, 4]:
		var g = _game(n)
		assert_eq(g.karts.size(), 6)
		assert_eq(g.views.size(), n)
		assert_eq(g.karts.filter(func(k): return k.id >= 0).size(), n)
		g.free()

func test_arranca_en_menos_de_3_segundos() -> void:
	var t0 := Time.get_ticks_msec()
	_game(4)
	assert_true(Time.get_ticks_msec() - t0 < 2500, "tardó %d ms" % (Time.get_ticks_msec() - t0))

func test_nadie_se_mueve_hasta_la_largada() -> void:
	var g = _game(2)
	var p: Vector3 = g.karts[0].sim.p
	_step(g, g.INTRO_TIME + 0.1)
	assert_eq(g.phase, g.Phase.COUNTDOWN)
	_step(g, g.COUNT_TIME - 0.5)
	assert_eq(g.karts[0].sim.p, p)
	_step(g, 2.0)
	assert_eq(g.phase, g.Phase.RACE)
	assert_true(g.karts[0].sim.p.distance_to(p) > 2.0)

func test_con_mas_de_4_corren_primero_los_que_miraron() -> void:
	var g = _game(6)
	g.on_controller_ready(1)
	g.on_controller_ready(6)
	assert_eq(sent.filter(func(s): return s[0] == 1 and s[1].t == "labels")[0][1].a, "Derrape")
	assert_eq(sent.filter(func(s): return s[0] == 6 and s[1].t == "labels")[0][1].a, "Corrés")
	g.free()
	g = _again(6)
	var ids: Array = g.karts.filter(func(k): return k.id >= 0).map(func(k): return k.id)
	assert_true(5 in ids and 6 in ids, str(ids))

func test_la_carrera_termina_y_da_puestos_una_sola_vez() -> void:
	var g = _game(2)
	var out := []
	g.finished.connect(func(r): out.append(r))
	# La IA maneja los dos karts humanos: la carrera se corre entera.
	g.karts[0].auto = true
	g.karts[1].auto = true
	_step(g, 200.0)
	assert_eq(out.size(), 1)
	if out.size() == 1:
		assert_eq(out[0].map(func(r): return r.place), [1, 2])

func test_quien_se_va_sigue_en_carrera_manejado_por_la_pc_y_vuelve() -> void:
	var g = _game(1)
	g.on_player_disconnected(1)
	assert_true(g.karts[0].auto)
	g.on_player_reconnected(1)
	assert_false(g.karts[0].auto)

func test_las_tres_calidades_se_aplican_sin_errores() -> void:
	var g = _game(4)
	for q in [0, 1, 2]:
		g._set_quality(q)
		assert_eq(g.views[0].viewport.msaa_3d, [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][q])

func test_dibuja_todas_las_etapas_sin_errores() -> void:
	var g = _game(3)
	for i in 3:
		await get_tree().process_frame
	_step(g, g.INTRO_TIME + 0.1)
	await get_tree().process_frame
	_step(g, g.COUNT_TIME + 0.2)
	await get_tree().process_frame
	assert_eq(g._message(g.karts[0]), "¡YA!")
	_step(g, 3.0)
	await get_tree().process_frame
	assert_true(g.views[2].visible)
