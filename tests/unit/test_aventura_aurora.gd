## Tests del capítulo 4 (Montaña de la Aurora): frío y calor, puzzles según cuántas personas
## juegan, que nadie quede trabado, y que cada misión se dibuje sin errores.
extends TestCase

const DT := 1.0 / 60.0
const S := AuroraSim.Step

func _sim(n: int, step := 0, auto := false, seed_ := 7) -> AuroraSim:
	var s := AuroraSim.new()
	s.rng.seed = seed_
	for i in n:
		s.add_hero(i + 1, "P%d" % (i + 1), i, Color.RED, auto)
	s.begin(step)
	s.events.clear()
	return s

func _run(s: AuroraSim, secs: float) -> void:
	for i in int(round(secs / DT)):
		s.tick(DT)

func _put(h: AdventureBase.Hero, p: Vector2) -> void:
	h.p = AuroraMap.ground(p)
	h.v = Vector3.ZERO

func _hold(h: AdventureBase.Hero, x: float, y: float, a := false, b := false) -> void:
	h.input = {"x": x, "y": y, "a": a, "b": b}

func _press(s: AuroraSim, h: AdventureBase.Hero) -> void:
	_hold(h, 0, 0, false, true)
	s.tick(DT)
	_hold(h, 0, 0)
	s.tick(DT)

func test_juntarse_abriga_y_el_fuego_mas() -> void:
	var s := _sim(3)
	s.imps = []
	for i in 60 * 6:
		_put(s.heroes[0], Vector2(60, -18))
		_put(s.heroes[1], Vector2(60, 17))
		_put(s.heroes[2], Vector2(61.6, 17))
		s.tick(DT)
	assert_true(s.heroes[0].air < s.heroes[1].air - 1.5, "acompañada pierde menos calor")
	for i in 60 * 3:
		_put(s.heroes[0], AuroraMap.FIRE + Vector2(3, 0))
		s.tick(DT)
	assert_true(s.heroes[0].air > s.heroes[1].air, "el fuego devuelve el calor")

func test_el_frio_lastima_pero_no_elimina() -> void:
	var s := _sim(1)
	s.imps = []
	var h: AdventureBase.Hero = s.heroes[0]
	for i in int((AuroraSim.COLD + 1.0) / DT):
		_put(h, Vector2(60, -18))
		s.tick(DT)
	assert_eq(h.hearts, AdventureBase.HEARTS - 1)

func test_llevar_fuego_y_soplar_la_brasa() -> void:
	var s := _sim(1)
	s.imps = []
	var h: AdventureBase.Hero = s.heroes[0]
	_put(h, AuroraMap.FIRE + Vector2(2.2, 0))
	s.tick(DT)
	assert_eq(h.carry, "flame")
	_put(h, AuroraMap.BOWLS[0] + Vector2(1.8, 0))
	s.tick(DT)
	assert_true(s.embers[0] > 0.0 and s.embers[0] < 1.0)
	assert_eq(s.buttons(h)[1], "Soplar")
	for i in 6:
		_press(s, h)
		_run(s, 0.3)
	assert_eq(s.embers[0], 1.0)
	assert_eq(s.done_count(), 1)

func test_la_brasa_que_nadie_sopla_se_apaga() -> void:
	var s := _sim(1)
	s.embers[0] = 0.3
	_run(s, 7.0)
	assert_eq(s.embers[0], 0.0)

func test_el_brasero_violeta_pide_dos_personas() -> void:
	assert_true(_sim(1).pairs.is_empty())
	var s := _sim(2)
	s.imps = []
	var i: int = s.pairs[0]
	for h in s.heroes:
		_put(h, AuroraMap.BOWLS[i] + Vector2(-1.8 if h.id == 1 else 1.8, 0))
	s.embers[i] = 0.35
	_press(s, s.heroes[0])
	assert_true(s.embers[i] < 0.36, "una sola no lo aviva")
	_press(s, s.heroes[1])
	assert_true(s.embers[i] > 0.5, "las dos seguidas, sí")

