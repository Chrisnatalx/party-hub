## Tests del capítulo final (Ciudad de las Nubes): saltos entre islas, puentes y acertijos según
## cuánta gente juega, que nadie se trabe, el Olvido, el cierre y que todo se dibuje.
extends TestCase

const Aventura := preload("res://games/aventura/aventura.gd")
const SAVE := "user://test_aventura_cloud.json"
const DT := 1.0 / 60.0
const S := CloudSim.Step

func _sim(n: int, step := 0, auto := false, seed_ := 7) -> CloudSim:
	var s := CloudSim.new()
	s.rng.seed = seed_
	for i in n:
		s.add_hero(i + 1, "P%d" % (i + 1), i, Color.RED, auto)
	s.begin(step)
	s.events.clear()
	return s

func _run(s: CloudSim, secs: float) -> void:
	for i in int(round(secs / DT)):
		s.tick(DT)

func _put(h: AdventureBase.Hero, p: Vector2) -> void:
	h.p = CloudMap.ground(p)
	h.v = Vector3.ZERO
	h.ground = true

func _hold(h: AdventureBase.Hero, x: float, y: float, a := false, b := false) -> void:
	h.input = {"x": x, "y": y, "a": a, "b": b}

func _press(s: CloudSim, h: AdventureBase.Hero) -> void:
	_hold(h, 0, 0, false, true)
	s.tick(DT)
	_hold(h, 0, 0)
	s.tick(DT)

func _seen(s: CloudSim, what: String) -> bool:
	return s.events.any(func(e): return e[0] == what)

# ---------------------------------------------------------------- moverse

func test_se_salta_mas_largo_que_en_el_valle() -> void:
	var s := _sim(1)
	var h: AdventureBase.Hero = s.heroes[0]
	_put(h, Vector2(-9, 0))
	_run(s, 0.1)
	var from := h.p.x
	_hold(h, 1, 0, true)
	s.tick(DT)
	_hold(h, 1, 0)
	var t := 0.0
	while not h.ground and t < 5.0:
		s.tick(DT)
		t += DT
	assert_true(h.p.x - from > 9.0, "%.1f m" % (h.p.x - from))
	assert_true(t > 1.8, "%.2f s en el aire" % t)

func test_caerse_al_vacio_devuelve_en_burbuja_a_piso_firme() -> void:
	var s := _sim(2)
	var h: AdventureBase.Hero = s.heroes[0]
	_run(s, 0.2)
	h.p = Vector3(16, 0, 22)
	_run(s, 3.0)
	assert_true(h.bubble > 0.0)
	_run(s, AdventureBase.BUBBLE + 0.5)
	assert_true(h.bubble <= 0.0 and h.ground, "volvió")
	assert_eq(h.hearts, AdventureBase.HEARTS)

func test_a_cada_bandera_se_llega_saltando() -> void:
	for i in CloudMap.BANNERS.size():
		var to := CloudMap.isle_at(CloudMap.BANNERS[i])
		var at := 0
		var hops := 0
		while at != to and hops < 20:
			at = CloudMap.hop(at, to)
			hops += 1
			assert_true(at >= 0, "bandera %d" % i)
			if at < 0:
				return
		assert_eq(at, to)

func test_las_columnas_no_tapan_nada_importante() -> void:
	var spots: Array = CloudMap.BANNERS + [CloudMap.START, CloudMap.NEST]
	for i in CloudMap.CHASMS.size():
		spots += CloudMap.plates(i, 0) + CloudMap.plates(i, 1)
	for q in CloudMap.solids():
		for p in spots:
			assert_true(p.distance_to(q[0]) > q[1] + 0.6, "%s cerca de %s" % [q[3], p])

# ---------------------------------------------------------------- puentes de luz

