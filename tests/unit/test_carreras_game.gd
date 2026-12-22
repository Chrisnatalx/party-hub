## Tests de la carrera completa: grilla, pantallas, etapas, llegada y turnos.
extends TestCase

const Carreras := preload("res://games/carreras/carreras.gd")

var sent := []

func _game(n: int, begin := "village") -> PartyGame:
	Carreras._sat_out = []
	return _again(n, begin)

func _again(n: int, begin := "village") -> PartyGame:
	var g: PartyGame = Carreras.new()
	add_child(g)
	g.send = func(id: int, msg: Dictionary) -> void: sent.append([id, msg])
	g.start(range(1, n + 1).map(func(i): return {"id": i, "name": "J%d" % i, "color": "#e53935"}))
	g.set_physics_process(false)  # los tests avanzan el tiempo a mano
	if begin != "":
		g.begin_race(begin)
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
	assert_eq(sent.filter(func(s): return s[0] == 1 and s[1].t == "labels")[-1][1].a, "Derrape")
	assert_eq(sent.filter(func(s): return s[0] == 6 and s[1].t == "labels")[-1][1].a, "Corrés")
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
	_step(g, 260.0)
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

func _tap(g, id: int, x: float, y: float, a := false) -> void:
	g.on_input(id, {"x": x, "y": y, "a": false, "b": false})
	g.on_input(id, {"x": 0.0, "y": 0.0, "a": a, "b": false})

func test_gana_la_pista_mas_votada_y_arranca() -> void:
	var g = _game(3, "")
	assert_eq(g.phase, g.Phase.VOTE)
	g.on_controller_ready(1)
	assert_eq(sent[-1][1].a, "Votar")
	_tap(g, 1, 1.0, 0.0)
	_tap(g, 1, 1.0, 0.0, true)
	_tap(g, 2, -1.0, 0.0)
	_tap(g, 2, 0.0, -1.0)
	_tap(g, 2, 1.0, 0.0, true)  # la última, arriba, y una a la derecha
	assert_eq(g.vote.votes(), [0, 0, 2, 0, 0])
	_step(g, 2.0)
	assert_eq(g.phase, g.Phase.VOTE, "falta una persona")
	_tap(g, 3, 0.0, 0.0, true)
	_step(g, g.vote.REVEAL + 0.3)
	assert_eq(g.phase, g.Phase.INTRO)
	assert_eq(g.world.title, "PARTY HUB  ·  COPA DEL GLACIAR")
	assert_eq(sent[-1][1].t, "team", "al arrancar cambia los botones y manda el color")

func test_sin_votos_se_sortea_al_acabar_el_tiempo() -> void:
	var g = _game(2, "")
	_step(g, g.vote.TIME + 0.1)
	assert_true(g.vote.winner in RaceTracks.IDS)
	_step(g, g.vote.REVEAL + 0.1)
	assert_eq(g.phase, g.Phase.INTRO)

func test_votar_se_puede_cambiar_y_quien_se_va_no_traba() -> void:
	var g = _game(2, "")
	_tap(g, 1, 0.0, 0.0, true)
	g.on_input(1, {"x": 0.0, "y": 0.0, "a": false, "b": true})
	assert_eq(g.vote.votes().max(), 0)
	_tap(g, 1, 0.0, 0.0, true)
	g.on_player_disconnected(2)
	_step(g, g.vote.REVEAL + 1.3)
	assert_eq(g.phase, g.Phase.INTRO)
	assert_true(g.karts[1].auto, "el kart de quien se fue lo maneja la PC")

func test_todas_las_pistas_se_corren_enteras() -> void:
	for id in RaceTracks.IDS:
		var t0 := Time.get_ticks_msec()
		var g = _game(1, id)
		assert_true(Time.get_ticks_msec() - t0 < 2500, "%s tardó %d ms" % [id, Time.get_ticks_msec() - t0])
		g.karts[0].auto = true
		_step(g, g.INTRO_TIME + g.COUNT_TIME + 60.0)
		for k in g.karts:
			assert_true(k.sim.progress > g.track.length, "%s: %s avanzó %.0f de %.0f" % [id, k.name, k.sim.progress, g.track.length])
		g.free()

func test_avisa_la_ultima_vuelta() -> void:
	var g = _game(1)
	_step(g, g.INTRO_TIME + g.COUNT_TIME + 2.0)
	g.karts[0].sim.progress = g.track.length * (g.LAPS - 1) + 5.0
	assert_eq(g._message(g.karts[0]), "¡ÚLTIMA VUELTA!")
	assert_eq(g.LAPS, 5)
