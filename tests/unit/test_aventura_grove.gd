## Tests del capítulo 5 (Bosque Gigante): cargas entre varios, trampolines, rocío, alas en
## espejo, la hoja que se inclina, libélulas, la reina, y que nadie quede trabado.
extends TestCase

const DT := 1.0 / 60.0
const S := GroveSim.Step
const Aventura := preload("res://games/aventura/aventura.gd")
const SAVE := "user://test_grove.json"

func _sim(n: int, step := 0, auto := false, seed_ := 7) -> GroveSim:
	var s := GroveSim.new()
	s.rng.seed = seed_
	for i in n:
		s.add_hero(i + 1, "P%d" % (i + 1), i, Color.RED, auto)
	s.begin(step)
	s.events.clear()
	return s

func _run(s: GroveSim, secs: float) -> void:
	for i in int(round(secs / DT)):
		s.tick(DT)

func _put(h: AdventureBase.Hero, p: Vector2, lift := 0.0) -> void:
	h.p = GroveMap.ground(p, lift)
	h.v = Vector3.ZERO

func _hold(h: AdventureBase.Hero, x: float, y: float, a := false, b := false) -> void:
	h.input = {"x": x, "y": y, "a": a, "b": b}

func _press(s: GroveSim, h: AdventureBase.Hero) -> void:
	_hold(h, 0, 0, false, true)
	s.tick(DT)
	_hold(h, 0, 0)
	s.tick(DT)

func _awake(s: GroveSim) -> void:
	for a in s.ants:
		a.awake = true
	for l in s.loads:
		l.ants = 0
	s.bugs.clear()

func _grab(s: GroveSim, h: AdventureBase.Hero, i: int, side: Vector2) -> void:
	_put(h, s.loads[i].p + side * (s.loads[i].r + 0.6))
	_press(s, h)

# ---------------------------------------------------------------- mapa

func test_nada_de_las_misiones_queda_encerrado_en_una_piedra() -> void:
	var spots: Array = GroveMap.LOADS.map(func(q): return q[0]) + GroveMap.BEETLES + GroveMap.SEESAWS + GroveMap.SPROUTS.map(func(q): return q[0]) + GroveMap.SPRINGS + GroveMap.MOTHS + [GroveMap.LANDING, GroveMap.START, GroveMap.ANTHILL]
	for q in GroveMap.PADS:
		spots.append(Vector2(q[0], q[1]))
	for p in spots:
		for q in GroveMap.solids():
			assert_true(p.distance_to(q[0]) > q[1] + 1.5, "%s contra %s" % [p, q])

func test_el_camino_queda_libre() -> void:
	for x in range(0, 350, 2):
		var p := Vector2(x, GroveMap.path_z(x))
		for q in GroveMap.near(x):
			assert_true(p.distance_to(q[0]) > q[1] + 1.0, "x %d" % x)

# ---------------------------------------------------------------- hormigas

func test_la_carga_no_se_mueve_hasta_despertar_a_sus_hormigas() -> void:
	var s := _sim(1)
	var h: AdventureBase.Hero = s.heroes[0]
	s.bugs.clear()
	_grab(s, h, 0, Vector2.RIGHT)
	assert_eq(h.carry, "load")
	var was: Vector2 = s.loads[0].p
	_hold(h, 1, 0)
	_run(s, 1.0)
	assert_true(s.loads[0].p.distance_to(was) < 0.05)
	assert_true(not s.hint().is_empty())
	_awake(s)
	_run(s, 1.0)
	assert_true(s.loads[0].p.x > was.x + 2.0)

func test_si_tiran_para_lados_opuestos_no_avanza() -> void:
	var s := _sim(2)
	_awake(s)
	_grab(s, s.heroes[0], 1, Vector2.RIGHT)
	_grab(s, s.heroes[1], 1, Vector2.LEFT)
	var was: Vector2 = s.loads[1].p
	_hold(s.heroes[0], 1, 0)
	_hold(s.heroes[1], -1, 0)
	_run(s, 1.0)
	assert_true(s.loads[1].p.distance_to(was) < 0.1)
	_hold(s.heroes[1], 1, 0)
	_run(s, 1.0)
	assert_true(s.loads[1].p.x > was.x + 2.0)