func test_el_brasero_violeta_cede_si_nadie_ayuda() -> void:
	var s := _sim(2)
	s.imps = []
	var i: int = s.pairs[0]
	s.embers[i] = 0.35
	for q in 22:
		_put(s.heroes[0], AuroraMap.BOWLS[i] + Vector2(-1.8, 0))
		_press(s, s.heroes[0])
		_run(s, 0.6)
	assert_eq(s.embers[i], 1.0)

func test_cuantas_madrigueras_hay_depende_de_la_gente() -> void:
	for q in [[1, 3], [2, 3], [3, 4], [4, 4], [5, 5], [8, 5]]:
		var s := _sim(q[0], S.TRACKS)
		assert_eq(s.dens.size(), q[1])
		assert_eq(s.dens.filter(func(d): return d[1] == 0).size(), 1, "una sola es la del lobezno")

func test_seguir_el_rastro_correcto_lleva_al_lobezno() -> void:
	var s := _sim(1, S.TRACKS)
	var h: AdventureBase.Hero = s.heroes[0]
	h.safe = 999.0
	var bad := (s.right_den() + 1) % s.dens.size()
	_put(h, s.dens[bad][0] + Vector2(1.5, 0))
	for i in 2:
		_press(s, h)
		_run(s, 0.4)
	assert_eq(s.stage, 0)
	assert_eq(s.imps.size(), 1, "la equivocada trae una escarchita")
	for q in AuroraMap.DENS.size():
		_put(h, s.dens[s.right_den()][0] + Vector2(1.5, 0))
		for i in 2:
			_press(s, h)
			_run(s, 0.4)
	assert_eq(s.step, S.BLOCKS)
	assert_true(s.cub != Vector2.INF)

func test_las_salas_de_bloques_se_resuelven_y_no_vienen_hechas() -> void:
	var s := _sim(1, S.BLOCKS)
	for i in AuroraMap.ROOMS.size():
		assert_true(not AuroraSim.room_done(i, s.room_state(i)))
		var plan: Variant = s.solve(i, s.room_state(i))
		assert_true(plan != null and plan.size() >= 3, "sala %d" % i)

func test_el_bloque_resbala_hasta_chocar() -> void:
	var s := _sim(1, S.BLOCKS)
	var h: AdventureBase.Hero = s.heroes[0]
	var plan: Array = s.solve(0, s.room_state(0))
	var b: Dictionary = s.blocks[0][plan[0][0]]
	_put(h, b.p - Vector2(plan[0][1]) * 2.3)
	assert_eq(s.buttons(h)[1], "Empujar")
	_press(s, h)
	_run(s, 2.5)
	assert_eq(b.at, AuroraSim.glide_to(0, [AuroraMap.cells(0, "B")[0]], 0, plan[0][1]))

func test_el_bloque_violeta_se_empuja_de_a_dos_y_si_no_cede() -> void:
	assert_true(_sim(1, S.BLOCKS).heavy.all(func(q): return q.is_empty()))
	for together in [true, false]:
		var s := _sim(2, S.BLOCKS)
		var plan: Array = s.solve(0, s.room_state(0))
		var b: Dictionary = s.blocks[0][0]
		var way := Vector2(plan[0][1])
		for h in s.heroes:
			_put(h, b.p - way * 2.3 + way.orthogonal() * (0.7 if h.id == 1 else -0.7))
		_press(s, s.heroes[0])
		assert_eq(b.at, b.to, "una sola no alcanza")
		if together:
			_press(s, s.heroes[1])
			assert_true(b.at != b.to, "las dos juntas")
		else:
			for q in AuroraSim.PATIENCE:
				_run(s, 0.6)
				_put(s.heroes[0], b.p - way * 2.3)
				if b.at == b.to:
					_press(s, s.heroes[0])
			assert_true(b.at != b.to or b.at != AuroraMap.cells(0, "B")[0], "cede solo")

