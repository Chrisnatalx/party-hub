## Tests de las reglas de la aventura: moverse, nadar, misiones, vuelo, guardián y burbujas.
extends TestCase

const DT := 1.0 / 60.0
const S := AdventureSim.Step

func _sim(n: int, step := 0, auto := false) -> AdventureSim:
	var s := AdventureSim.new()
	s.rng.seed = 7
	for i in n:
		s.add_hero(i + 1, "P%d" % (i + 1), i, Color.RED, auto)
	s.begin(step)
	s.events.clear()
	return s

func _run(s: AdventureSim, secs: float) -> void:
	for i in int(round(secs / DT)):
		s.tick(DT)

func _put(h: AdventureSim.Hero, p: Vector2, lift := 0.0) -> void:
	h.p = Vector3(p.x, ValleyMap.floor_at(p.x, p.y, 90.0)[0] + lift, p.y)
	h.v = Vector3.ZERO

func _hold(h: AdventureSim.Hero, x: float, y: float, a := false, b := false) -> void:
	h.input = {"x": x, "y": y, "a": a, "b": b}

func test_camina_salta_y_planea() -> void:
	var s := _sim(1)
	var h: AdventureSim.Hero = s.heroes[0]
	_run(s, 0.2)
	_hold(h, 1, 0)
	_run(s, 1.0)
	assert_true(h.p.x > 5.0, str(h.p))
	_hold(h, 0, 0, true)
	_run(s, 0.3)
	assert_true(not h.ground and h.p.y > ValleyMap.height(h.p.x, h.p.z) + 1.0, "saltó")
	_run(s, 0.35)
	assert_true(h.glide and h.v.y >= -2.61, "manteniendo A planea: %f" % h.v.y)
	_hold(h, 0, 0)
	_run(s, 1.0)
	assert_true(h.ground)

func test_el_hongo_alcanza_para_subir_a_las_piedras_altas() -> void:
	for f in ValleyMap.FRUITS + [ValleyMap.LIGHTS[2], ValleyMap.LIGHTS[7], ValleyMap.LANTERNS[2]]:
		var found := false
		for q in ValleyMap.solids():
			found = found or (q[3] == "bounce" and q[0].distance_to(f) < 7.5)
		assert_true(found, "sin hongo cerca de %s" % f)
	var top := AdventureSim.BOUNCE * AdventureSim.BOUNCE / (2.0 * AdventureSim.GRAVITY)
	assert_true(top > 4.2, "rebote de %.1f m" % top)

func test_las_espinas_frenan_hasta_terminar_la_mision() -> void:
	var s := _sim(1)
	var h: AdventureSim.Hero = s.heroes[0]
	_put(h, Vector2(80, 0))
	_hold(h, 1, 0)
	_run(s, 2.0)
	assert_true(h.p.x < ValleyMap.GATES[0], str(h.p))
	for i in ValleyMap.LIGHTS.size():
		s.got[i] = true
	_run(s, 2.0)
	assert_eq(s.step, S.LANTERNS)
	assert_true(h.p.x > ValleyMap.GATES[0] + 2.0, str(h.p))

func test_juntar_luciernagas_cuenta_para_todos() -> void:
	var s := _sim(2)
	_put(s.heroes[0], ValleyMap.LIGHTS[3])
	_put(s.heroes[1], ValleyMap.LIGHTS[5])
	_run(s, 0.1)
	assert_eq(s.done_count(), 2)
	assert_eq(s.heroes[0].helped, 1)

func test_faroles_se_prenden_con_fuego_de_la_fogata() -> void:
	var s := _sim(1, S.LANTERNS)
	var h: AdventureSim.Hero = s.heroes[0]
	s.shadows.clear()
	_put(h, ValleyMap.LANTERNS[0] + Vector2(1.5, 0))
	_run(s, 0.1)
	assert_eq(s.done_count(), 0, "sin fuego no se prende")
	_put(h, ValleyMap.FIRE)
	_run(s, 0.1)
	assert_eq(h.carry, "flame")
	_put(h, ValleyMap.LANTERNS[0] + Vector2(1.5, 0))
	_run(s, 0.1)
	assert_eq(s.done_count(), 1)
	assert_eq(h.carry, "")