func test_las_cargas_de_a_dos_dependen_de_la_gente_y_ceden_solas() -> void:
	assert_eq(_sim(1).loads.filter(func(l): return l.need > 1).size(), 0)
	assert_eq(_sim(2).loads.filter(func(l): return l.need > 1).size(), 2)
	assert_eq(_sim(6).loads.filter(func(l): return l.need > 1).size(), 3)
	assert_eq(_sim(6).loads.size(), 6)
	var s := _sim(2)
	_awake(s)
	_grab(s, s.heroes[0], 1, Vector2.LEFT)
	var was: Vector2 = s.loads[1].p
	_hold(s.heroes[0], 1, 0)
	_run(s, 1.0)
	assert_true(s.loads[1].p.distance_to(was) < 0.9, "una persona sola casi no la mueve")
	_hold(s.heroes[0], 0, 0)
	_run(s, GroveSim.EASE_T)
	assert_eq(s.loads[1].need, 1)

# ---------------------------------------------------------------- trampolines

func test_apretar_justo_al_caer_rebota_mas_alto() -> void:
	var tops := []
	for fine in [false, true]:
		var s := _sim(1, S.LEAVES)
		var h: AdventureBase.Hero = s.heroes[0]
		var q: Array = GroveMap.PADS[0]
		_put(h, Vector2(q[0], q[1]), q[2] + 4.0)
		h.ground = false
		var top := 0.0
		var hit := false
		for i in 200:
			_hold(h, 0, 0, fine and not hit and h.v.y < 0.0 and h.p.y - GroveMap.pad(0).y < 1.2 and h.p.y - GroveMap.pad(0).y > 0.8)
			s.tick(DT)
			hit = hit or h.sprung
			if hit:
				top = maxf(top, h.p.y)
		tops.append(top)
	assert_true(tops[1] > tops[0] + 1.5, str(tops))

func test_el_balancin_lanza_a_quien_esta_en_la_otra_punta() -> void:
	var s := _sim(2, S.LEAVES)
	_put(s.heroes[0], s.tip_at(0, -1), 0.7)
	_put(s.heroes[1], s.tip_at(0, 1), 5.0)
	s.heroes[1].ground = false
	_run(s, 1.6)
	assert_true(s.got.has(6), "la campanilla de arriba del balancín")

func test_en_soledad_ayuda_la_vaquita_y_con_mas_gente_si_nadie_se_anima() -> void:
	for n in [1, 3]:
		var s := _sim(n, S.LEAVES)
		for h in s.heroes:
			_put(h, Vector2(156, -9 - h.id))
		_put(s.heroes[0], s.tip_at(1, -1), 0.7)
		_run(s, 5.0)
		assert_eq(s.got.has(7), n == 1, "%d personas" % n)
		for i in 10:
			if not s.got.has(7):
				_put(s.heroes[0], s.tip_at(1, -1), 0.7)
				_run(s, 2.0)
		assert_true(s.got.has(7), "%d personas" % n)

func test_si_nadie_llega_las_campanillas_bajan_hasta_la_mano() -> void:
	var s := _sim(1, S.LEAVES)
	var h: AdventureBase.Hero = s.heroes[0]
	s.idle_t = 90.0
	for i in GroveMap.BELLS.size():
		_put(h, Vector2(GroveMap.BELLS[i].x, GroveMap.BELLS[i].z + 0.8))
		s.idle_t = 90.0
		h.ground = true
		_hold(h, 0, 0, true)
		_run(s, 0.6)
		_hold(h, 0, 0)
		_run(s, 0.6)
	assert_eq(s.step, S.DEW, "con un salto común")

# ---------------------------------------------------------------- rocío

func _dewdrop(s: GroveSim, at: Vector2, size := 1) -> GroveSim.Drop:
	var d := GroveSim.Drop.new()
	d.p = at
	d.size = size
	d.id = 900 + s.drops.size()
	s.drops.append(d)
	return d

func test_dos_gotas_se_juntan_y_el_musgo_seco_se_las_toma() -> void:
	var s := _sim(1, S.DEW)
	s._drip = 99.0
	_dewdrop(s, Vector2(220, 14))
	_dewdrop(s, Vector2(221.5, 14))
	_run(s, 0.1)
	var left: Array = s.drops.filter(func(d): return d.size > 0)
	assert_eq(left.size(), 1)
	assert_eq(left[0].size, 2)
	s.drops.clear()
	var d := _dewdrop(s, GroveMap.DRY[0][0], 2)
	for i in 110:
		d.p = GroveMap.DRY[0][0]
		s.tick(DT)
	assert_eq(d.size, 1)

