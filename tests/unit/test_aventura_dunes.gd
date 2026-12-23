## Tests de las reglas del capítulo 3 (Dunas de Cristal): misiones, puzzles según cuántas
## personas juegan, tormenta, bajada en tabla y escorpión.
extends TestCase

const DT := 1.0 / 60.0
const S := DunesSim.Step

func _sim(n: int, step := 0, auto := false) -> DunesSim:
	var s := DunesSim.new()
	s.rng.seed = 7
	for i in n:
		s.add_hero(i + 1, "P%d" % (i + 1), i, Color.RED, auto)
	s.begin(step)
	s.events.clear()
	return s

func _run(s: DunesSim, secs: float) -> void:
	for i in int(round(secs / DT)):
		s.tick(DT)

func _put(h: AdventureBase.Hero, p: Vector2, lift := 0.0) -> void:
	h.p = DunesMap.ground(p, lift)
	h.v = Vector3.ZERO

func _hold(h: AdventureBase.Hero, x: float, y: float, a := false, b := false) -> void:
	h.input = {"x": x, "y": y, "a": a, "b": b}

## Aprieta y suelta B una vez.
func _press(s: DunesSim, h: AdventureBase.Hero) -> void:
	_hold(h, 0, 0, false, true)
	s.tick(DT)
	_hold(h, 0, 0)
	s.tick(DT)

func test_desenterrar_y_llevar_una_pieza_al_reloj() -> void:
	var s := _sim(1)
	var h: AdventureBase.Hero = s.heroes[0]
	h.safe = 999.0
	var i := 0
	while s.digs[i][0] != "piece":
		i += 1
	_put(h, s.digs[i][2])
	assert_eq(s.buttons(h)[1], "Desenterrar")
	for q in DunesSim.DIG:
		_press(s, h)
		_run(s, 0.4)
	assert_eq(h.carry, "piece")
	_put(h, DunesMap.DIAL)
	_run(s, 0.1)
	assert_eq(s.done_count(), 1)
	assert_eq(h.carry, "")

func test_siempre_hay_ocho_piezas_enterradas() -> void:
	for n in [1, 8]:
		var s := _sim(n)
		assert_eq(s.digs.filter(func(q): return q[0] == "piece").size(), DunesMap.PIECES)

func test_a_todos_los_barriletes_se_llega_planeando_desde_su_chorro() -> void:
	var s := _sim(1, S.KITES)
	var h: AdventureBase.Hero = s.heroes[0]
	h.safe = 999.0
	for i in DunesMap.KITES.size() - 1:
		_put(h, DunesMap.JETS[i])
		for q in 60 * 14:
			var k := DunesMap.kite(i)
			var d := Vector2(k.x - h.p.x, k.z - h.p.z)
			var fly := not h.ground and h.p.y > k.y - 1.2
			_hold(h, d.x if fly else 0.0, d.y if fly else 0.0, fly)
			if h.ground:
				_put(h, DunesMap.JETS[i])
			s.tick(DT)
			if s.got.has(i):
				break
		assert_true(s.got.has(i), "barrilete %d" % i)

func test_las_salas_de_espejos_tienen_solucion_y_no_vienen_resueltas() -> void:
	var s := _sim(1, S.MIRRORS)
	for i in DunesMap.ROOMS.size():
		assert_true(s.lit[i].size() < DunesMap.ROOMS[i].goals.size(), "sala %d" % i)
		assert_true(not s._solve(i).is_empty(), "sala %d" % i)

func test_una_sola_persona_gira_cualquier_espejo() -> void:
	var s := _sim(1, S.MIRRORS)
	var h: AdventureBase.Hero = s.heroes[0]
	assert_true(s.heavy.all(func(q): return q.is_empty()))
	_put(h, DunesMap.ROOMS[0].mirrors[0][0] + Vector2(0, 1.6))
	var was: int = s.mirrors[0][0]
	_press(s, h)
	assert_eq(s.mirrors[0][0], 1 - was)

func test_el_espejo_pesado_se_gira_de_a_dos() -> void:
	var s := _sim(2, S.MIRRORS)
	var j: int = s.heavy[0][0]
	var at: Vector2 = DunesMap.ROOMS[0].mirrors[j][0]
	var was: int = s.mirrors[0][j]
	_put(s.heroes[0], at + Vector2(-1.7, 0))
	_put(s.heroes[1], at + Vector2(1.7, 0))
	assert_eq(s.buttons(s.heroes[0])[1], "Girar de a 2")
	_press(s, s.heroes[0])
	assert_eq(s.mirrors[0][j], was, "una sola no alcanza")
	assert_true(s.pushing([0, j]))
	_run(s, DunesSim.PAIR_TIME + 0.2)
	_press(s, s.heroes[1])
	assert_eq(s.mirrors[0][j], was, "demasiado tarde")
	_press(s, s.heroes[0])
	assert_eq(s.mirrors[0][j], 1 - was, "las dos juntas")

