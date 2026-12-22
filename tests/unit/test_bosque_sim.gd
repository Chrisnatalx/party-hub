## Tests de las reglas de Bosque encantado (sin dibujo).
extends TestCase

func _sim(kinds: Array, auto := false) -> BosqueSim:
	var s := BosqueSim.new(7)
	for i in kinds.size():
		s.add_hero(i + 1, "P%d" % (i + 1), kinds[i], Color.RED, auto)
	s.begin()
	return s

func _run(s: BosqueSim, seconds: float, calm := true) -> void:
	for i in int(seconds * 60.0):
		s.tick(1.0 / 60.0)
		if calm:  # sin bichos nuevos ni puntos sueltos que ensucien la prueba
			s._budget = -1.0

func test_arrancan_juntos_en_el_medio_de_la_luz() -> void:
	var s := _sim([0, 1, 2, 3, 4, 5, 6, 7])
	for h in s.heroes:
		assert_true(h.p.distance_to(s.light) < 3.0)
	for i in s.route.size() - 1:
		assert_true(s.route[i].distance_to(s.route[i + 1]) < 1.2, "la ruta no pega saltos")

func test_la_luz_avanza_frena_en_las_oleadas_y_llega_al_jefe() -> void:
	var s := _sim([0])
	s.heroes[0].safe = 1e9
	var stops := 0
	for i in 60 * 400:
		s.tick(1.0 / 60.0)
		s._budget = -1.0
		s.heroes[0].p = s.light
		stops += s.events.filter(func(e): return e[0] == "wave").size()
		s.events.clear()
		if s.boss_on:
			break
	assert_eq(stops, 3)
	assert_true(s.boss_on)
	assert_true(s.time > 240.0 and s.time < 340.0, "%.0f s" % s.time)

func test_afuera_de_la_luz_se_pierde_vida() -> void:
	var s := _sim([0, 1])
	s.heroes[0].p = s.light + Vector2(BosqueSim.LIGHT_R + 2.0, 0)
	_run(s, 1.0)
	assert_true(s.heroes[0].hp < 92.0)
	assert_eq(s.heroes[1].hp, BosqueSim.HERO_HP)

func test_se_mueve_para_donde_va_el_joystick_y_a_esquiva() -> void:
	var s := _sim([0])
	s.heroes[0].input = {"x": 1.0, "y": 0.0, "a": false, "b": false}
	_run(s, 0.5)
	var x: float = s.heroes[0].p.x
	assert_true(x > 2.0)
	s.heroes[0].input.a = true
	_run(s, 0.2)
	assert_true(s.heroes[0].p.x - x > 3.0, "el esquive es rápido")
	assert_true(s.heroes[0].safe > 0.0, "y no recibe golpes")

func test_un_amigo_al_lado_levanta_al_caido() -> void:
	var s := _sim([0, 1, 2])
	s.hurt(s.heroes[0], 1000.0)
	assert_true(s.heroes[0].down)
	s.heroes[1].p = s.light + Vector2(9, 0)
	s.heroes[2].p = s.light + Vector2(9, 0)
	_run(s, 3.0)
	assert_true(s.heroes[0].down, "solo no se levanta")
	for i in 200:
		s.heroes[1].p = s.heroes[0].p
		_run(s, 1.0 / 60.0)
	assert_false(s.heroes[0].down)
	assert_eq(s.heroes[1].saves, 1)

func test_pierden_si_caen_todos() -> void:
	var s := _sim([0, 1, 2])
	for h in s.heroes:
		s.hurt(h, 1000.0)
	_run(s, 0.1)
	assert_eq(s.state, BosqueSim.State.LOST)

func test_con_una_persona_se_levanta_sola_dos_veces() -> void:
	var s := _sim([0])
	for i in 2:
		s.heroes[0].safe = 0.0
		s.hurt(s.heroes[0], 1000.0)
		_run(s, 3.0)
		assert_eq(s.state, BosqueSim.State.PLAY)
		assert_false(s.heroes[0].down)
	s.heroes[0].safe = 0.0
	s.hurt(s.heroes[0], 1000.0)
	_run(s, 0.1)
	assert_eq(s.state, BosqueSim.State.LOST)

func test_las_ocho_armas_matan_y_los_especiales_andan() -> void:
	for k in 8:
		for special in [false, true]:
			var s := _sim([k])
			s.heroes[0].safe = 1e9
			for i in 12:
				s.add_bug(BosqueSim.Bug.BEETLE, s.light + Vector2.from_angle(i * 0.5) * 2.5)
			if special:
				s.heroes[0].charge = 1.0
				s.heroes[0].input.b = true
			_run(s, 6.0)
			assert_true(s.heroes[0].kills >= 8, "%s especial=%s mató %d" % [BosqueSim.KINDS[k].id, special, s.heroes[0].kills])
			assert_true(s.heroes[0].dealt > 0.0)

func test_el_jefe_ataca_y_vencerlo_gana() -> void:
	var s := _sim([1, 2])
	for h in s.heroes:
		h.safe = 1e9
	s._start_boss()
	var seen := {}
	for i in 60 * 14:
		s.tick(1.0 / 60.0)
		seen[s.boss_mode] = true
		for h in s.heroes:
			h.dealt = 0.0
		s.hp[s.boss_index()] = s.boss_max
	assert_eq(seen.size(), 4, str(seen.keys()))
	s.hit(s.boss_index(), 1e7, s.heroes[0], Vector2.ZERO)
	s.tick(1.0 / 60.0)
	assert_eq(s.state, BosqueSim.State.WON)
	assert_eq(s.results()[0].id, 1)

func test_nunca_pasa_del_tope_y_aguanta_el_maximo() -> void:
	var s := _sim([0, 1, 2, 3, 4, 5, 6, 7], true)
	for i in 900:
		s._add_near(i % 4)
	assert_eq(s.n, BosqueSim.MAX_BUGS)
	var t0 := Time.get_ticks_usec()
	for i in 60:
		for h in s.heroes:
			h.safe = 1.0
		s.tick(1.0 / 60.0)
	var ms := (Time.get_ticks_usec() - t0) / 60000.0
	assert_true(ms < 9.0, "%.1f ms por tick con el mapa lleno" % ms)

func test_partidas_enteras_con_piloto_automatico_terminan() -> void:
	for m in [1, 4, 8]:
		var s := _sim(range(m), true)
		while s.state == BosqueSim.State.PLAY and s.time < 600.0:
			s.tick(1.0 / 60.0)
			s.events.clear()
		assert_true(s.state != BosqueSim.State.PLAY, "%d personas: terminó en %.0f s" % [m, s.time])
		assert_eq(s.results().size(), m)