func test_la_magia_disuelve_sombras_y_las_sombras_lastiman() -> void:
	var s := _sim(1, S.LANTERNS)
	var h: AdventureSim.Hero = s.heroes[0]
	var sh: AdventureSim.Shadow = s.shadows[4]
	_put(h, sh.p + Vector2(4, 0))
	h.face = Vector2(-1, 0)
	_hold(h, 0, 0, false, true)
	_run(s, 0.5)
	assert_true(sh.away > 0.0, "disuelta")
	var other: AdventureSim.Shadow = s.shadows[1]
	_put(h, other.p)
	_hold(h, 0, 0)
	_run(s, 0.1)
	assert_eq(h.hearts, AdventureSim.HEARTS - 1)

func test_la_cancion_se_repite_en_orden() -> void:
	var s := _sim(1, S.SONG)
	var h: AdventureSim.Hero = s.heroes[0]
	_run(s, 7.6 + 0.9 * s.song.size())
	assert_eq(s.song_at, -1, "le toca a la gente")
	_put(h, ValleyMap.PADS[(s.song[0] + 1) % 5], 1.0)
	_run(s, 0.6)
	assert_eq(s.song_at, 0, "se equivocó: la canción suena de nuevo")
	_run(s, 1.9 + 0.9 * s.song.size())
	for note in s.song.duplicate():
		_put(h, ValleyMap.PADS[note], 1.0)
		h.ground = false
		_run(s, 0.6)
	assert_eq(s.song_round, 1)
	assert_eq(s.song.size(), 4, "la próxima es más larga")

func test_nada_bucea_y_sin_aire_vuelve_en_burbuja() -> void:
	var s := _sim(1, S.PEARLS)
	var h: AdventureSim.Hero = s.heroes[0]
	h.p = Vector3(ValleyMap.LAKE.x, -0.5, ValleyMap.LAKE.y)
	s._group()
	_run(s, 1.0)
	assert_true(h.swim and not h.under, "flota")
	_hold(h, 0, 0, false, true)
	_run(s, 2.0)
	assert_true(h.under and h.p.y < -4.0, str(h.p))
	_hold(h, 0, 0, true)
	_run(s, 2.0)
	assert_true(not h.under, "A lo sube")
	_hold(h, 0, 0, false, true)
	_run(s, AdventureSim.AIR + 0.5)
	assert_true(h.bubble > 0.0)
	_hold(h, 0, 0)
	_run(s, AdventureSim.BUBBLE + 0.2)
	assert_true(h.bubble <= 0.0 and h.hearts == AdventureSim.HEARTS and h.air > 14.0)

func test_las_perlas_estan_bajo_el_agua() -> void:
	for q in ValleyMap.PEARLS:
		assert_true(ValleyMap.height(q.x, q.y) < -1.5, "%s a %.1f" % [q, ValleyMap.height(q.x, q.y)])

func test_la_tortuga_espera_a_todos_pero_no_para_siempre() -> void:
	var s := _sim(2, S.TURTLE)
	s.heroes[0].p = Vector3(s.turtle.x, 2.5, s.turtle.y)
	_run(s, 5.0)
	assert_false(s.turtle_go)
	_run(s, 11.0)
	assert_true(s.turtle_go)
	_run(s, 25.0)
	assert_eq(s.step, S.FRUITS)
	for h in s.heroes:
		assert_true(h.p.x > 290.0, "%s cruzó" % h.p)