func test_si_nadie_ayuda_el_espejo_pesado_cede_igual() -> void:
	var s := _sim(2, S.MIRRORS)
	var j: int = s.heavy[0][0]
	var was: int = s.mirrors[0][j]
	_put(s.heroes[0], DunesMap.ROOMS[0].mirrors[j][0] + Vector2(-1.7, 0))
	for i in DunesSim.PATIENCE:
		assert_eq(s.mirrors[0][j], was)
		_press(s, s.heroes[0])
		_run(s, 0.5)
	assert_eq(s.mirrors[0][j], 1 - was)

func test_las_losas_dependen_de_cuantos_juegan() -> void:
	for n in range(1, 9):
		var s := _sim(n, S.PLATES)
		for r in DunesMap.PLATES.size():
			var stay := s.held.count(true)
			assert_true(stay <= n - 1, "%d personas, ronda %d: %d fijas" % [n, r, stay])
			assert_true(stay > 0 if n > 1 else stay == 0, "%d personas, ronda %d" % [n, r])
			var extra := 2 if n >= 7 else (1 if n >= 5 else 0)
			assert_eq(s.plates.size(), DunesMap.PLATES[r].size() + extra)
			s.round_ += 1
			s._new_round()

func test_la_losa_violeta_se_apaga_al_bajarse() -> void:
	var s := _sim(2, S.PLATES)
	_run(s, 1.3)
	var i := s.held.find(true)
	var j := s.held.find(false)
	for q in [[0, i], [1, j]]:
		s.heroes[q[0]].p = s.plate_at(q[1])
		s.heroes[q[0]].ground = true
	s.tick(DT)
	assert_true(s.plates[i] > 0.0 and s.plates[j] > 0.0)
	for h in s.heroes:
		_put(h, Vector2(270, -14))
	_run(s, 0.5)
	assert_eq(s.plates[i], 0.0)
	assert_true(s.plates[j] > 0.0)
	_run(s, DunesSim.PATIENCE_T)
	assert_true(not s.held.has(true), "si no sale, deja de exigirlo")

func test_en_la_rafaga_solo_se_salva_quien_esta_detras_de_un_obelisco() -> void:
	var s := _sim(2, S.STORM)
	var safe: AdventureBase.Hero = s.heroes[0]
	var out: AdventureBase.Hero = s.heroes[1]
	for i in int((DunesSim.CALM + DunesSim.WARN + 1.0) / DT):
		_put(safe, DunesMap.SHELTERS[0] + Vector2(-2.5, 0))
		_put(out, DunesMap.SHELTERS[0] + Vector2(-2.5, -7))
		s.tick(DT)
	assert_eq(s.wind, "gust")
	assert_eq(safe.hearts, AdventureBase.HEARTS)
	assert_eq(out.hearts, AdventureBase.HEARTS - 1)

func test_en_la_tabla_se_salta_y_la_rampa_eleva_mas() -> void:
	var s := _sim(1, S.RIDE)
	var h: AdventureBase.Hero = s.heroes[0]
	_hold(h, 0, 0, true)
	var top := 0.0
	for i in 90:
		s.tick(DT)
		top = maxf(top, h.f.y)
	assert_true(top > 2.0 and top < 5.0, "salto %f" % top)
	_hold(h, 0, 0)
	h.f = Vector2(s.ramps[0][1], 0)
	h.fv = Vector2.ZERO
	s.dist = s.ramps[0][0] - 1.0
	top = 0.0
	for i in 90:
		s.tick(DT)
		top = maxf(top, h.f.y)
	assert_true(top > 6.0, "rampa %f" % top)

func test_el_rayo_del_escorpion_rebota_en_el_espejo_y_le_rompe_el_vidrio() -> void:
	var s := _sim(1, S.GUARDIAN)
	var h: AdventureBase.Hero = s.heroes[0]
	s._boss_enter("hunt")
	s.boss_x = 0.0
	var spot := s.mirror_at(1) + (s.mirror_at(1) - s.boss_at()).normalized() * 2.4
	s.aim = {"who": h, "a": PI * 0.5, "t": 0.0}
	for i in int(DunesSim.AIM_TIME / DT) + 3:
		_put(h, spot)
		s.tick(DT)
		if s.boss_mode == "open":
			break
	assert_eq(s.boss_mode, "open")
	assert_eq(h.hearts, AdventureBase.HEARTS, "el espejo protege")

func test_sin_espejo_el_rayo_lastima() -> void:
	var s := _sim(1, S.GUARDIAN)
	var h: AdventureBase.Hero = s.heroes[0]
	h.safe = 0.0
	s._boss_enter("hunt")
	s.aim = {"who": h, "a": PI * 0.5, "t": 0.0}
	for i in int(DunesSim.AIM_TIME / DT) + 3:
		_put(h, DunesMap.ARENA + Vector2(0, 8))
		s.tick(DT)
	assert_eq(h.hearts, AdventureBase.HEARTS - 1)
	assert_eq(s.boss_mode, "hunt")

func test_el_capitulo_se_termina_solo_y_de_a_muchos() -> void:
	for n in [1, 2, 5, 8]:
		for step in [S.DIAL, S.MIRRORS, S.PLATES, S.STORM, S.GUARDIAN]:
			var s := _sim(n, step, true)
			var t := 0.0
			while s.step == step and t < 260.0:
				s.tick(DT)
				t += DT
			assert_true(s.step > step, "%d personas, misión %d, %d s" % [n, step, t])
