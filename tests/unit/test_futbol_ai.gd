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
	# Adaptado (ajustes 2.6): "libre" ahora es sin rival a menos de 2 m. La marca
	# pasa de 2,5 m a 1,5 m para que el humano siga marcado.
	var marker := _p(7, "blue", "mid", 7, -4.5)  # a 1,5 m del humano: marcado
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
	assert_eq(d.intent.kind, "clear", "despeje: un saque nunca queda colgado")

# --- Avance, tiro y pases (revisión de f4cd144) ---

func test_conduce_con_sprint_si_no_hay_rivales_adelante() -> void:
	var me := _p(1, "red", "mid", 0, 0)
	var behind := _p(6, "blue", "def", -4, 0)  # atrás: no lo frena
	var d := AiBrain.decide(me, _snap(Vector2(0.7, 0), 1, [me, behind]))
	assert_true(d.move.x > 0.9)
	assert_true(d.sprint, "campo libre adelante: sprint")

func test_conduce_sin_sprint_con_un_rival_adelante() -> void:
	var me := _p(1, "red", "mid", 0, 0)
	var ahead := _p(6, "blue", "def", 4, 1)  # a 4 m, adelante: no presiona pero frena el sprint
	var d := AiBrain.decide(me, _snap(Vector2(0.7, 0), 1, [me, ahead]))
	assert_eq(d.intent, {})
	assert_false(d.sprint)

func test_rival_a_3m_por_detras_no_es_presion() -> void:
	var me := _p(1, "red", "mid", 0, 0)
	var chaser := _p(6, "blue", "def", -2.5, 0.5)
	var mate := _p(2, "red", "fwd", 8, 4)
	var d := AiBrain.decide(me, _snap(Vector2(0.7, 0), 1, [me, chaser, mate]))
	assert_eq(d.intent, {}, "sigue conduciendo")
	assert_true(d.move.x > 0.9)

func test_rival_pegado_por_detras_si_es_presion() -> void:
	var me := _p(1, "red", "mid", 0, 0)
	var chaser := _p(6, "blue", "def", -1.2, 0)
	var mate := _p(2, "red", "fwd", 8, 4)
	var d := AiBrain.decide(me, _snap(Vector2(0.7, 0), 1, [me, chaser, mate]))
	assert_eq(d.intent.kind, "pass")
	assert_eq(d.intent.target, 2)

func test_presionado_de_frente_prefiere_el_pase_adelante() -> void:
	# Los dos compañeros están igual de libres; uno adelante y otro atrás.
	var me := _p(1, "red", "mid", 0, 0)
	var rival := _p(6, "blue", "def", 2.5, 0)  # de frente, a 2,5 m: presión pero no encima
	var back := _p(2, "red", "def", -7, -6)
	var fwd := _p(4, "red", "fwd", 7, -6)
	var d := AiBrain.decide(me, _snap(Vector2(0.7, 0), 1, [me, rival, back, fwd]))
	assert_eq(d.intent.kind, "pass")
	assert_eq(d.intent.target, 4)

func test_el_que_pateo_no_persigue_su_pelota_enseguida() -> void:
	var a := _p(1, "red", "mid", 0, 0)
	var b := _p(2, "red", "def", -6, 0)
	var s := _snap(Vector2(2, 0), -1, [a, b])
	s.ball_vel = Vector2(10, 0)
	s.last_kick_slot = 1
	s.kick_age = 0.2
	var da := AiBrain.decide(a, s)
	assert_true(da.move.x < 0.5, "el que pateó no la persigue")
	assert_true(AiBrain.decide(b, s).move.x > 0.9, "va el siguiente más cercano")
	s.kick_age = 0.8
	assert_true(AiBrain.decide(a, s).move.x > 0.9, "pasado 0,5 s vuelve a ser candidato")