func test_de_a_uno_el_puente_dura_y_alcanza_para_cruzar() -> void:
	var s := _sim(1, S.BRIDGES)
	var h: AdventureBase.Hero = s.heroes[0]
	h.safe = 999.0
	_put(h, CloudMap.plates(0, 0)[0])
	_run(s, 0.2)
	assert_true(s.beam_on(0))
	var long: float = CloudMap.CHASMS[0][2] - CloudMap.CHASMS[0][0] + 6.0
	assert_true(CloudSim.HOLD * AdventureBase.SPEED > long * 1.3, "sobra un 30 %")
	_put(h, Vector2(111, 0))
	_run(s, CloudSim.HOLD + 0.3)
	assert_true(not s.beam_on(0), "se apaga")

func test_de_a_dos_alguien_sostiene_de_cada_lado() -> void:
	var s := _sim(2, S.BRIDGES)
	var a: AdventureBase.Hero = s.heroes[0]
	var b: AdventureBase.Hero = s.heroes[1]
	_put(a, CloudMap.plates(0, 0)[0])
	_put(b, Vector2(CloudMap.CHASMS[0][2] + 2.0, 0))
	_run(s, 0.2)
	assert_true(s.beam_on(0))
	assert_eq(s.done_count(), 0, "falta quien sostiene")
	_put(a, Vector2(108, 0))
	_run(s, 0.8)
	assert_true(not s.beam_on(0), "sin nadie en la losa no hay puente")
	_put(b, CloudMap.plates(0, 1)[0])
	_run(s, 0.2)
	assert_true(s.beam_on(0), "ahora lo sostiene quien cruzó")
	_put(a, Vector2(CloudMap.CHASMS[0][2] + 2.0, 0))
	_run(s, 0.2)
	assert_eq(s.done_count(), 1)
	assert_true(s.fixed[0], "queda para siempre")

func test_las_losas_dependen_de_la_gente_y_siempre_alcanza() -> void:
	for n in range(1, 9):
		var s := _sim(n, S.BRIDGES)
		for c in 3:
			var k := s.plates_needed(c)
			assert_true(k >= 1 and k <= 3)
			assert_true(n == 1 or k * 2 <= n, "%d personas: %d de cada lado" % [n, k])
	assert_true(_sim(8, S.BRIDGES).plates_needed(2) > _sim(2, S.BRIDGES).plates_needed(2))

func test_si_nadie_sostiene_el_puente_igual_cede() -> void:
	var s := _sim(4, S.BRIDGES)
	assert_true(not s.timed())
	s.chasm_t = CloudSim.PATIENCE_T + 1.0
	_put(s.heroes[0], CloudMap.plates(0, 0)[0])
	_run(s, 0.1)
	assert_true(s.span_t[0] > 5.0, "con una sola persona ya dura")

func test_caerse_del_puente_no_reaparece_en_el_aire() -> void:
	var s := _sim(1, S.BRIDGES)
	_run(s, 0.3)
	var h: AdventureBase.Hero = s.heroes[0]
	s.span_t[0] = 0.4
	h.p = Vector3(130, 6.0, 0)
	_run(s, 0.3)
	_run(s, 4.0 + AdventureBase.BUBBLE)
	assert_true(CloudMap.floor_at(s.haven.x, s.haven.z, s.haven.y + 0.5) > CloudMap.VOID)
	assert_true(h.p.x < 114.0, "de vuelta en la isla")

# ---------------------------------------------------------------- astros

func test_todos_los_cielos_tienen_solucion_desde_cualquier_posicion() -> void:
	for g in CloudSim.GEARS:
		assert_eq(CloudSim._distances(g).size(), 216)

func test_seguir_la_palanca_buena_resuelve_en_lo_justo() -> void:
	for sd in 12:
		var s := _sim(1, S.STARS, false, sd)
		for r in 3:
			assert_eq(s.round_, r)
			assert_true(not s.rings3.has(0), "ningún astro viene puesto")
			var n := 0
			_run(s, 2.0)
			while s.round_ == r and n < 9:
				_put(s.heroes[0], CloudMap.LEVERS[s.right_lever()] + Vector2(1.7, 0))
				_press(s, s.heroes[0])
				_run(s, 0.9)
				n += 1
			assert_eq(n, CloudSim.DEPTH[r])
		assert_eq(s.step, S.MEMORIES)

