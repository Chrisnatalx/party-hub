## Tests de la cámara (encuadre puro) y de los nombres que no se pisan del HUD del Fútbol.
extends TestCase

func _frame(ball: Vector3, humans: Array) -> Dictionary:
	return FutbolHud.camera_frame(ball, humans)

func test_humanos_juntos_dan_la_distancia_minima() -> void:
	var humans := [Vector3(1, 0, 0), Vector3(-1, 0, 1), Vector3(0.5, 0, -1)]
	var f := _frame(Vector3.ZERO, humans)
	assert_eq(f.scale, 1.0, "escala mínima")
	var t := FutbolHud.camera_target(Vector3.ZERO, humans)
	var min_d := Vector2(FutbolHud.CAM_HEIGHT, FutbolHud.CAM_BACK).length()
	assert_true(absf(t.origin.distance_to(f.focus) - min_d) < 0.01, "distancia mínima %.2f" % t.origin.distance_to(f.focus))

func test_sin_humanos_es_la_distancia_minima() -> void:
	assert_eq(_frame(Vector3(5, 0, 3), []).scale, 1.0)

func test_humanos_dispersos_alejan_la_camara() -> void:
	var near := _frame(Vector3.ZERO, [Vector3(2, 0, 0), Vector3(-2, 0, 0)])
	var far := _frame(Vector3.ZERO, [Vector3(18, 0, 0), Vector3(-18, 0, -10)])
	assert_true(far.scale > near.scale, "dispersos: escala %.2f > %.2f" % [far.scale, near.scale])
	var t_far := FutbolHud.camera_target(Vector3.ZERO, [Vector3(18, 0, 0), Vector3(-18, 0, -10)])
	var t_near := FutbolHud.camera_target(Vector3.ZERO, [Vector3(2, 0, 0), Vector3(-2, 0, 0)])
	assert_true(t_far.origin.y > t_near.origin.y, "más alta al alejarse")
	assert_true(far.scale <= FutbolHud.CAM_MAX_SCALE, "nunca más lejos que el máximo")

func test_x_acotada_a_la_cancha() -> void:
	for bx in [-100.0, -25.0, 0.0, 25.0, 100.0]:
		var t := FutbolHud.camera_target(Vector3(bx, 0, 0), [Vector3(bx, 0, 12), Vector3(-bx, 0, -12)])
		assert_true(absf(t.origin.x) <= FutbolField.HALF_L, "x de la cámara %.1f con pelota en %.1f" % [t.origin.x, bx])
		var f := _frame(Vector3(bx, 0, 0), [])
		assert_true(absf(f.focus.x) <= FutbolHud.CAM_MAX_X + 0.001, "foco x %.1f" % f.focus.x)

func test_sigue_la_pelota_en_x_y_un_poco_en_z() -> void:
	var a := _frame(Vector3(-8, 0, 0), [])
	var b := _frame(Vector3(8, 0, 0), [])
	assert_true(b.focus.x > a.focus.x + 10.0, "sigue la X")
	var c := _frame(Vector3(0, 0, 10), [])
	assert_true(c.focus.z > 2.0 and c.focus.z < 10.0, "sigue un poco la Z: %.1f" % c.focus.z)

func test_la_camara_mira_un_poco_mas_alla_del_foco() -> void:
	var f := _frame(Vector3(3, 0, 2), [])
	var t := FutbolHud.camera_target(Vector3(3, 0, 2), [])
	var fwd := -t.basis.z
	var look: Vector3 = f.focus + Vector3(0, 0, -FutbolHud.CAM_LOOK_AHEAD)
	assert_true(fwd.normalized().dot((look - t.origin).normalized()) > 0.999)

func test_nombres_sin_superposicion_se_ven_todos() -> void:
	var rects := [Rect2(0, 0, 100, 30), Rect2(200, 0, 100, 30), Rect2(0, 100, 100, 30)]
	assert_eq(FutbolHud.visible_names(rects, [1.0, 2.0, 3.0]), [true, true, true] as Array[bool])

func test_nombres_que_se_pisan_gana_la_prioridad() -> void:
	var rects := [Rect2(0, 0, 100, 30), Rect2(50, 10, 100, 30), Rect2(120, 0, 100, 30)]
	# El 1 (más prioridad) se ve; el 0 y el 2 lo pisan y se ocultan.
	assert_eq(FutbolHud.visible_names(rects, [1.0, 5.0, 2.0]), [false, true, false] as Array[bool])
	# Si gana el 0, el 1 se oculta y el 2 (que solo pisaba al 1) se ve.
	assert_eq(FutbolHud.visible_names(rects, [9.0, 5.0, 2.0]), [true, false, true] as Array[bool])

func test_nombres_amontonados_nunca_se_pisan() -> void:
	var rects := []
	var prio := []
	for i in 8:
		rects.append(Rect2(i * 20.0, (i % 3) * 10.0, 90, 30))
		prio.append(float(i % 4))
	var vis := FutbolHud.visible_names(rects, prio)
	assert_true(vis.has(true), "al menos uno se ve")
	for i in 8:
		for j in range(i + 1, 8):
			if vis[i] and vis[j]:
				assert_false((rects[i] as Rect2).intersects(rects[j]), "%d y %d se pisan" % [i, j])

func test_hud_completo_en_un_partido() -> void:
	var g = load("res://games/futbol/futbol.gd").new()
	add_child(g)
	g.send = func(_id: int, _msg: Dictionary) -> void: pass
	g.rng.seed = 1
	var humans := []
	for i in 8:
		humans.append({"id": i + 1, "name": "J%d" % i, "color": "#%02x8040" % (i * 30)})
	g.start(humans)
	for i in 30:
		await get_tree().physics_frame
	var hud: FutbolHud = g.hud
	assert_eq(hud.chevron_count(), 8, "un chevron por humano")
	assert_true(hud.camera.current)
	assert_true(absf(hud.camera.global_position.x) <= FutbolField.HALF_L)
	assert_true(g.get_node_or_null("Estadio") != null, "hay estadio")
	# El estadio no tiene colisiones.
	var stack: Array = [g.get_node("Estadio")]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		assert_false(n is CollisionObject3D or n is CollisionShape3D, "sin colisión: %s" % n.name)
		stack.append_array(n.get_children())

func test_la_pelota_siempre_en_cuadro() -> void:
	var spread := [Vector3(-18, 0, -12), Vector3(18, 0, 12), Vector3(0, 0, -12)]
	for b in [Vector3(19.5, 0, 12.5), Vector3(-19.5, 0, -12.5), Vector3(19.5, 0, -12.5), Vector3(0, 0, 13), Vector3(-10, 0, 13)]:
		for humans in [[], spread, [Vector3(-15, 0, -10)]]:
			var f := _frame(b, humans)
			var s: float = f.scale
			assert_true(absf(b.x - f.focus.x) <= FutbolHud.FRAME_HALF_X * s + 0.01, "x: pelota %s foco %s" % [b, f.focus])
			var dz: float = b.z - f.focus.z
			assert_true(dz <= FutbolHud.FRAME_NEAR * s + 0.01 and -dz <= FutbolHud.FRAME_FAR * s + 0.01, "z: pelota %s foco %s" % [b, f.focus])
