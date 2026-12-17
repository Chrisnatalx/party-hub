## El Arena con física real: empujar a un jugador hacia afuera lo elimina.
## Tarda ~5 s porque la física corre en tiempo real (cuenta 3-2-1 incluida).
extends TestCase

const Arena := preload("res://games/arena/arena.gd")

func test_empujado_afuera_queda_eliminado_y_el_otro_gana_la_ronda() -> void:
	var arena: PartyGame = Arena.new()
	add_child(arena)
	var sent := []
	arena.send = func(id: int, msg: Dictionary) -> void: sent.append([id, msg])
	arena.start([{"id": 1, "name": "Ana", "color": "#e63946"}, {"id": 2, "name": "Beto", "color": "#3a86ff"}])
	# El jugador 1 aparece en +X; empujarlo hacia +X lo saca de la plataforma.
	arena.on_input(1, {"x": 1.0, "y": 0.0, "a": false})
	var ball: RigidBody3D = arena.balls[1]
	var frames_desde_el_borde := -1
	for i in 60 * 12:
		await get_tree().physics_frame
		if frames_desde_el_borde >= 0:
			frames_desde_el_borde += 1
		elif Vector2(ball.global_position.x, ball.global_position.z).length() > Arena.PLATFORM_RADIUS:
			frames_desde_el_borde = 0
		if arena.rules.round_over:
			break
	assert_true(arena.rules.round_over, "la ronda terminó")
	assert_eq(arena.rules.last_round_winner, 2)
	var eliminated := sent.filter(func(s): return s[0] == 1 and s[1].t == "state" and s[1].text == "¡Eliminado!")
	assert_eq(eliminated.size(), 1, "avisó al celular del eliminado")
	# Se elimina apenas está claramente afuera, no cuando ya cayó lejos.
	assert_true(ball.global_position.y > -3.0, "eliminado antes de caer mucho (y=%.2f)" % ball.global_position.y)
	# Caer libre de y=0,6 a y=-1 ya lleva ~0,57 s; antes eran ~1,3 s (con FALL_Y = -6).
	assert_true(frames_desde_el_borde >= 0 and frames_desde_el_borde <= 42, "eliminado ≤0,7 s después de pasar el borde (%d frames)" % frames_desde_el_borde)
	# Sigue visible mientras cae y sin fuerza del joystick en el aire.
	assert_true(ball.visible, "se ve caer")
	var v0 := Vector2(ball.linear_velocity.x, ball.linear_velocity.z).length()
	for i in 10:
		await get_tree().physics_frame
	var v1 := Vector2(ball.linear_velocity.x, ball.linear_velocity.z).length()
	assert_true(v1 <= v0 + 0.001, "el joystick no empuja en el aire (%.3f -> %.3f)" % [v0, v1])
	# Cuando ya cayó lejos se oculta y se congela.
	for i in 60 * 3:
		await get_tree().physics_frame
		if not ball.visible:
			break
	assert_false(ball.visible, "se oculta al caer lejos")
	assert_true(ball.freeze, "queda congelada al caer lejos")

func test_desconectado_se_ve_gris() -> void:
	var arena: PartyGame = Arena.new()
	add_child(arena)
	arena.start([{"id": 1, "name": "Ana", "color": "#e63946"}, {"id": 2, "name": "Beto", "color": "#3a86ff"}])
	arena.on_player_disconnected(2)
	assert_true(arena.labels[2].modulate.a < 1.0)
	arena.on_player_reconnected(2)
	assert_eq(arena.labels[2].modulate.a, 1.0)

func test_embestida_lleva_mas_lejos_que_solo_empujar() -> void:
	var arena: PartyGame = Arena.new()
	add_child(arena)
	arena.start([{"id": 1, "name": "Ana", "color": "#e63946"}, {"id": 2, "name": "Beto", "color": "#3a86ff"}])
	arena.phase_time = Arena.COUNTDOWN  # sin cuenta regresiva: arranca en el próximo frame
	# Los dos empujan hacia afuera (1 en +X, 2 en -X); solo el 1 embiste.
	arena.on_input(1, {"x": 1.0, "y": 0.0, "a": true})
	arena.on_input(2, {"x": -1.0, "y": 0.0, "a": false})
	for i in 30:  # medio segundo
		await get_tree().physics_frame
	var con_dash: float = arena.balls[1].global_position.x - Arena.SPAWN_RADIUS
	var sin_dash: float = -Arena.SPAWN_RADIUS - arena.balls[2].global_position.x
	assert_true(sin_dash > 0.3, "sin embestir igual se mueve (%.2f)" % sin_dash)
	assert_true(con_dash > sin_dash + 1.5, "la embestida se nota (%.2f vs %.2f)" % [con_dash, sin_dash])
	assert_eq(arena.inputs[1].cooldown > 0.0, true, "la embestida quedó en recarga")

func test_al_terminar_la_ronda_los_que_quedan_no_se_mueven() -> void:
	var arena: PartyGame = Arena.new()
	add_child(arena)
	arena.start([{"id": 1, "name": "Ana", "color": "#e63946"}, {"id": 2, "name": "Beto", "color": "#3a86ff"}])
	arena.phase_time = Arena.COUNTDOWN
	arena.on_input(1, {"x": 1.0, "y": 0.0, "a": true})
	arena.on_input(2, {"x": 1.0, "y": 0.0, "a": false})  # Beto va hacia el centro
	for i in 60 * 5:
		await get_tree().physics_frame
		if arena.rules.round_over:
			break
	assert_true(arena.rules.round_over, "la ronda terminó")
	var ball: RigidBody3D = arena.balls[2]
	var pos := ball.global_position
	arena.on_input(2, {"x": -1.0, "y": 0.0, "a": true})
	arena.on_input(2, {"x": 0.0, "y": 1.0, "a": false})
	arena.on_input(2, {"x": 0.0, "y": 1.0, "a": true})
	for i in 30:
		await get_tree().physics_frame
	assert_true(ball.global_position.distance_to(pos) < 0.0001, "el ganador quedó quieto (se movió %.4f)" % ball.global_position.distance_to(pos))
	assert_true(ball.freeze, "el ganador quedó congelado")
