## Tests de la geometría de la cancha.
extends TestCase

func test_dentro() -> void:
	assert_eq(FutbolField.classify(Vector3(0, 0.3, 0)).kind, "in")

func test_gol_en_x_positivo_es_de_rojo() -> void:
	var c := FutbolField.classify(Vector3(20.5, 0.5, 1.0))
	assert_eq(c.kind, "goal")
	assert_eq(c.team, "red")

func test_gol_en_x_negativo_es_de_azul() -> void:
	assert_eq(FutbolField.classify(Vector3(-20.5, 0.5, 0.0)).team, "blue")

func test_por_arriba_del_travesano_es_fondo() -> void:
	var c := FutbolField.classify(Vector3(20.5, 2.5, 0.0))
	assert_eq(c.kind, "end")
	assert_eq(c.x_sign, 1)

func test_al_lado_del_arco_es_fondo() -> void:
	assert_eq(FutbolField.classify(Vector3(-20.5, 0.3, 6.0)).kind, "end")

func test_costado() -> void:
	assert_eq(FutbolField.classify(Vector3(5, 0.3, 13.5)).kind, "side")

func test_puntos_de_reanudacion_dentro_de_la_cancha() -> void:
	assert_eq(FutbolField.restart_point("throw_in", Vector3(5, 0, 13.6)), Vector3(5, 0, FutbolField.HALF_W - 0.3))
	assert_eq(FutbolField.restart_point("corner", Vector3(20.6, 0, -4)), Vector3(FutbolField.HALF_L - 0.5, 0, -(FutbolField.HALF_W - 0.5)))
	assert_eq(FutbolField.restart_point("goal_kick", Vector3(-20.6, 0, 7)), Vector3(-(FutbolField.HALF_L - 2.0), 0, 0))
	assert_eq(FutbolField.restart_point("kickoff", Vector3(3, 0, 3)), Vector3.ZERO)
	assert_eq(FutbolField.restart_point("free_kick", Vector3(25, 0, 20)), Vector3(FutbolField.HALF_L - 0.5, 0, FutbolField.HALF_W - 0.5))

func test_build_crea_piso_y_dos_arcos() -> void:
	var f := FutbolField.new()
	add_child(f)
	f.build()
	assert_true(f.get_node_or_null("Piso") != null)
	assert_true(f.get_node_or_null("ArcoRojo") != null)
	assert_true(f.get_node_or_null("ArcoAzul") != null)

func test_borde_de_la_linea_sigue_dentro() -> void:
	assert_eq(FutbolField.classify(Vector3(20.2, 0.5, 0.0)).kind, "in")
	assert_eq(FutbolField.classify(Vector3(5, 0.3, 13.2)).kind, "in")

func test_mas_alla_de_la_red_es_fondo() -> void:
	assert_eq(FutbolField.classify(Vector3(20.0 + FutbolField.GOAL_DEPTH + 0.5, 0.5, 0.0)).kind, "end")

func test_red_con_su_propio_cuerpo() -> void:
	var f := FutbolField.new()
	add_child(f)
	f.build()
	assert_true(f.get_node_or_null("RedRojo") != null)
	assert_true(f.get_node_or_null("RedAzul") != null)

func _tirar_a_la_red(speed: float) -> FutbolBall:
	var f := FutbolField.new()
	add_child(f)
	f.build()
	var ball := FutbolBall.new()
	ball.setup()
	add_child(ball)
	ball.place(Vector3(18, 0.5, 0))
	ball.global_position = Vector3(18, 0.5, 0)
	ball.release()
	ball.gravity_scale = 0.0
	ball.linear_velocity = Vector3(speed, 0, 0)
	for i in 30:
		await get_tree().physics_frame
	return ball

func test_la_red_absorbe_la_pelota_a_8_ms() -> void:
	var ball := await _tirar_a_la_red(8.0)
	assert_eq(FutbolField.classify(ball.global_position).kind, "goal")
	assert_true(ball.linear_velocity.x >= -0.1, "rebota: vx=%s" % ball.linear_velocity.x)

func test_la_red_absorbe_la_pelota_a_26_ms() -> void:
	var ball := await _tirar_a_la_red(26.0)
	assert_eq(FutbolField.classify(ball.global_position).kind, "goal")
	assert_true(ball.linear_velocity.x >= -0.1, "rebota: vx=%s" % ball.linear_velocity.x)

func test_debajo_del_piso_no_es_gol() -> void:
	assert_eq(FutbolField.classify(Vector3(20.5, -0.5, 0.0)).kind, "end", "pelota hundida bajo el arco")
	assert_eq(FutbolField.classify(Vector3(20.5, 0.0, 0.0)).kind, "goal", "apoyada en el piso sí")