func test_la_fruta_se_lleva_al_nido_y_si_se_cae_vuelve() -> void:
	var s := _sim(1, S.FRUITS)
	var h: AdventureSim.Hero = s.heroes[0]
	_put(h, ValleyMap.FRUITS[0])
	_run(s, 0.1)
	assert_eq(h.carry, "fruit")
	assert_eq(s.fed(), 0)
	s._bubble(h)
	assert_false(s.got.has(0), "la fruta vuelve a su lugar")
	h.bubble = 0.0
	_put(h, ValleyMap.FRUITS[0])
	_run(s, 0.1)
	s.wishes[0][0] = s.fruit_kind[0]
	_put(h, ValleyMap.NEST)
	_run(s, 0.1)
	assert_eq(s.fed(), 1)
	assert_eq(h.carry, "")

func test_quien_se_aleja_vuelve_en_burbuja_y_a_solas_nunca() -> void:
	var s := _sim(3)
	_put(s.heroes[2], Vector2(60, 0))
	_run(s, 0.05)
	assert_true(s.heroes[2].bubble > 0.0)
	_run(s, 5.0)
	assert_true(s.heroes[2].p.distance_to(s.heroes[0].p) < 8.0)
	var one := _sim(1)
	_put(one.heroes[0], Vector2(70, 0))
	_run(one, 0.2)
	assert_eq(one.heroes[0].bubble, 0.0)

func test_el_vuelo_da_estrellas_y_los_golpes_no_eliminan() -> void:
	var s := _sim(1, S.FLIGHT)
	var h: AdventureSim.Hero = s.heroes[0]
	s.dist = s.rings[0][0] - 1.0
	h.f = s.rings[0][1]
	_run(s, 0.2)
	assert_eq(h.stars, 1)
	s._bump(h, 1.0)
	assert_eq(h.stars, 0)
	assert_true(h.safe > 0.0 and h.bubble == 0.0)
	s.dist = AdventureSim.FLY_LENGTH - 1.0
	_run(s, 0.2)
	assert_eq(s.step, S.GUARDIAN)

func test_el_guardian_solo_recibe_dano_con_el_puno_clavado() -> void:
	var s := _sim(1, S.GUARDIAN)
	var h: AdventureSim.Hero = s.heroes[0]
	assert_eq(s.boss_mode, "wake")
	_run(s, 4.1)
	assert_eq(s.boss_mode, "raise")
	assert_true(s._targets().is_empty())
	while s.boss_mode == "raise":
		s.tick(DT)
	h.p = Vector3(s.boss_hand.x, 30.1, s.boss_hand.y + 5.0)
	h.v = Vector3.ZERO
	h.face = Vector2(0, -1)
	h.safe = 9.0
	_hold(h, 0, 0, false, true)
	_run(s, 0.4)
	assert_true(s.boss_hp < s.boss_max, "%f de %f" % [s.boss_hp, s.boss_max])

func test_se_termina_con_1_2_4_y_8() -> void:
	for n in [1, 2, 4, 8]:
		var s := _sim(n, 0, true)
		while s.step != S.DONE and s.time < 1200.0:
			s.tick(DT)
			s.events.clear()
		assert_eq(s.step, S.DONE, "con %d quedó en %d a los %.0f s" % [n, s.step, s.time])
		var r := s.results()
		assert_eq(r.size(), n)
		assert_eq(r[0].place, 1)

func test_todo_lo_que_se_junta_esta_a_mano() -> void:
	for q in ValleyMap.LIGHTS + ValleyMap.LANTERNS + ValleyMap.FRUITS:
		assert_true(absf(q.y) < ValleyMap.HALF, str(q))
	for p in ValleyMap.stars():
		assert_true(absf(p.z) < ValleyMap.HALF and p.x < 402.0, str(p))

func test_dos_personas_en_el_mismo_lugar_se_separan() -> void:
	var s := _sim(2)
	for h in s.heroes:
		_put(h, Vector2(4, 2))
	_run(s, 1.5)
	assert_true(s.heroes[0].p.distance_to(s.heroes[1].p) > 0.9, "%s %s" % [s.heroes[0].p, s.heroes[1].p])

