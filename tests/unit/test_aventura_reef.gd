## Tests de las reglas del capítulo 2 (Arrecife de Luna): nadar, misiones, fosa y pulpo.
extends TestCase

const DT := 1.0 / 60.0
const S := ReefSim.Step

func _sim(n: int, step := 0, auto := false) -> ReefSim:
	var s := ReefSim.new()
	s.rng.seed = 7
	for i in n:
		s.add_hero(i + 1, "P%d" % (i + 1), i, Color.RED, auto)
	s.begin(step)
	s.events.clear()
	return s

func _run(s: ReefSim, secs: float) -> void:
	for i in int(round(secs / DT)):
		s.tick(DT)

func _put(h: AdventureBase.Hero, p: Vector3) -> void:
	h.p = p - Vector3(0, 0.8, 0)
	h.v = Vector3.ZERO

func _hold(h: AdventureBase.Hero, x: float, y: float, a := false, b := false) -> void:
	h.input = {"x": x, "y": y, "a": a, "b": b}

func test_mantener_a_sube_y_soltar_baja() -> void:
	var s := _sim(1)
	var h: AdventureBase.Hero = s.heroes[0]
	var y0 := h.p.y
	_hold(h, 0, 0, true)
	_run(s, 1.0)
	assert_true(h.p.y > y0 + 3.0, "subió a %f" % h.p.y)
	_run(s, 6.0)
	assert_true(h.p.y <= ReefMap.height(h.p.x, h.p.z) + ReefMap.CEILING + 0.01, "no se sale del agua")
	_hold(h, 0, 0)
	_run(s, 8.0)
	assert_true(h.ground)
	assert_eq(h.bubble, 0.0, "en este capítulo no falta el aire")

func test_el_coral_negro_frena_hasta_terminar_la_mision() -> void:
	var s := _sim(1)
	var h: AdventureBase.Hero = s.heroes[0]
	_put(h, ReefMap.ground(Vector2(80, 0), 2.0))
	_hold(h, 1, 0, true)
	_run(s, 3.0)
	assert_true(h.p.x < ReefMap.GATES[0], "por arriba tampoco: %s" % h.p)
	for i in ReefMap.CORALS.size():
		s.got[i] = true
	_run(s, 2.0)
	assert_eq(s.step, S.FISH)
	assert_true(h.p.x > ReefMap.GATES[0] + 2.0, str(h.p))

func test_se_llevan_hasta_tres_pececitos_a_la_anemona() -> void:
	var s := _sim(1, S.FISH)
	var h: AdventureBase.Hero = s.heroes[0]
	h.safe = 99.0
	for i in 4:
		_put(h, s.fish[i][0])
		s.tick(DT)
	assert_eq(s.following(h), 3)
	_put(h, ReefMap.ground(ReefMap.HOME, 2.0))
	_run(s, 0.1)
	assert_eq(s.done_count(), 3)
	assert_eq(s.following(h), 0)

func test_la_anguila_asusta_a_los_pececitos_y_la_magia_la_atrapa() -> void:
	var s := _sim(1, S.FISH)
	var h: AdventureBase.Hero = s.heroes[0]
	h.safe = 0.0
	s.fish[0][1] = h
	_put(h, s.eels[0].p)
	s.tick(DT)
	assert_eq(h.hearts, AdventureBase.HEARTS - 1)
	assert_eq(s.following(h), 0)
	_put(h, s.eels[1].p + Vector3(0, 0, 5))
	h.safe = 9.0
	h.face = Vector2(0, -1)
	_hold(h, 0, 0, false, true)
	_run(s, 0.6)
	assert_true(s.eels[1].away > 0.0, "quedó en una burbuja")

func test_las_ruedas_giran_solo_para_un_lado() -> void:
	for side in [1.0, -1.0]:
		var s := _sim(1, S.WHEELS)
		var h: AdventureBase.Hero = s.heroes[0]
		var c: Vector2 = ReefMap.WHEELS[0]
		_put(h, ReefMap.ground(c + Vector2(5, 0), 1.5))
		for i in 240:
			var d := (Vector2(h.p.x, h.p.z) - c).normalized()
			var go: Vector2 = (d.orthogonal() * -side + d * (5.0 - Vector2(h.p.x, h.p.z).distance_to(c))).normalized()
			_hold(h, go.x, go.y)
			s.tick(DT)
		var forward := s.turns[0] > 0.2
		assert_eq(forward, s.turns[0] > 0.0, "gira o no gira")
		if side > 0.0:
			set_meta("a", forward)
		else:
			assert_true(forward != get_meta("a"), "para un solo lado")