func test_el_destinatario_del_pase_va_a_cortarla() -> void:
	var target := _p(4, "red", "fwd", 8, 3)
	var nearer := _p(2, "red", "mid", 2, 2)
	var s := _snap(Vector2(0, 0), -1, [target, nearer])
	s.ball_vel = Vector2(10, 0)
	s.last_kick_slot = 1
	s.kick_age = 0.3
	s.pass_target = 4
	var d := AiBrain.decide(target, s)
	var t := 8.0 * sqrt(73.0) / 8.0 / 7.0  # distancia / 7
	var intercept := Vector2(10.0 * t, 0)
	assert_true(d.move.normalized().dot((intercept - (target.pos as Vector2)).normalized()) > 0.99,
		"corre a donde va a estar la pelota")
	assert_true(d.move.x > 0.0, "no vuelve hacia la pelota")
	var dn := AiBrain.decide(nearer, s)
	var to_ball: Vector2 = (Vector2.ZERO - (nearer.pos as Vector2)).normalized()
	assert_true(dn.move.length() < 0.9 or dn.move.normalized().dot(to_ball) < 0.9, "el compañero no le roba el pase")

func test_pase_viejo_ya_no_tiene_destinatario() -> void:
	var target := _p(4, "red", "fwd", 8, 3)
	var nearer := _p(2, "red", "mid", 2, 0)
	var s := _snap(Vector2(0, 0), -1, [target, nearer])
	s.pass_target = 4
	s.kick_age = 2.5
	assert_true(AiBrain.decide(nearer, s).move.x < -0.9, "pasados 2 s va el más cercano")

func test_dueno_que_no_esta_en_la_lista_es_pelota_suelta() -> void:
	var a := _p(1, "red", "mid", 0, 0)
	var d := AiBrain.decide(a, _snap(Vector2(3, 0), 42, [a]))
	assert_true(d.move.x > 0.9, "va a la pelota")
	assert_eq(d.intent, {})

func test_no_presiona_al_arquero_rival_con_la_pelota() -> void:
	var me := _p(1, "red", "fwd", 14, 0)
	var gk := _p(5, "blue", "gk", 19, 0)
	var ball := Vector2(18.3, 0)
	var d := AiBrain.decide(me, _snap(ball, 5, [me, gk]))
	assert_eq(d.intent, {})
	assert_true(d.move.x < 0.0, "se retira hacia su base")

func test_arquero_sin_companero_lejos_pasa_al_mas_cercano() -> void:
	var gk := _p(0, "red", "gk", -19, 0)
	var mate := _p(1, "red", "def", -17, 1)  # a menos de MIN_PASS_DIST
	var d := AiBrain.decide(gk, _snap(Vector2(-18.3, 0), 0, [gk, mate]))
	assert_eq(d.intent.kind, "pass")
	assert_eq(d.intent.target, 1)

func test_arquero_sin_companeros_despeja() -> void:
	var gk := _p(0, "red", "gk", -19, 0)
	var d := AiBrain.decide(gk, _snap(Vector2(-18.3, 0), 0, [gk]))
	assert_eq(d.intent.kind, "clear")

func test_saque_prefiere_un_companero_no_pegado() -> void:
	var taker := _p(2, "red", "mid", 0, -13)
	var stuck := _p(3, "red", "mid", 1, -12, true)  # pegado, aunque humano y libre
	var far := _p(4, "red", "fwd", 6, -6)
	var s := _restart_snap(Vector2(0, -12.5), 2, [taker, stuck, far], "throw_in", 2)
	assert_eq(AiBrain.decide(taker, s).intent.target, 4)
	var s2 := _restart_snap(Vector2(0, -12.5), 2, [taker, stuck], "throw_in", 2)
	assert_eq(AiBrain.decide(taker, s2).intent.target, 3, "si es el único, igual se la da")

func test_saque_sin_kind_pasa_aunque_haya_tiro() -> void:
	# Sin kind no se sabe si es córner o falta: se pasa (no se tira).
	var taker := _p(4, "red", "fwd", 9, 1)
	var mate := _p(2, "red", "mid", 4, 6)
	var s := _snap(Vector2(9.7, 1), 4, [taker, mate])
	s.restart = {"taker_slot": 4}
	var d := AiBrain.decide(taker, s)
	assert_eq(d.intent.kind, "pass")

func test_el_que_saca_camina_hasta_la_pelota() -> void:
	var taker := _p(2, "red", "mid", -3, -10)
	var s := _restart_snap(Vector2(0, -12.7), -1, [taker], "throw_in", 2)
	var d := AiBrain.decide(taker, s)
	var to_ball: Vector2 = (Vector2(0, -12.7) - (taker.pos as Vector2)).normalized()
	assert_true(d.move.normalized().dot(to_ball) > 0.99)
	assert_eq(d.intent, {})

