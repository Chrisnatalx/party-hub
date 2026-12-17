## Tests de decisiones de la IA sobre estados armados a mano.
extends TestCase

func _p(slot: int, team: String, role: String, x: float, z: float, human := false) -> Dictionary:
	return {"slot": slot, "team": team, "role": role, "pos": Vector2(x, z), "facing": Vector2(1, 0), "human": human}

func _snap(ball: Vector2, owner: int, players: Array) -> Dictionary:
	return {"ball": ball, "owner_slot": owner, "players": players, "restart": {}}

func _restart_snap(ball: Vector2, owner: int, players: Array, kind: String, taker: int) -> Dictionary:
	var s := _snap(ball, owner, players)
	s.restart = {"kind": kind, "team": "red", "taker_slot": taker, "point": ball}
	return s

func test_arquero_sigue_la_pelota_sobre_su_linea() -> void:
	var gk := _p(0, "red", "gk", -19.0, 0.0)
	var d := AiBrain.decide(gk, _snap(Vector2(-10, 2.0), -1, [gk]))
	assert_true(d.move.y > 0.1, "sube hacia z=2")
	var d2 := AiBrain.decide(gk, _snap(Vector2(-10, 10.0), -1, [gk]))
	assert_true(d2.move.y > 0.1, "sube hacia el palo")
	var target_z := AiBrain.gk_target(gk, Vector2(-10, 10.0)).y
	assert_true(target_z <= FutbolField.GOAL_HALF_W - 0.3)

func test_arquero_azul_se_para_sobre_su_propia_linea() -> void:
	var gk := _p(5, "blue", "gk", 19.0, 0.0)
	var t := AiBrain.gk_target(gk, Vector2(0, -20.0))
	assert_true(t.x > FutbolField.HALF_L - 1.5, "línea de Azul en +X")
	assert_true(t.y >= -FutbolField.GOAL_HALF_W + 0.3)

func test_ia_mas_cercana_va_a_la_pelota_suelta() -> void:
	var a := _p(1, "red", "mid", 0, 0)
	var b := _p(2, "red", "def", -10, 0)
	var s := _snap(Vector2(3, 0), -1, [a, b])
	assert_true(AiBrain.decide(a, s).move.x > 0.9)
	# La pelota está justo en +X desde b: si b la persiguiera, move.x sería ~1.
	assert_true(AiBrain.decide(b, s).move.x <= 0.5, "el que no es el más cercano no corre a la pelota")

func test_solo_uno_por_equipo_persigue_la_pelota_suelta() -> void:
	var ball := Vector2(5, 3)
	var players := [_p(1, "red", "def", -6, 0), _p(2, "red", "mid", 2, 5), _p(3, "red", "mid", 1, -4),
		_p(4, "red", "fwd", 8, 0), _p(6, "blue", "def", 12, 0), _p(7, "blue", "mid", 6, 6)]
	var s := _snap(ball, -1, players)
	var chasers := {"red": 0, "blue": 0}
	for p in players:
		var d := AiBrain.decide(p, s)
		var to_ball: Vector2 = (ball - (p.pos as Vector2)).normalized()
		if d.move.length() > 0.9 and d.move.normalized().dot(to_ball) > 0.99:
			chasers[p.team] += 1
	assert_eq(chasers.red, 1, "un solo rojo")
	assert_eq(chasers.blue, 1, "un solo azul")

func test_no_le_roba_la_pelota_suelta_a_un_humano_mas_cerca() -> void:
	var ai := _p(1, "red", "mid", 0, 0)
	var hu := _p(2, "red", "fwd", 2, 0, true)
	var d := AiBrain.decide(ai, _snap(Vector2(3, 0), -1, [ai, hu]))
	assert_true(d.move.distance_to(Vector2(1, 0)) > 0.3, "no corre directo a la pelota")

func test_con_pelota_cerca_del_arco_tira() -> void:
	var me := _p(1, "red", "fwd", 10, 0)
	var d := AiBrain.decide(me, _snap(Vector2(10.7, 0), 1, [me]))
	assert_eq(d.intent.kind, "shoot")