func test_el_brote_violeta_escupe_la_gota_chica_salvo_si_pasa_mucho_o_se_juega_en_soledad() -> void:
	for n in [1, 2]:
		var s := _sim(n, S.DEW)
		s._drip = 999.0
		_dewdrop(s, GroveMap.SPROUTS[1][0] + Vector2(1.5, 0))
		_run(s, 0.3)
		assert_eq(s.drunk[1], 1 if n == 1 else 0, "%d personas" % n)
	var s := _sim(2, S.DEW)
	s.sprout_t = 999.0
	_dewdrop(s, GroveMap.SPROUTS[1][0] + Vector2(1.5, 0))
	_run(s, 0.3)
	assert_eq(s.drunk[1], 1, "al rato acepta lo que venga")

func test_la_gota_grande_rueda_mejor_entre_dos() -> void:
	var far := []
	for n in [1, 2]:
		var s := _sim(2, S.DEW)
		s._drip = 999.0
		var d := _dewdrop(s, Vector2(215, 13), 3)
		var from := d.p
		for i in 60:
			for j in n:
				_put(s.heroes[j], d.p + Vector2(-d.r() - 0.4, 0.6 * (j * 2 - 1) * (n - 1)))
				_hold(s.heroes[j], 1, 0)
			s.tick(DT)
		far.append(d.p.x - from.x)
	assert_true(far[1] > far[0] * 1.8, str(far))

# ---------------------------------------------------------------- mariposas

func test_el_espejo_nunca_viene_resuelto_y_pide_mas_manchas_con_mas_gente() -> void:
	for n in range(1, 9):
		for sd in 5:
			var s := _sim(n, S.WINGS, false, sd)
			for m in 3:
				assert_true(s.have != s.want)
				assert_eq(s.want.size(), 3 + m if n < 5 else GroveMap.SPOTS[m].size())
				assert_eq(s.both.count(true), 0 if n == 1 or m == 0 else m + (1 if n >= 5 else 0), "%d personas, mariposa %d" % [n, m])
				s.moth += 1
				s._new_moth()

func test_pintar_la_mancha_violeta_es_de_a_dos_pero_cede_si_se_insiste() -> void:
	var s := _sim(2, S.WINGS)
	s.moth = 1
	s._new_moth()
	_run(s, 1.3)
	var j: int = s.both.find(true)
	_put(s.heroes[0], s.blank(j))
	_put(s.heroes[1], s.blank(j) + Vector2(0.8, 0))
	_press(s, s.heroes[0])
	assert_eq(s.have[j], GroveSim.PALE, "una sola no alcanza")
	_press(s, s.heroes[1])
	assert_eq(s.have[j], 0, "las dos juntas")
	_put(s.heroes[1], Vector2(320, 15))
	_run(s, 2.0)
	for i in 6:
		_press(s, s.heroes[0])
		_run(s, AdventureBase.PAIR_TIME + 0.2)
	assert_true(not s.both[j])

func test_la_ultima_mariposa_se_ve_de_a_ratos_y_despues_siempre() -> void:
	var s := _sim(1, S.WINGS)
	s.moth = 2
	s._new_moth()
	var seen := [0, 0]
	for i in 60:
		s.moth_t = i * 0.1
		seen[int(s.shown())] += 1
	assert_true(seen[0] > 10 and seen[1] > 10, str(seen))
	for i in 60:
		s.moth_t = GroveSim.STUDY + 0.1 + i * 0.1
		assert_true(s.shown())

# ---------------------------------------------------------------- el charco

func test_la_hoja_va_hacia_el_peso_y_sola_nunca_se_da_vuelta() -> void:
	var s := _sim(1, S.POND)
	var h: AdventureBase.Hero = s.heroes[0]
	_put(h, s.boat, 0.0)
	h.p.y = GroveMap.WATER + 0.4
	_run(s, 1.2)
	assert_true(s.sailing)
	var was := s.boat
	_hold(h, 1, 0)
	_run(s, 4.0)
	assert_true(s.boat.x > was.x + 5.0, "%s" % s.boat)
	assert_eq(h.bubble, 0.0)
	assert_eq(h.hits, 0)