func test_las_palancas_violetas_son_de_a_dos_y_ceden() -> void:
	assert_eq(_sim(1, S.STARS).heavy, [[], [], []])
	assert_eq(_sim(2, S.STARS).heavy[0].size(), 1)
	assert_eq(_sim(6, S.STARS).heavy[0].size(), 2)
	var s := _sim(2, S.STARS)
	_run(s, 2.0)
	var l: int = s.heavy[0][0]
	var was: Array = s.rings3.duplicate()
	for h in s.heroes:
		_put(h, CloudMap.LEVERS[l] + Vector2(1.6, h.id * 0.8 - 1.2))
	_press(s, s.heroes[0])
	assert_eq(s.rings3, was, "una persona sola no puede")
	_press(s, s.heroes[1])
	assert_true(s.rings3 != was, "entre dos sí")
	was = s.rings3.duplicate()
	_run(s, 3.0)
	for i in CloudSim.PATIENCE:
		_press(s, s.heroes[0])
		_run(s, CloudSim.PAIR_TIME + 0.2)
	assert_true(s.rings3 != was, "con paciencia, también")

func test_si_se_traban_los_astros_se_acomodan_solos() -> void:
	var s := _sim(3, S.STARS)
	_run(s, 1.0)
	s.round_t = CloudSim.DIAL_T
	_run(s, 8.0)
	assert_eq(s.round_, 1)

func test_la_flecha_recien_ayuda_despues_de_pensar() -> void:
	var s := _sim(1, S.STARS)
	_run(s, 2.0)
	assert_eq(s.target(s.center), Vector3.INF)
	s.round_t = AdventureBase.THINK_TIME + 1.0
	assert_true(s.target(s.center) != Vector3.INF)

# ---------------------------------------------------------------- recuerdos

func test_el_altar_acepta_solo_el_recuerdo_que_pide() -> void:
	var s := _sim(1, S.MEMORIES)
	var h: AdventureBase.Hero = s.heroes[0]
	h.safe = 999.0
	var good: int = s.asking()[0]
	var bad: int = (good + 1) % 5
	for k in [bad, good]:
		_put(h, CloudMap.shrine(k))
		_run(s, 0.1)
		assert_eq(h.carry, "memory")
		_put(h, CloudMap.altar(s.asks.find(good)) + Vector2(0, 1.4))
		_run(s, 0.1)
		assert_eq(h.carry, "")
		assert_eq(s.done_count(), 1 if k == good else 0)
		_run(s, 1.0)
	assert_true(s.memories[bad][0].distance_to(CloudMap.ground(CloudMap.shrine(bad), 0.9)) < 0.1, "el equivocado volvió a su isla")

func test_mas_gente_mas_altares_y_recuerdos_que_pesan() -> void:
	assert_eq(_sim(1, S.MEMORIES).asking().size(), 1)
	assert_eq(_sim(4, S.MEMORIES).asking().size(), 2)
	assert_eq(_sim(1, S.MEMORIES).weighty.size(), 0)
	assert_eq(_sim(2, S.MEMORIES).weighty.size(), 2)
	assert_eq(_sim(6, S.MEMORIES).weighty.size(), 3)
	var s := _sim(2, S.MEMORIES)
	var a: AdventureBase.Hero = s.heroes[0]
	a.carry = "memory"
	a.carry_kind = s.weighty[0]
	a.p = s.heroes[1].p + Vector3(12, 0, 0)
	assert_true(s.pace(a) < 0.7)
	a.p = s.heroes[1].p + Vector3(2, 0, 0)
	assert_true(s.pace(a) > 0.9)