func test_lejos_del_arco_no_tira() -> void:
	var me := _p(1, "red", "fwd", 4, 0)
	var d := AiBrain.decide(me, _snap(Vector2(4.7, 0), 1, [me]))
	assert_eq(d.intent, {})
	assert_true(d.move.x > 0.9, "avanza")

func test_sin_angulo_no_tira_y_sigue_hacia_el_arco() -> void:
	# A 6 m del arco pero casi sobre la línea de fondo: el arco casi no se ve.
	var me := _p(1, "red", "fwd", 19, 6)
	var d := AiBrain.decide(me, _snap(Vector2(19.5, 6), 1, [me]))
	assert_eq(d.intent, {})
	assert_true(d.move.y < -0.5, "se cierra hacia el centro del arco")

func test_tira_al_palo_lejos_del_arquero() -> void:
	var me := _p(1, "red", "fwd", 10, 0)
	var gk := _p(5, "blue", "gk", 19.2, 1.5)
	var d := AiBrain.decide(me, _snap(Vector2(10.7, 0), 1, [me, gk]))
	assert_eq(d.intent.kind, "shoot")
	assert_true(d.intent.stick.y < -0.3, "al palo de -Z, lejos del arquero")
	assert_true(d.intent.charge <= PassLogic.OVERCHARGE_FROM, "sin sobrecarga (no sale alto)")

func test_presionado_pasa_y_prefiere_humano() -> void:
	var me := _p(1, "red", "mid", 0, 0)
	var rival := _p(5, "blue", "def", 1.5, 0)
	var ai_mate := _p(2, "red", "fwd", 8, 2)
	var hu_mate := _p(3, "red", "mid", 7, -3, true)
	var d := AiBrain.decide(me, _snap(Vector2(0.7, 0), 1, [me, rival, ai_mate, hu_mate]))
	assert_eq(d.intent.kind, "pass")
	assert_eq(d.intent.target, 3)

func test_presionado_no_pasa_a_un_humano_marcado() -> void:
	var me := _p(1, "red", "mid", 0, 0)
	var rival := _p(6, "blue", "def", -1.5, 0)  # detrás: no tapa ninguna línea de pase
	var marker := _p(7, "blue", "mid", 7, -3.5)  # a 2,5 m del humano: marcado aunque no pegado
	var ai_marker := _p(8, "blue", "fwd", 6, 10)  # a 4 m de la IA: menos libre que sin nadie
	var ai_mate := _p(2, "red", "fwd", 6, 6)
	var hu_mate := _p(3, "red", "mid", 7, -6, true)
	var d := AiBrain.decide(me, _snap(Vector2(0.7, 0), 1, [me, rival, marker, ai_marker, ai_mate, hu_mate]))
	assert_eq(d.intent.kind, "pass")
	assert_eq(d.intent.target, 2, "el humano no está libre")

func test_no_pasa_a_un_companero_pegado() -> void:
	var me := _p(1, "red", "mid", 0, 0)
	var rival := _p(6, "blue", "def", 1.5, 0)
	var near := _p(2, "red", "fwd", 0, 1.0, true)
	var far := _p(3, "red", "mid", -6, 6)
	var d := AiBrain.decide(me, _snap(Vector2(0.7, 0), 1, [me, rival, near, far]))
	assert_eq(d.intent.kind, "pass")
	assert_eq(d.intent.target, 3)

func test_sin_presion_avanza_al_arco_rival() -> void:
	var me := _p(6, "blue", "mid", 0, 0)
	var d := AiBrain.decide(me, _snap(Vector2(-0.7, 0), 6, [me]))
	assert_true(d.move.x < -0.9)
	assert_eq(d.intent, {})

func test_defensa_el_mas_cercano_presiona_y_quita_si_esta_encima() -> void:
	var me := _p(5, "blue", "def", 2.0, 0)
	var rival := _p(1, "red", "fwd", 1.0, 0)
	var s := _snap(Vector2(1.7, 0), 1, [me, rival])
	var d := AiBrain.decide(me, s)
	assert_true(d.move.x < 0.0, "va hacia el poseedor")
	assert_eq(d.intent.kind, "tackle")