func test_el_farol_doble_pide_dos_llamas_casi_juntas() -> void:
	assert_true(_sim(1, S.LANTERNS).twins.is_empty(), "de a uno no hay")
	assert_eq(_sim(2, S.LANTERNS).twins.size(), 2)
	assert_eq(_sim(6, S.LANTERNS).twins.size(), 4, "con más gente, más")
	var s := _sim(2, S.LANTERNS)
	s.shadows.clear()
	var i: int = s.twins[0]
	for k in 2:
		_put(s.heroes[k], ValleyMap.FIRE)
	_run(s, 0.1)
	for k in 2:
		_put(s.heroes[k], ValleyMap.LANTERNS[i] + Vector2(1.5, k * 1.3))
	s.heroes[1].carry = ""
	_run(s, 0.1)
	assert_eq(s.done_count(), 0, "una sola llama no alcanza")
	assert_true(s.half.has(i))
	s.heroes[1].carry = "flame"
	s.heroes[1].carry_t = 5.0
	_run(s, 0.1)
	assert_true(s.got.has(i), "con la segunda se prende")

func test_el_farol_doble_no_deja_trabado_a_nadie() -> void:
	var s := _sim(2, S.LANTERNS)
	s.shadows.clear()
	var i: int = s.twins[0]
	for k in 3:
		for h in s.heroes:
			_put(h, ValleyMap.LANTERNS[i] + Vector2(1.5, 0))
		s.heroes[0].carry = "flame"
		s.heroes[0].carry_t = 5.0
		_run(s, AdventureSim.TWIN_TIME + 0.5)
	assert_true(s.got.has(i), "a la tercera alcanza con una llama")

func _to_chord(s: AdventureSim) -> void:
	s.song_round = 1
	s._new_song()
	s.song_at = -1
	s.song_done = s.song.size() - 1

func test_el_acorde_se_toca_de_a_dos() -> void:
	assert_eq(_sim(1, S.SONG).chords(), 0)
	assert_true(_sim(6, S.SONG).chords() > _sim(2, S.SONG).chords(), "con más gente, más acordes")
	var s := _sim(2, S.SONG)
	_to_chord(s)
	assert_true(s.chord())
	var last: int = s.song.size() - 1
	for h in s.heroes:
		_put(h, Vector2(177, 2))
	_put(s.heroes[0], ValleyMap.PADS[s.song[last]], 1.0)
	s.heroes[0].ground = false
	_run(s, 0.6)
	assert_eq(s.song_round, 1, "una sola flor no alcanza")
	_put(s.heroes[1], ValleyMap.PADS[s.song2[last]], 1.0)
	s.heroes[1].ground = false
	_run(s, 0.6)
	assert_eq(s.song_round, 2)

func test_las_notas_seguidas_nunca_repiten_flor() -> void:
	for sd in 30:
		var s := _sim(8, S.SONG)
		s.rng.seed = sd
		for r in 4:
			s.song_round = r
			s._new_song()
			for i in range(1, s.song.size()):
				for q in [s.song[i], s.song2[i]]:
					assert_true(q < 0 or (q != s.song[i - 1] and q != s.song2[i - 1]), "vuelta %d" % r)
				assert_true(s.song[i] != s.song2[i])

func test_el_dragon_rechaza_la_fruta_equivocada() -> void:
	var s := _sim(1, S.FRUITS)
	var h: AdventureSim.Hero = s.heroes[0]
	for c in 3:
		assert_eq(s.fruit_kind.count(c), 2)
	var bad: int = range(6).filter(func(i): return s.fruit_kind[i] != s.wish()[0])[0]
	_put(h, ValleyMap.FRUITS[bad])
	_run(s, 0.1)
	_put(h, ValleyMap.NEST)
	_run(s, 0.1)
	assert_eq(s.fed(), 0)
	assert_false(s.got.has(bad), "volvió a su árbol")
	assert_eq(s.target(h.p), Vector3.INF, "la flecha no sopla la respuesta")
	s.riddle_t = AdventureSim.THINK_TIME + 1.0
	assert_true(s.target(h.p) != Vector3.INF, "después de pensar un rato, ayuda")