func test_un_recuerdo_que_cae_al_vacio_vuelve_a_su_isla() -> void:
	var s := _sim(1, S.MEMORIES)
	var h: AdventureBase.Hero = s.heroes[0]
	_put(h, CloudMap.shrine(2))
	_run(s, 0.1)
	assert_eq(h.carry, "memory")
	h.p = Vector3(360, 5, 36)
	_run(s, 4.0)
	assert_eq(h.carry, "")
	assert_true(s.memories[2][0].distance_to(CloudMap.ground(CloudMap.shrine(2), 0.9)) < 0.1)

# ---------------------------------------------------------------- el camino que se borra

func test_la_tinta_alcanza_a_quien_se_queda_y_el_brasero_la_frena() -> void:
	var s := _sim(1, S.ERASED)
	_run(s, 25.0)
	assert_true(_seen(s, "inked"), "quedarse quieto moja")
	s = _sim(1, S.ERASED)
	var h: AdventureBase.Hero = s.heroes[0]
	_put(h, CloudMap.LAMPS[0] + Vector2(1.5, 0))
	s.stall = 0.0
	_run(s, 0.1)
	var was := s.ink
	_press(s, h)
	assert_true(s.ink < was - 5.0, "retrocede")
	assert_true(s.stall > 3.0)

func test_quien_vuelve_de_la_tinta_tiene_lugar() -> void:
	var s := _sim(2, S.ERASED)
	for i in 60 * 60:
		s.tick(DT)
		for h in s.heroes:
			assert_true(h.bubble > 0.0 or h.p.x > s.ink - 0.5)
	assert_true(s.haven.x > s.ink + 8.0)

# ---------------------------------------------------------------- el Olvido

func test_el_olvido_no_se_vence_con_magia() -> void:
	var s := _sim(1, S.OBLIVION)
	var h: AdventureBase.Hero = s.heroes[0]
	h.safe = 999.0
	_run(s, 6.0)
	assert_eq(s.boss_mode, "hunt")
	var was := s.left
	for i in 20:
		_put(h, CloudMap.ARENA + Vector2(s.boss_x, -6))
		h.carry = ""
		h.cool = 0.0
		for q in s.motes:
			q[1] = null
			q[0] = CloudMap.ground(CloudMap.ARENA + Vector2(0, 16))
		_hold(h, 0, -1, false, i % 2 == 0)
		_run(s, 0.1)
	assert_eq(s.left, was)

func test_devolver_recuerdos_lo_abre_y_todos_juntos_avanzan() -> void:
	var s := _sim(2, S.OBLIVION)
	for h in s.heroes:
		h.safe = 9999.0
	_run(s, 5.5)
	for i in 60 * 60:
		if s.boss_mode != "hunt":
			break
		var h: AdventureBase.Hero = s.heroes[0]
		h.bubble = 0.0
		if h.carry == "mote":
			_put(h, CloudMap.ARENA + Vector2(0, -3))
			_hold(h, 0, 0, false, not h.b_was)
		elif not s.motes.is_empty() and s.motes[0][1] == null:
			_hold(h, 0, 0)
			h.p = s.motes[0][0]
		s.tick(DT)
	assert_eq(s.boss_mode, "open")
	_put(s.heroes[0], s.posts()[0])
	_put(s.heroes[1], s.posts()[0])
	_run(s, 2.0)
	var half := s.link
	assert_true(half > 0.2 and half < 0.5, "una sola luz avanza a la mitad: %.2f" % half)
	_put(s.heroes[1], s.posts()[1])
	_run(s, 2.6)
	assert_eq(s.boss_phase, 1)

func test_el_centro_de_la_arena_nunca_se_borra() -> void:
	var s := _sim(1, S.OBLIVION)
	s.fade.fill(-2.0)
	assert_true(not s.erased(CloudMap.ARENA + Vector2(3, 2)))
	assert_true(s.erased(CloudMap.ARENA + Vector2(12, 2)))
	assert_true(Vector2(s.haven.x, s.haven.z).distance_to(CloudMap.ARENA) < 14.0)
	_run(s, 0.1)
	assert_true(Vector2(s.haven.x, s.haven.z).distance_to(CloudMap.ARENA) < CloudMap.HEART_R, "la burbuja vuelve al centro")

