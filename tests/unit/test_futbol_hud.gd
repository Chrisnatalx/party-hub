## Tests del HUD del Fútbol en un partido de verdad (cámara, chevrons, estadio y nombres).
extends TestCase

func _game() -> Node:
	var g = load("res://games/futbol/futbol.gd").new()
	add_child(g)
	g.send = func(_id: int, _msg: Dictionary) -> void: pass
	g.rng.seed = 1
	var humans := []
	for i in 8:
		humans.append({"id": i + 1, "name": "J%d" % i, "color": "#%02x8040" % (i * 30)})
	g.start(humans)
	return g

func test_hud_completo_en_un_partido() -> void:
	var g := _game()
	for i in 30:
		await get_tree().process_frame
	var hud: FutbolHud = g.hud
	assert_eq(hud.chevron_count(), 8, "un chevron por humano")
	assert_true(hud.camera.current)
	assert_true(absf(hud.camera.global_position.x) <= FutbolCamera.MAX_X)
	assert_eq(hud.overlay.obstacle_rects().size(), 1, "el marcador es obstáculo de los nombres")
	assert_true(g.get_node_or_null("Estadio") != null, "hay estadio")
	# El estadio no tiene colisiones.
	var stack: Array = [g.get_node("Estadio")]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		assert_false(n is CollisionObject3D or n is CollisionShape3D, "sin colisión: %s" % n.name)
		stack.append_array(n.get_children())

func test_el_nombre_3d_no_vuelve_al_reconectar() -> void:
	var g := _game()
	await get_tree().process_frame
	var f: Footballer = g.footballers[g.human_slot[1]]
	assert_false(f.model._name_label.visible, "el nombre lo dibuja el HUD")
	g.on_player_disconnected(1)
	g.on_player_reconnected(1)
	f.model.set_label("Otra")
	assert_false(f.model._name_label.visible, "ni al reconectar ni con set_label")
	assert_true(f.model.head_height() > 1.5 and f.model.head_height() < 2.5)