func test_presiona_sin_quitar_si_esta_lejos() -> void:
	var me := _p(6, "blue", "def", 6.0, 0)
	var rival := _p(1, "red", "fwd", 1.0, 0)
	var d := AiBrain.decide(me, _snap(Vector2(1.7, 0), 1, [me, rival]))
	assert_true(d.move.x < -0.9, "corre al poseedor")
	assert_eq(d.intent, {})

func test_presiona_la_ia_aunque_haya_un_humano_mas_cerca() -> void:
	# Elección documentada: el humano decide solo; entre las IA presiona la más cercana.
	var me := _p(6, "blue", "def", 6.0, 0)
	var hu := _p(7, "blue", "mid", 2.0, 0, true)
	var rival := _p(1, "red", "fwd", 1.0, 0)
	var d := AiBrain.decide(me, _snap(Vector2(1.7, 0), 1, [me, hu, rival]))
	assert_true(d.move.x < -0.9, "corre al poseedor")

func test_defendiendo_el_resto_vuelve_a_su_base() -> void:
	var presser := _p(6, "blue", "def", 3.0, 0)
	var me := _p(7, "blue", "mid", -5.0, 8.0)
	var rival := _p(1, "red", "fwd", 1.0, 0)
	var ball := Vector2(1.7, 0)
	var d := AiBrain.decide(me, _snap(ball, 1, [presser, me, rival]))
	var to_base := (AiBrain.base_pos(me, ball) - (me.pos as Vector2)).normalized()
	assert_true(d.move.length() > 0.3, "se mueve")
	assert_true(d.move.normalized().dot(to_base) > 0.99, "va a su base, no al poseedor")
	assert_eq(d.intent, {})

func test_atacando_acompana_mas_adelante_que_defendiendo() -> void:
	var me := _p(2, "red", "mid", -4, 5)
	var mate := _p(4, "red", "fwd", 2, 0)
	var rival := _p(9, "blue", "fwd", 2, 0)
	var ball := Vector2(2.7, 0)
	var att := AiBrain.decide(me, _snap(ball, 4, [me, mate, rival]))
	var def_presser := _p(1, "red", "def", 1, 0)
	var dfd := AiBrain.decide(me, _snap(ball, 9, [me, def_presser, mate, rival]))
	assert_true(att.move.x > dfd.move.x + 0.2, "con la pelota se suelta hacia adelante")

func test_bases_separadas_y_dentro_de_la_cancha() -> void:
	for team in ["red", "blue"]:
		var first := 1 if team == "red" else 6
		var roles := ["def", "mid", "mid", "fwd"]
		for bx in [-20.0, -10.0, 0.0, 10.0, 20.0]:
			for bz in [-13.0, 0.0, 13.0]:
				var ball := Vector2(bx, bz)
				var pts := []
				for i in 4:
					var b := AiBrain.base_pos(_p(first + i, team, roles[i], 0, 0), ball)
					assert_true(absf(b.x) <= FutbolField.HALF_L - 1.0 and absf(b.y) <= FutbolField.HALF_W - 1.0,
						"%s base %s dentro con pelota %s" % [team, b, ball])
					pts.append(b)
				for i in 4:
					for j in range(i + 1, 4):
						var gap: float = (pts[i] as Vector2).distance_to(pts[j])
						assert_true(gap >= 4.0, "%s %d-%d separados (%.1f) con pelota %s" % [team, i, j, gap, ball])

func test_la_ia_nunca_barre() -> void:
	var players := [_p(0, "red", "gk", -19, 0), _p(1, "red", "def", -8, 0), _p(2, "red", "mid", 0, 4),
		_p(3, "red", "mid", 0, -4), _p(4, "red", "fwd", 6, 0), _p(5, "blue", "gk", 19, 0),
		_p(6, "blue", "def", 8, 0), _p(7, "blue", "mid", 1, 4), _p(8, "blue", "mid", 1, -4), _p(9, "blue", "fwd", -6, 0)]
	for owner in range(-1, 10):
		for p in players:
			var d := AiBrain.decide(p, _snap(Vector2(0.5, 0.5), owner, players))
			assert_true(d.intent.get("kind", "") != "slide")