func test_recien_recibida_no_pasa_presionado_y_despues_si() -> void:
	var me := _p(1, "red", "mid", 0, 0)
	var mate := _p(4, "red", "fwd", 8, 6)
	var rival := _p(6, "blue", "mid", 1.0, 0.5)
	var s := _snap(Vector2(0.7, 0), 1, [me, mate, rival])
	s.owner_time = 0.1
	var d := AiBrain.decide(me, s)
	assert_true(d.intent.is_empty(), "primer toque: conduce")
	assert_true(d.move.length() > 0.5, "se mueve con la pelota")
	s.owner_time = AiBrain.FIRST_TOUCH
	assert_eq(AiBrain.decide(me, s).intent.get("kind", ""), "pass", "pasado el primer toque pasa")

func test_pase_desviado_ya_no_tiene_destinatario() -> void:
	var target := _p(4, "red", "fwd", 8, 3)
	var nearer := _p(2, "red", "mid", 2, 0)
	var s := _snap(Vector2(0, 0), -1, [target, nearer])
	s.pass_target = 4
	s.kick_age = 0.3
	s.last_kick_slot = 1
	s.ball_vel = Vector2(10, 0)
	assert_true(AiBrain.decide(nearer, s).move.x <= 0.5, "va hacia el destinatario: el compañero no la busca")
	s.ball_vel = Vector2(-10, 0)  # rebotó: se aleja del destinatario
	assert_true(AiBrain.decide(nearer, s).move.x < -0.9, "pelota suelta: va el más cercano")

func test_no_tira_si_un_defensor_tapa_los_dos_palos() -> void:
	var me := _p(1, "red", "fwd", 10, 0)
	var wall := _p(6, "blue", "def", 12, 0)  # pegado a la línea de tiro de los dos palos
	var d := AiBrain.decide(me, _snap(Vector2(10.7, 0), 1, [me, wall]))
	assert_true(d.intent.get("kind", "") != "shoot", "no tira contra el defensor")

func test_con_un_palo_tapado_tira_al_otro() -> void:
	var me := _p(1, "red", "fwd", 10, 0)
	var gk := _p(5, "blue", "gk", 19.2, -1.0)        # elige el palo +z (lejos del arquero)
	var wall := _p(6, "blue", "def", 15.5, 0.9)      # tapa el palo +z
	var d := AiBrain.decide(me, _snap(Vector2(10.7, 0), 1, [me, gk, wall]))
	assert_eq(d.intent.get("kind", ""), "shoot")
	assert_true(d.intent.stick.y < 0.0, "tira al palo libre")

## Arquero con la pelota y un rival encima: despeja (por arriba, en futbol.gd)
## hacia el lado contrario al rival, en vez de un pase corto que le cortan.
func test_arquero_presionado_despeja_lejos_del_rival() -> void:
	var gk := _p(5, "blue", "gk", 19.2, -1.0)
	var mate := _p(7, "blue", "mid", 10, 5)
	var rival := _p(4, "red", "fwd", 18.0, -1.5)
	var d := AiBrain.decide(gk, _snap(Vector2(18.5, -1.0), 5, [gk, mate, rival]))
	assert_eq(d.intent.get("kind", ""), "clear")
	assert_true(d.intent.stick.y > 0.0, "hacia el lado sin rival (+z)")

## Sin rival cerca pero con la línea de pase tapada, tampoco pasa por ahí.
func test_arquero_no_pasa_por_una_linea_tapada() -> void:
	var gk := _p(0, "red", "gk", -19, 0)
	var mate := _p(1, "red", "def", -10, 0)
	var rival := _p(9, "blue", "fwd", -14, 0.3)  # en la línea, a 5 m del arquero
	var d := AiBrain.decide(gk, _snap(Vector2(-18.3, 0), 0, [gk, mate, rival]))
	assert_true(d.intent.get("kind", "") != "pass" or d.intent.target != 1, "no pasa por la línea tapada")