func test_si_todos_van_al_mismo_borde_se_da_vuelta_y_se_vuelve_en_burbuja() -> void:
	var s := _sim(4, S.POND)
	for i in 4:
		_put(s.heroes[i], s.boat + Vector2(0, i * 0.4))
		s.heroes[i].p.y = GroveMap.WATER + 0.4
	_run(s, 1.2)
	assert_true(s.sailing)
	for h in s.heroes:
		_hold(h, 0, 1)
	_run(s, 4.5)
	assert_true(s.heroes.any(func(h): return h.bubble > 0.0 or h.hits > 0))
	for h in s.heroes:
		_hold(h, 0, 0)
	_run(s, AdventureBase.BUBBLE + 2.5)
	assert_true(s.heroes.all(func(h): return s.aboard(h)), "vuelven a la hoja")

func test_repartidos_no_se_da_vuelta() -> void:
	for n in [2, 4, 8]:
		var s := _sim(n, S.POND)
		for i in n:
			_put(s.heroes[i], s.boat + Vector2.from_angle(TAU * i / n) * 3.2)
			s.heroes[i].p.y = GroveMap.WATER + 0.4
		_run(s, 8.0)
		assert_eq(s.tilt_t, 0.0, "%d personas" % n)

func test_si_alguien_no_sube_la_hoja_sale_igual() -> void:
	var s := _sim(2, S.POND)
	_put(s.heroes[0], s.boat)
	s.heroes[0].p.y = GroveMap.WATER + 0.4
	_put(s.heroes[1], Vector2(348, 5))
	_run(s, 5.0)
	assert_true(not s.sailing)
	_run(s, 10.0)
	assert_true(s.sailing)

func test_si_nadie_maneja_la_hoja_la_lleva_la_brisa() -> void:
	var s := _sim(1, S.POND)
	_put(s.heroes[0], s.boat)
	s.heroes[0].p.y = GroveMap.WATER + 0.4
	var t := 0.0
	while s.step == S.POND and t < 500.0:
		s.tick(DT)
		t += DT
	assert_eq(s.step, S.WAIT, "llegó en %d s" % t)

func test_las_libelulas_bajan_antes_si_hay_calma() -> void:
	var times := []
	for calm in [true, false]:
		var s := _sim(2, S.WAIT)
		for h in s.heroes:
			_put(h, GroveMap.LANDING + Vector2(h.id, 0))
		var t := 0.0
		while s.step == S.WAIT and t < 40.0:
			for h in s.heroes:
				var a: Variant = t * 2.0 + h.id
				_hold(h, 0.0 if calm else cos(a), 0.0 if calm else sin(a))
			s.tick(DT)
			t += DT
		times.append(t)
	assert_true(times[0] < 4.0 and times[1] > 8.0 and times[1] < 20.0, str(times))

# ---------------------------------------------------------------- vuelo y reina

func test_la_chispa_rompe_la_tela_del_vuelo() -> void:
	var s := _sim(1, S.RIDE)
	var q: Array = s.nets[0]
	s.dist = q[0] - 20.0
	s.shots.append([Vector3(q[1].x, q[1].y, q[0] - 1.0), Vector3(0, 0, 60), 1.0, s.heroes[0]])
	s.tick(DT)
	assert_true(q[2])

func _queen(n: int) -> GroveSim:
	var s := _sim(n, S.GUARDIAN)
	_run(s, 4.2)
	for h in s.heroes:
		h.safe = 9999.0
	return s

func test_los_nudos_violetas_piden_a_otra_persona() -> void:
	assert_eq(_queen(1).knots.filter(func(q): return q[2]).size(), 0)
	assert_eq(_queen(6).knots.filter(func(q): return q[2]).size(), 2)
	var s := _queen(2)
	var i := 0
	while not s.knots[i][2]:
		i += 1
	for j in 2:
		s.heroes[j].p = s.knot_at(i) - Vector3(0, 1, 0)
		s.heroes[j].cool = 0.0
	s._cut(i, s.heroes[0])
	assert_true(not s.knots[i][1])
	s._cut(i, s.heroes[1])
	assert_true(s.knots[i][1])

func test_rebotar_varias_veces_en_la_tela_llega_a_los_nudos() -> void:
	var s := _queen(1)
	var h: AdventureBase.Hero = s.heroes[0]
	var tops := []
	s.webs = [[GroveMap.ARENA + Vector2(0, 6), 60.0]]
	_put(h, GroveMap.ARENA + Vector2(0, 6), 4.0)
	h.ground = false
	var top := 0.0
	var was := 0
	for i in 60 * 8:
		s.tick(DT)
		if s.hops.get(h, 0) != was:
			was = s.hops.get(h, 0)
			tops.append(top)
			top = 0.0
		top = maxf(top, h.p.y)
	tops.append(top)
	assert_true(tops.size() >= 3 and tops[-1] > 8.0, "sube cada vez más: %s" % [tops])