func test_la_sala_se_acomoda_sola_si_nadie_la_resuelve() -> void:
	var s := _sim(1, S.BLOCKS)
	_run(s, AuroraSim.ROOM_TIME + 25.0)
	assert_true(s.got.has(0))

func test_las_luces_del_lago_dependen_de_cuantos_juegan() -> void:
	for q in [[1, 1], [2, 2], [3, 2], [4, 3], [6, 3], [7, 4], [8, 4]]:
		var s := _sim(q[0], S.BELLS)
		assert_eq(s.lights.size(), q[1])
		assert_true(s.lights.size() <= q[0])
		for i in 40:
			s.notes = 99
			s.round_ = 2
			s._new_beat()
			assert_true(q[0] > 1 or not s.chord, "a solas no hay violetas")

func test_la_campana_suena_solo_a_tiempo() -> void:
	var s := _sim(1, S.BELLS)
	var h: AdventureBase.Hero = s.heroes[0]
	var i: int = s.lights[0][1]
	_put(h, AuroraMap.bell(i) * 1.0)
	_press(s, h)
	assert_true(not s.lights[0][2], "antes de tiempo no vale")
	while s.off_beat() < -0.1:
		_put(h, AuroraMap.bell(i))
		s.tick(DT)
	_press(s, h)
	assert_true(s.lights[0][2])

func test_las_campanas_aflojan_si_no_salen() -> void:
	var s := _sim(2, S.BELLS)
	var t := 0.0
	while s.step == S.BELLS and t < 400.0:
		s.tick(DT)
		t += DT
	assert_true(s.step > S.BELLS, "sin tocar nada, la canción termina avanzando")

func test_el_trineo_sube_mas_rapido_entre_todos() -> void:
	var far := []
	for many in [1, 2]:
		var s := _sim(2, S.SLED)
		s._next_ball = 999.0
		for i in 60 * 3:
			for h in s.heroes:
				_put(h, Vector2(s.sled - 2.0, s.sled_z + (0.6 if h.id == 1 else -0.6)) if h.id <= many else Vector2(s.sled - 9.0, 6))
				_hold(h, 1 if h.id <= many else 0, 0)
			s.tick(DT)
		far.append(s.sled)
	assert_true(far[1] > far[0] + 1.0, "%s" % [far])

func test_el_final_de_la_cuesta_pide_ayuda_pero_cede() -> void:
	var s := _sim(2, S.SLED)
	s.drifts.fill(0.0)
	s.sled = AuroraMap.STEEP
	var h: AdventureBase.Hero = s.heroes[0]
	var early := 0.0
	for i in 60 * 30:
		s._next_ball = 9.0
		_put(h, Vector2(s.sled - 2.0, s.sled_z))
		_put(s.heroes[1], Vector2(s.sled - 8.0, s.sled_z + 4.0))
		_hold(h, 1, 0)
		s.tick(DT)
		if i == 60 * 8:
			early = s.sled
	assert_true(early < AuroraMap.STEEP + 2.5, "a solas apenas se mueve: %f" % early)
	assert_true(s.sled_mode != "push", "al rato cede")

func test_la_manada_viene_cuando_aullan() -> void:
	var s := _sim(2, S.PACK)
	for h in s.heroes:
		_put(h, AuroraMap.PACK + Vector2(h.id, 0))
	_run(s, 0.3)
	assert_eq(s.buttons(s.heroes[0])[1], "Aullar")
	_press(s, s.heroes[0])
	_run(s, 0.3)
	assert_true(s.pack_t < 0.0, "falta alguien")
	_press(s, s.heroes[1])
	_run(s, 0.2)
	assert_true(s.pack_t >= 0.0)
	_run(s, 6.0)
	assert_eq(s.step, S.RIDE)

func test_los_lobos_no_se_enciman() -> void:
	var s := _sim(8, S.RIDE)
	for h in s.heroes:
		h.f = Vector2(h.id * 0.2, 0)
	_run(s, 3.0)
	for a in s.heroes:
		for b in s.heroes:
			assert_true(a == b or absf(a.f.x - b.f.x) > 1.7, "%f" % absf(a.f.x - b.f.x))

