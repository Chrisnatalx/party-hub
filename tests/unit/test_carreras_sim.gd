## Pista y manejo del juego de carreras (sin render).
extends TestCase

const DT := 1.0 / 60.0

func test_las_pistas_cierran_y_no_se_pisan() -> void:
	for id in RaceTracks.IDS:
		var t := RaceTracks.track(id)
		assert_true(t.length > 500.0 and t.length < 1000.0, "%s largo %.0f" % [id, t.length])
		assert_true(t.at(0).distance_to(t.at(t.length - 0.01)) < 0.1, "%s cierra" % id)
		for i in range(0, t.count, 5):
			assert_true(absf(t.bend(i)) < 1.0 / 16.0, "%s: curva muy cerrada en %d: r=%.1f" % [id, i, 1.0 / absf(t.bend(i))])
			for j in range(i + 60, mini(t.count, i + t.count - 60), 5):
				assert_true(t.pos[i].distance_to(t.pos[j]) > 30.0, "%s: tramos %d y %d muy cerca" % [id, i, j])

func test_locate_es_la_inversa_de_point() -> void:
	var t := RaceTrack.new()
	for s in [3.0, 120.0, 333.3, t.length - 2.0]:
		for d in [-6.0, 0.0, 5.0]:
			var q := t.locate(t.point(s, d))
			assert_true(absf(q.x - s) < 0.5 and absf(q.y - d) < 0.3, "s=%s d=%s -> %s" % [s, d, q])

func _run(k: KartSim, secs: float, x: float, brake := false, slide := false) -> void:
	for i in int(secs / DT):
		k.step(DT, x, brake, slide)

func test_acelera_solo_hasta_el_tope_y_frena() -> void:
	var t := RaceTrack.new()
	var k := KartSim.new(t, 0.0, 0.0)
	_run(k, 2.5, 0.0)
	assert_true(k.speed() > 15.0 and k.speed() <= KartSim.MAX_SPEED, "v=%.1f" % k.speed())
	_run(k, 1.0, 0.0, true)
	assert_true(k.speed() < 1.0, "frena: %.1f" % k.speed())

func test_stick_a_la_derecha_dobla_a_la_derecha() -> void:
	var t := RaceTrack.new()
	var k := KartSim.new(t, 0.0, 0.0)
	_run(k, 1.0, 0.0)
	var before := k.lateral
	_run(k, 0.4, 1.0)
	assert_true(k.lateral > before + 0.3, "%.2f -> %.2f" % [before, k.lateral])

func test_no_se_sale_del_banco_de_nieve() -> void:
	var t := RaceTrack.new()
	var k := KartSim.new(t, 0.0, 0.0)
	for i in 600:
		k.step(DT, 1.0, false, false)
		assert_true(absf(k.lateral) <= RaceTrack.EDGE + 0.01, "lateral %.2f" % k.lateral)

func test_derrapar_y_soltar_da_turbo() -> void:
	var t := RaceTrack.new()
	var k := KartSim.new(t, 0.0, -5.0)
	_run(k, 2.0, 0.0)
	_run(k, 0.9, 0.6, false, true)
	assert_true(k.charge_level() == 1, "carga %d" % k.charge_level())
	_run(k, DT * 1.5, 0.0)
	assert_true(k.boost > 0.0, "turbo")
	assert_eq(k.drift, 0)

func test_los_bots_dan_la_vuelta_sin_chocar_mucho() -> void:
	var t := RaceTrack.new()
	for lane in [-4.0, 0.0, 4.0]:
		var k := KartSim.new(t, -8.0, lane)
		var secs := 0.0
		var hits := 0
		while k.progress < t.length and secs < 60.0:
			k.step(DT, k.bot_steer(lane), false, false)
			secs += DT
			if k.hit > 0.3:
				hits += 1
		assert_true(secs < 45.0, "carril %s: %.1f s" % [lane, secs])
		assert_eq(hits, 0, "carril %s golpes" % lane)

func test_choque_separa_e_intercambia_velocidad() -> void:
	var t := RaceTrack.new()
	var a := KartSim.new(t, 0.0, 0.0)
	var b := KartSim.new(t, 1.5, 0.0)
	a.vel = Vector2(10, 0)
	KartSim.bump(a, b)
	assert_true(a.p.distance_to(b.p) >= KartSim.RADIUS * 2.0 - 0.01)
	assert_true(b.vel.x > 5.0 and a.vel.x < 5.0, "%s %s" % [a.vel, b.vel])