func test_de_la_seda_se_sale_sacudiendose_o_con_ayuda() -> void:
	var s := _queen(2)
	var h: AdventureBase.Hero = s.heroes[0]
	s.tied[h] = GroveSim.TAPS
	assert_eq(s.buttons(h)[0], "¡Sacudirse!")
	for i in GroveSim.TAPS:
		_press(s, h)
	assert_true(not s.tied.has(h))
	s.tied[h] = GroveSim.TAPS
	s.heroes[1].p = h.p + Vector3(2, 0, 0)
	s.heroes[1].cool = 0.0
	_press(s, s.heroes[1])
	assert_true(not s.tied.has(h))
	assert_true(s.heroes[1].helped > 0)

func test_si_no_salen_los_nudos_bajan() -> void:
	var s := _queen(1)
	var high := s.knot_at(0).y
	s.stage_t = 85.0
	assert_true(s.knot_at(0).y < high - 3.0)

# ---------------------------------------------------------------- de punta a punta

func test_los_bots_terminan_el_capitulo_con_cualquier_cantidad() -> void:
	for n in [1, 2, 4, 8]:
		var s := _sim(n, 0, true, 3 + n)
		var t := 0.0
		while not s.won() and t < 900.0:
			s.tick(DT)
			s.events.clear()
			t += DT
		assert_true(s.won(), "%d personas: paró en %d con %d de %d" % [n, s.step, s.done_count(), s.goal()])
		for h in s.heroes:
			assert_true(h.p.is_finite())

func _game(n: int) -> PartyGame:
	var g = Aventura.new()
	g.saved.path = SAVE
	g.saved.clear()
	add_child(g)
	g.start(range(n).map(func(i): return {"id": i + 1, "name": "P%d" % i, "color": "#e5393%d" % i}))
	g.set_physics_process(false)
	var k := 0
	for i in g._chapters().size():
		if g._chapters()[i].name == "Bosque Gigante":
			k = i
	g._from = {"chapter": k, "step": 0, "stars": []}
	var c := {}
	for i in n:
		c[i + 1] = i
	g.begin(c)
	return g

func test_dibuja_todas_las_misiones_con_cuadros_desparejos() -> void:
	var t0 := Time.get_ticks_msec()
	var g = _game(3)
	assert_true(Time.get_ticks_msec() - t0 < 5000, "armó en %d ms" % (Time.get_ticks_msec() - t0))
	assert_true(g.sim is GroveSim and g.view is GroveView and g.world is GroveWorld)
	for h in g.sim.heroes:
		h.auto = true
	for s in S.DONE + 1:
		g.sim.begin(mini(s, S.GUARDIAN))
		if s == S.DONE:
			g.sim._enter(s)
		g.view.tour = -1.0
		g.view.now = 0.0
		for i in 90:
			for q in 1 + i % 4:
				g.sim.tick(DT)
			g.view.draw([0.004, 0.016, 0.05, 0.2][i % 4])
		assert_true(g.view.camera.position.is_finite(), "misión %d" % s)
		assert_true(g.view.camera.position.distance_to(g.view.focus) < 60.0, "misión %d" % s)
	for q in 4:
		g.set_quality(q)
	g.saved.clear()

func test_la_camara_no_deja_a_nadie_afuera() -> void:
	var before := get_tree().root.size
	get_tree().root.size = Vector2i(1920, 1080)
	var g = _game(4)
	g._play()
	for q in [[S.ANTS, Vector2(40, 0)], [S.LEAVES, Vector2(135, 0)], [S.DEW, Vector2(222, 0)], [S.WINGS, Vector2(300, 4)]]:
		g.sim.begin(q[0])
		for spread in [[Vector2(-11, 0), Vector2(11, 0)], [Vector2(0, -11), Vector2(0, 11)], [Vector2(-8, 8), Vector2(8, -8)]]:
			for i in 4:
				_put(g.sim.heroes[i], q[1] + spread[i % 2] + Vector2(i, 0))
			g.sim._group()
			for i in 240:
				g.view.draw(DT)
			for h in g.sim.heroes:
				assert_true(g.view.camera.is_position_in_frustum(h.p + Vector3(0, 0.6, 0)), "misión %d: %s con %s" % [q[0], h.p, spread])
	get_tree().root.size = before
	g.saved.clear()