func test_arquero_con_pelota_la_pasa() -> void:
	var gk := _p(0, "red", "gk", -19, 0)
	var mate := _p(1, "red", "def", -10, 5)
	var d := AiBrain.decide(gk, _snap(Vector2(-18.3, 0), 0, [gk, mate]))
	assert_eq(d.intent.kind, "pass")
	assert_eq(d.intent.target, 1)

func test_arquero_pasa_al_mas_libre() -> void:
	var gk := _p(0, "red", "gk", -19, 0)
	var marked := _p(1, "red", "def", -12, 4)
	var rival := _p(9, "blue", "fwd", -12, 5)
	var free := _p(2, "red", "mid", -10, -6)
	var d := AiBrain.decide(gk, _snap(Vector2(-18.3, 0), 0, [gk, marked, rival, free]))
	assert_eq(d.intent.kind, "pass")
	assert_eq(d.intent.target, 2)

func test_en_un_saque_los_que_no_sacan_quedan_quietos() -> void:
	var taker := _p(2, "red", "mid", 0, -13)
	var other := _p(1, "red", "def", -10, 0)
	var rival := _p(6, "blue", "def", 5, 0)
	var s := _restart_snap(Vector2(0, -13), 2, [taker, other, rival], "throw_in", 2)
	for p in [other, rival]:
		var d := AiBrain.decide(p, s)
		assert_eq(d.move, Vector2.ZERO)
		assert_eq(d.intent, {})

func test_lateral_la_ia_pasa() -> void:
	var taker := _p(2, "red", "mid", 0, -13)
	var mate := _p(4, "red", "fwd", 6, -6)
	var s := _restart_snap(Vector2(0, -12.5), 2, [taker, mate], "throw_in", 2)
	var d := AiBrain.decide(taker, s)
	assert_eq(d.intent.kind, "pass")
	assert_eq(d.intent.target, 4)

func test_corner_sin_angulo_la_ia_pasa() -> void:
	var taker := _p(4, "red", "fwd", 20, 13)
	var mate := _p(2, "red", "mid", 14, 2)
	var s := _restart_snap(Vector2(19.7, 12.7), 4, [taker, mate], "corner", 4)
	var d := AiBrain.decide(taker, s)
	assert_eq(d.intent.kind, "pass")
	assert_eq(d.intent.target, 2)

func test_tiro_libre_cerca_del_arco_la_ia_tira() -> void:
	var taker := _p(4, "red", "fwd", 9, 1)
	var mate := _p(2, "red", "mid", 4, 6)
	var s := _restart_snap(Vector2(9.7, 1), 4, [taker, mate], "free_kick", 4)
	var d := AiBrain.decide(taker, s)
	assert_eq(d.intent.kind, "shoot")

func test_tiro_libre_lejos_la_ia_pasa() -> void:
	var taker := _p(4, "red", "fwd", -5, 1)
	var mate := _p(2, "red", "mid", 4, 6)
	var s := _restart_snap(Vector2(-4.3, 1), 4, [taker, mate], "free_kick", 4)
	var d := AiBrain.decide(taker, s)
	assert_eq(d.intent.kind, "pass")
	assert_eq(d.intent.target, 2)

func test_saque_de_arco_el_arquero_pasa() -> void:
	var gk := _p(0, "red", "gk", -17, 0)
	var mate := _p(1, "red", "def", -8, -5)
	var s := _restart_snap(Vector2(-16.3, 0), 0, [gk, mate], "goal_kick", 0)
	var d := AiBrain.decide(gk, s)
	assert_eq(d.intent.kind, "pass")
	assert_eq(d.intent.target, 1)

func test_saque_sin_companeros_a_tiro_igual_saca() -> void:
	var taker := _p(2, "red", "mid", -10, -13)
	var s := _restart_snap(Vector2(-10, -12.5), 2, [taker], "throw_in", 2)
	var d := AiBrain.decide(taker, s)
	assert_eq(d.intent.kind, "shoot", "despeje: un saque nunca queda colgado")