func test_el_soplo_congela_y_otra_persona_libera() -> void:
	var s := _sim(2, S.GUARDIAN)
	s._boss_enter("hunt")
	s._next_attack = 99.0
	s.breath = {"who": s.heroes[0], "a": PI * 0.5, "t": 0.0}
	s.heroes[0].safe = 0.0
	for i in int((AuroraSim.INHALE + 0.1) / DT):
		_put(s.heroes[0], s.boss_at() + Vector2(0, 16))
		_put(s.heroes[1], AuroraMap.ARENA + Vector2(-13, 10))
		s.tick(DT)
	assert_true(s.frozen.has(s.heroes[0]))
	assert_eq(s.heroes[0].hearts, AdventureBase.HEARTS - 1)
	s.breath = {}
	_put(s.heroes[1], Vector2(s.heroes[0].p.x + 2.0, s.heroes[0].p.z))
	_press(s, s.heroes[1])
	assert_true(not s.frozen.has(s.heroes[0]))

func test_el_hielo_de_una_sola_persona_se_rompe_solo() -> void:
	var s := _sim(1, S.GUARDIAN)
	s._boss_enter("hunt")
	s._next_attack = 99.0
	s.frozen[s.heroes[0]] = 3.4
	_run(s, 3.6)
	assert_true(s.frozen.is_empty())

func test_siempre_queda_fuego_en_el_circo() -> void:
	var s := _sim(1, S.GUARDIAN)
	s._boss_enter("hunt")
	s._next_attack = 99.0
	s.out.fill(7.0)
	_run(s, 0.1)
	assert_true(Array(s.out).any(func(q): return q <= 0.0))

func test_el_fuego_derrite_la_armadura_y_la_magia_sola_no() -> void:
	var s := _sim(1, S.GUARDIAN)
	var h: AdventureBase.Hero = s.heroes[0]
	s._boss_enter("hunt")
	s._next_attack = 99.0
	h.face = Vector2(0, -1)
	for flame in [false, true]:
		var was := s.ice
		_put(h, AuroraMap.ARENA + Vector2(0, 3))
		h.carry = "flame" if flame else ""
		h.carry_t = 9.0
		_press(s, h)
		_run(s, 1.2)
		assert_true(s.ice < was if flame else s.ice == was, "fuego: %s" % flame)

func test_se_termina_con_cualquier_cantidad_de_gente() -> void:
	for n in [1, 2, 4, 8]:
		for step in [S.EMBERS, S.TRACKS, S.BLOCKS, S.BELLS, S.SLED, S.PACK, S.GUARDIAN]:
			var s := _sim(n, step, true)
			var t := 0.0
			while s.step == step and t < 260.0:
				s.tick(DT)
				t += DT
			assert_true(s.step > step, "%d personas, misión %d, %d s" % [n, step, t])

func test_cada_mision_se_dibuja_con_cuadros_desparejos() -> void:
	var world := AuroraWorld.new()
	add_child(world)
	world.build()
	for step in S.values():
		var s := _sim(3 if step % 2 == 0 else 8, step, true)
		var view := AuroraView.new()
		add_child(view)
		view.setup(s, world)
		view.set_quality(step % 4)
		world.set_quality(step % 4)
		var last := Vector3.INF
		for i in 90:
			var dt: float = [0.016, 0.034, 0.007, 0.25][i % 4]
			for q in int(round(dt / DT)):
				s.tick(DT)
			view.draw(dt)
			assert_true(view.camera.position.is_finite() and view.camera.basis.is_finite(), "misión %d" % step)
			if last != Vector3.INF and s.step == step and not s.flying():
				assert_true(last.distance_to(view.camera.position) < 12.0, "la cámara saltó en la misión %d" % step)
			last = view.camera.position if s.step == step else Vector3.INF
		view.free()
	world.free()