## Ajustes 2.6: a 2,5 m de su marca el humano ya cuenta como libre (antes hacía
## falta 3 m) y se lleva el pase.
func test_presionado_pasa_a_un_humano_con_la_marca_a_2_5m() -> void:
	var me := _p(1, "red", "mid", 0, 0)
	var rival := _p(6, "blue", "def", -1.5, 0)
	var marker := _p(7, "blue", "mid", 7, -3.5)  # a 2,5 m del humano
	var ai_marker := _p(8, "blue", "fwd", 6, 10)
	var ai_mate := _p(2, "red", "fwd", 6, 6)
	var hu_mate := _p(3, "red", "mid", 7, -6, true)
	var d := AiBrain.decide(me, _snap(Vector2(0.7, 0), 1, [me, rival, marker, ai_marker, ai_mate, hu_mate]))
	assert_eq(d.intent.kind, "pass")
	assert_eq(d.intent.target, 3, "el humano a 2,5 m de su marca está libre")

## Ajustes 2.6: el bonus por humano libre (+12) le gana a una IA bastante más
## libre (con +6 ganaba la IA).
func test_bonus_humano_libre_le_gana_a_una_ia_mas_libre() -> void:
	var me := _p(1, "red", "mid", 0, 0)
	var rival := _p(6, "blue", "def", -1.5, 0)
	var ai_mate := _p(2, "red", "fwd", 8, 6)          # sin nadie cerca
	var hu_mate := _p(3, "red", "mid", 6, -6, true)
	var marker := _p(7, "blue", "mid", 6, -9)          # a 3 m del humano
	var d := AiBrain.decide(me, _snap(Vector2(0.7, 0), 1, [me, rival, ai_mate, hu_mate, marker]))
	assert_eq(d.intent.kind, "pass")
	assert_eq(d.intent.target, 3)

## Ajustes 2.3: contra un humano la IA quita recién a 0,9 m; contra otra IA, a 1,2 m.
func test_no_le_quita_a_un_humano_a_1_1m_y_a_una_ia_si() -> void:
	var me := _p(5, "blue", "def", 2.1, 0)
	var hu := _p(1, "red", "fwd", 1.0, 0, true)
	var d := AiBrain.decide(me, _snap(Vector2(1.7, 0), 1, [me, hu]))
	assert_true(d.move.x < 0.0, "igual va hacia el poseedor")
	assert_eq(d.intent, {}, "a 1,1 m de un humano no quita")
	var ai := _p(1, "red", "fwd", 1.0, 0)
	assert_eq(AiBrain.decide(me, _snap(Vector2(1.7, 0), 1, [me, ai])).intent.get("kind", ""), "tackle")
	me.pos = Vector2(1.85, 0)
	assert_eq(AiBrain.decide(me, _snap(Vector2(1.7, 0), 1, [me, hu])).intent.get("kind", ""), "tackle", "a 0,85 m sí")

## Ajustes 2.5: un pedido de pase reciente gana aunque haya un compañero mejor
## (y aunque no esté presionado).
func _pedido_snap(age: float, hu_x: float) -> Dictionary:
	var me := _p(1, "red", "mid", 0, 0)
	var rival := _p(6, "blue", "def", 1.5, 0)
	var ai_mate := _p(2, "red", "fwd", 8, 6)
	var hu_mate := _p(3, "red", "def", hu_x, -6, true)
	var marker := _p(7, "blue", "mid", hu_x, -7)      # marcado: sin pedido no se la daría
	var s := _snap(Vector2(0.7, 0), 1, [me, rival, ai_mate, hu_mate, marker])
	s.owner_time = 1.0
	s.pass_request = {"slot": 3, "age": age}
	return s

func test_pedido_de_pase_pasa_a_ese_humano() -> void:
	var s := _pedido_snap(0.2, -4)
	var me: Dictionary = s.players[0]
	var d := AiBrain.decide(me, s)
	assert_eq(d.intent.get("kind", ""), "pass")
	assert_eq(d.intent.get("target", -1), 3, "le pasa al que pidió")
	s.pass_request = {}
	assert_eq(AiBrain.decide(me, s).intent.get("target", -1), 2, "sin pedido elige otro")

func test_pedido_viejo_no_cuenta() -> void:
	var s := _pedido_snap(AiBrain.PASS_REQUEST_TIME + 0.1, -4)
	assert_eq(AiBrain.decide(s.players[0], s).intent.get("target", -1), 2)