func test_mas_gente_mas_recuerdos_y_mas_luces() -> void:
	var need := []
	var posts := []
	for n in [1, 2, 4, 8]:
		var s := _sim(n, S.OBLIVION)
		need.append(s._demand())
		posts.append(s.posts().size())
	assert_true(need[0] < need[3])
	assert_eq(posts, [1, 2, 4, 4])

func test_si_todos_estan_en_burbuja_se_olvida_de_uno() -> void:
	var s := _sim(2, S.OBLIVION)
	_run(s, 5.5)
	s.left = 1
	for h in s.heroes:
		h.bubble = 3.0
	_run(s, 0.1)
	assert_eq(s.left, 2)
	_run(s, 0.5)
	assert_eq(s.left, 2, "uno solo por caída")

# ---------------------------------------------------------------- de punta a punta

func test_los_bots_terminan_el_capitulo_de_a_1_2_4_y_8() -> void:
	for n in [1, 2, 4, 8]:
		var s := _sim(n, 0, true)
		var t := 0.0
		while not s.won() and t < 900.0:
			s.tick(1.0 / 30.0 if s.flying() else DT)
			s.events.clear()
			t += DT
		assert_true(s.won(), "%d personas quedaron en %d" % [n, s.step])

func _index() -> int:
	for i in AdventureChapters.all().size():
		if AdventureChapters.all()[i].has("ending"):
			return i
	return -1

func _game(n: int, step: int) -> PartyGame:
	var g = Aventura.new()
	g.saved.path = SAVE
	g.saved.clear()
	g.send = func(_id: int, _msg: Dictionary) -> void: pass
	add_child(g)
	g.start(range(n).map(func(i): return {"id": i + 1, "name": "P%d" % (i + 1), "color": "#e5393%d" % i}))
	g.set_physics_process(false)
	g._from = {"chapter": _index(), "step": step, "stars": []}
	var c := {}
	for i in n:
		c[i + 1] = i
	g.begin(c)
	return g

func test_todas_las_misiones_se_dibujan_con_cuadros_irregulares() -> void:
	var g = _game(4, 0)
	g._play()
	for h in g.sim.heroes:
		h.auto = true
	var frames := [0.016, 0.033, 0.008, 0.11, 0.016, 0.25]
	for step in range(S.DONE + 1):
		g.sim._enter(step)
		if step == S.OBLIVION:
			g.sim._gather(CloudMap.ARENA + Vector2(0, 8))
		for i in 90:
			for k in 6 if step == S.OBLIVION else 2:
				g.sim.tick(DT)
			g.view.draw(frames[i % frames.size()])
			if g.sim.step != step:
				break
		for h in g.sim.heroes:
			assert_true(g.view._bodies[h].root.position.is_finite())
		assert_true(g.view.camera.position.is_finite(), "misión %d" % step)
	for level in 4:
		g.set_quality(level)
		g.view.draw(0.016)
	g.queue_free()

func test_la_aventura_cierra_con_final_y_no_con_continuara() -> void:
	var g = _game(2, S.OBLIVION)
	var last := _index() == AdventureChapters.all().size() - 1
	assert_eq(g.hud.more, not last)
	g._play()
	g.sim.boss_phase = 2
	g.sim.boss_mode = "open"
	g.sim.link = 1.0
	for i in 60 * 10:
		g._physics_process(DT)
		g._process(DT)
	assert_true(g.sim.won())
	assert_eq(g.phase, g.Phase.DONE)
	assert_true(not g.hud.final.is_empty())
	assert_eq(g.hud.chapter.ending.size(), 2)
	assert_eq(g.hud.chapter.tones.call().size(), AdventureChapters.CRYSTALS)
	if last:
		assert_true(not FileAccess.file_exists(SAVE), "no queda una partida a medias")
	g.queue_free()