func test_seis_almejas_guardan_luz_y_hay_que_atraparla() -> void:
	var s := _sim(1, S.CLAMS)
	var h: AdventureBase.Hero = s.heroes[0]
	assert_eq(s.clams.filter(func(c): return c[0] == "light").size(), 6)
	assert_eq(s.clams.size(), ReefMap.CLAMS.size())
	for i in s.clams.size():
		s._open_clam(i, h)
	_put(h, ReefMap.ground(ReefMap.START, 1.0))
	_run(s, 3.0)
	assert_eq(s.done_count(), 0, "abrirlas no alcanza")
	for i in s.clams.size():
		if s.clams[i][0] == "light":
			_put(h, s.clams[i][2])
			s.tick(DT)
	assert_eq(s.step, S.LAMP)

func test_la_medusa_espera_y_lo_oscuro_asusta_sin_eliminar() -> void:
	var s := _sim(1, S.LAMP)
	var h: AdventureBase.Hero = s.heroes[0]
	_put(h, ReefMap.ground(Vector2(346, 12), 1.0))
	_run(s, 1.0)
	assert_eq(s.lamp, 0.0, "sin nadie cerca no avanza")
	_run(s, 3.0)
	assert_eq(h.hearts, AdventureBase.HEARTS - 1)
	for i in 120:
		h.safe = 1.0
		_put(h, s.lamp_pos())
		s.tick(DT)
	assert_true(s.lamp > 4.0, str(s.lamp))
	assert_eq(s.step, S.LAMP)

func test_el_corazon_solo_recibe_dano_sin_brotes() -> void:
	var s := _sim(1, S.GUARDIAN)
	var h: AdventureBase.Hero = s.heroes[0]
	h.safe = 999.0
	_run(s, 4.1)
	assert_eq(s.boss_mode, "guard")
	assert_true(not s._targets().has(s.heart()))
	for b in s.buds:
		b[1] = false
	s.tick(DT)
	assert_eq(s.boss_mode, "open")
	_put(h, s.heart() + Vector3(0, 0, 4))
	h.face = Vector2(0, -1)
	_hold(h, 0, 0, true, true)
	_run(s, 0.5)
	assert_true(s.boss_hp < s.boss_max, "%f de %f" % [s.boss_hp, s.boss_max])

func test_el_barrido_se_esquiva_por_arriba_o_por_abajo() -> void:
	for high in [true, false]:
		for up in [true, false]:
			var s := _sim(1, S.GUARDIAN)
			var h: AdventureBase.Hero = s.heroes[0]
			_run(s, 4.1)
			s._next_attack = 99.0
			s.sweep = [-0.1, 1.0, high]
			for i in 180:
				h.p = Vector3(ReefMap.ARENA.x, ReefMap.ARENA_Y + (6.0 if up else 0.1), ReefMap.ARENA.y + 4.0)
				s.tick(DT)
			assert_eq(h.hearts, AdventureBase.HEARTS - (1 if high == up else 0), "barrido alto=%s, persona arriba=%s" % [high, up])

func test_se_termina_con_1_2_4_y_8() -> void:
	for n in [1, 2, 4, 8]:
		var s := _sim(n, 0, true)
		while s.step != S.DONE and s.time < 1200.0:
			s.tick(DT)
			s.events.clear()
		assert_eq(s.step, S.DONE, "con %d quedó en %d a los %.0f s" % [n, s.step, s.time])
		assert_eq(s.results().size(), n)

func test_todo_queda_dentro_del_agua_y_antes_de_su_puerta() -> void:
	for i in 4:
		var gate: float = ReefMap.GATES[i]
		var list: Array = [ReefMap.CORALS, ReefMap.FISH, ReefMap.WHEELS, ReefMap.CLAMS][i]
		for q in list:
			var p := Vector2(q.x, q.z) if q is Vector3 else q as Vector2
			assert_true(p.x < gate - 2.0 and absf(p.y) < ReefMap.HALF, "misión %d: %s" % [i, q])
			if q is Vector3:
				assert_true(ReefMap.at(q).y < ReefMap.height(p.x, p.y) + ReefMap.CEILING + 1.5, "muy alto: %s" % q)
	for p in ReefMap.stars():
		assert_true(absf(p.z) < ReefMap.HALF and p.x < 466.0, str(p))