func test_pedido_sin_presion_igual_pasa() -> void:
	var s := _pedido_snap(0.2, -4)
	s.players.remove_at(1)  # sin el rival encima: sin pedido, conduciría
	var me: Dictionary = s.players[0]
	assert_eq(AiBrain.decide(me, s).intent.get("target", -1), 3)
	s.pass_request = {}
	assert_eq(AiBrain.decide(me, s).intent, {}, "sin pedido conduce")

func test_pedido_respeta_el_primer_toque() -> void:
	var s := _pedido_snap(0.2, -4)
	s.owner_time = 0.1
	assert_true(AiBrain.decide(s.players[0], s).intent.is_empty())

func test_pedido_fuera_de_alcance_conduce_hacia_el() -> void:
	var s := _pedido_snap(0.2, -4)
	var hu: Dictionary = s.players[3]
	hu.pos = Vector2(-28, -6)  # a ~28,6 m
	var d := AiBrain.decide(s.players[0], s)
	assert_true(d.intent.get("kind", "") != "pass", "lejos: no pasa")
	var to_hu: Vector2 = ((hu.pos as Vector2) - Vector2(0, 0)).normalized()
	assert_true(d.move.normalized().dot(to_hu) > 0.95, "conduce hacia el que pidió")

## El pedido es del equipo que lo hizo: la IA rival lo ignora.
func test_pedido_de_otro_equipo_no_cuenta() -> void:
	var s := _pedido_snap(0.2, -4)
	var me := _p(9, "blue", "fwd", 0, 0)
	var mate := _p(8, "blue", "mid", -8, 6)
	var s2 := _snap(Vector2(-0.7, 0), 9, [me, mate, s.players[3]])
	s2.owner_time = 1.0
	s2.pass_request = {"slot": 3, "age": 0.1}
	assert_true(AiBrain.decide(me, s2).intent.get("target", -1) != 3)

## Ajustes 2.2: no intenta quitarle a un humano que recién la recibió (gastaría la recarga).
func test_no_le_quita_a_un_humano_recien_recibida() -> void:
	var me := _p(5, "blue", "def", 1.8, 0)
	var hu := _p(1, "red", "fwd", 1.0, 0, true)
	var s := _snap(Vector2(1.7, 0), 1, [me, hu])
	s.owner_time = 0.3
	assert_eq(AiBrain.decide(me, s).intent, {}, "protegido")
	s.owner_time = Footballer.HUMAN_SHIELD_TIME
	assert_eq(AiBrain.decide(me, s).intent.get("kind", ""), "tackle", "pasada la protección")

## El arquero le pasa al que pidió solo con la línea de pase libre (si no, se la
## cortan y vuelve el ciclo de intercepción).
func test_arquero_no_pasa_al_que_pidio_por_una_linea_tapada() -> void:
	var gk := _p(0, "red", "gk", -19, 0)
	var hu := _p(3, "red", "mid", -10, 0, true)
	var rival := _p(9, "blue", "fwd", -13, 0.3)  # en la línea, a 6 m del arquero
	var s := _snap(Vector2(-18.3, 0), 0, [gk, hu, rival])
	s.owner_time = 2.0
	s.pass_request = {"slot": 3, "age": 0.2}
	var d := AiBrain.decide(gk, s)
	assert_true(d.intent.get("kind", "") != "pass" or d.intent.target != 3, "no pasa por la línea tapada")
	hu.pos = Vector2(-10, 8)  # con la línea libre, sí
	assert_eq(AiBrain.decide(gk, s).intent.get("target", -1), 3)

## Con tiro libre y un pedido fresco, la IA pasa (el pedido le gana al tiro).
func test_pedido_le_gana_al_tiro() -> void:
	var me := _p(1, "red", "fwd", 10, 0)
	var hu := _p(3, "red", "mid", 2, -6, true)
	var s := _snap(Vector2(10.7, 0), 1, [me, hu])
	s.owner_time = 1.0
	assert_eq(AiBrain.decide(me, s).intent.get("kind", ""), "shoot", "sin pedido tira")
	s.pass_request = {"slot": 3, "age": 0.2}
	var d := AiBrain.decide(me, s)
	assert_eq(d.intent.get("kind", ""), "pass")
	assert_eq(d.intent.get("target", -1), 3)
